--=============================================================================
-- RADAR · Administrador de noticias (P7)
-- 07 - Procedimientos para dar de alta y mantener los catálogos de contenido:
--
--   Vistas -> Secciones -> Grupos de noticias -> Noticias (+ jerarquía padre / hija)
--   Plantillas HTML, Tipos de objeto y Objetos (acciones), Iconos y Colores.
--
-- No crea tablas: trabaja sobre las tablas del modelo EJEMPLO v16 (Requisitos_Final)
-- y sobre RADAR_TC_DISENO_BLOQUE / RADAR_TC_PAGINA del editor (01).
--
-- Reglas de validación (las mismas que muestra la pestaña "Reglas" de la pantalla).
-- Los errores de negocio se lanzan con THROW 501xx y llegan al usuario tal cual:
--   50100  Campo obligatorio / longitud / formato (lo valida también el C#).
--   50101  La fecha fin es anterior a la fecha inicio.
--   50102  Ya existe otro elemento activo con ese nombre (en el mismo padre).
--   50103  El padre o el catálogo referido no existe o está inactivo.
--   50104  Color con formato inválido (#rgb o #rrggbb).
--   50105  Clase de tipo de objeto no reconocida.
--   50106  Falta un dato que exige la clase de la acción (p. ej. la liga de un Link).
--   50107  El elemento no existe.
--   50108  No se puede mover a otro padre: está colocado en páginas del editor.
--   50110  No se puede desactivar: tiene hijos activos.
--   50111  No se puede desactivar: está colocado en páginas del editor.
--   50112  No se puede desactivar: lo usan noticias activas.
--   50113  No se puede desactivar la noticia: tiene noticias hijas activas.
--   50114  No se puede activar: su padre está inactivo.
--   50115  Falta el destinatario de la noticia (registro, puesto y centro de costos).
--   50116  La noticia padre debe estar en el mismo grupo.
--   50117  La noticia padre debe ser de la misma persona (registro, puesto, cencos).
--   50118  La relación padre / hija formaría un ciclo.
--   50140  Requisito1: la vista, sección o grupo destino no existe o está inactivo.
--   50141  Requisito1: falta la encuesta (la acción es ENCUESTA DINAMICA).
--   50142  Requisito1: la encuesta no existe, está inactiva o fuera de vigencia.
--   50119  No se puede cambiar de grupo una noticia con hijas.
--
-- Se puede ejecutar varias veces (CREATE OR ALTER).
--=============================================================================

-- USE [INT_COMER]
-- GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

--=============================================================================
-- Funciones de apoyo
--=============================================================================
CREATE OR ALTER FUNCTION [PORTAL].[RADAR_FN_ADM_COLOR_OK] (@c NVARCHAR(20))
RETURNS BIT
AS
BEGIN
    IF @c IS NULL OR @c = N'' RETURN 1;
    IF @c LIKE N'#[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]' AND LEN(@c) = 4 RETURN 1;
    IF @c LIKE N'#[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]' AND LEN(@c) = 7 RETURN 1;
    RETURN 0;
END;
GO

/* Cuántos bloques activos de páginas activas apuntan a una vista / sección / grupo. */
CREATE OR ALTER FUNCTION [PORTAL].[RADAR_FN_ADM_USOS] (@nivel VARCHAR(10), @id BIGINT)
RETURNS INT
AS
BEGIN
    RETURN (
        SELECT COUNT(*)
          FROM PORTAL.RADAR_TC_DISENO_BLOQUE b WITH (NOLOCK)
          JOIN PORTAL.RADAR_TC_PAGINA p WITH (NOLOCK) ON p.id_pagina = b.id_pagina AND p.activo = 1
         WHERE b.activo = 1
           AND ((@nivel = 'vista'   AND b.id_vista = @id)
             OR (@nivel = 'seccion' AND b.id_seccion = @id)
             OR (@nivel = 'grupo'   AND b.id_gpo_noticia = @id)));
END;
GO

--=============================================================================
-- Árbol Vista -> Sección -> Grupo (activos e inactivos)
--   RS1 vistas · RS2 secciones · RS3 grupos
--=============================================================================
-- Páginas (activas, borrador del editor) en las que se ve el elemento: ids separados por coma.
-- Un grupo también se ve en las páginas donde está colocada su sección (la sección pinta sus grupos).
CREATE OR ALTER FUNCTION [PORTAL].[RADAR_FN_ADM_PAGINAS] (@nivel VARCHAR(10), @id BIGINT)
RETURNS VARCHAR(1000)
AS
BEGIN
    RETURN (
        SELECT STRING_AGG(CONVERT(VARCHAR(20), x.id_pagina), ',')
          FROM (SELECT DISTINCT b.id_pagina
                  FROM PORTAL.RADAR_TC_DISENO_BLOQUE b WITH (NOLOCK)
                  JOIN PORTAL.RADAR_TC_PAGINA p WITH (NOLOCK) ON p.id_pagina = b.id_pagina AND p.activo = 1
                 WHERE b.activo = 1
                   AND ((@nivel = 'vista'   AND b.id_vista = @id)
                     OR (@nivel = 'seccion' AND b.id_seccion = @id)
                     OR (@nivel = 'grupo'   AND (b.id_gpo_noticia = @id
                          OR b.id_seccion = (SELECT g.id_seccion FROM PORTAL.RADAR_TC_GRUPO_NOTICIA g WHERE g.id_gpo_noticia = @id))))) x);
END;
GO

CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_ADM_ARBOL]
AS
BEGIN
    SET NOCOUNT ON;

    SELECT v.id_vista, v.nombre_vista, v.desc_vista, v.comentario_vista, v.es_principal, v.posicion,
           v.fec_ini, v.fec_fin, v.activo, v.fec_act, v.usr_act,
           (SELECT COUNT(*) FROM PORTAL.RADAR_TC_SECCION s WITH (NOLOCK) WHERE s.id_vista = v.id_vista AND s.activo = 1) AS hijos_activos,
           PORTAL.RADAR_FN_ADM_USOS('vista', v.id_vista) AS usos,
           PORTAL.RADAR_FN_ADM_PAGINAS('vista', v.id_vista) AS paginas
      FROM PORTAL.RADAR_TC_VISTA v WITH (NOLOCK)
     ORDER BY v.activo DESC, v.posicion, v.nombre_vista;

    SELECT s.id_seccion, s.id_vista, s.nombre_seccion, s.desc_seccion, s.comentario, s.color_border, s.color_background,
           s.es_principal, s.posicion, s.fec_ini, s.fec_fin, s.activo, s.fec_act, s.usr_act,
           (SELECT COUNT(*) FROM PORTAL.RADAR_TC_GRUPO_NOTICIA g WITH (NOLOCK) WHERE g.id_seccion = s.id_seccion AND g.activo = 1) AS hijos_activos,
           PORTAL.RADAR_FN_ADM_USOS('seccion', s.id_seccion) AS usos,
           PORTAL.RADAR_FN_ADM_PAGINAS('seccion', s.id_seccion) AS paginas
      FROM PORTAL.RADAR_TC_SECCION s WITH (NOLOCK)
     ORDER BY s.activo DESC, s.posicion, s.nombre_seccion;

    SELECT g.id_gpo_noticia, g.id_seccion, g.nombre_gpo_noticia, g.desc_gpo_noticia, g.es_principal, g.posicion,
           g.fec_ini, g.fec_fin, g.activo, g.fec_act, g.usr_act,
           (SELECT COUNT(*) FROM PORTAL.RADAR_TC_NOTICIA n WITH (NOLOCK) WHERE n.id_grupo_noticia = g.id_gpo_noticia AND n.activo = 1) AS hijos_activos,
           PORTAL.RADAR_FN_ADM_USOS('grupo', g.id_gpo_noticia) AS usos,
           PORTAL.RADAR_FN_ADM_PAGINAS('grupo', g.id_gpo_noticia) AS paginas
      FROM PORTAL.RADAR_TC_GRUPO_NOTICIA g WITH (NOLOCK)
     ORDER BY g.activo DESC, g.posicion, g.nombre_gpo_noticia;

    -- Páginas activas del editor (para filtrar el árbol por uso)
    SELECT p.id_pagina, p.nombre_pagina, CAST(CASE WHEN p.id_version_publicada IS NULL THEN 0 ELSE 1 END AS BIT) AS publicada
      FROM PORTAL.RADAR_TC_PAGINA p WITH (NOLOCK)
     WHERE p.activo = 1
     ORDER BY p.nombre_pagina;
END;
GO

--=============================================================================
-- Requisito1 · punto 2: encuestas
--   ¿La acción es de tipo ENCUESTA DINAMICA? (por nombre del tipo de objeto;
--   acepta "ENCUESTA DINAMICA", "ENCUESTA_DINAMICA" y con acento).
--=============================================================================
CREATE OR ALTER FUNCTION [PORTAL].[RADAR_FN_ADM_ES_ENCUESTA] (@idObjeto BIGINT)
RETURNS BIT
AS
BEGIN
    RETURN (SELECT CAST(CASE WHEN COUNT(*) > 0 THEN 1 ELSE 0 END AS BIT)
              FROM PORTAL.RADAR_TC_OBJETO o
              JOIN PORTAL.RADAR_TC_TIPO_OBJETO t ON t.id_tipo_objeto = o.id_tipo_objeto
             WHERE o.id_objeto = @idObjeto
               AND REPLACE(REPLACE(UPPER(t.nombre_tipo_objeto), N'_', N' '), N'Á', N'A') = N'ENCUESTA DINAMICA');
END;
GO

--=============================================================================
-- Encuestas que se pueden elegir: vista PORTAL.RADAR_VW_ENCUESTA
--   Con el módulo Captura Dinámica (portal.capturadinamica_tp_encuesta) lee SUS encuestas:
--     vigente = encuesta activa con versión PUBLICADA (IdEstatus 2) dentro de sus fechas
--               (sin fecha de inicio o de cierre = sin límite).
--   Sin el módulo lee la tabla de ejemplo RADAR_TC_ENCUESTA (06).
--   Si el módulo se instala DESPUÉS, volver a ejecutar este script (07) para que la vista lo use.
--=============================================================================
DECLARE @vistaEncuesta NVARCHAR(MAX);
IF OBJECT_ID(N'portal.capturadinamica_tp_encuesta', N'U') IS NOT NULL
   AND OBJECT_ID(N'portal.capturadinamica_tp_encuestaversion', N'U') IS NOT NULL
BEGIN
    SET @vistaEncuesta = N'
CREATE OR ALTER VIEW [PORTAL].[RADAR_VW_ENCUESTA]
AS
-- Encuestas del módulo Captura Dinámica (creada por 07_RADAR_admin_noticias.sql)
SELECT e.IdEncuesta AS id_encuesta,
       CAST(e.Nombre AS NVARCHAR(250)) AS nombre_encuesta,
       CAST(e.Descripcion AS NVARCHAR(500)) AS desc_encuesta,
       CAST(CASE WHEN e.Activo = 1 AND v.IdVersion IS NOT NULL
                  AND (v.FechaInicio IS NULL OR v.FechaInicio <= CAST(GETDATE() AS DATE))
                  AND (v.FechaCierre IS NULL OR v.FechaCierre >= CAST(GETDATE() AS DATE))
                 THEN 1 ELSE 0 END AS BIT) AS vigente,
       CAST(''CAPTURA_DINAMICA'' AS VARCHAR(20)) AS origen
  FROM portal.capturadinamica_tp_encuesta e
  OUTER APPLY (SELECT TOP (1) x.IdVersion, x.FechaInicio, x.FechaCierre
                 FROM portal.capturadinamica_tp_encuestaversion x
                WHERE x.IdEncuesta = e.IdEncuesta AND x.IdEstatus = 2
                ORDER BY x.NumeroVersion DESC) v;';
    PRINT N'RADAR_VW_ENCUESTA lee las encuestas del módulo Captura Dinámica.';
END
ELSE
BEGIN
    SET @vistaEncuesta = N'
CREATE OR ALTER VIEW [PORTAL].[RADAR_VW_ENCUESTA]
AS
-- Tabla de ejemplo RADAR_TC_ENCUESTA (06): el módulo Captura Dinámica no está instalado
SELECT id_encuesta, nombre_encuesta, desc_encuesta,
       CAST(CASE WHEN activo = 1 AND fec_ini <= GETDATE() AND ISNULL(fec_fin, ''2999-12-31'') >= GETDATE()
                 THEN 1 ELSE 0 END AS BIT) AS vigente,
       CAST(''EJEMPLO'' AS VARCHAR(20)) AS origen
  FROM PORTAL.RADAR_TC_ENCUESTA;';
    PRINT N'AVISO: no está el módulo Captura Dinámica; RADAR_VW_ENCUESTA lee la tabla de ejemplo RADAR_TC_ENCUESTA.';
END;
EXEC (@vistaEncuesta);
GO

-- Encuestas para el selector del administrador de noticias (de RADAR_VW_ENCUESTA).
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_ADM_ENCUESTAS]
AS
BEGIN
    SET NOCOUNT ON;
    SELECT id_encuesta AS id, nombre_encuesta AS nombre, desc_encuesta AS descripcion, vigente AS activo
      FROM PORTAL.RADAR_VW_ENCUESTA
     ORDER BY vigente DESC, nombre_encuesta;
END;
GO

--=============================================================================
-- Catálogos para armar noticias
--   RS1 plantillas · RS2 tipos de objeto · RS3 objetos · RS4 iconos · RS5 colores
--   RS6 orígenes · RS7 consultas
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_ADM_CATALOGOS]
AS
BEGIN
    SET NOCOUNT ON;

    SELECT p.id_plantilla, p.nombre_plantilla, p.desc_plantilla, p.detalle_plantilla, p.es_principal, p.posicion,
           p.fec_ini, p.fec_fin, p.activo, p.fec_act, p.usr_act,
           (SELECT COUNT(*) FROM PORTAL.RADAR_TC_NOTICIA n WITH (NOLOCK) WHERE n.id_plantilla = p.id_plantilla AND n.activo = 1) AS usos
      FROM PORTAL.RADAR_TC_PLANTILLA p WITH (NOLOCK)
     ORDER BY p.activo DESC, p.posicion, p.nombre_plantilla;

    SELECT t.id_tipo_objeto, t.nombre_tipo_objeto, t.desc_tipo_objeto, t.clase_tipo_objeto, t.popup_tipo_objeto,
           t.fec_ini, t.fec_fin, t.activo, t.fec_act, t.usr_act,
           (SELECT COUNT(*) FROM PORTAL.RADAR_TC_OBJETO o WITH (NOLOCK) WHERE o.id_tipo_objeto = t.id_tipo_objeto AND o.activo = 1) AS usos
      FROM PORTAL.RADAR_TC_TIPO_OBJETO t WITH (NOLOCK)
     ORDER BY t.activo DESC, t.nombre_tipo_objeto;

    SELECT o.id_objeto, o.id_tipo_objeto, o.nombre_objeto, o.desc_objeto, o.comentario_objeto, o.icono_objeto,
           o.color_icono_objeto, o.clase_objeto, o.data_target_objeto, o.target_objeto, o.vinculo_objeto,
           o.imagenobjeto, o.texto_objeto, o.parametro1, o.parametro2, o.parametro3,
           o.fec_ini, o.fec_fin, o.activo, o.fec_act, o.usr_act,
           (SELECT COUNT(*) FROM PORTAL.RADAR_TC_NOTICIA n WITH (NOLOCK) WHERE n.id_objeto = o.id_objeto AND n.activo = 1) AS usos
      FROM PORTAL.RADAR_TC_OBJETO o WITH (NOLOCK)
     ORDER BY o.activo DESC, o.id_tipo_objeto, o.nombre_objeto, o.id_objeto;

    SELECT id_icono, clave_ico, nombre_ico, desc_ico, ver_fmw, activo
      FROM PORTAL.RADAR_TC_ICONO WITH (NOLOCK)
     ORDER BY activo DESC, nombre_ico;

    SELECT id_color, clave_clr, nombre_clr, desc_clr, ver_fmw, activo
      FROM PORTAL.RADAR_TC_COLOR WITH (NOLOCK)
     ORDER BY activo DESC, nombre_clr;

    SELECT id_origen AS id, nombre_origen AS nombre, CAST(1 AS BIT) AS activo
      FROM PORTAL.RADAR_TC_ORIGEN WITH (NOLOCK)
     ORDER BY id_origen;

    SELECT id_consulta AS id, nombre_consulta AS nombre, activo
      FROM PORTAL.RADAR_TC_CONSULTA WITH (NOLOCK)
     ORDER BY activo DESC, id_consulta;

    -- Requisito1 · punto 2: encuestas para el selector de ENCUESTA DINAMICA
    EXEC PORTAL.RADAR_SP_ADM_ENCUESTAS;
END;
GO

--=============================================================================
-- Vista: alta (@id NULL) o cambio
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_ADM_GUARDAR_VISTA]
    @id          BIGINT = NULL,
    @nombre      NVARCHAR(250),
    @descripcion NVARCHAR(500),
    @comentario  NVARCHAR(500) = NULL,
    @esPrincipal BIT = 0,
    @posicion    INT = 0,
    @fecIni      DATETIME2 = NULL,
    @fecFin      DATETIME2 = NULL,
    @usuario     VARCHAR(50),
    @soloValidar BIT = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET @nombre = LTRIM(RTRIM(@nombre));
    SET @descripcion = LTRIM(RTRIM(ISNULL(@descripcion, N'')));
    SET @fecIni = ISNULL(@fecIni, CAST(GETDATE() AS DATE));
    SET @fecFin = ISNULL(@fecFin, '2999-12-31');

    IF ISNULL(@nombre, N'') = N'' THROW 50100, N'Escribe el nombre de la vista.', 1;
    IF @descripcion = N'' THROW 50100, N'Escribe la descripción de la vista.', 1;
    IF @fecFin < @fecIni THROW 50101, N'La fecha fin no puede ser anterior a la fecha inicio.', 1;
    IF @id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_VISTA WHERE id_vista = @id)
        THROW 50107, N'La vista ya no existe.', 1;
    IF EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_VISTA
                WHERE activo = 1 AND nombre_vista = @nombre AND (@id IS NULL OR id_vista <> @id))
        THROW 50102, N'Ya existe otra vista activa con ese nombre.', 1;

    IF @soloValidar = 1 BEGIN SELECT ISNULL(@id, 0) AS id; RETURN; END;   -- 08: solo revisar las reglas, sin escribir

    IF @id IS NULL
    BEGIN
        INSERT INTO PORTAL.RADAR_TC_VISTA (nombre_vista, desc_vista, comentario_vista, es_principal, posicion,
               fec_ini, fec_fin, activo, fec_act, usr_act, fec_crea, usr_crea)
        VALUES (@nombre, @descripcion, @comentario, ISNULL(@esPrincipal, 0), ISNULL(@posicion, 0),
               @fecIni, @fecFin, 1, GETDATE(), @usuario, GETDATE(), @usuario);
        SET @id = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE PORTAL.RADAR_TC_VISTA
           SET nombre_vista = @nombre, desc_vista = @descripcion, comentario_vista = @comentario,
               es_principal = ISNULL(@esPrincipal, 0), posicion = ISNULL(@posicion, 0),
               fec_ini = @fecIni, fec_fin = @fecFin, fec_act = GETDATE(), usr_act = @usuario
         WHERE id_vista = @id;

    SELECT @id AS id;
END;
GO

--=============================================================================
-- Sección: pertenece a una vista (id_vista)
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_ADM_GUARDAR_SECCION]
    @id              BIGINT = NULL,
    @idVista         BIGINT,
    @nombre          NVARCHAR(150),
    @descripcion     NVARCHAR(150) = NULL,
    @comentario      NVARCHAR(1024) = NULL,
    @colorBorder     NVARCHAR(20) = NULL,
    @colorBackground VARCHAR(20) = NULL,
    @esPrincipal     BIT = 0,
    @posicion        INT = 0,
    @fecIni          DATETIME2 = NULL,
    @fecFin          DATETIME2 = NULL,
    @usuario         VARCHAR(50),
    @soloValidar BIT = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET @nombre = LTRIM(RTRIM(@nombre));
    SET @fecIni = ISNULL(@fecIni, CAST(GETDATE() AS DATE));
    SET @fecFin = ISNULL(@fecFin, '2999-12-31');
    IF @colorBorder = N'' SET @colorBorder = NULL;
    IF @colorBackground = '' SET @colorBackground = NULL;

    IF ISNULL(@nombre, N'') = N'' THROW 50100, N'Escribe el nombre de la sección.', 1;
    IF @fecFin < @fecIni THROW 50101, N'La fecha fin no puede ser anterior a la fecha inicio.', 1;
    IF PORTAL.RADAR_FN_ADM_COLOR_OK(@colorBorder) = 0 OR PORTAL.RADAR_FN_ADM_COLOR_OK(@colorBackground) = 0
        THROW 50104, N'Los colores deben tener el formato #rgb o #rrggbb.', 1;
    IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_VISTA WHERE id_vista = @idVista AND activo = 1)
        THROW 50103, N'Elige una vista activa: la sección tiene que pertenecer a una vista.', 1;

    DECLARE @vistaAnterior BIGINT;
    IF @id IS NOT NULL
    BEGIN
        SELECT @vistaAnterior = id_vista FROM PORTAL.RADAR_TC_SECCION WHERE id_seccion = @id;
        IF @vistaAnterior IS NULL THROW 50107, N'La sección ya no existe.', 1;
        IF @vistaAnterior <> @idVista AND PORTAL.RADAR_FN_ADM_USOS('seccion', @id) > 0
            THROW 50108, N'No se puede cambiar de vista: la sección está colocada en páginas del editor. Quítala de esas páginas primero.', 1;
    END;

    IF EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_SECCION
                WHERE activo = 1 AND id_vista = @idVista AND nombre_seccion = @nombre AND (@id IS NULL OR id_seccion <> @id))
        THROW 50102, N'Esa vista ya tiene otra sección activa con ese nombre.', 1;

    IF @soloValidar = 1 BEGIN SELECT ISNULL(@id, 0) AS id; RETURN; END;   -- 08: solo revisar las reglas, sin escribir

    IF @id IS NULL
    BEGIN
        INSERT INTO PORTAL.RADAR_TC_SECCION (id_vista, nombre_seccion, desc_seccion, comentario, color_border, color_background,
               es_principal, posicion, fec_ini, fec_fin, activo, fec_act, usr_act, fec_crea, usr_crea)
        VALUES (@idVista, @nombre, @descripcion, @comentario, @colorBorder, @colorBackground,
               ISNULL(@esPrincipal, 0), ISNULL(@posicion, 0), @fecIni, @fecFin, 1, GETDATE(), @usuario, GETDATE(), @usuario);
        SET @id = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE PORTAL.RADAR_TC_SECCION
           SET id_vista = @idVista, nombre_seccion = @nombre, desc_seccion = @descripcion, comentario = @comentario,
               color_border = @colorBorder, color_background = @colorBackground,
               es_principal = ISNULL(@esPrincipal, 0), posicion = ISNULL(@posicion, 0),
               fec_ini = @fecIni, fec_fin = @fecFin, fec_act = GETDATE(), usr_act = @usuario
         WHERE id_seccion = @id;

    SELECT @id AS id;
END;
GO

--=============================================================================
-- Grupo de noticias: pertenece a una sección (id_seccion)
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_ADM_GUARDAR_GRUPO]
    @id          BIGINT = NULL,
    @idSeccion   BIGINT,
    @nombre      NVARCHAR(250),
    @descripcion NVARCHAR(150) = NULL,
    @esPrincipal BIT = 0,
    @posicion    INT = 0,
    @fecIni      DATETIME2 = NULL,
    @fecFin      DATETIME2 = NULL,
    @usuario     VARCHAR(50),
    @soloValidar BIT = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET @nombre = LTRIM(RTRIM(@nombre));
    SET @fecIni = ISNULL(@fecIni, CAST(GETDATE() AS DATE));
    SET @fecFin = ISNULL(@fecFin, '2999-12-31');

    IF ISNULL(@nombre, N'') = N'' THROW 50100, N'Escribe el nombre del grupo.', 1;
    IF @fecFin < @fecIni THROW 50101, N'La fecha fin no puede ser anterior a la fecha inicio.', 1;
    IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_SECCION WHERE id_seccion = @idSeccion AND activo = 1)
        THROW 50103, N'Elige una sección activa: el grupo tiene que pertenecer a una sección.', 1;

    DECLARE @seccionAnterior BIGINT;
    IF @id IS NOT NULL
    BEGIN
        SELECT @seccionAnterior = id_seccion FROM PORTAL.RADAR_TC_GRUPO_NOTICIA WHERE id_gpo_noticia = @id;
        IF @seccionAnterior IS NULL THROW 50107, N'El grupo ya no existe.', 1;
        IF @seccionAnterior <> @idSeccion AND PORTAL.RADAR_FN_ADM_USOS('grupo', @id) > 0
            THROW 50108, N'No se puede cambiar de sección: el grupo está colocado en páginas del editor. Quítalo de esas páginas primero.', 1;
    END;

    IF EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_GRUPO_NOTICIA
                WHERE activo = 1 AND id_seccion = @idSeccion AND nombre_gpo_noticia = @nombre AND (@id IS NULL OR id_gpo_noticia <> @id))
        THROW 50102, N'Esa sección ya tiene otro grupo activo con ese nombre.', 1;

    IF @soloValidar = 1 BEGIN SELECT ISNULL(@id, 0) AS id; RETURN; END;   -- 08: solo revisar las reglas, sin escribir

    IF @id IS NULL
    BEGIN
        INSERT INTO PORTAL.RADAR_TC_GRUPO_NOTICIA (id_seccion, nombre_gpo_noticia, desc_gpo_noticia, es_principal, posicion,
               fec_ini, fec_fin, activo, fec_act, usr_act, fec_crea, usr_crea)
        VALUES (@idSeccion, @nombre, @descripcion, ISNULL(@esPrincipal, 0), ISNULL(@posicion, 0),
               @fecIni, @fecFin, 1, GETDATE(), @usuario, GETDATE(), @usuario);
        SET @id = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE PORTAL.RADAR_TC_GRUPO_NOTICIA
           SET id_seccion = @idSeccion, nombre_gpo_noticia = @nombre, desc_gpo_noticia = @descripcion,
               es_principal = ISNULL(@esPrincipal, 0), posicion = ISNULL(@posicion, 0),
               fec_ini = @fecIni, fec_fin = @fecFin, fec_act = GETDATE(), usr_act = @usuario
         WHERE id_gpo_noticia = @id;

    -- La jerarquía guarda el grupo de cada noticia: se mantiene igual.
    SELECT @id AS id;
END;
GO

--=============================================================================
-- Plantilla HTML
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_ADM_GUARDAR_PLANTILLA]
    @id          BIGINT = NULL,
    @nombre      NVARCHAR(150),
    @descripcion NVARCHAR(255) = NULL,
    @detalle     NVARCHAR(MAX),
    @esPrincipal BIT = 0,
    @posicion    INT = 0,
    @fecIni      DATETIME2 = NULL,
    @fecFin      DATETIME2 = NULL,
    @usuario     VARCHAR(50),
    @soloValidar BIT = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET @nombre = LTRIM(RTRIM(@nombre));
    SET @fecIni = ISNULL(@fecIni, CAST(GETDATE() AS DATE));
    SET @fecFin = ISNULL(@fecFin, '2999-12-31');

    IF ISNULL(@nombre, N'') = N'' THROW 50100, N'Escribe el nombre de la plantilla.', 1;
    IF LEN(LTRIM(RTRIM(ISNULL(@detalle, N'')))) = 0 THROW 50100, N'Escribe el HTML de la plantilla.', 1;
    IF @fecFin < @fecIni THROW 50101, N'La fecha fin no puede ser anterior a la fecha inicio.', 1;
    IF @id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_PLANTILLA WHERE id_plantilla = @id)
        THROW 50107, N'La plantilla ya no existe.', 1;
    IF EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_PLANTILLA
                WHERE activo = 1 AND nombre_plantilla = @nombre AND (@id IS NULL OR id_plantilla <> @id))
        THROW 50102, N'Ya existe otra plantilla activa con ese nombre.', 1;

    IF @soloValidar = 1 BEGIN SELECT ISNULL(@id, 0) AS id; RETURN; END;   -- 08: solo revisar las reglas, sin escribir

    IF @id IS NULL
    BEGIN
        INSERT INTO PORTAL.RADAR_TC_PLANTILLA (nombre_plantilla, desc_plantilla, detalle_plantilla, es_principal, posicion,
               fec_ini, fec_fin, activo, fec_act, usr_act, fec_crea, usr_crea)
        VALUES (@nombre, @descripcion, @detalle, ISNULL(@esPrincipal, 0), ISNULL(@posicion, 0),
               @fecIni, @fecFin, 1, GETDATE(), @usuario, GETDATE(), @usuario);
        SET @id = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE PORTAL.RADAR_TC_PLANTILLA
           SET nombre_plantilla = @nombre, desc_plantilla = @descripcion, detalle_plantilla = @detalle,
               es_principal = ISNULL(@esPrincipal, 0), posicion = ISNULL(@posicion, 0),
               fec_ini = @fecIni, fec_fin = @fecFin, fec_act = GETDATE(), usr_act = @usuario
         WHERE id_plantilla = @id;

    SELECT @id AS id;
END;
GO

--=============================================================================
-- Tipo de objeto (tipo de acción)
--   clase_tipo_objeto: Modal | Modal_Popup | Vista | Link | Vacio
--   (son los valores que entienden fn_obtieneOnclic / fn_obtieneModal y ValidarLink)
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_ADM_GUARDAR_TIPO_OBJETO]
    @id          BIGINT = NULL,
    @nombre      NVARCHAR(250),
    @descripcion NVARCHAR(250),
    @clase       NVARCHAR(150),
    @popup       NVARCHAR(100) = NULL,
    @fecIni      DATETIME2 = NULL,
    @fecFin      DATETIME2 = NULL,
    @usuario     VARCHAR(50),
    @soloValidar BIT = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET @nombre = LTRIM(RTRIM(@nombre));
    SET @descripcion = LTRIM(RTRIM(ISNULL(@descripcion, N'')));
    SET @fecIni = ISNULL(@fecIni, CAST(GETDATE() AS DATE));
    SET @fecFin = ISNULL(@fecFin, '2999-12-31');
    IF @popup = N'' SET @popup = NULL;

    IF ISNULL(@nombre, N'') = N'' THROW 50100, N'Escribe el nombre del tipo de acción.', 1;
    IF @descripcion = N'' THROW 50100, N'Escribe la descripción del tipo de acción.', 1;
    IF @fecFin < @fecIni THROW 50101, N'La fecha fin no puede ser anterior a la fecha inicio.', 1;
    IF @clase NOT IN (N'Modal', N'Modal_Popup', N'Vista', N'Link', N'Vacio')
        THROW 50105, N'La clase debe ser Modal, Modal_Popup, Vista, Link o Vacio.', 1;
    IF @popup IS NOT NULL AND @popup NOT LIKE N'#%'
        THROW 50100, N'El modal destino es el id del modal con # (por ejemplo #promptsModalHTML).', 1;
    IF @id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_TIPO_OBJETO WHERE id_tipo_objeto = @id)
        THROW 50107, N'El tipo de acción ya no existe.', 1;
    -- UQ_RADAR_TC_TIPO_OBJETO_nombre aplica también a los inactivos
    IF EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_TIPO_OBJETO WHERE nombre_tipo_objeto = @nombre AND (@id IS NULL OR id_tipo_objeto <> @id))
        THROW 50102, N'Ya existe un tipo de acción con ese nombre (aunque esté inactivo).', 1;

    IF @soloValidar = 1 BEGIN SELECT ISNULL(@id, 0) AS id; RETURN; END;   -- 08: solo revisar las reglas, sin escribir

    IF @id IS NULL
    BEGIN
        INSERT INTO PORTAL.RADAR_TC_TIPO_OBJETO (nombre_tipo_objeto, desc_tipo_objeto, clase_tipo_objeto, popup_tipo_objeto,
               activo, fec_ini, fec_fin, fec_act, usr_act, fec_crea, usr_crea)
        VALUES (@nombre, @descripcion, @clase, @popup, 1, @fecIni, @fecFin, GETDATE(), @usuario, GETDATE(), @usuario);
        SET @id = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE PORTAL.RADAR_TC_TIPO_OBJETO
           SET nombre_tipo_objeto = @nombre, desc_tipo_objeto = @descripcion, clase_tipo_objeto = @clase,
               popup_tipo_objeto = @popup, fec_ini = @fecIni, fec_fin = @fecFin, fec_act = GETDATE(), usr_act = @usuario
         WHERE id_tipo_objeto = @id;

    SELECT @id AS id;
END;
GO

--=============================================================================
-- Objeto (acción que se asigna a una noticia)
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_ADM_GUARDAR_OBJETO]
    @id           BIGINT = NULL,
    @idTipoObjeto BIGINT,
    @nombre       NVARCHAR(1024),
    @descripcion  NVARCHAR(1024) = NULL,
    @comentario   VARCHAR(150) = NULL,
    @icono        NVARCHAR(100) = NULL,
    @colorIcono   NVARCHAR(20) = NULL,
    @clase        NVARCHAR(150) = NULL,
    @dataTarget   NVARCHAR(150) = NULL,
    @target       NVARCHAR(150) = NULL,
    @vinculo      NVARCHAR(150) = NULL,
    @imagen       NVARCHAR(150) = NULL,
    @texto        NVARCHAR(MAX) = NULL,
    @parametro1   NVARCHAR(350) = NULL,
    @parametro2   NVARCHAR(350) = NULL,
    @parametro3   NVARCHAR(350) = NULL,
    @fecIni       DATETIME2 = NULL,
    @fecFin       DATETIME2 = NULL,
    @usuario      VARCHAR(50),
    @soloValidar BIT = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET @nombre = LTRIM(RTRIM(@nombre));
    SET @fecIni = ISNULL(@fecIni, CAST(GETDATE() AS DATE));
    SET @fecFin = ISNULL(@fecFin, '2999-12-31');

    DECLARE @claseTipo NVARCHAR(150) = (SELECT clase_tipo_objeto FROM PORTAL.RADAR_TC_TIPO_OBJETO
                                        WHERE id_tipo_objeto = @idTipoObjeto AND activo = 1);

    IF ISNULL(@nombre, N'') = N'' THROW 50100, N'Escribe el nombre de la acción.', 1;
    IF @fecFin < @fecIni THROW 50101, N'La fecha fin no puede ser anterior a la fecha inicio.', 1;
    IF @claseTipo IS NULL THROW 50103, N'Elige un tipo de acción activo.', 1;
    IF PORTAL.RADAR_FN_ADM_COLOR_OK(@colorIcono) = 0 THROW 50104, N'El color del icono debe tener el formato #rgb o #rrggbb.', 1;
    IF @claseTipo = N'Link' AND ISNULL(@vinculo, N'') IN (N'', N'href="#"')
        THROW 50106, N'Una acción de tipo Link necesita la liga (URL) que va a abrir.', 1;
    IF @claseTipo = N'Vista' AND ISNULL(@descripcion, N'') = N''
        THROW 50106, N'Una acción de tipo Vista necesita el contenedor destino (por ejemplo divModulo4) en la descripción.', 1;
    IF @id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_OBJETO WHERE id_objeto = @id)
        THROW 50107, N'La acción ya no existe.', 1;

    IF @soloValidar = 1 BEGIN SELECT ISNULL(@id, 0) AS id; RETURN; END;   -- 08: solo revisar las reglas, sin escribir

    IF @id IS NULL
    BEGIN
        INSERT INTO PORTAL.RADAR_TC_OBJETO (id_tipo_objeto, nombre_objeto, desc_objeto, comentario_objeto, icono_objeto,
               color_icono_objeto, clase_objeto, data_target_objeto, target_objeto, vinculo_objeto, imagenobjeto,
               texto_objeto, parametro1, parametro2, parametro3, activo, fec_ini, fec_fin, fec_act, usr_act, fec_crea, usr_crea)
        VALUES (@idTipoObjeto, @nombre, @descripcion, @comentario, NULLIF(@icono, N''), NULLIF(@colorIcono, N''),
               NULLIF(@clase, N''), NULLIF(@dataTarget, N''), NULLIF(@target, N''), NULLIF(@vinculo, N''), NULLIF(@imagen, N''),
               NULLIF(@texto, N''), NULLIF(@parametro1, N''), NULLIF(@parametro2, N''), NULLIF(@parametro3, N''),
               1, @fecIni, @fecFin, GETDATE(), @usuario, GETDATE(), @usuario);
        SET @id = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE PORTAL.RADAR_TC_OBJETO
           SET id_tipo_objeto = @idTipoObjeto, nombre_objeto = @nombre, desc_objeto = @descripcion,
               comentario_objeto = @comentario, icono_objeto = NULLIF(@icono, N''), color_icono_objeto = NULLIF(@colorIcono, N''),
               clase_objeto = NULLIF(@clase, N''), data_target_objeto = NULLIF(@dataTarget, N''), target_objeto = NULLIF(@target, N''),
               vinculo_objeto = NULLIF(@vinculo, N''), imagenobjeto = NULLIF(@imagen, N''), texto_objeto = NULLIF(@texto, N''),
               parametro1 = NULLIF(@parametro1, N''), parametro2 = NULLIF(@parametro2, N''), parametro3 = NULLIF(@parametro3, N''),
               fec_ini = @fecIni, fec_fin = @fecFin, fec_act = GETDATE(), usr_act = @usuario
         WHERE id_objeto = @id;

    SELECT @id AS id;
END;
GO

--=============================================================================
-- Icono (Bootstrap Icons) y Color
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_ADM_GUARDAR_ICONO]
    @id          INT = NULL,
    @clave       NVARCHAR(50),
    @nombre      VARCHAR(100),
    @descripcion VARCHAR(255) = NULL,
    @version     VARCHAR(20) = NULL,
    @usuario     VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    SET @clave = LTRIM(RTRIM(@clave));
    SET @nombre = LTRIM(RTRIM(@nombre));

    IF ISNULL(@clave, N'') = N'' OR @clave NOT LIKE N'bi bi-%'
        THROW 50100, N'La clave del icono es la clase de Bootstrap Icons, por ejemplo: bi bi-star.', 1;
    IF ISNULL(@nombre, '') = '' THROW 50100, N'Escribe el nombre del icono.', 1;
    IF @id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_ICONO WHERE id_icono = @id)
        THROW 50107, N'El icono ya no existe.', 1;
    IF EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_ICONO WHERE clave_ico = @clave AND (@id IS NULL OR id_icono <> @id))
        THROW 50102, N'Ese icono ya está en el catálogo.', 1;

    IF @id IS NULL
    BEGIN
        INSERT INTO PORTAL.RADAR_TC_ICONO (clave_ico, nombre_ico, desc_ico, ver_fmw, activo, fec_act, usr_act, fec_crea, usr_crea)
        VALUES (@clave, @nombre, NULLIF(@descripcion, ''), ISNULL(NULLIF(@version, ''), 'Bootstrap Icons'), 1, GETDATE(), @usuario, GETDATE(), @usuario);
        SET @id = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE PORTAL.RADAR_TC_ICONO
           SET clave_ico = @clave, nombre_ico = @nombre, desc_ico = NULLIF(@descripcion, ''),
               ver_fmw = ISNULL(NULLIF(@version, ''), ver_fmw), fec_act = GETDATE(), usr_act = @usuario
         WHERE id_icono = @id;

    SELECT CAST(@id AS BIGINT) AS id;
END;
GO

CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_ADM_GUARDAR_COLOR]
    @id          INT = NULL,
    @clave       NVARCHAR(20),
    @nombre      VARCHAR(50),
    @descripcion VARCHAR(255),
    @usuario     VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    SET @clave = LOWER(LTRIM(RTRIM(@clave)));
    SET @nombre = LTRIM(RTRIM(@nombre));
    SET @descripcion = LTRIM(RTRIM(ISNULL(@descripcion, '')));

    IF ISNULL(@clave, N'') = N'' OR PORTAL.RADAR_FN_ADM_COLOR_OK(@clave) = 0
        THROW 50104, N'El color debe tener el formato #rgb o #rrggbb.', 1;
    IF ISNULL(@nombre, '') = '' THROW 50100, N'Escribe el nombre del color.', 1;
    IF @descripcion = '' THROW 50100, N'Escribe para qué se usa el color.', 1;
    IF @id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_COLOR WHERE id_color = @id)
        THROW 50107, N'El color ya no existe.', 1;
    IF EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_COLOR WHERE clave_clr = @clave AND (@id IS NULL OR id_color <> @id))
        THROW 50102, N'Ese color ya está en el catálogo.', 1;

    IF @id IS NULL
    BEGIN
        INSERT INTO PORTAL.RADAR_TC_COLOR (clave_clr, nombre_clr, desc_clr, ver_fmw, activo, fec_act, usr_act, fec_crea, usr_crea)
        VALUES (@clave, @nombre, @descripcion, 'HEX', 1, GETDATE(), @usuario, GETDATE(), @usuario);
        SET @id = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE PORTAL.RADAR_TC_COLOR
           SET clave_clr = @clave, nombre_clr = @nombre, desc_clr = @descripcion, fec_act = GETDATE(), usr_act = @usuario
         WHERE id_color = @id;

    SELECT CAST(@id AS BIGINT) AS id;
END;
GO

--=============================================================================
-- Activar / desactivar (borrado lógico) cualquier elemento del administrador
--   @tipo: vista | seccion | grupo | plantilla | tipo_objeto | objeto | icono | color | noticia
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_ADM_ACTIVAR]
    @tipo    VARCHAR(20),
    @id      BIGINT,
    @activo  BIT,
    @usuario VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @n INT, @msg NVARCHAR(400);

    IF @activo = 0
    BEGIN
        -- Hijos activos
        SET @n = CASE @tipo
            WHEN 'vista'       THEN (SELECT COUNT(*) FROM PORTAL.RADAR_TC_SECCION WHERE id_vista = @id AND activo = 1)
            WHEN 'seccion'     THEN (SELECT COUNT(*) FROM PORTAL.RADAR_TC_GRUPO_NOTICIA WHERE id_seccion = @id AND activo = 1)
            WHEN 'grupo'       THEN (SELECT COUNT(*) FROM PORTAL.RADAR_TC_NOTICIA WHERE id_grupo_noticia = @id AND activo = 1)
            WHEN 'tipo_objeto' THEN (SELECT COUNT(*) FROM PORTAL.RADAR_TC_OBJETO WHERE id_tipo_objeto = @id AND activo = 1)
            ELSE 0 END;
        IF @n > 0
        BEGIN
            SET @msg = CONCAT(N'No se puede desactivar: tiene ', @n, CASE @tipo
                WHEN 'vista' THEN N' secciones activas' WHEN 'seccion' THEN N' grupos activos'
                WHEN 'grupo' THEN N' noticias activas' ELSE N' acciones activas' END,
                N'. Desactívalas o muévelas primero.');
            THROW 50110, @msg, 1;
        END;

        -- Colocado en páginas del editor
        IF @tipo IN ('vista', 'seccion', 'grupo')
        BEGIN
            SET @n = PORTAL.RADAR_FN_ADM_USOS(@tipo, @id);
            IF @n > 0
            BEGIN
                SET @msg = CONCAT(N'No se puede desactivar: está colocado en ', @n,
                    N' bloque(s) de páginas del editor. Quítalo de esas páginas primero (si no, no se podrían publicar).');
                THROW 50111, @msg, 1;
            END;
        END;

        -- Usado por noticias activas
        SET @n = CASE @tipo
            WHEN 'plantilla' THEN (SELECT COUNT(*) FROM PORTAL.RADAR_TC_NOTICIA WHERE id_plantilla = @id AND activo = 1)
            WHEN 'objeto'    THEN (SELECT COUNT(*) FROM PORTAL.RADAR_TC_NOTICIA WHERE id_objeto = @id AND activo = 1)
            ELSE 0 END;
        IF @n > 0
        BEGIN
            SET @msg = CONCAT(N'No se puede desactivar: la usan ', @n, N' noticias activas (dejarían de mostrarse). Cámbiales la ',
                CASE @tipo WHEN 'plantilla' THEN N'plantilla' ELSE N'acción' END, N' primero.');
            THROW 50112, @msg, 1;
        END;

        IF @tipo = 'noticia'
        BEGIN
            SET @n = (SELECT COUNT(*) FROM PORTAL.RADAR_TC_JERARQUIA_NOTICIA j
                        JOIN PORTAL.RADAR_TC_NOTICIA n ON n.id_noticia = j.id_noticia_hijo AND n.activo = 1
                       WHERE j.id_noticia_padre = @id AND j.activo = 1);
            IF @n > 0
            BEGIN
                SET @msg = CONCAT(N'No se puede desactivar: la noticia tiene ', @n, N' noticias hijas activas.');
                THROW 50113, @msg, 1;
            END;
        END;
    END
    ELSE
    BEGIN
        -- Para activar, el padre debe estar activo
        IF (@tipo = 'seccion' AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_SECCION s JOIN PORTAL.RADAR_TC_VISTA v ON v.id_vista = s.id_vista AND v.activo = 1 WHERE s.id_seccion = @id))
        OR (@tipo = 'grupo' AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_GRUPO_NOTICIA g JOIN PORTAL.RADAR_TC_SECCION s ON s.id_seccion = g.id_seccion AND s.activo = 1 WHERE g.id_gpo_noticia = @id))
        OR (@tipo = 'noticia' AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_NOTICIA n JOIN PORTAL.RADAR_TC_GRUPO_NOTICIA g ON g.id_gpo_noticia = n.id_grupo_noticia AND g.activo = 1 WHERE n.id_noticia = @id))
        OR (@tipo = 'objeto' AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_OBJETO o JOIN PORTAL.RADAR_TC_TIPO_OBJETO t ON t.id_tipo_objeto = o.id_tipo_objeto AND t.activo = 1 WHERE o.id_objeto = @id))
            THROW 50114, N'No se puede activar: el elemento al que pertenece está inactivo. Actívalo primero.', 1;

        -- Nombre repetido entre activos
        IF (@tipo = 'vista' AND EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_VISTA a JOIN PORTAL.RADAR_TC_VISTA b ON b.nombre_vista = a.nombre_vista AND b.id_vista <> a.id_vista AND b.activo = 1 WHERE a.id_vista = @id))
        OR (@tipo = 'seccion' AND EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_SECCION a JOIN PORTAL.RADAR_TC_SECCION b ON b.id_vista = a.id_vista AND b.nombre_seccion = a.nombre_seccion AND b.id_seccion <> a.id_seccion AND b.activo = 1 WHERE a.id_seccion = @id))
        OR (@tipo = 'grupo' AND EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_GRUPO_NOTICIA a JOIN PORTAL.RADAR_TC_GRUPO_NOTICIA b ON b.id_seccion = a.id_seccion AND b.nombre_gpo_noticia = a.nombre_gpo_noticia AND b.id_gpo_noticia <> a.id_gpo_noticia AND b.activo = 1 WHERE a.id_gpo_noticia = @id))
        OR (@tipo = 'plantilla' AND EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_PLANTILLA a JOIN PORTAL.RADAR_TC_PLANTILLA b ON b.nombre_plantilla = a.nombre_plantilla AND b.id_plantilla <> a.id_plantilla AND b.activo = 1 WHERE a.id_plantilla = @id))
            THROW 50102, N'No se puede activar: ya hay otro elemento activo con el mismo nombre.', 1;
    END;

    IF @tipo = 'vista'            UPDATE PORTAL.RADAR_TC_VISTA SET activo = @activo, fec_act = GETDATE(), usr_act = @usuario WHERE id_vista = @id;
    ELSE IF @tipo = 'seccion'     UPDATE PORTAL.RADAR_TC_SECCION SET activo = @activo, fec_act = GETDATE(), usr_act = @usuario WHERE id_seccion = @id;
    ELSE IF @tipo = 'grupo'       UPDATE PORTAL.RADAR_TC_GRUPO_NOTICIA SET activo = @activo, fec_act = GETDATE(), usr_act = @usuario WHERE id_gpo_noticia = @id;
    ELSE IF @tipo = 'plantilla'   UPDATE PORTAL.RADAR_TC_PLANTILLA SET activo = @activo, fec_act = GETDATE(), usr_act = @usuario WHERE id_plantilla = @id;
    ELSE IF @tipo = 'tipo_objeto' UPDATE PORTAL.RADAR_TC_TIPO_OBJETO SET activo = @activo, fec_act = GETDATE(), usr_act = @usuario WHERE id_tipo_objeto = @id;
    ELSE IF @tipo = 'objeto'      UPDATE PORTAL.RADAR_TC_OBJETO SET activo = @activo, fec_act = GETDATE(), usr_act = @usuario WHERE id_objeto = @id;
    ELSE IF @tipo = 'icono'       UPDATE PORTAL.RADAR_TC_ICONO SET activo = @activo, fec_act = GETDATE(), usr_act = @usuario WHERE id_icono = @id;
    ELSE IF @tipo = 'color'       UPDATE PORTAL.RADAR_TC_COLOR SET activo = @activo, fec_act = GETDATE(), usr_act = @usuario WHERE id_color = @id;
    ELSE IF @tipo = 'noticia'
    BEGIN
        UPDATE PORTAL.RADAR_TC_NOTICIA SET activo = @activo, fec_act = GETDATE(), usr_act = @usuario WHERE id_noticia = @id;
        UPDATE PORTAL.RADAR_TC_JERARQUIA_NOTICIA SET activo = @activo, fec_act = GETDATE(), usr_act = @usuario WHERE id_noticia_hijo = @id;
    END
    ELSE THROW 50100, N'Tipo de elemento no reconocido.', 1;

    IF @@ROWCOUNT = 0 THROW 50107, N'El elemento ya no existe.', 1;
END;
GO

--=============================================================================
-- Lista de noticias (con su ruta Vista > Sección > Grupo y su acción)
--   RS1: hasta @top filas · RS2: total que cumple el filtro
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_ADM_NOTICIAS]
    @idGrupo     BIGINT = NULL,
    @idSeccion   BIGINT = NULL,
    @registro    INT = NULL,
    @texto       NVARCHAR(100) = NULL,
    @soloActivas BIT = 1,
    @top         INT = 200
AS
BEGIN
    SET NOCOUNT ON;
    SET @texto = NULLIF(LTRIM(RTRIM(@texto)), N'');

    ;WITH f AS (
        SELECT n.*
          FROM PORTAL.RADAR_TC_NOTICIA n WITH (NOLOCK)
          JOIN PORTAL.RADAR_TC_GRUPO_NOTICIA g WITH (NOLOCK) ON g.id_gpo_noticia = n.id_grupo_noticia
         WHERE (@idGrupo IS NULL OR n.id_grupo_noticia = @idGrupo)
           AND (@idSeccion IS NULL OR g.id_seccion = @idSeccion)
           AND (@registro IS NULL OR n.registro = @registro)
           AND (@soloActivas = 0 OR n.activo = 1)
           AND (@texto IS NULL OR CONCAT(n.val1, N' ', n.val2, N' ', n.val3, N' ', n.val4, N' ', n.val5, N' ', n.id_noticia) LIKE N'%' + @texto + N'%')
    )
    SELECT TOP (@top)
           n.id_noticia, n.id_grupo_noticia, g.nombre_gpo_noticia, s.id_seccion, s.nombre_seccion, v.id_vista, v.nombre_vista,
           n.id_plantilla, p.nombre_plantilla, n.id_objeto, o.nombre_objeto, t.nombre_tipo_objeto, t.clase_tipo_objeto,
           n.icono, n.color_icono, n.val1, n.val2, n.val3, n.registro, n.cve_puesto, n.cencos, n.id_estructura,
           ISNULL(j.id_noticia_padre, 0) AS id_noticia_padre, ISNULL(j.nivel, 0) AS nivel,
           (SELECT COUNT(*) FROM PORTAL.RADAR_TC_JERARQUIA_NOTICIA h WITH (NOLOCK)
             WHERE h.id_noticia_padre = n.id_noticia AND h.activo = 1) AS hijas,
           CAST(CASE WHEN j.id_noticia_hijo IS NULL THEN 0 ELSE 1 END AS BIT) AS tiene_jerarquia,
           n.es_principal, n.posicion, n.fec_ini, n.fec_fin, n.activo, n.fec_act, n.usr_act,
           n.IdVistaDestino, vd.nombre_vista AS nombre_vista_destino,
           n.IdSeccionDestino, sd.nombre_seccion AS nombre_seccion_destino,
           n.IdGrupoNoticiaDestino, gd.nombre_gpo_noticia AS nombre_grupo_destino,
           n.IdEncuesta, en.nombre_encuesta
      FROM f n
      LEFT JOIN PORTAL.RADAR_TC_VISTA vd WITH (NOLOCK) ON vd.id_vista = n.IdVistaDestino
      LEFT JOIN PORTAL.RADAR_TC_SECCION sd WITH (NOLOCK) ON sd.id_seccion = n.IdSeccionDestino
      LEFT JOIN PORTAL.RADAR_TC_GRUPO_NOTICIA gd WITH (NOLOCK) ON gd.id_gpo_noticia = n.IdGrupoNoticiaDestino
      LEFT JOIN PORTAL.RADAR_VW_ENCUESTA en ON en.id_encuesta = n.IdEncuesta
      JOIN PORTAL.RADAR_TC_GRUPO_NOTICIA g WITH (NOLOCK) ON g.id_gpo_noticia = n.id_grupo_noticia
      LEFT JOIN PORTAL.RADAR_TC_SECCION s WITH (NOLOCK) ON s.id_seccion = g.id_seccion
      LEFT JOIN PORTAL.RADAR_TC_VISTA v WITH (NOLOCK) ON v.id_vista = s.id_vista
      LEFT JOIN PORTAL.RADAR_TC_PLANTILLA p WITH (NOLOCK) ON p.id_plantilla = n.id_plantilla
      LEFT JOIN PORTAL.RADAR_TC_OBJETO o WITH (NOLOCK) ON o.id_objeto = n.id_objeto
      LEFT JOIN PORTAL.RADAR_TC_TIPO_OBJETO t WITH (NOLOCK) ON t.id_tipo_objeto = o.id_tipo_objeto
      LEFT JOIN PORTAL.RADAR_TC_JERARQUIA_NOTICIA j WITH (NOLOCK) ON j.id_noticia_hijo = n.id_noticia
     ORDER BY n.activo DESC, n.registro, n.id_grupo_noticia, ISNULL(j.id_noticia_padre, 0), n.posicion, n.id_noticia;

    SELECT COUNT(*) AS total
      FROM PORTAL.RADAR_TC_NOTICIA n WITH (NOLOCK)
      JOIN PORTAL.RADAR_TC_GRUPO_NOTICIA g WITH (NOLOCK) ON g.id_gpo_noticia = n.id_grupo_noticia
     WHERE (@idGrupo IS NULL OR n.id_grupo_noticia = @idGrupo)
       AND (@idSeccion IS NULL OR g.id_seccion = @idSeccion)
       AND (@registro IS NULL OR n.registro = @registro)
       AND (@soloActivas = 0 OR n.activo = 1)
       AND (@texto IS NULL OR CONCAT(n.val1, N' ', n.val2, N' ', n.val3, N' ', n.val4, N' ', n.val5, N' ', n.id_noticia) LIKE N'%' + @texto + N'%');
END;
GO

--=============================================================================
-- Una noticia completa (+ su padre y sus hijas)
--   RS1 noticia · RS2 hijas (ids)
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_ADM_NOTICIA_GET]
    @id BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_NOTICIA WHERE id_noticia = @id)
        THROW 50107, N'La noticia ya no existe.', 1;

    SELECT n.id_noticia, n.id_usuario, n.id_grupo_noticia, n.id_plantilla, n.id_objeto, n.id_origen, n.id_consulta,
           n.icono, n.val1, n.val2, n.val3, n.val4, n.val5, n.icono_mini1, n.icono_mini2, n.icono_mini3,
           n.color_icono, n.color_val1, n.color_val2, n.color_val3, n.color_val4, n.color_val5,
           n.color_icono_mini1, n.color_icono_mini2, n.color_icono_mini3, n.color_border, n.color_background,
           n.accion_persona, n.es_principal, n.posicion, n.registro, n.cve_puesto, n.cencos, n.id_estructura,
           n.fecha_metrica, n.fec_ini, n.fec_fin, n.activo,
           ISNULL(j.id_noticia_padre, 0) AS id_noticia_padre,
           n.IdVistaDestino, n.IdSeccionDestino, n.IdGrupoNoticiaDestino, n.IdEncuesta
      FROM PORTAL.RADAR_TC_NOTICIA n WITH (NOLOCK)
      LEFT JOIN PORTAL.RADAR_TC_JERARQUIA_NOTICIA j WITH (NOLOCK) ON j.id_noticia_hijo = n.id_noticia
     WHERE n.id_noticia = @id;

    SELECT j.id_noticia_hijo AS id
      FROM PORTAL.RADAR_TC_JERARQUIA_NOTICIA j WITH (NOLOCK)
     WHERE j.id_noticia_padre = @id AND j.activo = 1;
END;
GO

--=============================================================================
-- Ancestros / descendientes de una noticia (para evitar ciclos)
--=============================================================================
CREATE OR ALTER FUNCTION [PORTAL].[RADAR_FN_ADM_DESCENDIENTES] (@id BIGINT)
RETURNS @r TABLE (id BIGINT PRIMARY KEY)
AS
BEGIN
    ;WITH d AS (
        SELECT id_noticia_hijo AS id, 1 AS n FROM PORTAL.RADAR_TC_JERARQUIA_NOTICIA WHERE id_noticia_padre = @id AND activo = 1 AND @id <> 0
        UNION ALL
        SELECT j.id_noticia_hijo, d.n + 1 FROM PORTAL.RADAR_TC_JERARQUIA_NOTICIA j JOIN d ON j.id_noticia_padre = d.id
         WHERE j.activo = 1 AND d.n < 50
    )
    INSERT INTO @r (id) SELECT DISTINCT id FROM d;
    RETURN;
END;
GO

CREATE OR ALTER FUNCTION [PORTAL].[RADAR_FN_ADM_ANCESTROS] (@id BIGINT)
RETURNS @r TABLE (id BIGINT PRIMARY KEY)
AS
BEGIN
    DECLARE @actual BIGINT = @id, @n INT = 0;
    WHILE @actual IS NOT NULL AND @actual <> 0 AND @n < 50
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM @r WHERE id = @actual) INSERT INTO @r (id) VALUES (@actual);
        SELECT @actual = id_noticia_padre FROM PORTAL.RADAR_TC_JERARQUIA_NOTICIA WHERE id_noticia_hijo = @actual;
        IF @@ROWCOUNT = 0 SET @actual = NULL;
        SET @n += 1;
    END;
    RETURN;
END;
GO

--=============================================================================
-- Noticia: alta o cambio, con su jerarquía.
--   @idPadre 0 / NULL = noticia principal (de primer nivel).
--   @hijas   ids separados por coma que pasan a ser hijas de esta noticia.
--            Las hijas que tenía y ya no vienen regresan a primer nivel.
--   id_noticia no es IDENTITY en el modelo: se toma MAX + 1 dentro de la transacción.
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_ADM_GUARDAR_NOTICIA]
    @id              BIGINT = NULL,
    @idGrupo         BIGINT,
    @idPlantilla     BIGINT,
    @idObjeto        BIGINT,
    @idOrigen        BIGINT,
    @idConsulta      BIGINT,
    @registro        INT,
    @cvePuesto       INT,
    @cencos          INT,
    @idEstructura    BIGINT = NULL,
    @icono           NVARCHAR(50) = NULL,
    @val1            NVARCHAR(250) = NULL,
    @val2            NVARCHAR(250) = NULL,
    @val3            NVARCHAR(250) = NULL,
    @val4            NVARCHAR(250) = NULL,
    @val5            NVARCHAR(250) = NULL,
    @iconoMini1      NVARCHAR(50) = NULL,
    @iconoMini2      NVARCHAR(50) = NULL,
    @iconoMini3      NVARCHAR(50) = NULL,
    @colorIcono      VARCHAR(20) = NULL,
    @colorVal1       VARCHAR(20) = NULL,
    @colorVal2       VARCHAR(20) = NULL,
    @colorVal3       VARCHAR(20) = NULL,
    @colorVal4       VARCHAR(20) = NULL,
    @colorVal5       VARCHAR(20) = NULL,
    @colorIconoMini1 VARCHAR(20) = NULL,
    @colorIconoMini2 VARCHAR(20) = NULL,
    @colorIconoMini3 VARCHAR(20) = NULL,
    @colorBorder     VARCHAR(20) = NULL,
    @colorBackground VARCHAR(20) = NULL,
    @accionPersona   VARCHAR(100) = NULL,
    @esPrincipal     BIT = 0,
    @posicion        INT = 0,
    @fechaMetrica    DATETIME2 = NULL,
    @fecIni          DATETIME2 = NULL,
    @fecFin          DATETIME2 = NULL,
    @idPadre         BIGINT = NULL,
    @hijas           NVARCHAR(MAX) = NULL,
    @usuario         VARCHAR(50),
    @activo          BIT = 1,          -- solo en el alta: 0 = nace inactiva y se activa al publicar (08)
    @idVistaDestino        INT = NULL, -- Requisito1: conexión con cualquier vista, sección o grupo
    @idSeccionDestino      INT = NULL,
    @idGrupoNoticiaDestino INT = NULL,
    @idEncuesta            INT = NULL, -- Requisito1: obligatoria si la acción es ENCUESTA DINAMICA
    @soloValidar BIT = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @idPadre = ISNULL(@idPadre, 0);
    SET @fecIni = ISNULL(@fecIni, CAST(GETDATE() AS DATE));
    SET @fecFin = ISNULL(@fecFin, '2999-12-31');
    SET @fechaMetrica = ISNULL(@fechaMetrica, GETDATE());

    -- ---------------- Catálogos ----------------
    IF @registro IS NULL OR @cvePuesto IS NULL OR @cencos IS NULL
        THROW 50115, N'Elige para quién es la noticia: registro, puesto y centro de costos.', 1;
    IF @fecFin < @fecIni THROW 50101, N'La fecha fin no puede ser anterior a la fecha inicio.', 1;
    IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_GRUPO_NOTICIA WHERE id_gpo_noticia = @idGrupo AND activo = 1)
        THROW 50103, N'Elige un grupo de noticias activo: la noticia tiene que pertenecer a un grupo.', 1;
    IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_PLANTILLA WHERE id_plantilla = @idPlantilla AND activo = 1)
        THROW 50103, N'Elige una plantilla activa.', 1;
    IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_OBJETO o JOIN PORTAL.RADAR_TC_TIPO_OBJETO t ON t.id_tipo_objeto = o.id_tipo_objeto
                    WHERE o.id_objeto = @idObjeto AND o.activo = 1 AND t.activo = 1)
        THROW 50103, N'Elige una acción activa (si no debe hacer nada, usa una acción de tipo Vacio).', 1;
    IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_ORIGEN WHERE id_origen = @idOrigen)
        THROW 50103, N'Elige un origen válido.', 1;
    IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_CONSULTA WHERE id_consulta = @idConsulta AND activo = 1)
        THROW 50103, N'Elige una consulta activa.', 1;
    IF PORTAL.RADAR_FN_ADM_COLOR_OK(@colorIcono) = 0 OR PORTAL.RADAR_FN_ADM_COLOR_OK(@colorVal1) = 0
       OR PORTAL.RADAR_FN_ADM_COLOR_OK(@colorVal2) = 0 OR PORTAL.RADAR_FN_ADM_COLOR_OK(@colorVal3) = 0
       OR PORTAL.RADAR_FN_ADM_COLOR_OK(@colorVal4) = 0 OR PORTAL.RADAR_FN_ADM_COLOR_OK(@colorVal5) = 0
       OR PORTAL.RADAR_FN_ADM_COLOR_OK(@colorIconoMini1) = 0 OR PORTAL.RADAR_FN_ADM_COLOR_OK(@colorIconoMini2) = 0
       OR PORTAL.RADAR_FN_ADM_COLOR_OK(@colorIconoMini3) = 0 OR PORTAL.RADAR_FN_ADM_COLOR_OK(@colorBorder) = 0
       OR PORTAL.RADAR_FN_ADM_COLOR_OK(@colorBackground) = 0
        THROW 50104, N'Los colores deben tener el formato #rgb o #rrggbb.', 1;

    DECLARE @grupoAnterior BIGINT;
    IF @id IS NOT NULL
    BEGIN
        SELECT @grupoAnterior = id_grupo_noticia FROM PORTAL.RADAR_TC_NOTICIA WHERE id_noticia = @id;
        IF @grupoAnterior IS NULL THROW 50107, N'La noticia ya no existe.', 1;
        -- Con @hijas = '' las hijas regresan a primer nivel y entonces sí se puede mover.
        IF @grupoAnterior <> @idGrupo AND EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_JERARQUIA_NOTICIA
                                                   WHERE id_noticia_padre = @id AND activo = 1)
           AND (@hijas IS NULL OR @hijas <> N'')
            THROW 50119, N'No se puede cambiar de grupo una noticia que tiene hijas. Quita las hijas o cámbialas de grupo primero.', 1;
    END;

    -- ---------------- Padre ----------------
    IF @idPadre <> 0
    BEGIN
        IF @id IS NOT NULL AND @idPadre = @id THROW 50118, N'Una noticia no puede ser hija de sí misma.', 1;
        IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_NOTICIA WHERE id_noticia = @idPadre AND activo = 1)
            THROW 50103, N'La noticia padre no existe o está inactiva.', 1;
        IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_NOTICIA WHERE id_noticia = @idPadre AND id_grupo_noticia = @idGrupo)
            THROW 50116, N'La noticia padre debe estar en el mismo grupo de noticias.', 1;
        IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_NOTICIA WHERE id_noticia = @idPadre
                        AND registro = @registro AND cve_puesto = @cvePuesto AND cencos = @cencos)
            THROW 50117, N'La noticia padre debe ser de la misma persona (registro, puesto y centro de costos).', 1;
        -- Ciclo: el padre no puede ser descendiente de esta noticia
        IF @id IS NOT NULL AND @idPadre IN (SELECT id FROM PORTAL.RADAR_FN_ADM_DESCENDIENTES(@id))
            THROW 50118, N'La relación formaría un ciclo: la noticia padre es hija (o nieta) de esta noticia.', 1;
    END;

    -- ---------------- Hijas ----------------
    DECLARE @h TABLE (id BIGINT PRIMARY KEY);
    INSERT INTO @h (id)
    SELECT DISTINCT TRY_CAST(value AS BIGINT) FROM STRING_SPLIT(ISNULL(@hijas, N''), N',')
     WHERE TRY_CAST(value AS BIGINT) IS NOT NULL AND TRY_CAST(value AS BIGINT) > 0;

    IF EXISTS (SELECT 1 FROM @h WHERE id = @id OR id = @idPadre)
        THROW 50118, N'Una noticia no puede ser hija de sí misma ni de su propia hija.', 1;
    IF EXISTS (SELECT 1 FROM @h h LEFT JOIN PORTAL.RADAR_TC_NOTICIA n ON n.id_noticia = h.id AND n.activo = 1 WHERE n.id_noticia IS NULL)
        THROW 50103, N'Alguna de las noticias hijas no existe o está inactiva.', 1;
    IF EXISTS (SELECT 1 FROM @h h JOIN PORTAL.RADAR_TC_NOTICIA n ON n.id_noticia = h.id WHERE n.id_grupo_noticia <> @idGrupo)
        THROW 50116, N'Las noticias hijas deben estar en el mismo grupo de noticias.', 1;
    IF EXISTS (SELECT 1 FROM @h h JOIN PORTAL.RADAR_TC_NOTICIA n ON n.id_noticia = h.id
                WHERE n.registro <> @registro OR n.cve_puesto <> @cvePuesto OR n.cencos <> @cencos)
        THROW 50117, N'Las noticias hijas deben ser de la misma persona (registro, puesto y centro de costos).', 1;
    IF @idPadre <> 0 AND EXISTS (SELECT 1 FROM @h h WHERE h.id IN (SELECT id FROM PORTAL.RADAR_FN_ADM_ANCESTROS(@idPadre)))
        THROW 50118, N'La relación formaría un ciclo: una de las hijas es ancestro de esta noticia.', 1;

    -- Requisito1 · punto 1: los destinos pueden ser de cualquier vista / sección / grupo, pero deben existir y estar activos
    IF @idVistaDestino IS NOT NULL AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_VISTA WHERE id_vista = @idVistaDestino AND activo = 1)
        THROW 50140, N'La vista destino no existe o está inactiva.', 1;
    IF @idSeccionDestino IS NOT NULL AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_SECCION WHERE id_seccion = @idSeccionDestino AND activo = 1)
        THROW 50140, N'La sección destino no existe o está inactiva.', 1;
    IF @idGrupoNoticiaDestino IS NOT NULL AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_GRUPO_NOTICIA WHERE id_gpo_noticia = @idGrupoNoticiaDestino AND activo = 1)
        THROW 50140, N'El grupo de noticias destino no existe o está inactivo.', 1;

    -- Requisito1 · punto 2: la encuesta solo aplica (y es obligatoria) con acciones de tipo ENCUESTA DINAMICA
    IF PORTAL.RADAR_FN_ADM_ES_ENCUESTA(@idObjeto) = 1
    BEGIN
        IF @idEncuesta IS NULL
            THROW 50141, N'Elige la encuesta: la acción es de tipo ENCUESTA DINAMICA.', 1;
        IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_VW_ENCUESTA WHERE id_encuesta = @idEncuesta AND vigente = 1)
            THROW 50142, N'La encuesta elegida no existe, no está publicada o está fuera de vigencia.', 1;
    END
    ELSE SET @idEncuesta = NULL;

    IF @soloValidar = 1 BEGIN SELECT ISNULL(@id, 0) AS id; RETURN; END;   -- 08: solo revisar las reglas, sin escribir

    BEGIN TRAN;

    IF @id IS NULL
    BEGIN
        SELECT @id = ISNULL(MAX(id_noticia), 0) + 1 FROM PORTAL.RADAR_TC_NOTICIA WITH (UPDLOCK, HOLDLOCK);
        INSERT INTO PORTAL.RADAR_TC_NOTICIA (id_noticia, id_usuario, id_grupo_noticia, id_plantilla, id_objeto, id_origen, id_consulta,
               icono, val1, val2, val3, val4, val5, icono_mini1, icono_mini2, icono_mini3,
               color_icono, color_val1, color_val2, color_val3, color_val4, color_val5,
               color_icono_mini1, color_icono_mini2, color_icono_mini3, color_border, color_background,
               accion_persona, es_principal, posicion, registro, cve_puesto, cencos, id_estructura,
               fecha_metrica, fec_ini, fec_fin, activo, fec_act, usr_act, fec_crea, usr_crea,
               IdVistaDestino, IdSeccionDestino, IdGrupoNoticiaDestino, IdEncuesta)
        VALUES (@id, @registro, @idGrupo, @idPlantilla, @idObjeto, @idOrigen, @idConsulta,
               NULLIF(@icono, N''), NULLIF(@val1, N''), NULLIF(@val2, N''), NULLIF(@val3, N''), NULLIF(@val4, N''), NULLIF(@val5, N''),
               NULLIF(@iconoMini1, N''), NULLIF(@iconoMini2, N''), NULLIF(@iconoMini3, N''),
               NULLIF(@colorIcono, ''), NULLIF(@colorVal1, ''), NULLIF(@colorVal2, ''), NULLIF(@colorVal3, ''), NULLIF(@colorVal4, ''), NULLIF(@colorVal5, ''),
               NULLIF(@colorIconoMini1, ''), NULLIF(@colorIconoMini2, ''), NULLIF(@colorIconoMini3, ''), NULLIF(@colorBorder, ''), NULLIF(@colorBackground, ''),
               NULLIF(@accionPersona, ''), ISNULL(@esPrincipal, 0), ISNULL(@posicion, 0), @registro, @cvePuesto, @cencos, @idEstructura,
               @fechaMetrica, @fecIni, @fecFin, ISNULL(@activo, 1), GETDATE(), @usuario, GETDATE(), @usuario,
               @idVistaDestino, @idSeccionDestino, @idGrupoNoticiaDestino, @idEncuesta);
    END
    ELSE
        UPDATE PORTAL.RADAR_TC_NOTICIA
           SET id_usuario = @registro, id_grupo_noticia = @idGrupo, id_plantilla = @idPlantilla, id_objeto = @idObjeto,
               id_origen = @idOrigen, id_consulta = @idConsulta,
               icono = NULLIF(@icono, N''), val1 = NULLIF(@val1, N''), val2 = NULLIF(@val2, N''), val3 = NULLIF(@val3, N''),
               val4 = NULLIF(@val4, N''), val5 = NULLIF(@val5, N''),
               icono_mini1 = NULLIF(@iconoMini1, N''), icono_mini2 = NULLIF(@iconoMini2, N''), icono_mini3 = NULLIF(@iconoMini3, N''),
               color_icono = NULLIF(@colorIcono, ''), color_val1 = NULLIF(@colorVal1, ''), color_val2 = NULLIF(@colorVal2, ''),
               color_val3 = NULLIF(@colorVal3, ''), color_val4 = NULLIF(@colorVal4, ''), color_val5 = NULLIF(@colorVal5, ''),
               color_icono_mini1 = NULLIF(@colorIconoMini1, ''), color_icono_mini2 = NULLIF(@colorIconoMini2, ''),
               color_icono_mini3 = NULLIF(@colorIconoMini3, ''), color_border = NULLIF(@colorBorder, ''),
               color_background = NULLIF(@colorBackground, ''), accion_persona = NULLIF(@accionPersona, ''),
               es_principal = ISNULL(@esPrincipal, 0), posicion = ISNULL(@posicion, 0),
               registro = @registro, cve_puesto = @cvePuesto, cencos = @cencos, id_estructura = @idEstructura,
               fecha_metrica = @fechaMetrica, fec_ini = @fecIni, fec_fin = @fecFin, fec_act = GETDATE(), usr_act = @usuario,
               IdVistaDestino = @idVistaDestino, IdSeccionDestino = @idSeccionDestino,
               IdGrupoNoticiaDestino = @idGrupoNoticiaDestino, IdEncuesta = @idEncuesta
         WHERE id_noticia = @id;

    -- Jerarquía de esta noticia (RADAR_SP_GET_NOTICIAS_SECCION la exige: INNER JOIN)
    DECLARE @nivel INT = 0;
    IF @idPadre <> 0
        SELECT @nivel = ISNULL((SELECT nivel FROM PORTAL.RADAR_TC_JERARQUIA_NOTICIA WHERE id_noticia_hijo = @idPadre), 0) + 1;

    IF EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_JERARQUIA_NOTICIA WHERE id_noticia_hijo = @id)
        UPDATE PORTAL.RADAR_TC_JERARQUIA_NOTICIA
           SET id_noticia_padre = @idPadre, id_grupo_noticia = @idGrupo, nivel = @nivel, activo = 1,
               fec_act = GETDATE(), usr_act = @usuario
         WHERE id_noticia_hijo = @id;
    ELSE
        INSERT INTO PORTAL.RADAR_TC_JERARQUIA_NOTICIA (id_noticia_padre, id_noticia_hijo, id_grupo_noticia, nivel, activo,
               fec_ini, fec_fin, fec_act, usr_act, fec_crea, usr_crea)
        VALUES (@idPadre, @id, @idGrupo, @nivel, ISNULL(@activo, 1), @fecIni, '2999-12-31', GETDATE(), @usuario, GETDATE(), @usuario);

    -- Hijas: las que ya no vienen regresan a primer nivel; las nuevas apuntan a esta noticia
    IF @hijas IS NOT NULL
    BEGIN
        UPDATE PORTAL.RADAR_TC_JERARQUIA_NOTICIA
           SET id_noticia_padre = 0, nivel = 0, fec_act = GETDATE(), usr_act = @usuario
         WHERE id_noticia_padre = @id AND id_noticia_hijo NOT IN (SELECT id FROM @h);

        UPDATE j
           SET id_noticia_padre = @id, id_grupo_noticia = @idGrupo, nivel = @nivel + 1, activo = 1,
               fec_act = GETDATE(), usr_act = @usuario
          FROM PORTAL.RADAR_TC_JERARQUIA_NOTICIA j
          JOIN @h h ON h.id = j.id_noticia_hijo;

        INSERT INTO PORTAL.RADAR_TC_JERARQUIA_NOTICIA (id_noticia_padre, id_noticia_hijo, id_grupo_noticia, nivel, activo,
               fec_ini, fec_fin, fec_act, usr_act, fec_crea, usr_crea)
        SELECT @id, h.id, @idGrupo, @nivel + 1, 1, GETDATE(), '2999-12-31', GETDATE(), @usuario, GETDATE(), @usuario
          FROM @h h
         WHERE NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_JERARQUIA_NOTICIA j WHERE j.id_noticia_hijo = h.id);
    END;

    -- Niveles de toda la descendencia (por si la noticia cambió de nivel)
    ;WITH arbol AS (
        SELECT j.id_noticia_hijo AS id, @nivel + 1 AS nivel
          FROM PORTAL.RADAR_TC_JERARQUIA_NOTICIA j WHERE j.id_noticia_padre = @id AND j.activo = 1
        UNION ALL
        SELECT j.id_noticia_hijo, a.nivel + 1
          FROM PORTAL.RADAR_TC_JERARQUIA_NOTICIA j JOIN arbol a ON j.id_noticia_padre = a.id WHERE j.activo = 1
    )
    UPDATE j SET nivel = a.nivel
      FROM PORTAL.RADAR_TC_JERARQUIA_NOTICIA j JOIN arbol a ON a.id = j.id_noticia_hijo
     WHERE j.nivel <> a.nivel
    OPTION (MAXRECURSION 50);

    COMMIT;

    SELECT @id AS id;
END;
GO

--=============================================================================
-- Asignar una acción (objeto) a varias noticias a la vez.
--   Se usa desde el administrador y desde el editor de páginas (panel del grupo).
--   @ids: ids separados por coma; si viene vacío y hay @idGrupo, aplica a
--   todas las noticias activas del grupo.
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_ADM_NOTICIA_ACCION]
    @ids           NVARCHAR(MAX) = NULL,
    @idGrupo       BIGINT = NULL,
    @idObjeto      BIGINT,
    @accionPersona VARCHAR(100) = NULL,
    @cambiarParametro BIT = 0,
    @usuario       VARCHAR(50),
    @soloValidar BIT = 0,
    @idEncuesta    INT = NULL        -- Requisito1: obligatoria si la acción es ENCUESTA DINAMICA; con otra acción se borra
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_OBJETO o JOIN PORTAL.RADAR_TC_TIPO_OBJETO t ON t.id_tipo_objeto = o.id_tipo_objeto
                    WHERE o.id_objeto = @idObjeto AND o.activo = 1 AND t.activo = 1)
        THROW 50103, N'Elige una acción activa.', 1;

    -- Requisito1 · punto 2: misma regla que al guardar una noticia (50141 / 50142)
    IF PORTAL.RADAR_FN_ADM_ES_ENCUESTA(@idObjeto) = 1
    BEGIN
        IF @idEncuesta IS NULL
            THROW 50141, N'Elige la encuesta: la acción es de tipo ENCUESTA DINAMICA.', 1;
        IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_VW_ENCUESTA WHERE id_encuesta = @idEncuesta AND vigente = 1)
            THROW 50142, N'La encuesta elegida no existe, no está publicada o está fuera de vigencia.', 1;
    END
    ELSE SET @idEncuesta = NULL;

    DECLARE @x TABLE (id BIGINT PRIMARY KEY);
    IF ISNULL(@ids, N'') <> N''
        INSERT INTO @x (id)
        SELECT DISTINCT TRY_CAST(value AS BIGINT) FROM STRING_SPLIT(@ids, N',')
         WHERE TRY_CAST(value AS BIGINT) IS NOT NULL;
    ELSE IF @idGrupo IS NOT NULL
        INSERT INTO @x (id) SELECT id_noticia FROM PORTAL.RADAR_TC_NOTICIA WHERE id_grupo_noticia = @idGrupo AND activo = 1;

    IF NOT EXISTS (SELECT 1 FROM @x) THROW 50100, N'Elige al menos una noticia.', 1;

    IF @soloValidar = 1 BEGIN SELECT COUNT(*) AS actualizadas FROM @x; RETURN; END;

    UPDATE n
       SET id_objeto = @idObjeto,
           accion_persona = CASE WHEN @cambiarParametro = 1 THEN NULLIF(@accionPersona, '') ELSE n.accion_persona END,
           IdEncuesta = @idEncuesta,
           fec_act = GETDATE(), usr_act = @usuario
      FROM PORTAL.RADAR_TC_NOTICIA n JOIN @x x ON x.id = n.id_noticia;

    SELECT @@ROWCOUNT AS actualizadas;
END;
GO

