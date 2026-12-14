--=============================================================================
-- RADAR · Vistas, secciones y grupos de noticias por usuario
-- 15 - RADAR_SP_GET_ADMINISTRADOR_PORTAL
--
--   Por usuario (real o emulado), puesto, cencos y origen devuelve la página que ve y,
--   de su diseño publicado, sus vistas, secciones y grupos de noticias, con cuántas
--   noticias activas tiene el usuario en cada grupo. Filtros opcionales por página,
--   vista, sección y grupo.
--
--   Ejemplo:
--     EXEC PORTAL.RADAR_SP_GET_ADMINISTRADOR_PORTAL
--          @NumEmpleadoReal = 99999999, @NumEmpleado = NULL, @cvePuesto = 200100, @cencos = 99,
--          @segmento = NULL, @catalogo = NULL, @origenID = 1, @SeccionID = 9;
--
-- Requiere 01, 03, 04 y 06 (página, plantilla, diseño publicado y noticias). Re-ejecutable.
--=============================================================================

-- USE [INT_COMER]
-- GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

--=============================================================================
-- Vistas, secciones y grupos de noticias que ve un usuario en su página RADAR
--   1. Página: la variante publicada más específica para su origen, estructura,
--      nivel y puesto (misma regla que RADAR_SP_DISENO_GET_PAGINA_USUARIO).
--   2. Vistas, secciones y grupos: los bloques del diseño PUBLICADO de esa página.
--      Un bloque de vista sin secciones dentro trae todas sus secciones;
--      un bloque de sección sin grupos dentro trae todos sus grupos.
--   3. noticias = cuántas noticias activas tiene el usuario en cada grupo
--      (mismo filtro que RADAR_SP_GET_NOTICIAS_SECCION).
--   @paginaID, @VistaID, @SeccionID, @GNID: filtros opcionales (NULL = todos).
--   @paginaID fuerza esa página en lugar de calcularla.
--   @segmento y @catalogo no se usan (se dejan para no cambiar la firma).
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_GET_ADMINISTRADOR_PORTAL]
    @NumEmpleadoReal INT,
    @NumEmpleado     INT,            -- emulado; NULL = el real
    @cvePuesto       INT,
    @cencos          INT,
    @segmento        INT,
    @catalogo        INT,
    @origenID        INT,
    @paginaID        INT = NULL,
    @VistaID         INT = NULL,
    @SeccionID       INT = NULL,
    @GNID            INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @hoy DATETIME2 = GETDATE();
    DECLARE @registro INT = ISNULL(@NumEmpleado, @NumEmpleadoReal);

    -- Estructura y nivel del usuario (plantilla vigente)
    DECLARE @idEstructura BIGINT, @idNivel BIGINT;
    SELECT TOP (1) @idEstructura = ep.id_estructura, @idNivel = pu.id_nivel
      FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA ep WITH (NOLOCK)
      LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA_PUESTO pu WITH (NOLOCK)
             ON pu.id_estructura = ep.id_estructura AND pu.clave_puesto = ep.clave_puesto AND pu.activo = 1
     WHERE ep.registro = @registro AND ep.activo = 1
       AND @hoy BETWEEN ep.fec_ini AND ISNULL(ep.fec_fin, '2999-12-31')
     ORDER BY CASE WHEN ep.clave_puesto = @cvePuesto THEN 0 ELSE 1 END, ep.id_estructura;

    -- 1. Página publicada del usuario
    DECLARE @idPagina BIGINT, @json NVARCHAR(MAX);
    SELECT TOP (1) @idPagina = p.id_pagina, @json = v.diseno_json
      FROM PORTAL.RADAR_TC_PAGINA p WITH (NOLOCK)
      JOIN PORTAL.RADAR_TC_DISENO_VERSION v WITH (NOLOCK) ON v.id_version = p.id_version_publicada
     WHERE p.activo = 1
       AND p.fec_ini <= @hoy AND ISNULL(p.fec_fin, '2999-12-31') >= @hoy
       AND (   (@paginaID IS NOT NULL AND p.id_pagina = @paginaID)
            OR (@paginaID IS NULL AND p.id_origen = @origenID AND (
                   (p.id_estructura = @idEstructura AND p.cve_puesto = @cvePuesto)
                OR (p.id_estructura = @idEstructura AND p.id_nivel = @idNivel AND p.cve_puesto = 0)
                OR (p.id_estructura = @idEstructura AND p.id_nivel IS NULL AND p.cve_puesto = 0)
                OR (p.id_estructura IS NULL AND p.id_nivel IS NULL AND p.cve_puesto = @cvePuesto)
                OR (p.id_estructura IS NULL AND p.id_nivel IS NULL AND p.cve_puesto = 0))))
     ORDER BY CASE
                WHEN p.id_estructura = @idEstructura AND p.cve_puesto = @cvePuesto                  THEN 1
                WHEN p.id_estructura = @idEstructura AND p.id_nivel = @idNivel AND p.cve_puesto = 0 THEN 2
                WHEN p.id_estructura = @idEstructura AND p.id_nivel IS NULL AND p.cve_puesto = 0    THEN 3
                WHEN p.id_estructura IS NULL AND p.id_nivel IS NULL AND p.cve_puesto = @cvePuesto    THEN 4
                ELSE 5 END;

    IF @idPagina IS NULL
    BEGIN
        SELECT CAST(NULL AS BIGINT) AS id_pagina, CAST(NULL AS NVARCHAR(150)) AS nombre_pagina,
               CAST(NULL AS BIGINT) AS id_vista, CAST(NULL AS NVARCHAR(150)) AS nombre_vista,
               CAST(NULL AS BIGINT) AS id_seccion, CAST(NULL AS NVARCHAR(150)) AS nombre_seccion,
               CAST(NULL AS BIGINT) AS id_gpo_noticia, CAST(NULL AS NVARCHAR(150)) AS nombre_gpo_noticia,
               CAST(0 AS INT) AS noticias
         WHERE 1 = 0;
        RETURN;
    END;

    -- 2. Bloques del diseño publicado
    SELECT j.idBloque, j.idBloquePadre, j.nivel, j.idVista, j.idSeccion, j.idGpoNoticia
      INTO #b
      FROM OPENJSON(@json, '$.bloques')
      WITH (idBloque BIGINT, idBloquePadre BIGINT, nivel VARCHAR(12),
            idVista BIGINT, idSeccion BIGINT, idGpoNoticia BIGINT) j;

    -- Secciones: las de bloques de sección + todas las de una vista que no trae secciones dentro
    SELECT DISTINCT s.id_seccion
      INTO #s
      FROM PORTAL.RADAR_TC_SECCION s WITH (NOLOCK)
     WHERE s.activo = 1
       AND (   s.id_seccion IN (SELECT idSeccion FROM #b WHERE nivel = 'seccion')
            OR s.id_vista IN (SELECT bv.idVista FROM #b bv
                               WHERE bv.nivel = 'vista'
                                 AND NOT EXISTS (SELECT 1 FROM #b h WHERE h.idBloquePadre = bv.idBloque AND h.nivel = 'seccion')));

    -- Grupos: los de bloques de grupo + todos los de una sección que no trae grupos dentro
    SELECT DISTINCT g.id_gpo_noticia
      INTO #g
      FROM PORTAL.RADAR_TC_GRUPO_NOTICIA g WITH (NOLOCK)
     WHERE g.activo = 1
       AND (   g.id_gpo_noticia IN (SELECT idGpoNoticia FROM #b WHERE nivel = 'grupo')
            OR g.id_seccion IN (SELECT s.id_seccion FROM #s s
                                 WHERE NOT EXISTS (SELECT 1 FROM #b bs JOIN #b h ON h.idBloquePadre = bs.idBloque AND h.nivel = 'grupo'
                                                    WHERE bs.nivel = 'seccion' AND bs.idSeccion = s.id_seccion)));

    -- 3. Resultado
    SELECT p.id_pagina, p.nombre_pagina,
           vi.id_vista, vi.nombre_vista,
           se.id_seccion, se.nombre_seccion,
           g.id_gpo_noticia, g.nombre_gpo_noticia,
           (SELECT COUNT(*) FROM PORTAL.RADAR_TC_NOTICIA n WITH (NOLOCK)
             WHERE n.id_grupo_noticia = g.id_gpo_noticia
               AND n.registro = @registro AND n.cve_puesto = @cvePuesto AND n.cencos = @cencos
               AND n.id_origen = @origenID AND n.activo = 1
               AND (n.id_estructura IS NULL OR @idEstructura IS NULL OR n.id_estructura = @idEstructura)) AS noticias
      FROM #g x
      JOIN PORTAL.RADAR_TC_GRUPO_NOTICIA g WITH (NOLOCK) ON g.id_gpo_noticia = x.id_gpo_noticia
      JOIN PORTAL.RADAR_TC_SECCION se      WITH (NOLOCK) ON se.id_seccion = g.id_seccion AND se.activo = 1
      LEFT JOIN PORTAL.RADAR_TC_VISTA vi   WITH (NOLOCK) ON vi.id_vista = se.id_vista AND vi.activo = 1
      JOIN PORTAL.RADAR_TC_PAGINA p        WITH (NOLOCK) ON p.id_pagina = @idPagina
     WHERE (@VistaID   IS NULL OR vi.id_vista = @VistaID)
       AND (@SeccionID IS NULL OR se.id_seccion = @SeccionID)
       AND (@GNID      IS NULL OR g.id_gpo_noticia = @GNID)
     ORDER BY vi.posicion, se.posicion, g.posicion;
END;
GO
