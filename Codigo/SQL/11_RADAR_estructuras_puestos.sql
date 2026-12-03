--=============================================================================
-- RADAR · Administración de estructuras y puestos
-- 11 - Alcance (tramo de control) del puesto y SP de la pantalla "Estructuras y puestos"
--
--   RADAR_TC_ESTRUCTURA_PUESTO.alcance   qué información ve el puesto en indicadores y oportunidades
--       ESTRUCTURA    Toda la estructura
--       DIVISIONAL    Su divisional
--       SUBDIRECCION  Su subdirección
--       SUCURSAL      Su sucursal
--       PROPIO        Solo su información (ejecutivos). Los niveles superiores consolidan
--                     sus indicadores con los valores de los puestos con alcance PROPIO.
--
--   RADAR_FN_ALCANCE_ORDEN            1..5 (ESTRUCTURA..PROPIO), para validar contra el nivel
--   RADAR_SP_ESTRUCTURA_ADM_LISTA     estructuras con sus puestos y empleados vigentes
--   RADAR_SP_ESTRUCTURA_ADM_GUARDAR   alta / cambio de estructura
--   RADAR_SP_ESTRUCTURA_PUESTO_GUARDAR alta / cambio de puesto
--   RADAR_SP_PLANTILLA_CATALOGOS      (se vuelve a crear) ahora regresa el alcance del puesto
--
-- Errores de negocio: THROW 50150..50159.
-- Requiere 03_RADAR_plantilla_tablas.sql y 05_RADAR_plantilla_sp.sql. Re-ejecutable.
--=============================================================================

-- USE [INT_COMER]
-- GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

--=============================================================================
-- Columna alcance
--=============================================================================
IF COL_LENGTH(N'PORTAL.RADAR_TC_ESTRUCTURA_PUESTO', N'alcance') IS NULL
BEGIN
    ALTER TABLE [PORTAL].[RADAR_TC_ESTRUCTURA_PUESTO]
        ADD [alcance] VARCHAR(20) NOT NULL CONSTRAINT [DF_RADAR_TC_ESTRUCTURA_PUESTO_alcance] DEFAULT ('PROPIO');

    -- Valor inicial según el nivel: el primer puesto de cada nivel por estructura ve su nivel;
    -- en sucursal, los gerentes ven su sucursal y los demás (ejecutivos) solo lo suyo.
    EXEC (N'
    UPDATE ep
       SET alcance = CASE n.clave_nivel
                         WHEN ''NACIONAL''     THEN ''ESTRUCTURA''
                         WHEN ''DIVISIONAL''   THEN ''DIVISIONAL''
                         WHEN ''SUBDIRECCION'' THEN ''SUBDIRECCION''
                         ELSE CASE WHEN ep.nombre_puesto LIKE N''Gerente%'' THEN ''SUCURSAL'' ELSE ''PROPIO'' END
                     END
      FROM PORTAL.RADAR_TC_ESTRUCTURA_PUESTO ep
      JOIN PORTAL.RADAR_TC_NIVEL n ON n.id_nivel = ep.id_nivel;');
END;
GO

IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_RADAR_TC_ESTRUCTURA_PUESTO_alcance')
    ALTER TABLE [PORTAL].[RADAR_TC_ESTRUCTURA_PUESTO] ADD CONSTRAINT [CK_RADAR_TC_ESTRUCTURA_PUESTO_alcance]
        CHECK ([alcance] IN ('ESTRUCTURA', 'DIVISIONAL', 'SUBDIRECCION', 'SUCURSAL', 'PROPIO'));
GO

--=============================================================================
-- Orden del alcance (1 = más amplio). Debe ser igual o más estrecho que el nivel del puesto.
--=============================================================================
CREATE OR ALTER FUNCTION [PORTAL].[RADAR_FN_ALCANCE_ORDEN] (@alcance VARCHAR(20))
RETURNS INT
AS
BEGIN
    RETURN CASE @alcance WHEN 'ESTRUCTURA' THEN 1 WHEN 'DIVISIONAL' THEN 2 WHEN 'SUBDIRECCION' THEN 3
                         WHEN 'SUCURSAL' THEN 4 WHEN 'PROPIO' THEN 5 END;
END;
GO

--=============================================================================
-- Catálogos de la plantilla (05) con el alcance del puesto
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_PLANTILLA_CATALOGOS]
AS
BEGIN
    SET NOCOUNT ON;

    SELECT id_estructura, clave_estructura, nombre_estructura, posicion, es_staff
      FROM PORTAL.RADAR_TC_ESTRUCTURA WITH (NOLOCK) WHERE activo = 1 ORDER BY posicion, nombre_estructura;

    SELECT id_nivel, clave_nivel, nombre_nivel, orden
      FROM PORTAL.RADAR_TC_NIVEL WITH (NOLOCK) WHERE activo = 1 ORDER BY orden;

    SELECT ep.id_estructura, ep.clave_puesto, ep.nombre_puesto, ep.id_nivel, ep.posicion, ep.alcance
      FROM PORTAL.RADAR_TC_ESTRUCTURA_PUESTO ep WITH (NOLOCK)
     WHERE ep.activo = 1
     ORDER BY ep.id_estructura, ep.posicion;
END;
GO

--=============================================================================
-- Pantalla: estructuras (1), puestos (2) y niveles (3), con empleados vigentes
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_ESTRUCTURA_ADM_LISTA]
AS
BEGIN
    SET NOCOUNT ON;

    SELECT e.id_estructura, e.clave_estructura, e.nombre_estructura, e.posicion, e.es_staff, e.activo,
           e.fec_act, e.usr_act,
           (SELECT COUNT(*) FROM PORTAL.RADAR_TC_ESTRUCTURA_PUESTO ep WITH (NOLOCK)
             WHERE ep.id_estructura = e.id_estructura AND ep.activo = 1) AS puestos,
           (SELECT COUNT(DISTINCT p.registro) FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA p WITH (NOLOCK)
             WHERE p.id_estructura = e.id_estructura AND p.activo = 1) AS empleados
      FROM PORTAL.RADAR_TC_ESTRUCTURA e WITH (NOLOCK)
     ORDER BY e.activo DESC, e.posicion, e.nombre_estructura;

    SELECT ep.id_estructura_puesto, ep.id_estructura, ep.clave_puesto, ep.nombre_puesto, ep.id_nivel,
           n.clave_nivel, n.nombre_nivel, ep.posicion, ep.alcance, ep.activo, ep.fec_act, ep.usr_act,
           (SELECT COUNT(DISTINCT p.registro) FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA p WITH (NOLOCK)
             WHERE p.id_estructura = ep.id_estructura AND p.clave_puesto = ep.clave_puesto AND p.activo = 1) AS empleados
      FROM PORTAL.RADAR_TC_ESTRUCTURA_PUESTO ep WITH (NOLOCK)
      LEFT JOIN PORTAL.RADAR_TC_NIVEL n WITH (NOLOCK) ON n.id_nivel = ep.id_nivel
     ORDER BY ep.id_estructura, ep.activo DESC, ep.posicion, ep.nombre_puesto;

    SELECT id_nivel, clave_nivel, nombre_nivel, orden
      FROM PORTAL.RADAR_TC_NIVEL WITH (NOLOCK) WHERE activo = 1 ORDER BY orden;
END;
GO

--=============================================================================
-- Guardar estructura
--   50150 nombre vacío · 50151 clave vacía o con caracteres no válidos · 50152 clave repetida
--   50153 la estructura ya no existe
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_ESTRUCTURA_ADM_GUARDAR]
    @id       BIGINT = NULL,
    @nombre   NVARCHAR(100),
    @clave    VARCHAR(30),
    @posicion INT = 0,
    @activo   BIT = 1,
    @usuario  VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @nombre = LTRIM(RTRIM(ISNULL(@nombre, N'')));
    SET @clave  = UPPER(LTRIM(RTRIM(ISNULL(@clave, ''))));
    SET @posicion = ISNULL(@posicion, 0);

    IF @nombre = N'' THROW 50150, N'Escribe el nombre de la estructura.', 1;
    IF @clave = '' OR @clave LIKE '%[^A-Z0-9_]%'
        THROW 50151, N'La clave solo puede llevar letras sin acento, números y guion bajo (p. ej. SEGUROS_BDM).', 1;
    IF EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_ESTRUCTURA WHERE clave_estructura = @clave AND (@id IS NULL OR id_estructura <> @id))
        THROW 50152, N'Ya existe una estructura con esa clave.', 1;
    IF @id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_ESTRUCTURA WHERE id_estructura = @id)
        THROW 50153, N'La estructura ya no existe.', 1;

    IF @id IS NULL
    BEGIN
        INSERT INTO PORTAL.RADAR_TC_ESTRUCTURA (clave_estructura, nombre_estructura, posicion, es_staff, activo,
                                                fec_ini, fec_fin, fec_act, usr_act, fec_crea, usr_crea)
        VALUES (@clave, @nombre, @posicion, 0, ISNULL(@activo, 1),
                GETDATE(), CASE WHEN ISNULL(@activo, 1) = 1 THEN '2999-12-31' ELSE GETDATE() END, GETDATE(), @usuario, GETDATE(), @usuario);
        SET @id = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE PORTAL.RADAR_TC_ESTRUCTURA
           SET clave_estructura = @clave, nombre_estructura = @nombre, posicion = @posicion,
               fec_fin = CASE WHEN ISNULL(@activo, 1) = 1 THEN '2999-12-31'
                              WHEN activo = 1 THEN CASE WHEN GETDATE() < fec_ini THEN fec_ini ELSE GETDATE() END
                              ELSE fec_fin END,
               activo = ISNULL(@activo, 1), fec_act = GETDATE(), usr_act = @usuario
         WHERE id_estructura = @id;

    SELECT @id AS id;
END;
GO

--=============================================================================
-- Guardar puesto
--   50154 estructura no válida · 50155 nombre vacío · 50156 clave de puesto no válida
--   50157 nivel o alcance no válido / alcance más amplio que el nivel
--   50158 clave repetida en la estructura · 50159 no se puede cambiar clave o estructura con empleados
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_ESTRUCTURA_PUESTO_GUARDAR]
    @id           BIGINT = NULL,
    @idEstructura BIGINT,
    @nombre       NVARCHAR(150),
    @clavePuesto  INT,
    @idNivel      BIGINT,
    @posicion     INT = 0,
    @alcance      VARCHAR(20),
    @activo       BIT = 1,
    @usuario      VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @ordenNivel INT, @nombreNivel NVARCHAR(100), @antEstructura BIGINT, @antClave INT, @empleados INT;
    SET @nombre = LTRIM(RTRIM(ISNULL(@nombre, N'')));
    SET @alcance = UPPER(LTRIM(RTRIM(ISNULL(@alcance, ''))));
    SET @posicion = ISNULL(@posicion, 0);

    IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_ESTRUCTURA WHERE id_estructura = @idEstructura)
        THROW 50154, N'Elige la estructura.', 1;
    IF @nombre = N'' THROW 50155, N'Escribe el nombre del puesto.', 1;
    IF ISNULL(@clavePuesto, 0) <= 0 THROW 50156, N'La clave de puesto debe ser un número mayor que cero (p. ej. 200103).', 1;

    SELECT @ordenNivel = orden, @nombreNivel = nombre_nivel FROM PORTAL.RADAR_TC_NIVEL WHERE id_nivel = @idNivel AND activo = 1;
    IF @ordenNivel IS NULL THROW 50157, N'Elige el nivel del puesto.', 1;
    IF PORTAL.RADAR_FN_ALCANCE_ORDEN(@alcance) IS NULL THROW 50157, N'Elige el alcance (tramo de control) del puesto.', 1;
    IF PORTAL.RADAR_FN_ALCANCE_ORDEN(@alcance) < @ordenNivel
    BEGIN
        DECLARE @msg NVARCHAR(400) = N'Un puesto de nivel ' + @nombreNivel + N' no puede ver más que su nivel: elige un alcance igual o más reducido.';
        THROW 50157, @msg, 1;
    END;

    IF ISNULL(@activo, 1) = 1 AND EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_ESTRUCTURA_PUESTO
                    WHERE id_estructura = @idEstructura AND clave_puesto = @clavePuesto AND activo = 1
                      AND (@id IS NULL OR id_estructura_puesto <> @id))
        THROW 50158, N'Esa clave de puesto ya está activa en esta estructura.', 1;

    IF @id IS NOT NULL
    BEGIN
        SELECT @antEstructura = id_estructura, @antClave = clave_puesto
          FROM PORTAL.RADAR_TC_ESTRUCTURA_PUESTO WHERE id_estructura_puesto = @id;
        IF @antEstructura IS NULL THROW 50154, N'El puesto ya no existe.', 1;
        IF @antEstructura <> @idEstructura OR @antClave <> @clavePuesto
        BEGIN
            SELECT @empleados = COUNT(DISTINCT registro) FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA
             WHERE id_estructura = @antEstructura AND clave_puesto = @antClave AND activo = 1;
            IF @empleados > 0
            BEGIN
                DECLARE @msg2 NVARCHAR(400) = N'No se puede cambiar la clave ni la estructura: ' + CAST(@empleados AS NVARCHAR(10)) +
                    N' empleado(s) de la plantilla vigente tienen este puesto. Da de alta el puesto nuevo y cambia la plantilla.';
                THROW 50159, @msg2, 1;
            END;
        END;
    END;

    IF @id IS NULL
    BEGIN
        INSERT INTO PORTAL.RADAR_TC_ESTRUCTURA_PUESTO (id_estructura, clave_puesto, nombre_puesto, id_nivel, posicion, alcance, activo,
                                                       fec_ini, fec_fin, fec_act, usr_act, fec_crea, usr_crea)
        VALUES (@idEstructura, @clavePuesto, @nombre, @idNivel, @posicion, @alcance, ISNULL(@activo, 1),
                GETDATE(), CASE WHEN ISNULL(@activo, 1) = 1 THEN '2999-12-31' ELSE GETDATE() END, GETDATE(), @usuario, GETDATE(), @usuario);
        SET @id = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE PORTAL.RADAR_TC_ESTRUCTURA_PUESTO
           SET id_estructura = @idEstructura, clave_puesto = @clavePuesto, nombre_puesto = @nombre, id_nivel = @idNivel,
               posicion = @posicion, alcance = @alcance,
               fec_fin = CASE WHEN ISNULL(@activo, 1) = 1 THEN '2999-12-31'
                              WHEN activo = 1 THEN CASE WHEN GETDATE() < fec_ini THEN fec_ini ELSE GETDATE() END
                              ELSE fec_fin END,
               activo = ISNULL(@activo, 1), fec_act = GETDATE(), usr_act = @usuario
         WHERE id_estructura_puesto = @id;

    SELECT @id AS id;
END;
GO

PRINT 'Estructuras y puestos listos.';
GO
