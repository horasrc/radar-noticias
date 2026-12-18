--=============================================================================
-- RADAR · Jerarquía de las estructuras, fase 3: población congelada
-- 19 - A quién va dirigida cada ejecución de una noticia o encuesta, resuelto con la
--      jerarquía del mes (script 17) y guardado tal cual: si la jerarquía cambia después,
--      la población de la ejecución no cambia.
--
--   RADAR_TB_EJECUCION_NOTICIA      cada ejecución: tipo, qué se ejecuta, mes, estructura, raíz, estado y total
--   RADAR_TD_EJECUCION_USUARIO      la población congelada: una fila por persona
--   RADAR_TR_EJECUCION_USUARIO_CONGELADA  trigger: la población no se modifica ni se borra (salvo al depurar)
--
--   RADAR_SP_EJECUCION_CONGELAR     resuelve la población con la tabla de cierre y la guarda (una transacción)
--   RADAR_FN_EJECUCION_POBLACION    la población de una ejecución CONGELADA (para el proceso que genera las noticias)
--   RADAR_SP_EJECUCION_DETALLE      la ejecución y su población
--   RADAR_SP_EJECUCION_AVANCE       encuestas: cuántos de la población contestaron y quién falta
--   RADAR_SP_EJECUCION_CANCELAR     la deja CANCELADA (la población se conserva como evidencia)
--   RADAR_SP_EJECUCION_DEPURAR      borra ejecuciones canceladas o de meses viejos
--
-- Tipos de ejecución:
--   NOTICIA   id_version = lo que genera las noticias (patrón, proceso...): RADAR no lo interpreta.
--   ENCUESTA  id_version = IdVersion de Captura Dinámica (capturadinamica_tp_encuestaversion). Al congelar
--             o cancelar, PoblacionObjetivo de la versión = personas distintas en sus ejecuciones CONGELADAS.
--
-- Quién entra (raíz de la población; solo una de las dos o ninguna):
--   @registroRaiz    los dependientes de esa persona, como en "Mi equipo": si es titular, todo lo que cuelga
--                    de su unidad (sin ella ni los co-titulares); si no, lo que cuelga de ella.
--   @claveNodoRaiz   todas las personas que cuelgan de ese nodo ('R', 'U:S2', 'P:99999999'...), él incluido.
--   ninguna          toda la estructura.
--   Filtros: @profundidadMax (niveles debajo de la raíz), @soloOperativos (sin titulares), @clavePuesto.
--   No entra quien está en la plantilla con un puesto inactivo en la estructura (no entra a Radar).
--
-- Se usa la jerarquía publicada del mes (o la última anterior) con su cierre LISTA. En el mes actual, si la
-- estructura se genera desde la plantilla y la plantilla cambió después, primero corre
-- RADAR_SP_CARGA_ESTRUCTURA_EJECUTAR (error 50203). usa_jerarquia no aplica aquí: congelar siempre la usa.
--
-- Errores de negocio: THROW 50200..50209. Requiere 03, 11, 17 y 18. Re-ejecutable.
--=============================================================================

-- USE [INT_COMER]
-- GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

IF OBJECT_ID(N'PORTAL.RADAR_TB_EJECUCION_NOTICIA', N'U') IS NULL
    CREATE TABLE [PORTAL].[RADAR_TB_EJECUCION_NOTICIA](
        [id_ejecucion]     BIGINT IDENTITY(1,1) NOT NULL,
        [tipo_ejecucion]   VARCHAR(10)   NOT NULL,          -- NOTICIA | ENCUESTA
        [id_version]       BIGINT        NULL,              -- qué se ejecuta (ver encabezado)
        [nombre]           NVARCHAR(150) NULL,
        [cve_mes]          INT           NOT NULL,          -- mes de la jerarquía usada (AAAAMM)
        [id_estructura]    BIGINT        NOT NULL,
        [id_nodo_raiz]     BIGINT        NOT NULL,
        [clave_nodo_raiz]  VARCHAR(20)   NOT NULL,
        [registro_raiz]    INT           NULL,              -- si la raíz fue una persona (sus dependientes)
        [profundidad_max]  INT           NULL,
        [solo_operativos]  BIT           NOT NULL,
        [clave_puesto]     INT           NULL,
        [estado]           VARCHAR(10)   NOT NULL,          -- CONGELADA | CANCELADA
        [total_usuarios]   INT           NOT NULL,
        [motivo_cancela]   NVARCHAR(300) NULL,
        [fec_congelado]    DATETIME2(7)  NOT NULL,
        [fec_cancela]      DATETIME2(7)  NULL,
        [fec_act]          DATETIME2(7)  NOT NULL CONSTRAINT [DF_RADAR_TB_EJECUCION_NOTICIA_fec_act] DEFAULT (SYSDATETIME()),
        [usr_act]          VARCHAR(50)   NULL,
        [fec_crea]         DATETIME2(7)  NOT NULL CONSTRAINT [DF_RADAR_TB_EJECUCION_NOTICIA_fec_crea] DEFAULT (SYSDATETIME()),
        [usr_crea]         VARCHAR(50)   NULL,
        CONSTRAINT [PK_RADAR_TB_EJECUCION_NOTICIA] PRIMARY KEY CLUSTERED ([id_ejecucion])
    );
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_RADAR_TB_EJECUCION_NOTICIA_version')
    CREATE INDEX [IX_RADAR_TB_EJECUCION_NOTICIA_version] ON [PORTAL].[RADAR_TB_EJECUCION_NOTICIA] ([tipo_ejecucion], [id_version], [estado]);
GO

IF OBJECT_ID(N'PORTAL.RADAR_TD_EJECUCION_USUARIO', N'U') IS NULL
    CREATE TABLE [PORTAL].[RADAR_TD_EJECUCION_USUARIO](
        [id_ejecucion]     BIGINT        NOT NULL,
        [registro]         INT           NOT NULL,
        [nombre]           NVARCHAR(200) NULL,
        [clave_puesto]     INT           NULL,
        [cencos]           INT           NULL,
        [id_nodo_origen]   BIGINT        NOT NULL,          -- nodo de la persona en la jerarquía del mes
        [clave_unidad]     VARCHAR(20)   NULL,              -- de qué unidad cuelga
        [nom_unidad]       NVARCHAR(150) NULL,
        [es_titular]       BIT           NOT NULL,
        [profundidad]      INT           NOT NULL,          -- niveles debajo de la raíz
        [fec_crea]         DATETIME2(7)  NOT NULL CONSTRAINT [DF_RADAR_TD_EJECUCION_USUARIO_fec_crea] DEFAULT (SYSDATETIME()),
        CONSTRAINT [PK_RADAR_TD_EJECUCION_USUARIO] PRIMARY KEY CLUSTERED ([id_ejecucion], [registro])
    );
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_RADAR_TD_EJECUCION_USUARIO_registro')
    CREATE INDEX [IX_RADAR_TD_EJECUCION_USUARIO_registro] ON [PORTAL].[RADAR_TD_EJECUCION_USUARIO] ([registro]) INCLUDE ([id_ejecucion]);
GO

--=============================================================================
-- La población congelada no se cambia: solo RADAR_SP_EJECUCION_DEPURAR puede borrarla
--=============================================================================
CREATE OR ALTER TRIGGER [PORTAL].[RADAR_TR_EJECUCION_USUARIO_CONGELADA]
ON [PORTAL].[RADAR_TD_EJECUCION_USUARIO]
AFTER UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM deleted) RETURN;
    IF EXISTS (SELECT 1 FROM inserted) OR ISNULL(CAST(SESSION_CONTEXT(N'RADAR_EJECUCION_DEPURA') AS INT), 0) <> 1
        THROW 50208, N'La población de una ejecución está congelada: no se modifica ni se borra (usa RADAR_SP_EJECUCION_CANCELAR o RADAR_SP_EJECUCION_DEPURAR).', 1;
END;
GO

--=============================================================================
-- PoblacionObjetivo de una versión de encuesta = personas distintas en sus ejecuciones CONGELADAS
-- (si ya no le queda ninguna, se deja como está)
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_EJECUCION_POBLACION_OBJETIVO]
    @idVersion BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    IF @idVersion IS NULL OR OBJECT_ID(N'portal.capturadinamica_tp_encuestaversion', N'U') IS NULL RETURN;
    DECLARE @n INT = (SELECT COUNT(DISTINCT u.registro)
                        FROM PORTAL.RADAR_TB_EJECUCION_NOTICIA x
                        JOIN PORTAL.RADAR_TD_EJECUCION_USUARIO u ON u.id_ejecucion = x.id_ejecucion
                       WHERE x.tipo_ejecucion = 'ENCUESTA' AND x.id_version = @idVersion AND x.estado = 'CONGELADA');
    IF @n > 0
        UPDATE portal.capturadinamica_tp_encuestaversion SET PoblacionObjetivo = @n WHERE IdVersion = @idVersion;
END;
GO

--=============================================================================
-- Congelar la población de una ejecución
--   Resultados (@devolver = 1): 1) la ejecución
--   @simular = 1: no guarda nada; regresa la población que quedaría (vacía si nadie cumple)
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_EJECUCION_CONGELAR]
    @tipo            VARCHAR(10),
    @idVersion       BIGINT        = NULL,
    @idEstructura    BIGINT,
    @registroRaiz    INT           = NULL,
    @claveNodoRaiz   VARCHAR(20)   = NULL,
    @profundidadMax  INT           = NULL,
    @soloOperativos  BIT           = 0,
    @clavePuesto     INT           = NULL,
    @nombre          NVARCHAR(150) = NULL,
    @cveMes          INT           = NULL,
    @usuario         VARCHAR(50),
    @idEjecucion     BIGINT        = NULL OUTPUT,
    @devolver        BIT           = 1,
    @simular         BIT           = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @hoy DATETIME2 = SYSDATETIME(), @mesActual INT = YEAR(GETDATE()) * 100 + MONTH(GETDATE()),
            @mes INT, @raiz BIGINT, @clave VARCHAR(20), @ambito BIGINT, @yo BIGINT, @fuente SYSNAME, @total INT;
    SET @idEjecucion = NULL;
    SET @tipo = UPPER(LTRIM(RTRIM(@tipo)));
    SET @claveNodoRaiz = NULLIF(LTRIM(RTRIM(@claveNodoRaiz)), '');
    SET @cveMes = ISNULL(@cveMes, @mesActual);

    IF @tipo IS NULL OR @tipo NOT IN ('NOTICIA', 'ENCUESTA')
        THROW 50200, N'El tipo de ejecución debe ser NOTICIA o ENCUESTA.', 1;
    IF @registroRaiz IS NOT NULL AND @claveNodoRaiz IS NOT NULL
        THROW 50200, N'Indica la raíz con @registroRaiz o con @claveNodoRaiz, no con las dos.', 1;
    IF @profundidadMax IS NOT NULL AND @profundidadMax < 0
        THROW 50200, N'@profundidadMax no puede ser negativa.', 1;
    IF @tipo = 'ENCUESTA'
    BEGIN
        IF @idVersion IS NULL OR OBJECT_ID(N'portal.capturadinamica_tp_encuestaversion', N'U') IS NULL
            THROW 50205, N'Una ejecución de encuesta necesita @idVersion de una versión de Captura Dinámica.', 1;
        IF NOT EXISTS (SELECT 1 FROM portal.capturadinamica_tp_encuestaversion WHERE IdVersion = @idVersion)
            THROW 50205, N'La versión de encuesta no existe.', 1;
    END;

    -- Jerarquía del mes
    SET @mes = PORTAL.RADAR_FN_JERARQUIA_MES(@idEstructura, @cveMes);
    IF @mes IS NULL
        THROW 50201, N'La estructura no tiene jerarquía publicada para ese mes. Corre RADAR_SP_CARGA_ESTRUCTURA_EJECUTAR.', 1;
    IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TB_CIERRE_CONTROL WHERE cve_mes = @mes AND id_estructura = @idEstructura AND estado = 'LISTA')
        THROW 50202, N'La jerarquía de ese mes está pendiente de regenerar (SUCIA). Corre RADAR_SP_CONTROLA_ACTUALIZACION_CIERRE.', 1;
    SELECT @fuente = NULLIF(LTRIM(RTRIM(fuente_jerarquia)), '') FROM PORTAL.RADAR_TC_ESTRUCTURA WHERE id_estructura = @idEstructura;
    IF @cveMes = @mesActual AND @fuente IS NULL
       AND EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_ESTRUCTURA WHERE id_estructura = @idEstructura AND usa_jerarquia = 1)
       AND PORTAL.RADAR_FN_JERARQUIA_VIGENTE(@idEstructura) IS NULL
        THROW 50203, N'La plantilla cambió después de la última jerarquía. Corre RADAR_SP_CARGA_ESTRUCTURA_EJECUTAR y vuelve a congelar.', 1;

    -- Raíz
    IF @registroRaiz IS NOT NULL
    BEGIN
        SELECT TOP (1) @yo = id_nodo, @clave = clave_nodo,
               @ambito = CASE WHEN es_titular = 1 AND id_nodo_padre IS NOT NULL THEN id_nodo_padre ELSE id_nodo END
          FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA
         WHERE cve_mes = @mes AND id_estructura = @idEstructura AND num_empleado = @registroRaiz AND tipo_nodo = 'P' AND activo = 1;
        SET @raiz = @yo;
    END
    ELSE
    BEGIN
        SELECT @raiz = id_nodo, @clave = clave_nodo, @ambito = id_nodo
          FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA
         WHERE cve_mes = @mes AND id_estructura = @idEstructura AND activo = 1
           AND ((@claveNodoRaiz IS NULL AND tipo_nodo = 'R') OR clave_nodo = @claveNodoRaiz);
    END;
    IF @raiz IS NULL
        THROW 50204, N'La raíz (persona o nodo) no está en la jerarquía de ese mes.', 1;

    -- Población
    DECLARE @pob TABLE (registro INT PRIMARY KEY, nombre NVARCHAR(200), clave_puesto INT, cencos INT, id_nodo BIGINT,
                        clave_unidad VARCHAR(20), nom_unidad NVARCHAR(150), es_titular BIT, profundidad INT);
    INSERT INTO @pob
    SELECT x.registro, x.nombre, x.clave_puesto, x.cencos, x.id_nodo, x.clave_unidad, x.nom_unidad, x.es_titular, x.profundidad
      FROM (
        SELECT CAST(d.num_empleado AS INT) AS registro, ISNULL(e.nombre, d.nom_nodo) AS nombre, e.clave_puesto, e.cencos,
               d.id_nodo, u.clave_nodo AS clave_unidad, u.nom_nodo AS nom_unidad, d.es_titular, c.distancia AS profundidad,
               ROW_NUMBER() OVER (PARTITION BY d.num_empleado ORDER BY c.distancia, d.id_nodo) AS rn
          FROM PORTAL.RADAR_TC_JERARQUIA_CIERRE c
          JOIN PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA d ON d.id_nodo = c.id_descendiente AND d.tipo_nodo = 'P'
               AND d.activo = 1 AND d.num_empleado IS NOT NULL
          LEFT JOIN PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA u ON u.id_nodo = d.id_nodo_padre
          LEFT JOIN PORTAL.RADAR_TC_EMPLEADO_PLANTILLA e ON e.id_estructura = @idEstructura AND e.registro = d.num_empleado
               AND e.activo = 1 AND @hoy BETWEEN e.fec_ini AND e.fec_fin
          LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA_PUESTO ep ON ep.id_estructura = e.id_estructura
               AND ep.clave_puesto = e.clave_puesto AND ep.activo = 1
         WHERE c.cve_mes = @mes AND c.id_estructura = @idEstructura AND c.id_antecesor = @ambito
           AND (@registroRaiz IS NULL OR (c.distancia > 0 AND d.id_nodo <> @yo
                                          AND NOT (@ambito <> @yo AND d.es_titular = 1 AND d.id_nodo_padre = @ambito)))
           AND (@profundidadMax IS NULL OR c.distancia <= @profundidadMax)
           AND (@soloOperativos = 0 OR d.es_titular = 0)
           AND (@clavePuesto IS NULL OR e.clave_puesto = @clavePuesto)
           AND (e.registro IS NULL OR ep.id_estructura_puesto IS NOT NULL)) x
     WHERE x.rn = 1;

    IF @simular = 1
    BEGIN
        SELECT registro, nombre, clave_puesto, clave_unidad, nom_unidad, es_titular, profundidad
          FROM @pob ORDER BY profundidad, nom_unidad, nombre;
        RETURN;
    END;

    SET @total = (SELECT COUNT(*) FROM @pob);
    IF @total = 0
        THROW 50206, N'La población quedó vacía: nadie de la jerarquía cumple la raíz y los filtros.', 1;

    BEGIN TRAN;
        INSERT INTO PORTAL.RADAR_TB_EJECUCION_NOTICIA
            (tipo_ejecucion, id_version, nombre, cve_mes, id_estructura, id_nodo_raiz, clave_nodo_raiz, registro_raiz,
             profundidad_max, solo_operativos, clave_puesto, estado, total_usuarios, fec_congelado, usr_act, usr_crea)
        VALUES (@tipo, @idVersion, @nombre, @mes, @idEstructura, @raiz, @clave, @registroRaiz,
                @profundidadMax, ISNULL(@soloOperativos, 0), @clavePuesto, 'CONGELADA', @total, SYSDATETIME(), @usuario, @usuario);
        SET @idEjecucion = SCOPE_IDENTITY();

        INSERT INTO PORTAL.RADAR_TD_EJECUCION_USUARIO
            (id_ejecucion, registro, nombre, clave_puesto, cencos, id_nodo_origen, clave_unidad, nom_unidad, es_titular, profundidad)
        SELECT @idEjecucion, registro, nombre, clave_puesto, cencos, id_nodo, clave_unidad, nom_unidad, es_titular, profundidad
          FROM @pob;

        IF @tipo = 'ENCUESTA' EXEC PORTAL.RADAR_SP_EJECUCION_POBLACION_OBJETIVO @idVersion = @idVersion;
    COMMIT;

    IF @devolver = 1
        SELECT * FROM PORTAL.RADAR_TB_EJECUCION_NOTICIA WHERE id_ejecucion = @idEjecucion;
END;
GO

--=============================================================================
-- Población de una ejecución CONGELADA (una cancelada no devuelve a nadie).
--   Para el proceso que genera las noticias: INSERT ... SELECT ... FROM esta función.
--=============================================================================
CREATE OR ALTER FUNCTION [PORTAL].[RADAR_FN_EJECUCION_POBLACION] (@idEjecucion BIGINT)
RETURNS TABLE
AS
RETURN
    SELECT u.registro, u.nombre, u.clave_puesto, u.cencos, x.id_estructura, u.clave_unidad, u.nom_unidad,
           u.es_titular, u.profundidad
      FROM PORTAL.RADAR_TB_EJECUCION_NOTICIA x
      JOIN PORTAL.RADAR_TD_EJECUCION_USUARIO u ON u.id_ejecucion = x.id_ejecucion
     WHERE x.id_ejecucion = @idEjecucion AND x.estado = 'CONGELADA';
GO

--=============================================================================
-- Detalle: 1) la ejecución  2) su población
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_EJECUCION_DETALLE]
    @idEjecucion BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TB_EJECUCION_NOTICIA WHERE id_ejecucion = @idEjecucion)
        THROW 50207, N'La ejecución no existe.', 1;
    SELECT * FROM PORTAL.RADAR_TB_EJECUCION_NOTICIA WHERE id_ejecucion = @idEjecucion;
    SELECT registro, nombre, clave_puesto, cencos, clave_unidad, nom_unidad, es_titular, profundidad
      FROM PORTAL.RADAR_TD_EJECUCION_USUARIO WHERE id_ejecucion = @idEjecucion
     ORDER BY profundidad, nom_unidad, nombre;
END;
GO

--=============================================================================
-- Avance de una ejecución de encuesta
--   1) total, contestaron, pendientes, porcentaje y respuestas de personas fuera de la población
--   2) una fila por persona de la población: si contestó, cuántas veces y cuándo por primera y última vez
--   @resultados = 1: solo el resumen; 2: solo las personas (para pruebas con INSERT ... EXEC).
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_EJECUCION_AVANCE]
    @idEjecucion BIGINT,
    @resultados  TINYINT = 0
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @tipo VARCHAR(10), @ver BIGINT;
    SELECT @tipo = tipo_ejecucion, @ver = id_version FROM PORTAL.RADAR_TB_EJECUCION_NOTICIA WHERE id_ejecucion = @idEjecucion;
    IF @tipo IS NULL THROW 50207, N'La ejecución no existe.', 1;
    IF @tipo <> 'ENCUESTA' OR OBJECT_ID(N'portal.capturadinamica_tp_respuestaencuesta', N'U') IS NULL
        THROW 50207, N'El avance solo aplica a ejecuciones de encuesta.', 1;

    DECLARE @r TABLE (registro BIGINT PRIMARY KEY, respuestas INT, primera DATETIME, ultima DATETIME);
    INSERT INTO @r
    SELECT TRY_CAST(NumEmpleado AS BIGINT), COUNT(*), MIN(FechaRespuesta), MAX(FechaRespuesta)
      FROM portal.capturadinamica_tp_respuestaencuesta
     WHERE IdVersion = @ver AND TRY_CAST(NumEmpleado AS BIGINT) IS NOT NULL
     GROUP BY TRY_CAST(NumEmpleado AS BIGINT);

    DECLARE @total INT, @si INT;
    SELECT @total = COUNT(*), @si = SUM(CASE WHEN r.registro IS NULL THEN 0 ELSE 1 END)
      FROM PORTAL.RADAR_TD_EJECUCION_USUARIO u LEFT JOIN @r r ON r.registro = u.registro
     WHERE u.id_ejecucion = @idEjecucion;

    IF @resultados <> 2
    SELECT @idEjecucion AS id_ejecucion, @ver AS id_version, @total AS total_usuarios, @si AS contestaron,
           @total - @si AS pendientes,
           CAST(CASE WHEN @total = 0 THEN 0 ELSE 100.0 * @si / @total END AS DECIMAL(5, 1)) AS porcentaje,
           (SELECT COUNT(*) FROM @r r WHERE NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TD_EJECUCION_USUARIO u
                                                         WHERE u.id_ejecucion = @idEjecucion AND u.registro = r.registro)) AS fuera_poblacion;

    IF @resultados <> 1
    SELECT u.registro, u.nombre, u.clave_unidad, u.nom_unidad, u.profundidad,
           CAST(CASE WHEN r.registro IS NULL THEN 0 ELSE 1 END AS BIT) AS contesto,
           ISNULL(r.respuestas, 0) AS respuestas, r.primera AS primera_respuesta, r.ultima AS ultima_respuesta
      FROM PORTAL.RADAR_TD_EJECUCION_USUARIO u LEFT JOIN @r r ON r.registro = u.registro
     WHERE u.id_ejecucion = @idEjecucion
     ORDER BY CASE WHEN r.registro IS NULL THEN 0 ELSE 1 END, u.nom_unidad, u.nombre;
END;
GO

--=============================================================================
-- Cancelar: la ejecución deja de dar población; la lista queda como evidencia
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_EJECUCION_CANCELAR]
    @idEjecucion BIGINT,
    @usuario     VARCHAR(50),
    @motivo      NVARCHAR(300) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @estado VARCHAR(10), @tipo VARCHAR(10), @ver BIGINT;
    SELECT @estado = estado, @tipo = tipo_ejecucion, @ver = id_version
      FROM PORTAL.RADAR_TB_EJECUCION_NOTICIA WHERE id_ejecucion = @idEjecucion;
    IF @estado IS NULL THROW 50207, N'La ejecución no existe.', 1;
    IF @estado <> 'CONGELADA' THROW 50207, N'La ejecución ya está cancelada.', 1;

    BEGIN TRAN;
        UPDATE PORTAL.RADAR_TB_EJECUCION_NOTICIA
           SET estado = 'CANCELADA', motivo_cancela = @motivo, fec_cancela = SYSDATETIME(),
               fec_act = SYSDATETIME(), usr_act = @usuario
         WHERE id_ejecucion = @idEjecucion;
        IF @tipo = 'ENCUESTA' EXEC PORTAL.RADAR_SP_EJECUCION_POBLACION_OBJETIVO @idVersion = @ver;
    COMMIT;
END;
GO

--=============================================================================
-- Depurar: borra una ejecución CANCELADA (@idEjecucion) o todas las de meses anteriores a @antesDeMes
--   Resultados: 1) ejecuciones borradas
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_EJECUCION_DEPURAR]
    @idEjecucion BIGINT = NULL,
    @antesDeMes  INT    = NULL,
    @devolver    BIT    = 1
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF (@idEjecucion IS NULL AND @antesDeMes IS NULL) OR (@idEjecucion IS NOT NULL AND @antesDeMes IS NOT NULL)
        THROW 50209, N'Indica @idEjecucion (una cancelada) o @antesDeMes (AAAAMM), uno de los dos.', 1;
    IF @idEjecucion IS NOT NULL AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TB_EJECUCION_NOTICIA
                                                 WHERE id_ejecucion = @idEjecucion AND estado = 'CANCELADA')
        THROW 50209, N'Solo se borra por id una ejecución CANCELADA.', 1;

    DECLARE @ids TABLE (id BIGINT PRIMARY KEY);
    INSERT INTO @ids
    SELECT id_ejecucion FROM PORTAL.RADAR_TB_EJECUCION_NOTICIA
     WHERE (@idEjecucion IS NOT NULL AND id_ejecucion = @idEjecucion) OR (@antesDeMes IS NOT NULL AND cve_mes < @antesDeMes);

    BEGIN TRY
        BEGIN TRAN;
            EXEC sys.sp_set_session_context @key = N'RADAR_EJECUCION_DEPURA', @value = 1;
            DELETE u FROM PORTAL.RADAR_TD_EJECUCION_USUARIO u JOIN @ids i ON i.id = u.id_ejecucion;
            EXEC sys.sp_set_session_context @key = N'RADAR_EJECUCION_DEPURA', @value = NULL;
            DELETE x FROM PORTAL.RADAR_TB_EJECUCION_NOTICIA x JOIN @ids i ON i.id = x.id_ejecucion;
        COMMIT;
    END TRY
    BEGIN CATCH
        EXEC sys.sp_set_session_context @key = N'RADAR_EJECUCION_DEPURA', @value = NULL;
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH;

    IF @devolver = 1 SELECT COUNT(*) AS ejecuciones_borradas FROM @ids;
END;
GO
