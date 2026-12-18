--=============================================================================
-- RADAR · Página del usuario (/radar/home) y tableros de encuestas
-- 12 - Columnas de acomodo (ancho, fila, columna, carrusel) y SP de la página
--
--   Requisitos_Radar (capturas 1 a 9):
--   * Al entrar se muestran las VISTAS de inicio del usuario; cada vista trae sus SECCIONES,
--     cada sección sus GRUPOS y cada grupo sus NOTICIAS (RADAR_SP_GET_NOTICIAS_SECCION).
--   * Las demás vistas son "bajo demanda": aparecen al final cuando el usuario da clic en una
--     noticia cuya acción apunta a esa vista (IdVistaDestino). Un segundo clic la enfoca.
--   * El acomodo se configura en la base: ancho de cada columna (1 a 12 de Bootstrap), fila y
--     columna de cada sección, y si un grupo se muestra como carrusel.
--   * Vista TABLERO: resumen de una encuesta del módulo Captura Dinámica (ej. "Ventas cantadas")
--     con secciones calculadas: CONTEOS (1), PERIODO (2), FILTROS (3), GRID (4) y DETALLE (5).
--
--   RADAR_TC_VISTA          + en_inicio, tipo_vista, IdEncuesta
--   RADAR_TC_SECCION        + fila, columna, ancho_col, ancho_col_md, tipo_seccion, parametro_seccion, mostrar_titulo
--   RADAR_TC_GRUPO_NOTICIA  + ancho_col, ancho_col_md, carrusel, elementos_visibles
--
--   RADAR_SP_HOME_ESTRUCTURA   vistas de inicio (o una vista) con sus secciones y grupos
--   RADAR_SP_HOME_ACCION       qué hace el clic en una noticia (tipo, objeto, destino, encuesta)
--   RADAR_SP_HOME_PERSONA      datos de la persona y su equipo (según el alcance del puesto, script 11)
--
-- Requiere 06, 07 y 11. Re-ejecutable.
--=============================================================================

-- USE [INT_COMER]
-- GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

--=============================================================================
-- Vistas: de inicio o bajo demanda, y tipo
--=============================================================================
IF COL_LENGTH(N'PORTAL.RADAR_TC_VISTA', N'en_inicio') IS NULL
    ALTER TABLE [PORTAL].[RADAR_TC_VISTA] ADD [en_inicio] BIT NOT NULL
        CONSTRAINT [DF_RADAR_TC_VISTA_en_inicio] DEFAULT (0);
GO
IF COL_LENGTH(N'PORTAL.RADAR_TC_VISTA', N'tipo_vista') IS NULL
    ALTER TABLE [PORTAL].[RADAR_TC_VISTA] ADD [tipo_vista] VARCHAR(20) NULL;   -- NULL o NOTICIAS | TABLERO
GO
IF COL_LENGTH(N'PORTAL.RADAR_TC_VISTA', N'IdEncuesta') IS NULL
    ALTER TABLE [PORTAL].[RADAR_TC_VISTA] ADD [IdEncuesta] INT NULL;           -- solo TABLERO
GO
IF OBJECT_ID(N'PORTAL.CK_RADAR_TC_VISTA_tipo_vista', N'C') IS NULL
    ALTER TABLE [PORTAL].[RADAR_TC_VISTA] WITH CHECK ADD CONSTRAINT [CK_RADAR_TC_VISTA_tipo_vista]
        CHECK ([tipo_vista] IS NULL OR [tipo_vista] IN ('NOTICIAS', 'TABLERO'));
GO

--=============================================================================
-- Secciones: acomodo en la vista y tipo
--   fila / columna: las secciones con la misma fila van lado a lado; las que además tienen la
--   misma columna se apilan dentro de esa columna (ej. el tablero: 1 | 2,3,4 | 5).
--   ancho_col: ancho de la columna en pantallas grandes (1 a 12); ancho_col_md: en tabletas.
--   En celular todo ocupa el ancho completo.
--=============================================================================
IF COL_LENGTH(N'PORTAL.RADAR_TC_SECCION', N'fila') IS NULL
    ALTER TABLE [PORTAL].[RADAR_TC_SECCION] ADD [fila] INT NULL;
GO
IF COL_LENGTH(N'PORTAL.RADAR_TC_SECCION', N'columna') IS NULL
    ALTER TABLE [PORTAL].[RADAR_TC_SECCION] ADD [columna] INT NULL;
GO
IF COL_LENGTH(N'PORTAL.RADAR_TC_SECCION', N'ancho_col') IS NULL
    ALTER TABLE [PORTAL].[RADAR_TC_SECCION] ADD [ancho_col] TINYINT NULL;
GO
IF COL_LENGTH(N'PORTAL.RADAR_TC_SECCION', N'ancho_col_md') IS NULL
    ALTER TABLE [PORTAL].[RADAR_TC_SECCION] ADD [ancho_col_md] TINYINT NULL;
GO
IF COL_LENGTH(N'PORTAL.RADAR_TC_SECCION', N'tipo_seccion') IS NULL
    ALTER TABLE [PORTAL].[RADAR_TC_SECCION] ADD [tipo_seccion] VARCHAR(20) NULL;  -- NULL o NOTICIAS | CONTEOS | PERIODO | FILTROS | GRID | DETALLE
GO
IF COL_LENGTH(N'PORTAL.RADAR_TC_SECCION', N'parametro_seccion') IS NULL
    ALTER TABLE [PORTAL].[RADAR_TC_SECCION] ADD [parametro_seccion] NVARCHAR(400) NULL;  -- ej. "umbral=100000"
GO
IF COL_LENGTH(N'PORTAL.RADAR_TC_SECCION', N'mostrar_titulo') IS NULL
    ALTER TABLE [PORTAL].[RADAR_TC_SECCION] ADD [mostrar_titulo] BIT NOT NULL
        CONSTRAINT [DF_RADAR_TC_SECCION_mostrar_titulo] DEFAULT (1);
GO
IF OBJECT_ID(N'PORTAL.CK_RADAR_TC_SECCION_ancho', N'C') IS NULL
    ALTER TABLE [PORTAL].[RADAR_TC_SECCION] WITH CHECK ADD CONSTRAINT [CK_RADAR_TC_SECCION_ancho]
        CHECK (([ancho_col] IS NULL OR [ancho_col] BETWEEN 1 AND 12) AND ([ancho_col_md] IS NULL OR [ancho_col_md] BETWEEN 1 AND 12));
GO
IF OBJECT_ID(N'PORTAL.CK_RADAR_TC_SECCION_tipo', N'C') IS NULL
    ALTER TABLE [PORTAL].[RADAR_TC_SECCION] WITH CHECK ADD CONSTRAINT [CK_RADAR_TC_SECCION_tipo]
        CHECK ([tipo_seccion] IS NULL OR [tipo_seccion] IN ('NOTICIAS', 'CONTEOS', 'PERIODO', 'FILTROS', 'GRID', 'DETALLE'));
GO

--=============================================================================
-- Grupos: ancho dentro de la sección y carrusel
--   carrusel = 1: las noticias del grupo se desplazan de izquierda a derecha con flechas;
--   elementos_visibles: cuántas se ven a la vez en pantallas grandes (en tableta la mitad, en celular 1).
--=============================================================================
IF COL_LENGTH(N'PORTAL.RADAR_TC_GRUPO_NOTICIA', N'ancho_col') IS NULL
    ALTER TABLE [PORTAL].[RADAR_TC_GRUPO_NOTICIA] ADD [ancho_col] TINYINT NULL;
GO
IF COL_LENGTH(N'PORTAL.RADAR_TC_GRUPO_NOTICIA', N'ancho_col_md') IS NULL
    ALTER TABLE [PORTAL].[RADAR_TC_GRUPO_NOTICIA] ADD [ancho_col_md] TINYINT NULL;
GO
IF COL_LENGTH(N'PORTAL.RADAR_TC_GRUPO_NOTICIA', N'carrusel') IS NULL
    ALTER TABLE [PORTAL].[RADAR_TC_GRUPO_NOTICIA] ADD [carrusel] BIT NOT NULL
        CONSTRAINT [DF_RADAR_TC_GRUPO_NOTICIA_carrusel] DEFAULT (0);
GO
IF COL_LENGTH(N'PORTAL.RADAR_TC_GRUPO_NOTICIA', N'elementos_visibles') IS NULL
    ALTER TABLE [PORTAL].[RADAR_TC_GRUPO_NOTICIA] ADD [elementos_visibles] TINYINT NULL;
GO
IF OBJECT_ID(N'PORTAL.CK_RADAR_TC_GRUPO_NOTICIA_ancho', N'C') IS NULL
    ALTER TABLE [PORTAL].[RADAR_TC_GRUPO_NOTICIA] WITH CHECK ADD CONSTRAINT [CK_RADAR_TC_GRUPO_NOTICIA_ancho]
        CHECK (([ancho_col] IS NULL OR [ancho_col] BETWEEN 1 AND 12) AND ([ancho_col_md] IS NULL OR [ancho_col_md] BETWEEN 1 AND 12)
           AND ([elementos_visibles] IS NULL OR [elementos_visibles] BETWEEN 1 AND 12));
GO

--=============================================================================
-- RADAR_SP_HOME_ESTRUCTURA
--   @idVista NULL: vistas de inicio (en_inicio = 1) que tienen noticias para la persona, más
--   las de tipo TABLERO de inicio. @idVista con valor: solo esa vista (bajo demanda).
--   Mismos filtros de persona que RADAR_SP_GET_NOTICIAS_SECCION.
--   Resultados: 1) vistas  2) secciones  3) grupos
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_HOME_ESTRUCTURA]
    @idVista            INT    = NULL,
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

    DECLARE @v TABLE (id_vista INT PRIMARY KEY);

    INSERT INTO @v (id_vista)
    SELECT v.id_vista
      FROM PORTAL.RADAR_TC_VISTA v
     WHERE v.activo = 1 AND @hoy BETWEEN v.fec_ini AND v.fec_fin
       AND (   (@idVista IS NOT NULL AND v.id_vista = @idVista)
            OR (@idVista IS NULL AND v.en_inicio = 1
                AND (v.tipo_vista = 'TABLERO'
                     OR EXISTS (SELECT 1
                                  FROM PORTAL.RADAR_TC_NOTICIA n
                                  JOIN PORTAL.RADAR_TC_GRUPO_NOTICIA g ON g.id_gpo_noticia = n.id_grupo_noticia AND g.activo = 1
                                  JOIN PORTAL.RADAR_TC_SECCION s ON s.id_seccion = g.id_seccion AND s.activo = 1
                                 WHERE s.id_vista = v.id_vista
                                   AND n.activo = 1 AND n.registro = @registro AND n.cve_puesto = @cvePuesto
                                   AND n.cencos = @cencos AND n.id_origen = @origenID
                                   AND (@estructuraID IS NULL OR n.id_estructura IS NULL OR n.id_estructura = @estructuraID)))));

    SELECT v.id_vista, v.nombre_vista, v.desc_vista, v.en_inicio, ISNULL(v.tipo_vista, 'NOTICIAS') AS tipo_vista,
           v.IdEncuesta, v.posicion
      FROM PORTAL.RADAR_TC_VISTA v JOIN @v x ON x.id_vista = v.id_vista
     ORDER BY v.posicion, v.id_vista;

    SELECT s.id_seccion, s.id_vista, s.nombre_seccion, s.desc_seccion, s.color_border, s.color_background,
           s.fila, s.columna, s.ancho_col, s.ancho_col_md, ISNULL(s.tipo_seccion, 'NOTICIAS') AS tipo_seccion,
           s.parametro_seccion, s.mostrar_titulo, s.posicion
      FROM PORTAL.RADAR_TC_SECCION s JOIN @v x ON x.id_vista = s.id_vista
     WHERE s.activo = 1 AND @hoy BETWEEN s.fec_ini AND s.fec_fin
     ORDER BY s.id_vista, ISNULL(s.fila, s.posicion), ISNULL(s.columna, 1), s.posicion, s.id_seccion;

    SELECT g.id_gpo_noticia, g.id_seccion, g.nombre_gpo_noticia, g.desc_gpo_noticia,
           g.ancho_col, g.ancho_col_md, g.carrusel, g.elementos_visibles, g.posicion
      FROM PORTAL.RADAR_TC_GRUPO_NOTICIA g
      JOIN PORTAL.RADAR_TC_SECCION s ON s.id_seccion = g.id_seccion
      JOIN @v x ON x.id_vista = s.id_vista
     WHERE g.activo = 1 AND s.activo = 1 AND @hoy BETWEEN g.fec_ini AND g.fec_fin
     ORDER BY g.id_seccion, g.posicion, g.id_gpo_noticia;
END;
GO

--=============================================================================
-- RADAR_SP_HOME_ACCION: qué hace el clic en una noticia de la persona.
--   Lo usa ValidarLink en la página: abre el modal (imagen / HTML), la vista parcial en un
--   popup (Modal_Popup), la encuesta o agrega la vista destino al final.
--   Solo regresa la noticia si es de la persona (mismos filtros del portal).
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_HOME_ACCION]
    @idNoticia          BIGINT,
    @numEmpleadoReal    INT    = NULL,
    @numEmpleadoEmulado INT    = NULL,
    @cvePuesto          INT,
    @cencos             INT,
    @origenID           INT,
    @estructuraID       BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @registro INT = ISNULL(@numEmpleadoEmulado, @numEmpleadoReal);

    SELECT n.id_noticia, n.val1 AS titulo, n.accion_persona,
           n.IdVistaDestino, n.IdSeccionDestino, n.IdGrupoNoticiaDestino, n.IdEncuesta,
           o.id_objeto, o.nombre_objeto, o.desc_objeto, o.imagenobjeto, o.texto_objeto,
           o.vinculo_objeto, o.target_objeto, o.parametro1,
           t.id_tipo_objeto, t.nombre_tipo_objeto, t.clase_tipo_objeto, t.popup_tipo_objeto,
           vd.nombre_vista AS nombre_vista_destino
      FROM PORTAL.RADAR_TC_NOTICIA n
      JOIN PORTAL.RADAR_TC_OBJETO o ON o.id_objeto = n.id_objeto
      JOIN PORTAL.RADAR_TC_TIPO_OBJETO t ON t.id_tipo_objeto = o.id_tipo_objeto
      LEFT JOIN PORTAL.RADAR_TC_VISTA vd ON vd.id_vista = n.IdVistaDestino AND vd.activo = 1
     WHERE n.id_noticia = @idNoticia
       AND n.activo = 1 AND n.registro = @registro AND n.cve_puesto = @cvePuesto
       AND n.cencos = @cencos AND n.id_origen = @origenID
       AND (@estructuraID IS NULL OR n.id_estructura IS NULL OR n.id_estructura = @estructuraID);
END;
GO

--=============================================================================
-- RADAR_SP_HOME_PERSONA: la persona (encabezado de la página) y su equipo.
--   Equipo = personas vigentes de la misma estructura con puesto de alcance PROPIO que caen
--   dentro del alcance del puesto de la persona (script 11): ESTRUCTURA, DIVISIONAL,
--   SUBDIRECCION o SUCURSAL. Con alcance PROPIO no tiene equipo.
--   Resultados: 1) persona (0 o 1 fila)  2) equipo
--   El 18 lo vuelve a crear para que use la jerarquía (script 17): si vuelves a ejecutar este, ejecuta el 18.
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_HOME_PERSONA]
    @registro     INT,
    @estructuraID BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @hoy DATETIME2 = SYSDATETIME();

    DECLARE @p TABLE (registro INT, nombre NVARCHAR(200), clave_puesto INT, nombre_puesto NVARCHAR(150),
                      id_estructura BIGINT, nombre_estructura NVARCHAR(150), clave_divisional INT, clave_subdireccion INT,
                      clave_sucursal INT, sucursal NVARCHAR(150), subdireccion NVARCHAR(150), divisional NVARCHAR(150),
                      alcance VARCHAR(20));

    INSERT INTO @p
    SELECT TOP (1) e.registro, e.nombre, e.clave_puesto,
           COALESCE(ep.nombre_puesto, pu.nombre_puesto),
           e.id_estructura, es.nombre_estructura, e.clave_divisional, e.clave_subdireccion,
           e.clave_sucursal, e.sucursal, e.subdireccion, e.divisional,
           ISNULL(ep.alcance, 'PROPIO')
      FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA e
      JOIN PORTAL.RADAR_TC_ESTRUCTURA es ON es.id_estructura = e.id_estructura
      LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA_PUESTO ep ON ep.id_estructura = e.id_estructura
                AND ep.clave_puesto = e.clave_puesto AND ep.activo = 1
      LEFT JOIN PORTAL.RADAR_TC_PUESTO pu ON pu.clave_puesto = e.clave_puesto
     WHERE e.registro = @registro AND e.activo = 1 AND @hoy BETWEEN e.fec_ini AND e.fec_fin
       AND (@estructuraID IS NULL OR e.id_estructura = @estructuraID)
     ORDER BY es.posicion, e.id_estructura;

    SELECT * FROM @p;

    SELECT e.registro, e.nombre, e.clave_puesto, COALESCE(ep.nombre_puesto, pu.nombre_puesto) AS nombre_puesto,
           e.clave_promotor, e.sucursal
      FROM @p p
      JOIN PORTAL.RADAR_TC_EMPLEADO_PLANTILLA e ON e.id_estructura = p.id_estructura AND e.registro <> p.registro
      JOIN PORTAL.RADAR_TC_ESTRUCTURA_PUESTO ep ON ep.id_estructura = e.id_estructura
           AND ep.clave_puesto = e.clave_puesto AND ep.activo = 1 AND ep.alcance = 'PROPIO'
      LEFT JOIN PORTAL.RADAR_TC_PUESTO pu ON pu.clave_puesto = e.clave_puesto
     WHERE e.activo = 1 AND @hoy BETWEEN e.fec_ini AND e.fec_fin
       AND (   p.alcance = 'ESTRUCTURA'
            OR (p.alcance = 'DIVISIONAL'   AND e.clave_divisional   = p.clave_divisional)
            OR (p.alcance = 'SUBDIRECCION' AND e.clave_subdireccion = p.clave_subdireccion)
            OR (p.alcance = 'SUCURSAL'     AND e.clave_sucursal     = p.clave_sucursal))
     ORDER BY e.nombre;
END;
GO

PRINT N'12_RADAR_home_tablero: columnas de acomodo y SP RADAR_SP_HOME_* listos.';
GO
