--=============================================================================
-- RADAR · Página del usuario (/radar/home)
-- 16 - Secciones CONSULTA y ENCUESTA: una lista que sale de RADAR_TC_CONSULTA y la
--      encuesta para capturar sobre el renglón elegido
--
--   Para datos que NO son capturas de una encuesta (prospectos, clientes, cartera…):
--
--   * Sección CONSULTA: lista (grid) con lo que regresa una consulta de RADAR_TC_CONSULTA.
--       - Al abrir la vista ejecuta la consulta del parámetro "consulta=N" (opcional).
--       - Al dar clic en una noticia de tipo GRID_DINAMICO (en la misma vista, o una cuya vista
--         destino tenga la sección CONSULTA) ejecuta la consulta de ESA noticia (id_consulta).
--         Así funcionan las tarjetas "Prospectos del mes" y las pestañas "Todas / Clientes…".
--       - Cada renglón tiene un lápiz que abre la encuesta con el campo llave ya puesto.
--   * Sección ENCUESTA: donde se abre la encuesta del renglón elegido (por ejemplo a la
--     derecha de la lista). Si la vista no tiene sección ENCUESTA, se abre en un modal.
--
--   Parámetro de la sección CONSULTA (parametro_seccion), separado por punto y coma:
--       consulta=2              consulta que se ejecuta al abrir la vista (opcional)
--       encuesta=4              # de la encuesta (Captura Dinámica) que abre el lápiz
--       llave=NoCliente         columna cuyo valor se pone en el campo llave de la encuesta
--       titulo=Cliente          columna que se muestra como título de la captura (opcional)
--       pestanas=Tipo           columna con la que se arman pestañas "Todas (n) | valor (n)" (opcional)
--       html=Combinada,val1     columnas que traen HTML y se pintan tal cual (las demás como texto)
--       ocultar=NoticiaID,Contenedor   columnas que no se muestran (también las que empiezan con _)
--     Ej.: consulta=8; encuesta=4; llave=NoCliente; titulo=Cliente; pestanas=Tipo
--
--   La consulta (detalle_consulta) puede usar estos parámetros:
--       @registro / @numEmpleado   número de empleado de la persona (el emulado si emula)
--       @cvePuesto, @cencos, @origenID, @estructuraID
--       @idNoticia                 noticia a la que se le dio clic (NULL al abrir la vista)
--       @idSeccion                 sección CONSULTA que la pide
--   Se ejecuta en SOLO LECTURA: la aplicación deshace (ROLLBACK) cualquier cambio que haga.
--   La lista muestra hasta 1,000 renglones.
--
--   RADAR_SP_HOME_CONSULTA   valida la sección y la noticia de la persona y ejecuta la consulta
--
-- Requiere 12. Re-ejecutable.
--=============================================================================

-- USE [INT_COMER]
-- GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

--=============================================================================
-- Tipos de sección: + CONSULTA y ENCUESTA
--=============================================================================
IF OBJECT_ID(N'PORTAL.CK_RADAR_TC_SECCION_tipo', N'C') IS NOT NULL
    ALTER TABLE [PORTAL].[RADAR_TC_SECCION] DROP CONSTRAINT [CK_RADAR_TC_SECCION_tipo];
GO
ALTER TABLE [PORTAL].[RADAR_TC_SECCION] WITH CHECK ADD CONSTRAINT [CK_RADAR_TC_SECCION_tipo]
    CHECK ([tipo_seccion] IS NULL OR [tipo_seccion] IN ('NOTICIAS', 'CONTEOS', 'PERIODO', 'FILTROS', 'GRID', 'DETALLE',
                                                        'CONSULTA', 'ENCUESTA'));
GO

--=============================================================================
-- RADAR_SP_HOME_CONSULTA
--   @idSeccion   sección CONSULTA activa (de una vista activa)
--   @idNoticia   noticia a la que se dio clic: tiene que ser de la persona; se usa su id_consulta
--   @idConsulta  sin noticia: la consulta del parámetro de la sección
--   Resultados: 1) id_consulta, nombre_consulta, titulo (val1 de la noticia)  2) lo que regrese la consulta
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_HOME_CONSULTA]
    @idSeccion          INT,
    @idNoticia          BIGINT = NULL,
    @idConsulta         BIGINT = NULL,
    @numEmpleadoReal    INT    = NULL,
    @numEmpleadoEmulado INT    = NULL,
    @cvePuesto          INT,
    @cencos             INT,
    @origenID           INT,
    @estructuraID       BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @hoy DATETIME2 = SYSDATETIME();
    DECLARE @registro INT = ISNULL(@numEmpleadoEmulado, @numEmpleadoReal);
    DECLARE @titulo NVARCHAR(500) = NULL, @sql NVARCHAR(MAX) = NULL, @nombre NVARCHAR(250) = NULL, @msj NVARCHAR(300);

    IF NOT EXISTS (SELECT 1
                     FROM PORTAL.RADAR_TC_SECCION s
                     JOIN PORTAL.RADAR_TC_VISTA v ON v.id_vista = s.id_vista
                    WHERE s.id_seccion = @idSeccion AND s.activo = 1 AND s.tipo_seccion = 'CONSULTA'
                      AND v.activo = 1 AND @hoy BETWEEN s.fec_ini AND s.fec_fin)
        THROW 50170, N'Esta lista ya no está disponible.', 1;

    IF @idNoticia IS NOT NULL
    BEGIN
        SELECT @idConsulta = n.id_consulta, @titulo = n.val1
          FROM PORTAL.RADAR_TC_NOTICIA n
         WHERE n.id_noticia = @idNoticia
           AND n.activo = 1 AND n.registro = @registro AND n.cve_puesto = @cvePuesto
           AND n.cencos = @cencos AND n.id_origen = @origenID
           AND (@estructuraID IS NULL OR n.id_estructura IS NULL OR n.id_estructura = @estructuraID);
        IF @@ROWCOUNT = 0
            THROW 50171, N'Esta noticia ya no está disponible.', 1;
    END;

    IF @idConsulta IS NULL
        THROW 50172, N'Elige una opción para ver la lista.', 1;

    SELECT @sql = c.detalle_consulta, @nombre = c.nombre_consulta
      FROM PORTAL.RADAR_TC_CONSULTA c
     WHERE c.id_consulta = @idConsulta AND c.activo = 1
       AND @hoy >= c.fec_ini AND (c.fec_fin IS NULL OR @hoy <= c.fec_fin);

    IF @sql IS NULL OR LTRIM(RTRIM(@sql)) = N''
    BEGIN
        SET @msj = CONCAT(N'La consulta #', @idConsulta, N' no está activa o no tiene texto.');
        THROW 50173, @msj, 1;
    END;

    SELECT @idConsulta AS id_consulta, @nombre AS nombre_consulta, @titulo AS titulo;

    EXEC sys.sp_executesql @sql,
         N'@registro INT, @numEmpleado INT, @cvePuesto INT, @cencos INT, @origenID INT, @estructuraID BIGINT, @idNoticia BIGINT, @idSeccion INT',
         @registro = @registro, @numEmpleado = @registro, @cvePuesto = @cvePuesto, @cencos = @cencos,
         @origenID = @origenID, @estructuraID = @estructuraID, @idNoticia = @idNoticia, @idSeccion = @idSeccion;
END;
GO

PRINT N'16 · Secciones CONSULTA y ENCUESTA y RADAR_SP_HOME_CONSULTA listos.';
GO
