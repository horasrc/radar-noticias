--=============================================================================
-- RADAR · Jerarquía de las estructuras (Requisitos_Estructura, fase 1)
-- 17 - Padre-hijo con historia mensual, tabla de cierre (closure) y control de cargas
--
-- Qué guarda: quién cuelga de quién en cada estructura (RADAR_TC_ESTRUCTURA), con
-- cualquier número de niveles, y todas las relaciones antecesor → descendiente ya
-- calculadas para consultar "mis superiores" y "mis dependientes" sin recursión.
--
--   RADAR_TB_CARGA_ESTRUCTURA        cada carga: estructura, mes, origen, estado y totales
--   RADAR_STG_JERARQUIA_ESTRUCTURA   nodos recibidos, antes de validar y publicar
--   RADAR_TC_JERARQUIA_ESTRUCTURA    padre-hijo publicado, por mes (nodos activos e inactivos)
--   RADAR_TC_JERARQUIA_CIERRE        antecesor → descendiente (con distancia) de los nodos activos
--   RADAR_TB_CIERRE_CONTROL          por mes y estructura: SUCIA (hay que regenerar) o LISTA
--   RADAR_TC_ESTRUCTURA.fuente_jerarquia  SP generador de la estructura (NULL = desde la plantilla)
--
--   RADAR_FN_JERARQUIA_MES                     último mes publicado <= un mes dado
--   RADAR_SP_FUENTE_ESTRUCTURA_PLANTILLA       generador: arma el árbol desde RADAR_TC_EMPLEADO_PLANTILLA
--   RADAR_SP_CARGA_ESTRUCTURA_CREAR            abre una carga y corre el generador (o la deja para carga manual)
--   RADAR_SP_CARGA_ESTRUCTURA_VALIDAR          integridad y comparación contra lo publicado
--   RADAR_SP_CARGA_ESTRUCTURA_PUBLICAR         altas, cambios, transferencias y bajas lógicas + cierre (una transacción)
--   RADAR_SP_CARGA_ESTRUCTURA_EJECUTAR         crear + validar + publicar (para el job mensual o diario)
--   RADAR_SP_CARGA_ESTRUCTURA_DETALLE          la carga, sus errores y sus diferencias
--   RADAR_SP_GENERA_JERARQUIA_CIERRE           recalcula la tabla de cierre de un mes y estructura
--   RADAR_SP_CONTROLA_ACTUALIZACION_CIERRE     regenera las que quedaron SUCIA (ej. tras un cambio a mano)
--   RADAR_SP_CONSULTA_JERARQUIA_CIERRE         superiores o dependientes de una persona
--   RADAR_TR_JERARQUIA_INVALIDA_CIERRE         trigger: cualquier cambio al padre-hijo marca SUCIA
--
-- Estados de la carga: RECIBIDA → VALIDADA | INVALIDA | SIN_CAMBIOS → PUBLICANDO → PUBLICADA | ERROR
-- Estados del cierre:  SUCIA (el padre-hijo cambió) | LISTA (se puede consultar)
--
-- Contrato de un generador (para agregar Premier, ONE... sin tocar el validador ni el publicador):
--   PROCEDURE PORTAL.RADAR_SP_FUENTE_ESTRUCTURA_<NOMBRE> @idCarga BIGINT
--   inserta en RADAR_STG_JERARQUIA_ESTRUCTURA (id_carga, clave_nodo, clave_nodo_padre, nom_nodo,
--   tipo_nodo, nivel, num_empleado, es_titular) los nodos del mes y la estructura de la carga.
--     tipo_nodo   R = raíz (una sola, sin padre) · U = unidad (divisional, sucursal...) · P = persona
--     clave_nodo  clave de negocio única en la estructura (ej. 'U:S3', 'P:55555555')
--     es_titular  1 = la persona encabeza la unidad de la que cuelga (gerente, subdirector...):
--                 sus dependientes son los de esa unidad. 0 = solo lo suyo.
--     nivel       nivel organizacional (orden de RADAR_TC_NIVEL) o NULL
--   Se registra en RADAR_TC_ESTRUCTURA.fuente_jerarquia = 'RADAR_SP_FUENTE_ESTRUCTURA_<NOMBRE>'.
--
-- Reglas: varias estructuras (id_estructura) · historia mensual (cve_mes = AAAAMM) · id_nodo es
-- IDENTITY y se conserva dentro del mes · los nodos que se van quedan inactivos (fuera del cierre) ·
-- solo se publica lo que cambió · si falla una etapa se deshace todo · sin llaves foráneas.
--
-- Errores de negocio: THROW 50180..50191. Requiere 03 y 11. Re-ejecutable.
--=============================================================================

-- USE [INT_COMER]
-- GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

--=============================================================================
-- Generador de cada estructura
--=============================================================================
IF COL_LENGTH(N'PORTAL.RADAR_TC_ESTRUCTURA', N'fuente_jerarquia') IS NULL
    ALTER TABLE [PORTAL].[RADAR_TC_ESTRUCTURA] ADD [fuente_jerarquia] SYSNAME NULL;
GO

--=============================================================================
-- Cargas
--=============================================================================
IF OBJECT_ID(N'[PORTAL].[RADAR_TB_CARGA_ESTRUCTURA]', N'U') IS NULL
BEGIN
    CREATE TABLE [PORTAL].[RADAR_TB_CARGA_ESTRUCTURA](
        [id_carga]             BIGINT IDENTITY(1,1) NOT NULL,
        [cve_mes]              INT            NOT NULL,
        [id_estructura]        BIGINT         NOT NULL,
        [origen]               SYSNAME        NOT NULL,     -- SP generador o MANUAL
        [estado]               VARCHAR(15)    NOT NULL CONSTRAINT [DF_RADAR_TB_CARGA_ESTRUCTURA_estado] DEFAULT ('RECIBIDA'),
        [cve_mes_base]         INT            NULL,         -- mes publicado contra el que se comparó
        [total_recibidos]      INT            NOT NULL CONSTRAINT [DF_RADAR_TB_CARGA_ESTRUCTURA_rec]   DEFAULT (0),
        [total_altas]          INT            NOT NULL CONSTRAINT [DF_RADAR_TB_CARGA_ESTRUCTURA_alt]   DEFAULT (0),
        [total_cambios]        INT            NOT NULL CONSTRAINT [DF_RADAR_TB_CARGA_ESTRUCTURA_cam]   DEFAULT (0),
        [total_transferencias] INT            NOT NULL CONSTRAINT [DF_RADAR_TB_CARGA_ESTRUCTURA_tra]   DEFAULT (0),
        [total_bajas]          INT            NOT NULL CONSTRAINT [DF_RADAR_TB_CARGA_ESTRUCTURA_baj]   DEFAULT (0),
        [total_errores]        INT            NOT NULL CONSTRAINT [DF_RADAR_TB_CARGA_ESTRUCTURA_err]   DEFAULT (0),
        [mensaje]              NVARCHAR(2000) NULL,
        [fec_inicio]           DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TB_CARGA_ESTRUCTURA_ini]   DEFAULT (SYSDATETIME()),
        [fec_validacion]       DATETIME2(7)   NULL,
        [fec_fin]              DATETIME2(7)   NULL,
        [usr_crea]             VARCHAR(50)    NOT NULL CONSTRAINT [DF_RADAR_TB_CARGA_ESTRUCTURA_usr]   DEFAULT (SUSER_SNAME()),
        [usr_act]              VARCHAR(50)    NULL,
        CONSTRAINT [PK_RADAR_TB_CARGA_ESTRUCTURA] PRIMARY KEY CLUSTERED ([id_carga] ASC),
        CONSTRAINT [CK_RADAR_TB_CARGA_ESTRUCTURA_estado] CHECK ([estado] IN
            ('RECIBIDA', 'VALIDADA', 'INVALIDA', 'SIN_CAMBIOS', 'PUBLICANDO', 'PUBLICADA', 'ERROR')),
        CONSTRAINT [CK_RADAR_TB_CARGA_ESTRUCTURA_mes] CHECK ([cve_mes] BETWEEN 200001 AND 299912 AND [cve_mes] % 100 BETWEEN 1 AND 12)
    );
    CREATE NONCLUSTERED INDEX [IX_RADAR_TB_CARGA_ESTRUCTURA_estructura]
        ON [PORTAL].[RADAR_TB_CARGA_ESTRUCTURA] ([id_estructura], [cve_mes], [id_carga] DESC) INCLUDE ([estado]);
END;
GO

--=============================================================================
-- Tabla de paso: lo que entrega el generador
--=============================================================================
IF OBJECT_ID(N'[PORTAL].[RADAR_STG_JERARQUIA_ESTRUCTURA]', N'U') IS NULL
BEGIN
    CREATE TABLE [PORTAL].[RADAR_STG_JERARQUIA_ESTRUCTURA](
        [id_stg]           BIGINT IDENTITY(1,1) NOT NULL,
        [id_carga]         BIGINT         NOT NULL,
        [clave_nodo]       VARCHAR(60)    NULL,
        [clave_nodo_padre] VARCHAR(60)    NULL,
        [nom_nodo]         NVARCHAR(200)  NULL,
        [tipo_nodo]        CHAR(1)        NULL,
        [nivel]            INT            NULL,
        [num_empleado]     BIGINT         NULL,
        [es_titular]       BIT            NOT NULL CONSTRAINT [DF_RADAR_STG_JERARQUIA_titular] DEFAULT (0),
        [nivel_relativo]   INT            NULL,      -- lo calcula el validador (raíz = 0)
        [accion]           VARCHAR(15)    NULL,      -- ALTA | CAMBIO | TRANSFERENCIA | IGUAL (validador)
        [error]            NVARCHAR(400)  NULL,
        CONSTRAINT [PK_RADAR_STG_JERARQUIA_ESTRUCTURA] PRIMARY KEY CLUSTERED ([id_stg] ASC)
    );
    CREATE NONCLUSTERED INDEX [IX_RADAR_STG_JERARQUIA_carga]
        ON [PORTAL].[RADAR_STG_JERARQUIA_ESTRUCTURA] ([id_carga], [clave_nodo]) INCLUDE ([clave_nodo_padre]);
END;
GO

--=============================================================================
-- Padre-hijo publicado (maestra). Una fila por nodo, mes y estructura.
--=============================================================================
IF OBJECT_ID(N'[PORTAL].[RADAR_TC_JERARQUIA_ESTRUCTURA]', N'U') IS NULL
BEGIN
    CREATE TABLE [PORTAL].[RADAR_TC_JERARQUIA_ESTRUCTURA](
        [id_nodo]          BIGINT IDENTITY(1,1) NOT NULL,
        [cve_mes]          INT            NOT NULL,
        [id_estructura]    BIGINT         NOT NULL,
        [clave_nodo]       VARCHAR(60)    NOT NULL,
        [clave_nodo_padre] VARCHAR(60)    NULL,
        [id_nodo_padre]    BIGINT         NULL,
        [nom_nodo]         NVARCHAR(200)  NOT NULL,
        [tipo_nodo]        CHAR(1)        NOT NULL,
        [nivel]            INT            NULL,
        [nivel_relativo]   INT            NOT NULL CONSTRAINT [DF_RADAR_TC_JERARQUIA_nivel_rel] DEFAULT (0),
        [num_empleado]     BIGINT         NULL,
        [es_titular]       BIT            NOT NULL CONSTRAINT [DF_RADAR_TC_JERARQUIA_titular]   DEFAULT (0),
        [activo]           BIT            NOT NULL CONSTRAINT [DF_RADAR_TC_JERARQUIA_activo]    DEFAULT (1),
        [id_carga]         BIGINT         NULL,      -- última carga que lo cambió
        [fec_act]          DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_JERARQUIA_fec_act]   DEFAULT (SYSDATETIME()),
        [usr_act]          VARCHAR(50)    NULL,
        [fec_crea]         DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_JERARQUIA_fec_crea]  DEFAULT (SYSDATETIME()),
        [usr_crea]         VARCHAR(50)    NOT NULL CONSTRAINT [DF_RADAR_TC_JERARQUIA_usr_crea]  DEFAULT (SUSER_SNAME()),
        CONSTRAINT [PK_RADAR_TC_JERARQUIA_ESTRUCTURA] PRIMARY KEY CLUSTERED ([id_nodo] ASC),
        CONSTRAINT [CK_RADAR_TC_JERARQUIA_tipo] CHECK ([tipo_nodo] IN ('R', 'U', 'P'))
    );
    CREATE UNIQUE NONCLUSTERED INDEX [UQ_RADAR_TC_JERARQUIA_clave]
        ON [PORTAL].[RADAR_TC_JERARQUIA_ESTRUCTURA] ([cve_mes], [id_estructura], [clave_nodo]);
    CREATE NONCLUSTERED INDEX [IX_RADAR_TC_JERARQUIA_empleado]
        ON [PORTAL].[RADAR_TC_JERARQUIA_ESTRUCTURA] ([cve_mes], [id_estructura], [num_empleado])
        INCLUDE ([id_nodo_padre], [es_titular], [tipo_nodo])
        WHERE [activo] = 1 AND [num_empleado] IS NOT NULL;
END;
GO

--=============================================================================
-- Tabla de cierre: relaciones antecesor → descendiente de los nodos activos
--   (cada nodo consigo mismo con distancia 0)
--=============================================================================
IF OBJECT_ID(N'[PORTAL].[RADAR_TC_JERARQUIA_CIERRE]', N'U') IS NULL
BEGIN
    CREATE TABLE [PORTAL].[RADAR_TC_JERARQUIA_CIERRE](
        [cve_mes]         INT     NOT NULL,
        [id_estructura]   BIGINT  NOT NULL,
        [id_antecesor]    BIGINT  NOT NULL,
        [id_descendiente] BIGINT  NOT NULL,
        [distancia]       INT     NOT NULL,
        CONSTRAINT [PK_RADAR_TC_JERARQUIA_CIERRE] PRIMARY KEY CLUSTERED
            ([cve_mes], [id_estructura], [id_antecesor], [id_descendiente])
    );
    CREATE NONCLUSTERED INDEX [IX_RADAR_TC_JERARQUIA_CIERRE_desc]
        ON [PORTAL].[RADAR_TC_JERARQUIA_CIERRE] ([cve_mes], [id_estructura], [id_descendiente])
        INCLUDE ([id_antecesor], [distancia]);
END;
GO

--=============================================================================
-- Control del cierre por mes y estructura
--=============================================================================
IF OBJECT_ID(N'[PORTAL].[RADAR_TB_CIERRE_CONTROL]', N'U') IS NULL
BEGIN
    CREATE TABLE [PORTAL].[RADAR_TB_CIERRE_CONTROL](
        [cve_mes]        INT           NOT NULL,
        [id_estructura]  BIGINT        NOT NULL,
        [estado]         VARCHAR(10)   NOT NULL,
        [relaciones]     INT           NOT NULL CONSTRAINT [DF_RADAR_TB_CIERRE_CONTROL_rel] DEFAULT (0),
        [fec_cambio]     DATETIME2(7)  NOT NULL CONSTRAINT [DF_RADAR_TB_CIERRE_CONTROL_cam] DEFAULT (SYSDATETIME()),
        [fec_generacion] DATETIME2(7)  NULL,
        [id_carga]       BIGINT        NULL,
        CONSTRAINT [PK_RADAR_TB_CIERRE_CONTROL] PRIMARY KEY CLUSTERED ([cve_mes], [id_estructura]),
        CONSTRAINT [CK_RADAR_TB_CIERRE_CONTROL_estado] CHECK ([estado] IN ('SUCIA', 'LISTA'))
    );
END;
GO

--=============================================================================
-- Trigger: cualquier cambio al padre-hijo (la publicación o uno a mano) deja el
-- cierre de ese mes y estructura en SUCIA hasta que se regenere.
--=============================================================================
CREATE OR ALTER TRIGGER [PORTAL].[RADAR_TR_JERARQUIA_INVALIDA_CIERRE]
ON [PORTAL].[RADAR_TC_JERARQUIA_ESTRUCTURA]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted) RETURN;

    MERGE [PORTAL].[RADAR_TB_CIERRE_CONTROL] AS t
    USING (SELECT cve_mes, id_estructura FROM inserted
           UNION
           SELECT cve_mes, id_estructura FROM deleted) AS s
       ON t.cve_mes = s.cve_mes AND t.id_estructura = s.id_estructura
     WHEN MATCHED THEN UPDATE SET estado = 'SUCIA', fec_cambio = SYSDATETIME()
     WHEN NOT MATCHED THEN INSERT (cve_mes, id_estructura, estado, relaciones, fec_cambio)
                           VALUES (s.cve_mes, s.id_estructura, 'SUCIA', 0, SYSDATETIME());
END;
GO

--=============================================================================
-- Último mes publicado de la estructura que sea <= @cveMes (NULL si no hay).
-- Un mes sin carga propia usa el anterior: SIN_CAMBIOS no copia nada.
--=============================================================================
CREATE OR ALTER FUNCTION [PORTAL].[RADAR_FN_JERARQUIA_MES] (@idEstructura BIGINT, @cveMes INT)
RETURNS INT
AS
BEGIN
    RETURN (SELECT MAX(cve_mes) FROM PORTAL.RADAR_TB_CIERRE_CONTROL
             WHERE id_estructura = @idEstructura AND cve_mes <= @cveMes);
END;
GO

--=============================================================================
-- Generador desde la plantilla vigente (RADAR_TC_EMPLEADO_PLANTILLA):
--   R            la estructura
--   U:D<clave>   divisional          (cuelga de la raíz)
--   U:S<clave>   subdirección        (de su divisional, o de la raíz si no tiene)
--   U:U<clave>   sucursal            (de su subdirección, divisional o raíz)
--   P:<registro> persona. Con alcance (script 11) DIVISIONAL, SUBDIRECCION o SUCURSAL es
--                titular y cuelga de esa unidad; con ESTRUCTURA, de la raíz; con PROPIO (o si
--                le falta la clave de su alcance) cuelga de su unidad más baja y no es titular.
-- Así "mis dependientes" da lo mismo que el equipo de RADAR_SP_HOME_PERSONA.
-- Si una unidad llega con dos padres distintos, el validador lo marca como error.
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_FUENTE_ESTRUCTURA_PLANTILLA]
    @idCarga BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @e BIGINT, @hoy DATETIME2 = SYSDATETIME(), @nombre NVARCHAR(100);
    SELECT @e = id_estructura FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA WHERE id_carga = @idCarga;
    SELECT @nombre = nombre_estructura FROM PORTAL.RADAR_TC_ESTRUCTURA WHERE id_estructura = @e;

    SELECT p.registro, p.nombre,
           NULLIF(LTRIM(RTRIM(p.clave_divisional)), '')   AS d, p.divisional,
           NULLIF(LTRIM(RTRIM(p.clave_subdireccion)), '') AS s, p.subdireccion,
           NULLIF(LTRIM(RTRIM(p.clave_sucursal)), '')     AS u, p.sucursal,
           ISNULL(ep.alcance, 'PROPIO') AS alcance, n.orden AS nivel
      INTO #p
      FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA p
      LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA_PUESTO ep ON ep.id_estructura = p.id_estructura
                AND ep.clave_puesto = p.clave_puesto AND ep.activo = 1
      LEFT JOIN PORTAL.RADAR_TC_NIVEL n ON n.id_nivel = ep.id_nivel
     WHERE p.id_estructura = @e AND p.activo = 1 AND @hoy BETWEEN p.fec_ini AND ISNULL(p.fec_fin, '2999-12-31');

    DECLARE @nNac INT = (SELECT orden FROM PORTAL.RADAR_TC_NIVEL WHERE clave_nivel = 'NACIONAL'),
            @nDiv INT = (SELECT orden FROM PORTAL.RADAR_TC_NIVEL WHERE clave_nivel = 'DIVISIONAL'),
            @nSub INT = (SELECT orden FROM PORTAL.RADAR_TC_NIVEL WHERE clave_nivel = 'SUBDIRECCION'),
            @nSuc INT = (SELECT orden FROM PORTAL.RADAR_TC_NIVEL WHERE clave_nivel = 'SUCURSAL');

    INSERT INTO PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA
           (id_carga, clave_nodo, clave_nodo_padre, nom_nodo, tipo_nodo, nivel, num_empleado, es_titular)
    SELECT @idCarga, 'R', NULL, @nombre, 'R', @nNac, NULL, 0
    UNION ALL
    SELECT @idCarga, 'U:D' + d, 'R', ISNULL(MAX(divisional), N'Divisional ' + d), 'U', @nDiv, NULL, 0
      FROM #p WHERE d IS NOT NULL GROUP BY d
    UNION ALL
    SELECT @idCarga, 'U:S' + s, ISNULL('U:D' + d, 'R'), ISNULL(MAX(subdireccion), N'Subdirección ' + s), 'U', @nSub, NULL, 0
      FROM #p WHERE s IS NOT NULL GROUP BY s, d
    UNION ALL
    SELECT @idCarga, 'U:U' + u, COALESCE('U:S' + s, 'U:D' + d, 'R'), ISNULL(MAX(sucursal), N'Sucursal ' + u), 'U', @nSuc, NULL, 0
      FROM #p WHERE u IS NOT NULL GROUP BY u, s, d
    UNION ALL
    SELECT @idCarga, 'P:' + CAST(registro AS VARCHAR(20)),
           CASE WHEN t.unidad IS NOT NULL THEN t.unidad
                ELSE COALESCE('U:U' + u, 'U:S' + s, 'U:D' + d, 'R') END,
           nombre, 'P', nivel, registro, CASE WHEN t.unidad IS NOT NULL THEN 1 ELSE 0 END
      FROM #p
     CROSS APPLY (SELECT CASE alcance WHEN 'ESTRUCTURA'   THEN 'R'
                                      WHEN 'DIVISIONAL'   THEN 'U:D' + d
                                      WHEN 'SUBDIRECCION' THEN 'U:S' + s
                                      WHEN 'SUCURSAL'     THEN 'U:U' + u END AS unidad) t;
END;
GO

--=============================================================================
-- Abre una carga para la estructura y el mes (AAAAMM; NULL = el mes actual) y corre su
-- generador. Con @manual = 1 no corre nada: quien llama llena la tabla de paso y valida.
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_CARGA_ESTRUCTURA_CREAR]
    @idEstructura BIGINT,
    @cveMes       INT          = NULL,
    @usuario      VARCHAR(50),
    @manual       BIT          = 0,
    @idCarga      BIGINT       = NULL OUTPUT,
    @devolver     BIT          = 1
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @fuente SYSNAME, @activa BIT, @sql NVARCHAR(400), @msg NVARCHAR(2000);
    SET @cveMes = ISNULL(@cveMes, YEAR(GETDATE()) * 100 + MONTH(GETDATE()));

    SELECT @activa = activo, @fuente = ISNULL(NULLIF(LTRIM(RTRIM(fuente_jerarquia)), ''), N'RADAR_SP_FUENTE_ESTRUCTURA_PLANTILLA')
      FROM PORTAL.RADAR_TC_ESTRUCTURA WHERE id_estructura = @idEstructura;
    IF @activa IS NULL OR @activa = 0 THROW 50180, N'La estructura no existe o está inactiva.', 1;
    IF @cveMes NOT BETWEEN 200001 AND 299912 OR @cveMes % 100 NOT BETWEEN 1 AND 12
        THROW 50181, N'El mes debe venir como AAAAMM (por ejemplo 202612).', 1;

    -- Solo SP de PORTAL con el prefijo del contrato: nada de texto libre en el EXEC
    IF @manual = 0 AND (@fuente NOT LIKE N'RADAR[_]SP[_]FUENTE[_]ESTRUCTURA[_]%'
                        OR OBJECT_ID(N'PORTAL.' + QUOTENAME(@fuente), N'P') IS NULL)
    BEGIN
        SET @msg = N'El generador "' + @fuente + N'" no existe en PORTAL o no empieza con RADAR_SP_FUENTE_ESTRUCTURA_.';
        THROW 50182, @msg, 1;
    END;

    INSERT INTO PORTAL.RADAR_TB_CARGA_ESTRUCTURA (cve_mes, id_estructura, origen, estado, usr_crea)
    VALUES (@cveMes, @idEstructura, CASE WHEN @manual = 1 THEN N'MANUAL' ELSE @fuente END, 'RECIBIDA', @usuario);
    SET @idCarga = SCOPE_IDENTITY();

    IF @manual = 0
    BEGIN
        BEGIN TRY
            SET @sql = N'EXEC PORTAL.' + QUOTENAME(@fuente) + N' @idCarga = @c;';
            EXEC sp_executesql @sql, N'@c BIGINT', @c = @idCarga;
            UPDATE PORTAL.RADAR_TB_CARGA_ESTRUCTURA
               SET total_recibidos = (SELECT COUNT(*) FROM PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA WHERE id_carga = @idCarga)
             WHERE id_carga = @idCarga;
        END TRY
        BEGIN CATCH
            SET @msg = N'Falló el generador ' + @fuente + N': ' + ERROR_MESSAGE();
            IF XACT_STATE() = -1 ROLLBACK;
            DELETE FROM PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA WHERE id_carga = @idCarga;
            UPDATE PORTAL.RADAR_TB_CARGA_ESTRUCTURA
               SET estado = 'ERROR', mensaje = LEFT(@msg, 2000), fec_fin = SYSDATETIME(), usr_act = @usuario
             WHERE id_carga = @idCarga;
            THROW 50185, @msg, 1;
        END CATCH;
    END;

    IF @devolver = 1
        SELECT * FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA WHERE id_carga = @idCarga;
END;
GO

--=============================================================================
-- Valida la integridad de lo recibido y lo compara contra lo publicado.
--   Errores por nodo: sin clave / nombre / tipo, persona sin num_empleado, clave o persona
--   repetida, padre inexistente, más de una raíz, nodo que no cuelga de la raíz (ciclo).
--   Sin errores: ALTA / CAMBIO / TRANSFERENCIA / IGUAL por nodo y bajas (publicados que ya
--   no vienen). VALIDADA si hay diferencias, SIN_CAMBIOS si no, INVALIDA si hay errores.
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_CARGA_ESTRUCTURA_VALIDAR]
    @idCarga  BIGINT,
    @usuario  VARCHAR(50),
    @devolver BIT = 1
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @estado VARCHAR(15), @e BIGINT, @mes INT, @base INT, @errores INT, @raices INT,
            @altas INT = 0, @cambios INT = 0, @transf INT = 0, @bajas INT = 0, @recibidos INT;

    SELECT @estado = estado, @e = id_estructura, @mes = cve_mes
      FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA WHERE id_carga = @idCarga;
    IF @estado IS NULL THROW 50183, N'La carga no existe.', 1;
    IF @estado IN ('PUBLICANDO', 'PUBLICADA', 'ERROR') THROW 50183, N'Esta carga ya no se puede validar (publicada o con error).', 1;

    UPDATE PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA
       SET error = NULL, accion = NULL, nivel_relativo = NULL,
           clave_nodo = NULLIF(LTRIM(RTRIM(clave_nodo)), ''),
           clave_nodo_padre = NULLIF(LTRIM(RTRIM(clave_nodo_padre)), ''),
           nom_nodo = NULLIF(LTRIM(RTRIM(nom_nodo)), ''),
           tipo_nodo = UPPER(tipo_nodo)
     WHERE id_carga = @idCarga;

    -- 1. Datos de cada nodo
    UPDATE PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA
       SET error = CASE
               WHEN clave_nodo IS NULL                         THEN N'Falta la clave del nodo.'
               WHEN tipo_nodo IS NULL OR tipo_nodo NOT IN ('R', 'U', 'P') THEN N'Tipo de nodo inválido (R, U o P).'
               WHEN nom_nodo IS NULL                           THEN N'Falta el nombre del nodo.'
               WHEN tipo_nodo = 'P' AND num_empleado IS NULL   THEN N'Una persona (P) necesita num_empleado.'
               WHEN tipo_nodo <> 'P' AND es_titular = 1        THEN N'Solo una persona (P) puede ser titular.'
               WHEN clave_nodo = clave_nodo_padre              THEN N'El nodo no puede ser su propio padre.'
               WHEN tipo_nodo = 'R' AND clave_nodo_padre IS NOT NULL THEN N'La raíz (R) no lleva padre.'
               WHEN tipo_nodo <> 'R' AND clave_nodo_padre IS NULL    THEN N'Solo la raíz (R) va sin padre.'
           END
     WHERE id_carga = @idCarga;

    -- 2. Repetidos
    ;WITH r AS (SELECT error, COUNT(*) OVER (PARTITION BY clave_nodo) AS n
                  FROM PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA WHERE id_carga = @idCarga AND clave_nodo IS NOT NULL)
    UPDATE r SET error = N'La clave del nodo viene ' + CAST(n AS NVARCHAR(10)) + N' veces.' WHERE n > 1 AND error IS NULL;

    ;WITH r AS (SELECT error, COUNT(*) OVER (PARTITION BY num_empleado) AS n
                  FROM PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA WHERE id_carga = @idCarga AND tipo_nodo = 'P' AND num_empleado IS NOT NULL)
    UPDATE r SET error = N'La persona viene ' + CAST(n AS NVARCHAR(10)) + N' veces en la estructura.' WHERE n > 1 AND error IS NULL;

    -- 3. Una sola raíz
    SELECT @raices = COUNT(*) FROM PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA WHERE id_carga = @idCarga AND tipo_nodo = 'R';
    IF @raices > 1
        UPDATE PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA
           SET error = N'Debe haber una sola raíz (vienen ' + CAST(@raices AS NVARCHAR(10)) + N').'
         WHERE id_carga = @idCarga AND tipo_nodo = 'R' AND error IS NULL;

    -- 4. Padre que no viene en la carga
    UPDATE s SET error = N'El padre ' + s.clave_nodo_padre + N' no viene en la carga.'
      FROM PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA s
     WHERE s.id_carga = @idCarga AND s.error IS NULL AND s.clave_nodo_padre IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA p
                        WHERE p.id_carga = @idCarga AND p.clave_nodo = s.clave_nodo_padre);

    -- 5. Recorrido desde la raíz: profundidad de cada nodo. El que no se alcanza está en un
    --    ciclo, cuelga de un nodo con error o pasa de 50 niveles.
    ;WITH ok AS (SELECT id_stg, clave_nodo, clave_nodo_padre
                   FROM PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA WHERE id_carga = @idCarga AND error IS NULL),
     arbol AS (SELECT id_stg, clave_nodo, 0 AS prof FROM ok WHERE clave_nodo_padre IS NULL
               UNION ALL
               SELECT o.id_stg, o.clave_nodo, a.prof + 1 FROM ok o JOIN arbol a ON o.clave_nodo_padre = a.clave_nodo
                WHERE a.prof < 50)
    UPDATE s SET nivel_relativo = a.prof
      FROM PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA s JOIN arbol a ON a.id_stg = s.id_stg
    OPTION (MAXRECURSION 60);

    UPDATE PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA
       SET error = N'No cuelga de la raíz: su padre tiene error, hay un ciclo o pasa de 50 niveles.'
     WHERE id_carga = @idCarga AND error IS NULL AND nivel_relativo IS NULL;

    SELECT @errores = COUNT(*), @recibidos = (SELECT COUNT(*) FROM PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA WHERE id_carga = @idCarga)
      FROM PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA WHERE id_carga = @idCarga AND error IS NOT NULL;

    IF @recibidos = 0
    BEGIN
        UPDATE PORTAL.RADAR_TB_CARGA_ESTRUCTURA
           SET estado = 'INVALIDA', total_recibidos = 0, total_errores = 1, mensaje = N'La carga no trae nodos.',
               fec_validacion = SYSDATETIME(), fec_fin = SYSDATETIME(), usr_act = @usuario
         WHERE id_carga = @idCarga;
    END
    ELSE IF @errores > 0 OR @raices = 0
    BEGIN
        UPDATE PORTAL.RADAR_TB_CARGA_ESTRUCTURA
           SET estado = 'INVALIDA', total_recibidos = @recibidos, total_errores = @errores,
               total_altas = 0, total_cambios = 0, total_transferencias = 0, total_bajas = 0,
               mensaje = CASE WHEN @raices = 0 THEN N'No viene la raíz (tipo R). ' ELSE N'' END
                         + CAST(@errores AS NVARCHAR(10)) + N' nodo(s) con error: revisa insumos.',
               fec_validacion = SYSDATETIME(), fec_fin = SYSDATETIME(), usr_act = @usuario
         WHERE id_carga = @idCarga;
    END
    ELSE
    BEGIN
        -- 6. Comparación contra el último mes publicado <= mes de la carga
        SET @base = PORTAL.RADAR_FN_JERARQUIA_MES(@e, @mes);

        UPDATE s
           SET accion = CASE
                   WHEN b.id_nodo IS NULL OR b.activo = 0 THEN 'ALTA'
                   WHEN ISNULL(b.clave_nodo_padre, '') <> ISNULL(s.clave_nodo_padre, '') THEN 'TRANSFERENCIA'
                   WHEN EXISTS (SELECT s.nom_nodo, s.tipo_nodo, s.nivel, s.num_empleado, s.es_titular
                                EXCEPT
                                SELECT b.nom_nodo, b.tipo_nodo, b.nivel, b.num_empleado, b.es_titular) THEN 'CAMBIO'
                   ELSE 'IGUAL' END
          FROM PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA s
          LEFT JOIN PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA b
                 ON b.cve_mes = @base AND b.id_estructura = @e AND b.clave_nodo = s.clave_nodo
         WHERE s.id_carga = @idCarga;

        SELECT @altas  = SUM(CASE WHEN accion = 'ALTA' THEN 1 ELSE 0 END),
               @cambios = SUM(CASE WHEN accion = 'CAMBIO' THEN 1 ELSE 0 END),
               @transf = SUM(CASE WHEN accion = 'TRANSFERENCIA' THEN 1 ELSE 0 END)
          FROM PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA WHERE id_carga = @idCarga;

        SELECT @bajas = COUNT(*)
          FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA b
         WHERE b.cve_mes = @base AND b.id_estructura = @e AND b.activo = 1
           AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA s
                            WHERE s.id_carga = @idCarga AND s.clave_nodo = b.clave_nodo);

        UPDATE PORTAL.RADAR_TB_CARGA_ESTRUCTURA
           SET estado = CASE WHEN @altas + @cambios + @transf + @bajas = 0 THEN 'SIN_CAMBIOS' ELSE 'VALIDADA' END,
               cve_mes_base = @base, total_recibidos = @recibidos, total_errores = 0,
               total_altas = @altas, total_cambios = @cambios, total_transferencias = @transf, total_bajas = @bajas,
               mensaje = CASE WHEN @altas + @cambios + @transf + @bajas = 0
                              THEN N'Sin cambios contra ' + CAST(@base AS NVARCHAR(6)) + N': se conserva la estructura.'
                              ELSE NULL END,
               fec_validacion = SYSDATETIME(),
               fec_fin = CASE WHEN @altas + @cambios + @transf + @bajas = 0 THEN SYSDATETIME() ELSE NULL END,
               usr_act = @usuario
         WHERE id_carga = @idCarga;
    END;

    IF @devolver = 1
        SELECT * FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA WHERE id_carga = @idCarga;
END;
GO

--=============================================================================
-- Recalcula la tabla de cierre de un mes y estructura y la deja LISTA.
-- Lo llama la publicación dentro de su transacción; si se llama suelto, abre la suya.
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_GENERA_JERARQUIA_CIERRE]
    @cveMes       INT,
    @idEstructura BIGINT,
    @idCarga      BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @propia BIT = CASE WHEN @@TRANCOUNT = 0 THEN 1 ELSE 0 END, @nodos INT, @rel INT, @msg NVARCHAR(400);
    IF @propia = 1 BEGIN TRANSACTION;

    -- Integridad antes de generar: una raíz activa y todo nodo activo con padre activo
    IF (SELECT COUNT(*) FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA
         WHERE cve_mes = @cveMes AND id_estructura = @idEstructura AND activo = 1 AND id_nodo_padre IS NULL) <> 1
       OR EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA h
                   WHERE h.cve_mes = @cveMes AND h.id_estructura = @idEstructura AND h.activo = 1 AND h.id_nodo_padre IS NOT NULL
                     AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA p
                                      WHERE p.id_nodo = h.id_nodo_padre AND p.activo = 1
                                        AND p.cve_mes = h.cve_mes AND p.id_estructura = h.id_estructura))
    BEGIN
        IF @propia = 1 ROLLBACK;
        SET @msg = N'No se puede generar el cierre de ' + CAST(@cveMes AS NVARCHAR(6))
                 + N': falta la raíz o hay nodos activos con padre inactivo.';
        THROW 50186, @msg, 1;
    END;

    DELETE FROM PORTAL.RADAR_TC_JERARQUIA_CIERRE WHERE cve_mes = @cveMes AND id_estructura = @idEstructura;

    ;WITH n AS (SELECT id_nodo, id_nodo_padre FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA
                 WHERE cve_mes = @cveMes AND id_estructura = @idEstructura AND activo = 1),
     c AS (SELECT id_nodo AS anc, id_nodo AS des, 0 AS dist FROM n
           UNION ALL
           SELECT x.id_nodo_padre, c.des, c.dist + 1 FROM c JOIN n x ON x.id_nodo = c.anc
            WHERE x.id_nodo_padre IS NOT NULL AND c.dist < 100)
    INSERT INTO PORTAL.RADAR_TC_JERARQUIA_CIERRE (cve_mes, id_estructura, id_antecesor, id_descendiente, distancia)
    SELECT @cveMes, @idEstructura, anc, des, dist FROM c
    OPTION (MAXRECURSION 110);
    SET @rel = @@ROWCOUNT;

    SELECT @nodos = COUNT(*) FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA
     WHERE cve_mes = @cveMes AND id_estructura = @idEstructura AND activo = 1;
    IF (SELECT COUNT(*) FROM PORTAL.RADAR_TC_JERARQUIA_CIERRE
         WHERE cve_mes = @cveMes AND id_estructura = @idEstructura AND distancia = 0) <> @nodos
    BEGIN
        IF @propia = 1 ROLLBACK;
        THROW 50186, N'La generación del cierre no cuadra con los nodos activos.', 1;
    END;

    MERGE PORTAL.RADAR_TB_CIERRE_CONTROL AS t
    USING (SELECT @cveMes AS cve_mes, @idEstructura AS id_estructura) AS s
       ON t.cve_mes = s.cve_mes AND t.id_estructura = s.id_estructura
     WHEN MATCHED THEN UPDATE SET estado = 'LISTA', relaciones = @rel, fec_generacion = SYSDATETIME(),
                                  id_carga = ISNULL(@idCarga, t.id_carga)
     WHEN NOT MATCHED THEN INSERT (cve_mes, id_estructura, estado, relaciones, fec_cambio, fec_generacion, id_carga)
                           VALUES (@cveMes, @idEstructura, 'LISTA', @rel, SYSDATETIME(), SYSDATETIME(), @idCarga);

    IF @propia = 1 COMMIT;
END;
GO

--=============================================================================
-- Publica una carga VALIDADA, todo en una transacción:
--   1. si el mes no tiene filas, copia el último mes publicado (historia mensual)
--   2. altas, cambios y transferencias desde la tabla de paso; bajas lógicas (activo = 0)
--   3. el trigger deja el cierre SUCIA; se regenera y queda LISTA
--   4. la carga queda PUBLICADA. Si algo falla: ROLLBACK y la carga queda en ERROR.
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_CARGA_ESTRUCTURA_PUBLICAR]
    @idCarga  BIGINT,
    @usuario  VARCHAR(50),
    @devolver BIT = 1
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @e BIGINT, @mes INT, @baseValidada INT, @base INT, @fecVal DATETIME2, @r INT, @msg NVARCHAR(2000),
            @recurso NVARCHAR(100), @ahora DATETIME2 = SYSDATETIME(),
            @altas INT, @cambios INT, @transf INT, @bajas INT;

    -- Marca de "publicando" fuera de la transacción: evita que otra sesión publique la misma carga
    UPDATE PORTAL.RADAR_TB_CARGA_ESTRUCTURA SET estado = 'PUBLICANDO', usr_act = @usuario
     WHERE id_carga = @idCarga AND estado = 'VALIDADA';
    IF @@ROWCOUNT = 0
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA WHERE id_carga = @idCarga)
            THROW 50183, N'La carga no existe.', 1;
        THROW 50183, N'Solo se puede publicar una carga VALIDADA.', 1;
    END;

    SELECT @e = id_estructura, @mes = cve_mes, @baseValidada = cve_mes_base, @fecVal = fec_validacion
      FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA WHERE id_carga = @idCarga;
    SET @recurso = N'RADAR_JERARQUIA_' + CAST(@e AS NVARCHAR(20));

    BEGIN TRY
        BEGIN TRANSACTION;

        EXEC @r = sp_getapplock @Resource = @recurso, @LockMode = 'Exclusive', @LockOwner = 'Transaction', @LockTimeout = 0;
        IF @r < 0 THROW 50189, N'Otra carga de esta estructura se está publicando. Intenta en unos minutos.', 1;

        IF EXISTS (SELECT 1 FROM PORTAL.RADAR_TB_CIERRE_CONTROL WHERE id_estructura = @e AND cve_mes > @mes)
            THROW 50184, N'Ya hay publicada una jerarquía de un mes posterior: no se puede publicar un mes anterior.', 1;

        -- Lo publicado no debe haber cambiado desde que se validó
        SET @base = PORTAL.RADAR_FN_JERARQUIA_MES(@e, @mes);
        IF ISNULL(@base, 0) <> ISNULL(@baseValidada, 0)
           OR EXISTS (SELECT 1 FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA
                       WHERE id_estructura = @e AND estado = 'PUBLICADA' AND fec_fin > @fecVal)
           OR EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA
                       WHERE id_estructura = @e AND cve_mes = @base AND fec_act > @fecVal)
            THROW 50190, N'La jerarquía publicada cambió después de validar esta carga: vuelve a validarla.', 1;

        -- 1. Mes nuevo: copia del último publicado (activos e inactivos)
        IF @base IS NOT NULL AND @base < @mes
            INSERT INTO PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA
                   (cve_mes, id_estructura, clave_nodo, clave_nodo_padre, nom_nodo, tipo_nodo, nivel, nivel_relativo,
                    num_empleado, es_titular, activo, id_carga, fec_act, usr_act, fec_crea, usr_crea)
            SELECT @mes, id_estructura, clave_nodo, clave_nodo_padre, nom_nodo, tipo_nodo, nivel, nivel_relativo,
                   num_empleado, es_titular, activo, id_carga, @ahora, @usuario, @ahora, @usuario
              FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA
             WHERE cve_mes = @base AND id_estructura = @e;

        -- 2a. Altas de claves nuevas
        INSERT INTO PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA
               (cve_mes, id_estructura, clave_nodo, clave_nodo_padre, nom_nodo, tipo_nodo, nivel, nivel_relativo,
                num_empleado, es_titular, activo, id_carga, fec_act, usr_act, fec_crea, usr_crea)
        SELECT @mes, @e, s.clave_nodo, s.clave_nodo_padre, s.nom_nodo, s.tipo_nodo, s.nivel, s.nivel_relativo,
               s.num_empleado, s.es_titular, 1, @idCarga, @ahora, @usuario, @ahora, @usuario
          FROM PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA s
         WHERE s.id_carga = @idCarga
           AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA h
                            WHERE h.cve_mes = @mes AND h.id_estructura = @e AND h.clave_nodo = s.clave_nodo);

        -- 2b. Reactivaciones, cambios y transferencias (conservan su id_nodo)
        UPDATE h
           SET clave_nodo_padre = s.clave_nodo_padre, nom_nodo = s.nom_nodo, tipo_nodo = s.tipo_nodo, nivel = s.nivel,
               nivel_relativo = s.nivel_relativo, num_empleado = s.num_empleado, es_titular = s.es_titular, activo = 1,
               id_carga = @idCarga, fec_act = @ahora, usr_act = @usuario
          FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA h
          JOIN PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA s ON s.id_carga = @idCarga AND s.clave_nodo = h.clave_nodo
         WHERE h.cve_mes = @mes AND h.id_estructura = @e
           AND EXISTS (SELECT s.clave_nodo_padre, s.nom_nodo, s.tipo_nodo, s.nivel, s.nivel_relativo, s.num_empleado, s.es_titular, CAST(1 AS BIT)
                       EXCEPT
                       SELECT h.clave_nodo_padre, h.nom_nodo, h.tipo_nodo, h.nivel, h.nivel_relativo, h.num_empleado, h.es_titular, h.activo);

        -- 2c. Bajas lógicas
        UPDATE h SET activo = 0, id_carga = @idCarga, fec_act = @ahora, usr_act = @usuario
          FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA h
         WHERE h.cve_mes = @mes AND h.id_estructura = @e AND h.activo = 1
           AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA s
                            WHERE s.id_carga = @idCarga AND s.clave_nodo = h.clave_nodo);

        -- 2d. Padre físico (id_nodo) de cada nodo del mes
        UPDATE h SET id_nodo_padre = p.id_nodo
          FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA h
          LEFT JOIN PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA p
                 ON p.cve_mes = h.cve_mes AND p.id_estructura = h.id_estructura AND p.clave_nodo = h.clave_nodo_padre
         WHERE h.cve_mes = @mes AND h.id_estructura = @e
           AND ISNULL(h.id_nodo_padre, -1) <> ISNULL(p.id_nodo, -1);

        -- 3. Cierre (el trigger ya lo dejó SUCIA)
        EXEC PORTAL.RADAR_SP_GENERA_JERARQUIA_CIERRE @cveMes = @mes, @idEstructura = @e, @idCarga = @idCarga;

        -- 4. Carga publicada (totales finales)
        SELECT @altas = SUM(CASE WHEN accion = 'ALTA' THEN 1 ELSE 0 END),
               @cambios = SUM(CASE WHEN accion = 'CAMBIO' THEN 1 ELSE 0 END),
               @transf = SUM(CASE WHEN accion = 'TRANSFERENCIA' THEN 1 ELSE 0 END)
          FROM PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA WHERE id_carga = @idCarga;

        UPDATE PORTAL.RADAR_TB_CARGA_ESTRUCTURA
           SET estado = 'PUBLICADA', fec_fin = SYSDATETIME(), usr_act = @usuario,
               mensaje = N'Publicada: ' + CAST(ISNULL(@altas, 0) AS NVARCHAR(10)) + N' altas, '
                       + CAST(ISNULL(@cambios, 0) AS NVARCHAR(10)) + N' cambios, '
                       + CAST(ISNULL(@transf, 0) AS NVARCHAR(10)) + N' transferencias, '
                       + CAST(total_bajas AS NVARCHAR(10)) + N' bajas.'
         WHERE id_carga = @idCarga;

        COMMIT;
    END TRY
    BEGIN CATCH
        SET @msg = ERROR_MESSAGE();
        IF @@TRANCOUNT > 0 ROLLBACK;
        UPDATE PORTAL.RADAR_TB_CARGA_ESTRUCTURA
           SET estado = CASE WHEN ERROR_NUMBER() IN (50189, 50190) THEN 'VALIDADA' ELSE 'ERROR' END,
               mensaje = LEFT(N'No se publicó (se deshizo todo): ' + @msg, 2000),
               fec_fin = CASE WHEN ERROR_NUMBER() IN (50189, 50190) THEN NULL ELSE SYSDATETIME() END, usr_act = @usuario
         WHERE id_carga = @idCarga;
        THROW;
    END CATCH;

    IF @devolver = 1
        SELECT * FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA WHERE id_carga = @idCarga;
END;
GO

--=============================================================================
-- Crear + validar + publicar. @idEstructura NULL = todas las estructuras activas.
-- Para el job: solo se reconstruyen las que cambiaron (las demás quedan SIN_CAMBIOS).
-- Regresa una fila por estructura con el estado final de su carga. No lo captures con
-- INSERT ... EXEC: si una estructura falla, el ROLLBACK no se permite dentro de esa instrucción.
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_CARGA_ESTRUCTURA_EJECUTAR]
    @idEstructura BIGINT      = NULL,
    @cveMes       INT         = NULL,
    @usuario      VARCHAR(50),
    @publicar     BIT         = 1,
    @devolver     BIT         = 1     -- 0: sin resultado (consultar RADAR_TB_CARGA_ESTRUCTURA)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @e BIGINT, @c BIGINT, @estado VARCHAR(15);
    DECLARE @cargas TABLE (id_carga BIGINT NULL, id_estructura BIGINT, error NVARCHAR(2000) NULL);

    DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
        SELECT id_estructura FROM PORTAL.RADAR_TC_ESTRUCTURA
         WHERE activo = 1 AND (@idEstructura IS NULL OR id_estructura = @idEstructura)
         ORDER BY posicion, id_estructura;
    OPEN cur;
    FETCH NEXT FROM cur INTO @e;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @c = NULL;
        BEGIN TRY
            EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_CREAR @idEstructura = @e, @cveMes = @cveMes, @usuario = @usuario,
                 @idCarga = @c OUTPUT, @devolver = 0;
            EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_VALIDAR @idCarga = @c, @usuario = @usuario, @devolver = 0;
            SELECT @estado = estado FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA WHERE id_carga = @c;
            IF @estado = 'VALIDADA' AND @publicar = 1
                EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_PUBLICAR @idCarga = @c, @usuario = @usuario, @devolver = 0;
            INSERT INTO @cargas VALUES (@c, @e, NULL);
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK;
            INSERT INTO @cargas VALUES (@c, @e, ERROR_MESSAGE());   -- una estructura con error no detiene a las demás
        END CATCH;
        FETCH NEXT FROM cur INTO @e;
    END;
    CLOSE cur; DEALLOCATE cur;

    IF @devolver = 1
    SELECT x.id_estructura, es.clave_estructura, es.nombre_estructura, c.id_carga, c.cve_mes, c.estado,
           c.total_recibidos, c.total_altas, c.total_cambios, c.total_transferencias, c.total_bajas, c.total_errores,
           ISNULL(x.error, c.mensaje) AS mensaje
      FROM @cargas x
      JOIN PORTAL.RADAR_TC_ESTRUCTURA es ON es.id_estructura = x.id_estructura
      LEFT JOIN PORTAL.RADAR_TB_CARGA_ESTRUCTURA c ON c.id_carga = x.id_carga
     ORDER BY es.posicion, x.id_estructura;
END;
GO

--=============================================================================
-- Detalle de una carga: 1) la carga  2) nodos con error o con diferencia (incluye las bajas)
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_CARGA_ESTRUCTURA_DETALLE]
    @idCarga BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @e BIGINT, @base INT;
    SELECT @e = id_estructura, @base = cve_mes_base FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA WHERE id_carga = @idCarga;
    IF @e IS NULL THROW 50183, N'La carga no existe.', 1;

    SELECT * FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA WHERE id_carga = @idCarga;

    SELECT ISNULL(s.error, N'') AS error, s.accion, s.clave_nodo, s.clave_nodo_padre, b.clave_nodo_padre AS clave_padre_anterior,
           s.nom_nodo, s.tipo_nodo, s.nivel, s.nivel_relativo, s.num_empleado, s.es_titular
      FROM PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA s
      LEFT JOIN PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA b
             ON b.cve_mes = @base AND b.id_estructura = @e AND b.clave_nodo = s.clave_nodo
     WHERE s.id_carga = @idCarga AND (s.error IS NOT NULL OR ISNULL(s.accion, '') <> 'IGUAL')
    UNION ALL
    SELECT N'', 'BAJA', b.clave_nodo, NULL, b.clave_nodo_padre, b.nom_nodo, b.tipo_nodo, b.nivel, b.nivel_relativo,
           b.num_empleado, b.es_titular
      FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA b
     WHERE b.cve_mes = @base AND b.id_estructura = @e AND b.activo = 1
       AND EXISTS (SELECT 1 FROM PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA x WHERE x.id_carga = @idCarga AND x.accion IS NOT NULL)
       AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA s WHERE s.id_carga = @idCarga AND s.clave_nodo = b.clave_nodo)
     ORDER BY error DESC, accion, clave_nodo;
END;
GO

--=============================================================================
-- Regenera los cierres que quedaron SUCIA (por ejemplo, tras corregir un nodo a mano).
-- @idEstructura NULL = todas. Regresa lo que hizo con cada una.
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_CONTROLA_ACTUALIZACION_CIERRE]
    @idEstructura BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @m INT, @e BIGINT, @r INT, @recurso NVARCHAR(100);
    DECLARE @res TABLE (cve_mes INT, id_estructura BIGINT, resultado NVARCHAR(400));

    DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
        SELECT cve_mes, id_estructura FROM PORTAL.RADAR_TB_CIERRE_CONTROL
         WHERE estado = 'SUCIA' AND (@idEstructura IS NULL OR id_estructura = @idEstructura)
         ORDER BY id_estructura, cve_mes;
    OPEN cur;
    FETCH NEXT FROM cur INTO @m, @e;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @recurso = N'RADAR_JERARQUIA_' + CAST(@e AS NVARCHAR(20));
        BEGIN TRY
            BEGIN TRANSACTION;
            EXEC @r = sp_getapplock @Resource = @recurso, @LockMode = 'Exclusive', @LockOwner = 'Transaction', @LockTimeout = 0;
            IF @r < 0 THROW 50189, N'Otra carga de esta estructura se está publicando.', 1;
            -- El padre físico puede no cuadrar si el cambio fue a mano
            UPDATE h SET id_nodo_padre = p.id_nodo
              FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA h
              LEFT JOIN PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA p
                     ON p.cve_mes = h.cve_mes AND p.id_estructura = h.id_estructura AND p.clave_nodo = h.clave_nodo_padre
             WHERE h.cve_mes = @m AND h.id_estructura = @e AND ISNULL(h.id_nodo_padre, -1) <> ISNULL(p.id_nodo, -1);
            EXEC PORTAL.RADAR_SP_GENERA_JERARQUIA_CIERRE @cveMes = @m, @idEstructura = @e;
            COMMIT;
            INSERT INTO @res VALUES (@m, @e, N'LISTA');
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK;
            INSERT INTO @res VALUES (@m, @e, N'Sigue SUCIA: ' + LEFT(ERROR_MESSAGE(), 380));
        END CATCH;
        FETCH NEXT FROM cur INTO @m, @e;
    END;
    CLOSE cur; DEALLOCATE cur;

    SELECT * FROM @res;
END;
GO

--=============================================================================
-- Superiores o dependientes de una persona en una estructura.
--   @modo DEPENDIENTES: si la persona es titular, todo lo que cuelga de su unidad (sin ella ni
--         sus co-titulares); si no, lo que cuelga de ella (en árboles de personas).
--   @modo SUPERIORES:   las personas de quienes depende: los titulares de cada unidad arriba
--         de ella (y las personas antecesoras en árboles de personas).
--   @cveMes NULL = mes actual; se usa el último mes publicado <= ese mes. Si el cierre está
--   SUCIA se rechaza (50188). Persona que no está en la estructura: sin filas.
--   distancia: niveles del árbol desde la unidad de la persona (si es titular) o desde ella.
--   es_titular permite quedarse solo con los operativos (0).
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_CONSULTA_JERARQUIA_CIERRE]
    @idEstructura BIGINT,
    @numEmpleado  BIGINT,
    @modo         VARCHAR(12) = 'DEPENDIENTES',
    @cveMes       INT         = NULL,
    @soloPersonas BIT         = 1
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @mes INT, @estado VARCHAR(10), @p BIGINT, @a BIGINT, @msg NVARCHAR(400);
    SET @modo = UPPER(LTRIM(RTRIM(@modo)));
    IF @modo NOT IN ('DEPENDIENTES', 'SUPERIORES') THROW 50191, N'El modo debe ser DEPENDIENTES o SUPERIORES.', 1;

    SET @mes = PORTAL.RADAR_FN_JERARQUIA_MES(@idEstructura, ISNULL(@cveMes, YEAR(GETDATE()) * 100 + MONTH(GETDATE())));
    IF @mes IS NULL THROW 50187, N'La estructura no tiene jerarquía publicada para ese mes.', 1;
    SELECT @estado = estado FROM PORTAL.RADAR_TB_CIERRE_CONTROL WITH (READCOMMITTEDLOCK)
     WHERE cve_mes = @mes AND id_estructura = @idEstructura;
    IF @estado = 'SUCIA'
    BEGIN
        SET @msg = N'La jerarquía de ' + CAST(@mes AS NVARCHAR(6)) + N' cambió y su cierre no se ha regenerado (SUCIA).';
        THROW 50188, @msg, 1;
    END;

    SELECT @p = id_nodo, @a = CASE WHEN es_titular = 1 AND id_nodo_padre IS NOT NULL THEN id_nodo_padre ELSE id_nodo END
      FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA
     WHERE cve_mes = @mes AND id_estructura = @idEstructura AND num_empleado = @numEmpleado AND tipo_nodo = 'P' AND activo = 1;

    IF @modo = 'DEPENDIENTES'
        SELECT @mes AS cve_mes, d.id_nodo, d.clave_nodo, d.nom_nodo, d.tipo_nodo, d.num_empleado, d.es_titular, d.nivel,
               c.distancia, u.clave_nodo AS clave_unidad, u.nom_nodo AS nom_unidad
          FROM PORTAL.RADAR_TC_JERARQUIA_CIERRE c
          JOIN PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA d ON d.id_nodo = c.id_descendiente
          LEFT JOIN PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA u ON u.id_nodo = d.id_nodo_padre
         WHERE c.cve_mes = @mes AND c.id_estructura = @idEstructura AND c.id_antecesor = @a AND c.distancia > 0
           AND d.id_nodo <> @p
           AND NOT (d.es_titular = 1 AND d.id_nodo_padre = @a AND @a <> @p)     -- co-titulares de su unidad
           AND (@soloPersonas = 0 OR d.tipo_nodo = 'P')
         ORDER BY c.distancia, d.nom_nodo;
    ELSE
        SELECT @mes AS cve_mes, s.id_nodo, s.clave_nodo, s.nom_nodo, s.tipo_nodo, s.num_empleado, s.es_titular, s.nivel,
               c.distancia, u.clave_nodo AS clave_unidad, u.nom_nodo AS nom_unidad
          FROM PORTAL.RADAR_TC_JERARQUIA_CIERRE c
          JOIN PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA x ON x.id_nodo = c.id_antecesor
          JOIN PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA s
            ON s.cve_mes = x.cve_mes AND s.id_estructura = x.id_estructura AND s.activo = 1
           AND (s.id_nodo = x.id_nodo AND (x.tipo_nodo = 'P' OR @soloPersonas = 0)          -- el antecesor mismo
                OR s.id_nodo_padre = x.id_nodo AND s.es_titular = 1 AND x.tipo_nodo <> 'P')   -- titulares de esa unidad
          LEFT JOIN PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA u ON u.id_nodo = s.id_nodo_padre
         WHERE c.cve_mes = @mes AND c.id_estructura = @idEstructura AND c.id_descendiente = @a AND c.distancia > 0
           AND s.id_nodo <> @p
           AND (@soloPersonas = 0 OR s.tipo_nodo = 'P')
         ORDER BY c.distancia, s.nom_nodo;
END;
GO

PRINT N'17_RADAR_jerarquia_estructura: tablas, trigger y SP de la jerarquía listos.';
GO
