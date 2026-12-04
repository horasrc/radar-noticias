--=============================================================================
-- RADAR · Editor visual de secciones
-- 04 - Procedimientos almacenados (sección 7 del diseño funcional v1)
--
--   RADAR_SP_DISENO_LISTA_PAGINAS      P1 · lista de páginas
--   RADAR_SP_DISENO_SET_PAGINA         P1 · nueva página / editar datos generales
--   RADAR_SP_DISENO_DUPLICAR_PAGINA    P1 · duplicar para otro puesto / estructura
--   RADAR_SP_DISENO_BLOQUEO            RN-11 · tomar / liberar candado de edición
--   RADAR_SP_DISENO_PALETA             P2 · tipos de bloque + Vistas/Secciones/Grupos
--   RADAR_SP_DISENO_GET_LIENZO         P2 · bloques, conexiones y migas de un lienzo
--   RADAR_SP_DISENO_SET_LIENZO         P2 · guardar un lienzo (transacción, OPENJSON)
--   RADAR_SP_DISENO_PUBLICAR           Flujo D · valida RN-10 y crea versión N+1
--   RADAR_SP_DISENO_GET_VERSIONES      P3 · historial
--   RADAR_SP_DISENO_RESTAURAR          P3 · carga una versión como borrador (RN-12)
--   RADAR_SP_DISENO_GET_PUBLICADO      Render / P4 · JSON publicado de una página
--   RADAR_SP_DISENO_GET_PAGINA_USUARIO Render · variante más específica (sección 10.3)
--   RADAR_SP_DISENO_CATALOGOS          P1 · orígenes y puestos para los selectores
--   RADAR_FN_DISENO_JSON               Foto JSON del borrador (función)
--   RADAR_SP_DISENO_GET_DISENO         P4 · borrador o versión para la vista previa
--   RADAR_SP_DISENO_BUSCA_EMPLEADO     P4 · empleados para "Ver como"
--
-- Errores de negocio: THROW 50001..50099 con el mensaje para el usuario.
--   50011 = la página la tiene otro usuario (candado, RN-11).
-- La aplicación muestra tal cual el mensaje de cualquier error >= 50000.
--
-- Requiere SQL Server 2016 SP1+ (CREATE OR ALTER, OPENJSON, FOR JSON). Probado en 2019.
--=============================================================================

-- USE [INT_COMER]
-- GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

--=============================================================================
-- Lista de páginas (P1)
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_DISENO_LISTA_PAGINAS]
    @idOrigen BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        p.id_pagina,
        p.nombre_pagina,
        p.desc_pagina,
        p.id_origen,
        o.nombre_origen,
        p.id_estructura,
        p.id_nivel,
        p.cve_puesto,
        CASE WHEN p.cve_puesto = 0 THEN N'General' ELSE COALESCE(ep.nombre_puesto, pu.nombre_puesto, CONVERT(NVARCHAR(20), p.cve_puesto)) END AS nombre_puesto,
        e.nombre_estructura,
        n.nombre_nivel,
        CASE WHEN p.id_version_publicada IS NULL THEN 'Borrador' ELSE 'Publicada' END AS estado,
        v.num_version AS num_version_publicada,
        v.fec_crea    AS fec_publicacion,
        -- Hay cambios en el borrador posteriores a la última publicación
        CAST(CASE WHEN v.id_version IS NULL OR p.fec_act > v.fec_crea THEN 1 ELSE 0 END AS BIT) AS tiene_cambios,
        p.fec_act,
        p.usr_act,
        CASE WHEN p.bloqueo_fec > DATEADD(MINUTE, -30, GETDATE()) THEN p.bloqueo_usr END AS bloqueo_usr,
        CASE WHEN p.bloqueo_fec > DATEADD(MINUTE, -30, GETDATE()) THEN p.bloqueo_fec END AS bloqueo_fec,
        (SELECT COUNT(*) FROM PORTAL.RADAR_TC_DISENO_BLOQUE b WITH (NOLOCK)
          WHERE b.id_pagina = p.id_pagina AND b.activo = 1) AS total_bloques
    FROM PORTAL.RADAR_TC_PAGINA p WITH (NOLOCK)
    LEFT JOIN PORTAL.RADAR_TC_ORIGEN o WITH (NOLOCK) ON o.id_origen = p.id_origen
    OUTER APPLY (SELECT TOP (1) cp.nombre_puesto FROM PORTAL.RADAR_TC_ESTRUCTURA_PUESTO cp WITH (NOLOCK)
                    WHERE cp.clave_puesto = p.cve_puesto ORDER BY cp.activo DESC, cp.id_estructura_puesto) pu
    LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA e WITH (NOLOCK) ON e.id_estructura = p.id_estructura
    LEFT JOIN PORTAL.RADAR_TC_NIVEL n WITH (NOLOCK) ON n.id_nivel = p.id_nivel
    LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA_PUESTO ep WITH (NOLOCK)
           ON ep.id_estructura = p.id_estructura AND ep.clave_puesto = p.cve_puesto AND ep.activo = 1
    LEFT JOIN PORTAL.RADAR_TC_DISENO_VERSION v WITH (NOLOCK) ON v.id_version = p.id_version_publicada
    WHERE p.activo = 1
      AND (@idOrigen IS NULL OR p.id_origen = @idOrigen)
    ORDER BY p.nombre_pagina, e.posicion, n.orden, p.cve_puesto;
END;
GO

--=============================================================================
-- Nueva página / editar datos generales (P1)
--   @idPagina NULL = nueva. Regresa la fila de la página.
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_DISENO_SET_PAGINA]
    @idPagina     BIGINT        = NULL,
    @idOrigen     BIGINT,
    @idEstructura BIGINT        = NULL,
    @idNivel      BIGINT        = NULL,
    @cvePuesto    INT           = 0,
    @nombre       NVARCHAR(150),
    @descripcion  NVARCHAR(500) = NULL,
    @anchoMaxPx   INT           = NULL,
    @usuario      VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @msg NVARCHAR(2048);
    SET @nombre    = LTRIM(RTRIM(ISNULL(@nombre, N'')));
    SET @cvePuesto = ISNULL(@cvePuesto, 0);

    IF @nombre = N''
        THROW 50001, N'El nombre de la página es obligatorio.', 1;

    IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_ORIGEN WHERE id_origen = @idOrigen AND activo = 1)
        THROW 50001, N'El origen indicado no existe o está inactivo.', 1;

    IF EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_PAGINA
                WHERE activo = 1
                  AND id_origen = @idOrigen
                  AND ((id_estructura = @idEstructura) OR (id_estructura IS NULL AND @idEstructura IS NULL))
                  AND ((id_nivel = @idNivel) OR (id_nivel IS NULL AND @idNivel IS NULL))
                  AND cve_puesto = @cvePuesto
                  AND (@idPagina IS NULL OR id_pagina <> @idPagina))
        THROW 50001, N'Ya existe una página para ese origen, estructura y puesto.', 1;

    IF @idPagina IS NULL
    BEGIN
        INSERT INTO PORTAL.RADAR_TC_PAGINA
            (id_origen, id_estructura, id_nivel, cve_puesto, nombre_pagina, desc_pagina, ancho_max_px,
             activo, fec_ini, fec_fin, fec_act, usr_act, fec_crea, usr_crea)
        VALUES
            (@idOrigen, @idEstructura, @idNivel, @cvePuesto, @nombre, @descripcion, @anchoMaxPx,
             1, GETDATE(), '2999-12-31', GETDATE(), @usuario, GETDATE(), @usuario);

        SET @idPagina = SCOPE_IDENTITY();
    END
    ELSE
    BEGIN
        UPDATE PORTAL.RADAR_TC_PAGINA
           SET id_origen = @idOrigen, id_estructura = @idEstructura, id_nivel = @idNivel,
               cve_puesto = @cvePuesto, nombre_pagina = @nombre, desc_pagina = @descripcion,
               ancho_max_px = @anchoMaxPx, fec_act = GETDATE(), usr_act = @usuario
         WHERE id_pagina = @idPagina AND activo = 1
           AND (bloqueo_usr IS NULL OR bloqueo_usr = @usuario OR bloqueo_fec <= DATEADD(MINUTE, -30, GETDATE()));

        IF @@ROWCOUNT = 0
        BEGIN
            SELECT @msg = CASE WHEN activo = 0 THEN N'La página no existe o está inactiva.'
                               ELSE CONCAT(N'La página la está editando ', bloqueo_usr, N' desde ', FORMAT(bloqueo_fec, 'HH:mm'), N'.') END
              FROM PORTAL.RADAR_TC_PAGINA WHERE id_pagina = @idPagina;
            SET @msg = ISNULL(@msg, N'La página no existe o está inactiva.');
            THROW 50011, @msg, 1;
        END;
    END;

    SELECT id_pagina, id_origen, id_estructura, id_nivel, cve_puesto, nombre_pagina, desc_pagina, ancho_max_px
      FROM PORTAL.RADAR_TC_PAGINA WHERE id_pagina = @idPagina;
END;
GO

--=============================================================================
-- Candado de edición (RN-11)
--   @accion = 'TOMAR'   -> toma o renueva el candado si está libre, vencido o es suyo.
--   @accion = 'LIBERAR' -> lo suelta si es suyo.
--   Regresa: ok, mensaje, bloqueo_usr, bloqueo_fec (no lanza error si lo tiene otro).
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_DISENO_BLOQUEO]
    @idPagina BIGINT,
    @usuario  VARCHAR(50),
    @accion   VARCHAR(10) = 'TOMAR'
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_PAGINA WHERE id_pagina = @idPagina AND activo = 1)
        THROW 50002, N'La página no existe o está inactiva.', 1;

    IF @accion = 'LIBERAR'
    BEGIN
        UPDATE PORTAL.RADAR_TC_PAGINA
           SET bloqueo_usr = NULL, bloqueo_fec = NULL
         WHERE id_pagina = @idPagina AND bloqueo_usr = @usuario;

        SELECT CAST(1 AS BIT) AS ok, N'Página liberada.' AS mensaje,
               CAST(NULL AS VARCHAR(50)) AS bloqueo_usr, CAST(NULL AS DATETIME2) AS bloqueo_fec;
        RETURN;
    END;

    UPDATE PORTAL.RADAR_TC_PAGINA
       SET bloqueo_usr = @usuario, bloqueo_fec = GETDATE()
     WHERE id_pagina = @idPagina AND activo = 1
       AND (bloqueo_usr IS NULL OR bloqueo_usr = @usuario OR bloqueo_fec <= DATEADD(MINUTE, -30, GETDATE()));

    IF @@ROWCOUNT = 1
        SELECT CAST(1 AS BIT) AS ok, N'Página tomada para edición.' AS mensaje, bloqueo_usr, bloqueo_fec
          FROM PORTAL.RADAR_TC_PAGINA WHERE id_pagina = @idPagina;
    ELSE
        SELECT CAST(0 AS BIT) AS ok,
               CONCAT(N'La página la está editando ', bloqueo_usr, N' desde ', FORMAT(bloqueo_fec, 'HH:mm'), N'.') AS mensaje,
               bloqueo_usr, bloqueo_fec
          FROM PORTAL.RADAR_TC_PAGINA WHERE id_pagina = @idPagina;
END;
GO

--=============================================================================
-- Paleta (P2)
--   RS1: tipos de bloque.
--   RS2: Vistas, Secciones y Grupos activos; marca vigencia y si ya están en la página.
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_DISENO_PALETA]
    @idPagina BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @hoy DATETIME2 = GETDATE();

    SELECT id_tipo_bloque, clave_bloque, nombre_bloque, desc_bloque, nivel, icono,
           zona_default, ancho_default, alto_default, es_lienzo, posicion
      FROM PORTAL.RADAR_TC_TIPO_BLOQUE WITH (NOLOCK)
     WHERE activo = 1 AND fec_ini <= @hoy AND ISNULL(fec_fin, '2999-12-31') >= @hoy
     ORDER BY posicion, nombre_bloque;

    ;WITH usados AS (
        SELECT id_bloque, id_vista, id_seccion, id_gpo_noticia
          FROM PORTAL.RADAR_TC_DISENO_BLOQUE WITH (NOLOCK)
         WHERE id_pagina = @idPagina AND activo = 1
    )
    SELECT 'vista' AS nivel, v.id_vista AS id_ref, CAST(NULL AS BIGINT) AS id_ref_padre,
           v.nombre_vista AS nombre, v.desc_vista AS descripcion, CAST(NULL AS NVARCHAR(250)) AS nombre_padre,
           v.posicion,
           CAST(CASE WHEN v.fec_ini <= @hoy AND ISNULL(v.fec_fin, '2999-12-31') >= @hoy THEN 1 ELSE 0 END AS BIT) AS vigente,
           u.id_bloque AS id_bloque_uso
      FROM PORTAL.RADAR_TC_VISTA v WITH (NOLOCK)
      LEFT JOIN usados u ON u.id_vista = v.id_vista
     WHERE v.activo = 1
    UNION ALL
    SELECT 'seccion', s.id_seccion, s.id_vista, s.nombre_seccion, s.desc_seccion, v.nombre_vista,
           s.posicion,
           CAST(CASE WHEN s.fec_ini <= @hoy AND ISNULL(s.fec_fin, '2999-12-31') >= @hoy THEN 1 ELSE 0 END AS BIT),
           u.id_bloque
      FROM PORTAL.RADAR_TC_SECCION s WITH (NOLOCK)
      LEFT JOIN PORTAL.RADAR_TC_VISTA v WITH (NOLOCK) ON v.id_vista = s.id_vista
      LEFT JOIN usados u ON u.id_seccion = s.id_seccion
     WHERE s.activo = 1
    UNION ALL
    SELECT 'grupo', g.id_gpo_noticia, g.id_seccion, g.nombre_gpo_noticia, g.desc_gpo_noticia, s.nombre_seccion,
           g.posicion,
           CAST(CASE WHEN g.fec_ini <= @hoy AND ISNULL(g.fec_fin, '2999-12-31') >= @hoy THEN 1 ELSE 0 END AS BIT),
           u.id_bloque
      FROM PORTAL.RADAR_TC_GRUPO_NOTICIA g WITH (NOLOCK)
      LEFT JOIN PORTAL.RADAR_TC_SECCION s WITH (NOLOCK) ON s.id_seccion = g.id_seccion
      LEFT JOIN usados u ON u.id_gpo_noticia = g.id_gpo_noticia
     WHERE g.activo = 1
    ORDER BY nivel, id_ref_padre, posicion, nombre;
END;
GO

--=============================================================================
-- Cargar un lienzo (P2)
--   @idPadre NULL = lienzo raíz.
--   RS1: datos de la página.  RS2: bloques del lienzo.
--   RS3: conexiones del lienzo.  RS4: migas (de la raíz al lienzo actual).
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_DISENO_GET_LIENZO]
    @idPagina BIGINT,
    @idPadre  BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_PAGINA WHERE id_pagina = @idPagina AND activo = 1)
        THROW 50002, N'La página no existe o está inactiva.', 1;

    IF @idPadre IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM PORTAL.RADAR_TC_DISENO_BLOQUE
         WHERE id_bloque = @idPadre AND id_pagina = @idPagina AND activo = 1)
        THROW 50003, N'El lienzo solicitado ya no existe.', 1;

    -- RS1 · página
    SELECT p.id_pagina, p.nombre_pagina, p.id_origen, p.id_estructura, p.id_nivel, p.cve_puesto,
           p.columnas, p.ancho_max_px,
           CASE WHEN p.id_version_publicada IS NULL THEN 'Borrador' ELSE 'Publicada' END AS estado,
           v.num_version AS num_version_publicada,
           CASE WHEN p.bloqueo_fec > DATEADD(MINUTE, -30, GETDATE()) THEN p.bloqueo_usr END AS bloqueo_usr,
           CASE WHEN p.bloqueo_fec > DATEADD(MINUTE, -30, GETDATE()) THEN p.bloqueo_fec END AS bloqueo_fec,
           p.fec_act
      FROM PORTAL.RADAR_TC_PAGINA p
      LEFT JOIN PORTAL.RADAR_TC_DISENO_VERSION v ON v.id_version = p.id_version_publicada
     WHERE p.id_pagina = @idPagina;

    -- Bloques del lienzo
    SELECT b.id_bloque
      INTO #lienzo
      FROM PORTAL.RADAR_TC_DISENO_BLOQUE b
     WHERE b.id_pagina = @idPagina AND b.activo = 1
       AND (b.id_bloque_padre = @idPadre OR (b.id_bloque_padre IS NULL AND @idPadre IS NULL));

    -- Descendientes de cada bloque (para el aviso de RN-08)
    ;WITH d AS (
        SELECT l.id_bloque AS raiz, h.id_bloque
          FROM #lienzo l
          JOIN PORTAL.RADAR_TC_DISENO_BLOQUE h ON h.id_bloque_padre = l.id_bloque AND h.activo = 1
        UNION ALL
        SELECT d.raiz, h.id_bloque
          FROM d
          JOIN PORTAL.RADAR_TC_DISENO_BLOQUE h ON h.id_bloque_padre = d.id_bloque AND h.activo = 1
    )
    SELECT raiz, COUNT(*) AS num_descendientes
      INTO #desc
      FROM d GROUP BY raiz;

    -- RS2 · bloques
    SELECT b.id_bloque, b.id_bloque_padre, b.id_tipo_bloque, t.clave_bloque, t.nivel, t.icono,
           b.id_vista, b.id_seccion, b.id_gpo_noticia,
           COALESCE(v.nombre_vista, s.nombre_seccion, g.nombre_gpo_noticia, t.nombre_bloque) AS nombre_referencia,
           b.titulo, b.zona, b.columna_inicio, b.fila_inicio, b.ancho, b.alto_px, b.orden,
           b.es_lienzo, b.oculto_movil, b.color_border, b.color_background,
           ISNULL(dd.num_descendientes, 0) AS num_descendientes
      FROM #lienzo l
      JOIN PORTAL.RADAR_TC_DISENO_BLOQUE b ON b.id_bloque = l.id_bloque
      JOIN PORTAL.RADAR_TC_TIPO_BLOQUE t ON t.id_tipo_bloque = b.id_tipo_bloque
      LEFT JOIN PORTAL.RADAR_TC_VISTA v          ON v.id_vista = b.id_vista
      LEFT JOIN PORTAL.RADAR_TC_SECCION s        ON s.id_seccion = b.id_seccion
      LEFT JOIN PORTAL.RADAR_TC_GRUPO_NOTICIA g  ON g.id_gpo_noticia = b.id_gpo_noticia
      LEFT JOIN #desc dd ON dd.raiz = b.id_bloque
     ORDER BY CASE b.zona WHEN 'arriba' THEN 1 WHEN 'izquierda' THEN 2 WHEN 'centro' THEN 3
                          WHEN 'derecha' THEN 4 ELSE 5 END,
              b.fila_inicio, b.columna_inicio, b.orden;

    -- RS3 · conexiones (ambos extremos en este lienzo)
    SELECT c.id_conexion, c.id_bloque_origen, c.id_bloque_destino, c.etiqueta, c.orden
      FROM PORTAL.RADAR_TC_DISENO_CONEXION c
      JOIN #lienzo o ON o.id_bloque = c.id_bloque_origen
      JOIN #lienzo d ON d.id_bloque = c.id_bloque_destino
     WHERE c.id_pagina = @idPagina AND c.activo = 1
     ORDER BY c.orden, c.id_conexion;

    -- RS4 · migas
    ;WITH m AS (
        SELECT b.id_bloque, b.id_bloque_padre, 0 AS nivel_migas
          FROM PORTAL.RADAR_TC_DISENO_BLOQUE b WHERE b.id_bloque = @idPadre
        UNION ALL
        SELECT p.id_bloque, p.id_bloque_padre, m.nivel_migas + 1
          FROM m JOIN PORTAL.RADAR_TC_DISENO_BLOQUE p ON p.id_bloque = m.id_bloque_padre
    )
    SELECT m.id_bloque,
           COALESCE(b.titulo, v.nombre_vista, s.nombre_seccion, g.nombre_gpo_noticia, t.nombre_bloque) AS titulo,
           t.nivel, b.id_vista, b.id_seccion, b.id_gpo_noticia
      FROM m
      JOIN PORTAL.RADAR_TC_DISENO_BLOQUE b ON b.id_bloque = m.id_bloque
      JOIN PORTAL.RADAR_TC_TIPO_BLOQUE t ON t.id_tipo_bloque = b.id_tipo_bloque
      LEFT JOIN PORTAL.RADAR_TC_VISTA v          ON v.id_vista = b.id_vista
      LEFT JOIN PORTAL.RADAR_TC_SECCION s        ON s.id_seccion = b.id_seccion
      LEFT JOIN PORTAL.RADAR_TC_GRUPO_NOTICIA g  ON g.id_gpo_noticia = b.id_gpo_noticia
     ORDER BY m.nivel_migas DESC;
END;
GO

--=============================================================================
-- Guardar un lienzo (P2) · una transacción
--
-- @json:
-- {
--   "bloques": [
--     { "id": -1, "idTipoBloque": 2, "idVista": null, "idSeccion": 5, "idGpoNoticia": null,
--       "titulo": "KPIs semana", "zona": "centro", "columnaInicio": 1, "filaInicio": 1,
--       "ancho": 7, "altoPx": null, "orden": 1, "esLienzo": true, "ocultoMovil": false,
--       "colorBorder": null, "colorBackground": null }
--   ],
--   "conexiones": [ { "origen": -1, "destino": 345, "etiqueta": null, "orden": 1 } ]
-- }
--   id > 0  : bloque existente de este lienzo (se actualiza).
--   id <= 0 : bloque nuevo (id temporal, único dentro del JSON).
--   Los bloques del lienzo que no vienen se desactivan con sus descendientes (RN-08).
--
-- RS1: ok, mensaje, fec_act.   RS2: mapa id_temporal -> id_real de los bloques nuevos.
--
-- Reglas de colocación (RN-05). Se toma el ancestro más cercano que no sea
-- contenedor ("padre efectivo"; la raíz si no hay):
--   raíz       -> vista, seccion (cualquiera), contenedor
--   vista V    -> vista (ej. Vista Tarjeta dentro de Mis Oportunidades),
--                 seccion que pertenezca a V, contenedor
--   seccion S  -> grupo que pertenezca a S, contenedor
--   grupo      -> solo contenedor
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_DISENO_SET_LIENZO]
    @idPagina BIGINT,
    @idPadre  BIGINT = NULL,
    @usuario  VARCHAR(50),
    @json     NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @msg NVARCHAR(2048), @n INT, @ahora DATETIME2 = GETDATE();

    IF ISJSON(@json) <> 1
        THROW 50001, N'El diseño recibido no es válido.', 1;

    ------------------------------------------------------------------ lectura
    CREATE TABLE #b (
        id               BIGINT        NOT NULL,
        id_tipo_bloque   INT           NULL,
        id_vista         BIGINT        NULL,
        id_seccion       BIGINT        NULL,
        id_gpo           BIGINT        NULL,
        titulo           NVARCHAR(150) NULL,
        zona             VARCHAR(10)   NULL,
        columna_inicio   INT           NULL,
        fila_inicio      INT           NULL,
        ancho            INT           NULL,
        alto_px          INT           NULL,
        orden            INT           NULL,
        es_lienzo        BIT           NULL,
        oculto_movil     BIT           NULL,
        color_border     VARCHAR(20)   NULL,
        color_background VARCHAR(20)   NULL,
        nivel            VARCHAR(12)   NULL,
        nombre_ref       NVARCHAR(250) NULL
    );

    INSERT INTO #b (id, id_tipo_bloque, id_vista, id_seccion, id_gpo, titulo, zona, columna_inicio, fila_inicio,
                    ancho, alto_px, orden, es_lienzo, oculto_movil, color_border, color_background)
    SELECT ISNULL(j.id, 0), j.idTipoBloque, j.idVista, j.idSeccion, j.idGpoNoticia,
           NULLIF(LTRIM(RTRIM(j.titulo)), N''), LOWER(LTRIM(RTRIM(j.zona))),
           j.columnaInicio, j.filaInicio, j.ancho, j.altoPx, ISNULL(j.orden, 0),
           ISNULL(j.esLienzo, 0), ISNULL(j.ocultoMovil, 0),
           NULLIF(LTRIM(RTRIM(j.colorBorder)), ''), NULLIF(LTRIM(RTRIM(j.colorBackground)), '')
      FROM OPENJSON(@json, '$.bloques')
      WITH (
        id              BIGINT        '$.id',
        idTipoBloque    INT           '$.idTipoBloque',
        idVista         BIGINT        '$.idVista',
        idSeccion       BIGINT        '$.idSeccion',
        idGpoNoticia    BIGINT        '$.idGpoNoticia',
        titulo          NVARCHAR(150) '$.titulo',
        zona            VARCHAR(10)   '$.zona',
        columnaInicio   INT           '$.columnaInicio',
        filaInicio      INT           '$.filaInicio',
        ancho           INT           '$.ancho',
        altoPx          INT           '$.altoPx',
        orden           INT           '$.orden',
        esLienzo        BIT           '$.esLienzo',
        ocultoMovil     BIT           '$.ocultoMovil',
        colorBorder     VARCHAR(20)   '$.colorBorder',
        colorBackground VARCHAR(20)   '$.colorBackground'
      ) j;

    CREATE TABLE #c (origen BIGINT NOT NULL, destino BIGINT NOT NULL, etiqueta NVARCHAR(100) NULL, orden INT NOT NULL);

    INSERT INTO #c (origen, destino, etiqueta, orden)
    SELECT j.origen, j.destino, NULLIF(LTRIM(RTRIM(j.etiqueta)), N''), ISNULL(j.orden, 0)
      FROM OPENJSON(@json, '$.conexiones')
      WITH (origen BIGINT '$.origen', destino BIGINT '$.destino', etiqueta NVARCHAR(100) '$.etiqueta', orden INT '$.orden') j
     WHERE j.origen IS NOT NULL AND j.destino IS NOT NULL;

    BEGIN TRY
    BEGIN TRANSACTION;

    ------------------------------------------------------------------ candado (RN-11)
    UPDATE PORTAL.RADAR_TC_PAGINA WITH (UPDLOCK, HOLDLOCK)
       SET bloqueo_usr = @usuario, bloqueo_fec = @ahora, fec_act = @ahora, usr_act = @usuario
     WHERE id_pagina = @idPagina AND activo = 1
       AND (bloqueo_usr IS NULL OR bloqueo_usr = @usuario OR bloqueo_fec <= DATEADD(MINUTE, -30, @ahora));

    IF @@ROWCOUNT = 0
    BEGIN
        SELECT @msg = CASE WHEN activo = 0 THEN N'La página no existe o está inactiva.'
                           ELSE CONCAT(N'La página la está editando ', bloqueo_usr, N' desde ', FORMAT(bloqueo_fec, 'HH:mm'), N'.') END
          FROM PORTAL.RADAR_TC_PAGINA WHERE id_pagina = @idPagina;
        SET @msg = ISNULL(@msg, N'La página no existe o está inactiva.');
        THROW 50011, @msg, 1;
    END;

    ------------------------------------------------------------------ padre efectivo
    DECLARE @nivelEf VARCHAR(12) = 'raiz', @refEf BIGINT = NULL;

    IF @idPadre IS NOT NULL
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_DISENO_BLOQUE
                        WHERE id_bloque = @idPadre AND id_pagina = @idPagina AND activo = 1)
            THROW 50003, N'El lienzo que intentas guardar ya no existe.', 1;

        ;WITH anc AS (
            SELECT b.id_bloque, b.id_bloque_padre, t.nivel,
                   COALESCE(b.id_vista, b.id_seccion, b.id_gpo_noticia) AS id_ref, 0 AS dist
              FROM PORTAL.RADAR_TC_DISENO_BLOQUE b
              JOIN PORTAL.RADAR_TC_TIPO_BLOQUE t ON t.id_tipo_bloque = b.id_tipo_bloque
             WHERE b.id_bloque = @idPadre
            UNION ALL
            SELECT p.id_bloque, p.id_bloque_padre, t.nivel,
                   COALESCE(p.id_vista, p.id_seccion, p.id_gpo_noticia), a.dist + 1
              FROM anc a
              JOIN PORTAL.RADAR_TC_DISENO_BLOQUE p ON p.id_bloque = a.id_bloque_padre
              JOIN PORTAL.RADAR_TC_TIPO_BLOQUE t ON t.id_tipo_bloque = p.id_tipo_bloque
             WHERE a.nivel = 'contenedor'
        )
        SELECT TOP (1) @nivelEf = nivel, @refEf = id_ref
          FROM anc WHERE nivel <> 'contenedor' ORDER BY dist;
    END;

    ------------------------------------------------------------------ validaciones
    -- ids repetidos en el JSON
    IF EXISTS (SELECT 1 FROM #b GROUP BY id HAVING COUNT(*) > 1)
        THROW 50001, N'El diseño trae bloques repetidos.', 1;

    -- RN-01
    IF (SELECT COUNT(*) FROM #b) > 20
        THROW 50010, N'Este lienzo ya tiene 20 bloques.', 1;

    -- Tipo de bloque
    UPDATE b SET nivel = t.nivel
      FROM #b b JOIN PORTAL.RADAR_TC_TIPO_BLOQUE t ON t.id_tipo_bloque = b.id_tipo_bloque AND t.activo = 1;

    IF EXISTS (SELECT 1 FROM #b WHERE nivel IS NULL)
        THROW 50001, N'Hay bloques con un tipo no válido.', 1;

    -- Nombre de referencia (para mensajes)
    UPDATE b SET nombre_ref = COALESCE(b.titulo, v.nombre_vista, s.nombre_seccion, g.nombre_gpo_noticia, t.nombre_bloque)
      FROM #b b
      JOIN PORTAL.RADAR_TC_TIPO_BLOQUE t ON t.id_tipo_bloque = b.id_tipo_bloque
      LEFT JOIN PORTAL.RADAR_TC_VISTA v         ON v.id_vista = b.id_vista
      LEFT JOIN PORTAL.RADAR_TC_SECCION s       ON s.id_seccion = b.id_seccion
      LEFT JOIN PORTAL.RADAR_TC_GRUPO_NOTICIA g ON g.id_gpo_noticia = b.id_gpo;

    -- RN-02
    IF EXISTS (SELECT 1 FROM #b WHERE zona IS NULL OR zona NOT IN ('arriba','abajo','izquierda','derecha','centro'))
        THROW 50001, N'Hay bloques con una zona no válida.', 1;

    -- RN-03 (+ fila y alto)
    SELECT TOP (1) @msg = CONCAT(N'El bloque se sale de la cuadrícula: ', nombre_ref, N'.')
      FROM #b
     WHERE ancho IS NULL OR columna_inicio IS NULL OR fila_inicio IS NULL
        OR ancho NOT BETWEEN 1 AND 12 OR columna_inicio NOT BETWEEN 1 AND 12
        OR columna_inicio + ancho - 1 > 12 OR fila_inicio < 1
        OR (alto_px IS NOT NULL AND alto_px NOT BETWEEN 20 AND 4000);
    IF @@ROWCOUNT > 0 THROW 50001, @msg, 1;

    -- Colores: solo #rgb o #rrggbb (terminan en un atributo style de la página final)
    SELECT TOP (1) @msg = CONCAT(N'Color no válido en el bloque "', nombre_ref, N'". Usa un color como #c6c6c6.')
      FROM #b
     WHERE (color_border IS NOT NULL
            AND color_border NOT LIKE '#[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]'
            AND color_border NOT LIKE '#[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]')
        OR (color_background IS NOT NULL
            AND color_background NOT LIKE '#[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]'
            AND color_background NOT LIKE '#[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]');
    IF @@ROWCOUNT > 0 THROW 50001, @msg, 1;

    -- Referencia acorde al nivel del tipo
    SELECT TOP (1) @msg = CONCAT(N'El bloque "', nombre_ref, N'" no apunta a una referencia válida para su tipo.')
      FROM #b
     WHERE NOT (
           (nivel = 'vista'      AND id_vista IS NOT NULL AND id_seccion IS NULL AND id_gpo IS NULL)
        OR (nivel = 'seccion'    AND id_vista IS NULL AND id_seccion IS NOT NULL AND id_gpo IS NULL)
        OR (nivel = 'grupo'      AND id_vista IS NULL AND id_seccion IS NULL AND id_gpo IS NOT NULL)
        OR (nivel = 'contenedor' AND id_vista IS NULL AND id_seccion IS NULL AND id_gpo IS NULL));
    IF @@ROWCOUNT > 0 THROW 50001, @msg, 1;

    -- La referencia existe y está activa (la vigencia se valida al publicar, RN-10)
    SELECT TOP (1) @msg = CONCAT(N'La referencia del bloque "', b.nombre_ref, N'" no existe o está inactiva.')
      FROM #b b
     WHERE (b.nivel = 'vista'   AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_VISTA x WHERE x.id_vista = b.id_vista AND x.activo = 1))
        OR (b.nivel = 'seccion' AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_SECCION x WHERE x.id_seccion = b.id_seccion AND x.activo = 1))
        OR (b.nivel = 'grupo'   AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_GRUPO_NOTICIA x WHERE x.id_gpo_noticia = b.id_gpo AND x.activo = 1));
    IF @@ROWCOUNT > 0 THROW 50001, @msg, 1;

    -- RN-05
    SELECT TOP (1) @msg = CONCAT(N'Este bloque no puede ir aquí: ', b.nombre_ref, N'.')
      FROM #b b
     WHERE NOT (
           b.nivel = 'contenedor'
        OR (@nivelEf = 'raiz'    AND b.nivel IN ('vista', 'seccion'))
        OR (@nivelEf = 'vista'   AND b.nivel = 'vista')
        OR (@nivelEf = 'vista'   AND b.nivel = 'seccion'
                                 AND EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_SECCION s WHERE s.id_seccion = b.id_seccion AND s.id_vista = @refEf))
        OR (@nivelEf = 'seccion' AND b.nivel = 'grupo'
                                 AND EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_GRUPO_NOTICIA g WHERE g.id_gpo_noticia = b.id_gpo AND g.id_seccion = @refEf)));
    IF @@ROWCOUNT > 0 THROW 50001, @msg, 1;

    -- Los bloques existentes deben pertenecer a este lienzo
    SELECT TOP (1) @msg = CONCAT(N'El bloque ', b.id, N' no pertenece a este lienzo. Recarga la página.')
      FROM #b b
     WHERE b.id > 0 AND NOT EXISTS (
           SELECT 1 FROM PORTAL.RADAR_TC_DISENO_BLOQUE x
            WHERE x.id_bloque = b.id AND x.id_pagina = @idPagina AND x.activo = 1
              AND (x.id_bloque_padre = @idPadre OR (x.id_bloque_padre IS NULL AND @idPadre IS NULL)));
    IF @@ROWCOUNT > 0 THROW 50003, @msg, 1;

    -- Un bloque con bloques internos no puede cambiar de tipo ni de referencia
    SELECT TOP (1) @msg = CONCAT(N'No se puede cambiar el tipo o la referencia de "', b.nombre_ref, N'" porque tiene bloques internos.')
      FROM #b b
      JOIN PORTAL.RADAR_TC_DISENO_BLOQUE x ON x.id_bloque = b.id
     WHERE b.id > 0
       AND (x.id_tipo_bloque <> b.id_tipo_bloque
            OR ISNULL(x.id_vista, -1) <> ISNULL(b.id_vista, -1)
            OR ISNULL(x.id_seccion, -1) <> ISNULL(b.id_seccion, -1)
            OR ISNULL(x.id_gpo_noticia, -1) <> ISNULL(b.id_gpo, -1))
       AND EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_DISENO_BLOQUE h WHERE h.id_bloque_padre = b.id AND h.activo = 1);
    IF @@ROWCOUNT > 0 THROW 50001, @msg, 1;

    -- Bloques que se quitan (no vienen en el JSON) + todos sus descendientes (RN-08)
    CREATE TABLE #baja (id_bloque BIGINT NOT NULL PRIMARY KEY);

    ;WITH quitar AS (
        SELECT x.id_bloque
          FROM PORTAL.RADAR_TC_DISENO_BLOQUE x
         WHERE x.id_pagina = @idPagina AND x.activo = 1
           AND (x.id_bloque_padre = @idPadre OR (x.id_bloque_padre IS NULL AND @idPadre IS NULL))
           AND NOT EXISTS (SELECT 1 FROM #b b WHERE b.id = x.id_bloque)
        UNION ALL
        SELECT h.id_bloque
          FROM quitar q
          JOIN PORTAL.RADAR_TC_DISENO_BLOQUE h ON h.id_bloque_padre = q.id_bloque AND h.activo = 1
    )
    INSERT INTO #baja (id_bloque) SELECT DISTINCT id_bloque FROM quitar;

    -- RN-06 · repetidos dentro del lienzo
    SELECT TOP (1) @msg = CONCAT(CASE nivel WHEN 'vista' THEN N'La vista ' WHEN 'seccion' THEN N'La sección ' ELSE N'El grupo ' END,
                                 nombre_ref, CASE nivel WHEN 'grupo' THEN N' ya está colocado' ELSE N' ya está colocada' END, N' en esta página.')
      FROM (
        SELECT b.nivel, b.nombre_ref,
               COUNT(*) OVER (PARTITION BY b.nivel, COALESCE(b.id_vista, b.id_seccion, b.id_gpo)) AS veces
          FROM #b b WHERE b.nivel <> 'contenedor'
      ) r
     WHERE r.veces > 1;
    IF @@ROWCOUNT > 0 THROW 50001, @msg, 1;

    -- RN-06 · contra el resto de la página (excluye lo que se queda en este lienzo y lo que se da de baja)
    SELECT TOP (1) @msg = CONCAT(CASE b.nivel WHEN 'vista' THEN N'La vista ' WHEN 'seccion' THEN N'La sección ' ELSE N'El grupo ' END,
                                 b.nombre_ref, CASE b.nivel WHEN 'grupo' THEN N' ya está colocado' ELSE N' ya está colocada' END, N' en esta página.')
      FROM #b b
      JOIN PORTAL.RADAR_TC_DISENO_BLOQUE x
        ON x.id_pagina = @idPagina AND x.activo = 1
       AND (   (b.id_vista   IS NOT NULL AND x.id_vista       = b.id_vista)
            OR (b.id_seccion IS NOT NULL AND x.id_seccion     = b.id_seccion)
            OR (b.id_gpo     IS NOT NULL AND x.id_gpo_noticia = b.id_gpo))
     WHERE NOT EXISTS (SELECT 1 FROM #b y WHERE y.id = x.id_bloque)
       AND NOT EXISTS (SELECT 1 FROM #baja z WHERE z.id_bloque = x.id_bloque);
    IF @@ROWCOUNT > 0 THROW 50001, @msg, 1;

    -- RN-07 · conexiones: mismo lienzo, sin lazos, sin repetidos (se ignoran en silencio)
    DELETE c FROM #c c
     WHERE c.origen = c.destino
        OR NOT EXISTS (SELECT 1 FROM #b b WHERE b.id = c.origen)
        OR NOT EXISTS (SELECT 1 FROM #b b WHERE b.id = c.destino);

    ;WITH r AS (SELECT ROW_NUMBER() OVER (PARTITION BY origen, destino ORDER BY orden) AS rn FROM #c)
    DELETE FROM r WHERE rn > 1;

    ------------------------------------------------------------------ escritura
    -- Baja lógica de bloques y de sus conexiones
    UPDATE x SET activo = 0, fec_act = @ahora, usr_act = @usuario
      FROM PORTAL.RADAR_TC_DISENO_BLOQUE x JOIN #baja z ON z.id_bloque = x.id_bloque;

    UPDATE c SET activo = 0, fec_act = @ahora, usr_act = @usuario
      FROM PORTAL.RADAR_TC_DISENO_CONEXION c
     WHERE c.id_pagina = @idPagina AND c.activo = 1
       AND (EXISTS (SELECT 1 FROM #baja z WHERE z.id_bloque = c.id_bloque_origen)
         OR EXISTS (SELECT 1 FROM #baja z WHERE z.id_bloque = c.id_bloque_destino));

    -- Actualiza los existentes
    UPDATE x
       SET id_tipo_bloque = b.id_tipo_bloque, id_vista = b.id_vista, id_seccion = b.id_seccion, id_gpo_noticia = b.id_gpo,
           titulo = b.titulo, zona = b.zona, columna_inicio = b.columna_inicio, fila_inicio = b.fila_inicio,
           ancho = b.ancho, alto_px = b.alto_px, orden = b.orden, es_lienzo = b.es_lienzo, oculto_movil = b.oculto_movil,
           color_border = b.color_border, color_background = b.color_background,
           fec_act = @ahora, usr_act = @usuario
      FROM PORTAL.RADAR_TC_DISENO_BLOQUE x
      JOIN #b b ON b.id = x.id_bloque
     WHERE b.id > 0;

    -- Inserta los nuevos y guarda el mapa idTemporal -> idReal
    DECLARE @mapa TABLE (id_temporal BIGINT NOT NULL PRIMARY KEY, id_real BIGINT NOT NULL);

    MERGE PORTAL.RADAR_TC_DISENO_BLOQUE AS tgt
    USING (SELECT * FROM #b WHERE id <= 0) AS src
       ON 1 = 0
    WHEN NOT MATCHED THEN
        INSERT (id_pagina, id_bloque_padre, id_tipo_bloque, id_vista, id_seccion, id_gpo_noticia, titulo, zona,
                columna_inicio, fila_inicio, ancho, alto_px, orden, es_lienzo, oculto_movil, color_border, color_background,
                activo, fec_ini, fec_fin, fec_act, usr_act, fec_crea, usr_crea)
        VALUES (@idPagina, @idPadre, src.id_tipo_bloque, src.id_vista, src.id_seccion, src.id_gpo, src.titulo, src.zona,
                src.columna_inicio, src.fila_inicio, src.ancho, src.alto_px, src.orden, src.es_lienzo, src.oculto_movil,
                src.color_border, src.color_background,
                1, @ahora, '2999-12-31', @ahora, @usuario, @ahora, @usuario)
    OUTPUT src.id, inserted.id_bloque INTO @mapa (id_temporal, id_real);

    -- Reemplaza las conexiones del lienzo
    UPDATE c SET activo = 0, fec_act = @ahora, usr_act = @usuario
      FROM PORTAL.RADAR_TC_DISENO_CONEXION c
     WHERE c.id_pagina = @idPagina AND c.activo = 1
       AND EXISTS (SELECT 1 FROM #b b
                    LEFT JOIN @mapa m ON m.id_temporal = b.id
                   WHERE CASE WHEN b.id > 0 THEN b.id ELSE m.id_real END IN (c.id_bloque_origen, c.id_bloque_destino));

    INSERT INTO PORTAL.RADAR_TC_DISENO_CONEXION
        (id_pagina, id_bloque_origen, id_bloque_destino, etiqueta, orden,
         activo, fec_ini, fec_fin, fec_act, usr_act, fec_crea, usr_crea)
    SELECT @idPagina,
           CASE WHEN c.origen  > 0 THEN c.origen  ELSE mo.id_real END,
           CASE WHEN c.destino > 0 THEN c.destino ELSE md.id_real END,
           c.etiqueta, c.orden,
           1, @ahora, '2999-12-31', @ahora, @usuario, @ahora, @usuario
      FROM #c c
      LEFT JOIN @mapa mo ON mo.id_temporal = c.origen
      LEFT JOIN @mapa md ON md.id_temporal = c.destino;

    COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;

    SELECT CAST(1 AS BIT) AS ok, N'Cambios guardados.' AS mensaje, @ahora AS fec_act,
           (SELECT COUNT(*) FROM #baja) AS bloques_quitados;

    SELECT id_temporal, id_real FROM @mapa ORDER BY id_temporal DESC;
END;
GO

--=============================================================================
-- Foto JSON de la página (borrador actual).
--   La usan PUBLICAR (se guarda como versión) y GET_DISENO (vista previa del
--   borrador), así el render recibe siempre la misma forma.
--=============================================================================
CREATE OR ALTER FUNCTION [PORTAL].[RADAR_FN_DISENO_JSON] (@idPagina BIGINT)
RETURNS NVARCHAR(MAX)
AS
BEGIN
    RETURN (
    SELECT p.id_pagina AS idPagina, p.nombre_pagina AS nombrePagina, p.id_origen AS idOrigen,
           p.id_estructura AS idEstructura, p.id_nivel AS idNivel, p.cve_puesto AS cvePuesto,
           p.columnas, p.ancho_max_px AS anchoMaxPx,
           JSON_QUERY(ISNULL((
               SELECT b.id_bloque AS idBloque, b.id_bloque_padre AS idBloquePadre, b.id_tipo_bloque AS idTipoBloque,
                      t.clave_bloque AS claveBloque, t.nivel,
                      b.id_vista AS idVista, b.id_seccion AS idSeccion, b.id_gpo_noticia AS idGpoNoticia,
                      COALESCE(v.nombre_vista, s.nombre_seccion, g.nombre_gpo_noticia, t.nombre_bloque) AS nombreReferencia,
                      b.titulo, b.zona, b.columna_inicio AS columnaInicio, b.fila_inicio AS filaInicio,
                      b.ancho, b.alto_px AS altoPx, b.orden, b.es_lienzo AS esLienzo, b.oculto_movil AS ocultoMovil,
                      b.color_border AS colorBorder, b.color_background AS colorBackground
                 FROM PORTAL.RADAR_TC_DISENO_BLOQUE b
                 JOIN PORTAL.RADAR_TC_TIPO_BLOQUE t ON t.id_tipo_bloque = b.id_tipo_bloque
                 LEFT JOIN PORTAL.RADAR_TC_VISTA v         ON v.id_vista = b.id_vista
                 LEFT JOIN PORTAL.RADAR_TC_SECCION s       ON s.id_seccion = b.id_seccion
                 LEFT JOIN PORTAL.RADAR_TC_GRUPO_NOTICIA g ON g.id_gpo_noticia = b.id_gpo_noticia
                WHERE b.id_pagina = p.id_pagina AND b.activo = 1
                ORDER BY b.id_bloque_padre, b.zona, b.fila_inicio, b.columna_inicio, b.orden
                  FOR JSON PATH, INCLUDE_NULL_VALUES), N'[]')) AS bloques,
           JSON_QUERY(ISNULL((
               SELECT c.id_conexion AS idConexion, c.id_bloque_origen AS origen, c.id_bloque_destino AS destino,
                      c.etiqueta, c.orden
                 FROM PORTAL.RADAR_TC_DISENO_CONEXION c
                WHERE c.id_pagina = p.id_pagina AND c.activo = 1
                ORDER BY c.orden, c.id_conexion
                  FOR JSON PATH, INCLUDE_NULL_VALUES), N'[]')) AS conexiones
      FROM PORTAL.RADAR_TC_PAGINA p
     WHERE p.id_pagina = @idPagina
       FOR JSON PATH, WITHOUT_ARRAY_WRAPPER, INCLUDE_NULL_VALUES);
END;
GO

--=============================================================================
-- Publicar (Flujo D · RN-09 / RN-10)
--   RS1: ok, num_version, mensaje.
--   RS2: bloques con referencia vencida o inactiva (vacío si se publicó).
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_DISENO_PUBLICAR]
    @idPagina   BIGINT,
    @usuario    VARCHAR(50),
    @comentario NVARCHAR(500)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @msg NVARCHAR(2048), @ahora DATETIME2 = GETDATE(), @json NVARCHAR(MAX),
            @numVersion INT, @idVersion BIGINT;
    DECLARE @errores TABLE (id_bloque BIGINT, titulo NVARCHAR(250), nivel VARCHAR(12), motivo NVARCHAR(200));

    SET @comentario = LTRIM(RTRIM(ISNULL(@comentario, N'')));
    IF @comentario = N''
        THROW 50001, N'El comentario de la publicación es obligatorio.', 1;

    BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE PORTAL.RADAR_TC_PAGINA WITH (UPDLOCK, HOLDLOCK)
       SET bloqueo_usr = @usuario, bloqueo_fec = @ahora
     WHERE id_pagina = @idPagina AND activo = 1
       AND (bloqueo_usr IS NULL OR bloqueo_usr = @usuario OR bloqueo_fec <= DATEADD(MINUTE, -30, @ahora));

    IF @@ROWCOUNT = 0
    BEGIN
        SELECT @msg = CASE WHEN activo = 0 THEN N'La página no existe o está inactiva.'
                           ELSE CONCAT(N'La página la está editando ', bloqueo_usr, N' desde ', FORMAT(bloqueo_fec, 'HH:mm'), N'.') END
          FROM PORTAL.RADAR_TC_PAGINA WHERE id_pagina = @idPagina;
        SET @msg = ISNULL(@msg, N'La página no existe o está inactiva.');
        THROW 50011, @msg, 1;
    END;

    IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_DISENO_BLOQUE WHERE id_pagina = @idPagina AND activo = 1)
        THROW 50001, N'La página no tiene bloques; no hay nada que publicar.', 1;

    -- RN-10 · referencias activas y vigentes
    -- (variable de tabla: sobrevive al ROLLBACK para poder regresar la lista)
    INSERT INTO @errores (id_bloque, titulo, nivel, motivo)
    SELECT b.id_bloque,
           COALESCE(b.titulo, v.nombre_vista, s.nombre_seccion, g.nombre_gpo_noticia) AS titulo,
           t.nivel,
           CASE
             WHEN t.nivel = 'vista'   AND (v.id_vista IS NULL OR v.activo = 0)        THEN N'La vista está inactiva.'
             WHEN t.nivel = 'seccion' AND (s.id_seccion IS NULL OR s.activo = 0)      THEN N'La sección está inactiva.'
             WHEN t.nivel = 'grupo'   AND (g.id_gpo_noticia IS NULL OR g.activo = 0)  THEN N'El grupo está inactivo.'
             ELSE N'La referencia está fuera de vigencia.'
           END AS motivo
      FROM PORTAL.RADAR_TC_DISENO_BLOQUE b
      JOIN PORTAL.RADAR_TC_TIPO_BLOQUE t ON t.id_tipo_bloque = b.id_tipo_bloque
      LEFT JOIN PORTAL.RADAR_TC_VISTA v         ON v.id_vista = b.id_vista
      LEFT JOIN PORTAL.RADAR_TC_SECCION s       ON s.id_seccion = b.id_seccion
      LEFT JOIN PORTAL.RADAR_TC_GRUPO_NOTICIA g ON g.id_gpo_noticia = b.id_gpo_noticia
     WHERE b.id_pagina = @idPagina AND b.activo = 1
       AND (
            (t.nivel = 'vista'   AND (v.id_vista IS NULL OR v.activo = 0 OR v.fec_ini > @ahora OR ISNULL(v.fec_fin, '2999-12-31') < @ahora))
         OR (t.nivel = 'seccion' AND (s.id_seccion IS NULL OR s.activo = 0 OR s.fec_ini > @ahora OR ISNULL(s.fec_fin, '2999-12-31') < @ahora))
         OR (t.nivel = 'grupo'   AND (g.id_gpo_noticia IS NULL OR g.activo = 0 OR g.fec_ini > @ahora OR ISNULL(g.fec_fin, '2999-12-31') < @ahora))
       );

    IF EXISTS (SELECT 1 FROM @errores)
    BEGIN
        ROLLBACK TRANSACTION;
        SELECT CAST(0 AS BIT) AS ok, CAST(NULL AS INT) AS num_version,
               N'No se puede publicar: hay bloques con referencia vencida o inactiva.' AS mensaje;
        SELECT id_bloque, titulo, nivel, motivo FROM @errores ORDER BY id_bloque;
        RETURN;
    END;

    -- Foto JSON de toda la página
    SET @json = PORTAL.RADAR_FN_DISENO_JSON(@idPagina);

    SELECT @numVersion = ISNULL(MAX(num_version), 0) + 1
      FROM PORTAL.RADAR_TC_DISENO_VERSION WHERE id_pagina = @idPagina;

    UPDATE PORTAL.RADAR_TC_DISENO_VERSION
       SET es_publicada = 0, fec_act = @ahora, usr_act = @usuario
     WHERE id_pagina = @idPagina AND es_publicada = 1;

    INSERT INTO PORTAL.RADAR_TC_DISENO_VERSION
        (id_pagina, num_version, diseno_json, comentario, es_publicada,
         activo, fec_ini, fec_fin, fec_act, usr_act, fec_crea, usr_crea)
    VALUES
        (@idPagina, @numVersion, @json, @comentario, 1,
         1, @ahora, '2999-12-31', @ahora, @usuario, @ahora, @usuario);

    SET @idVersion = SCOPE_IDENTITY();

    UPDATE PORTAL.RADAR_TC_PAGINA
       SET id_version_publicada = @idVersion, fec_act = @ahora, usr_act = @usuario
     WHERE id_pagina = @idPagina;

    COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;

    SELECT CAST(1 AS BIT) AS ok, @numVersion AS num_version,
           CONCAT(N'Diseño publicado (versión ', @numVersion, N').') AS mensaje;
    SELECT CAST(NULL AS BIGINT) AS id_bloque, CAST(NULL AS NVARCHAR(250)) AS titulo,
           CAST(NULL AS VARCHAR(12)) AS nivel, CAST(NULL AS NVARCHAR(200)) AS motivo
     WHERE 1 = 0;
END;
GO

--=============================================================================
-- Historial de versiones (P3)
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_DISENO_GET_VERSIONES]
    @idPagina BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT v.id_version, v.num_version, v.fec_crea, v.usr_crea, v.comentario, v.es_publicada,
           (SELECT COUNT(*) FROM OPENJSON(v.diseno_json, '$.bloques')) AS total_bloques
      FROM PORTAL.RADAR_TC_DISENO_VERSION v WITH (NOLOCK)
     WHERE v.id_pagina = @idPagina AND v.activo = 1
     ORDER BY v.num_version DESC;
END;
GO

--=============================================================================
-- Restaurar una versión como borrador (P3 · RN-12)
--   Reemplaza el borrador completo por la foto; no publica.
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_DISENO_RESTAURAR]
    @idPagina   BIGINT,
    @numVersion INT,
    @usuario    VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @msg NVARCHAR(2048), @ahora DATETIME2 = GETDATE(), @json NVARCHAR(MAX);

    SELECT @json = diseno_json
      FROM PORTAL.RADAR_TC_DISENO_VERSION
     WHERE id_pagina = @idPagina AND num_version = @numVersion AND activo = 1;

    IF @json IS NULL
        THROW 50001, N'La versión solicitada no existe.', 1;

    BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE PORTAL.RADAR_TC_PAGINA WITH (UPDLOCK, HOLDLOCK)
       SET bloqueo_usr = @usuario, bloqueo_fec = @ahora, fec_act = @ahora, usr_act = @usuario
     WHERE id_pagina = @idPagina AND activo = 1
       AND (bloqueo_usr IS NULL OR bloqueo_usr = @usuario OR bloqueo_fec <= DATEADD(MINUTE, -30, @ahora));

    IF @@ROWCOUNT = 0
    BEGIN
        SELECT @msg = CASE WHEN activo = 0 THEN N'La página no existe o está inactiva.'
                           ELSE CONCAT(N'La página la está editando ', bloqueo_usr, N' desde ', FORMAT(bloqueo_fec, 'HH:mm'), N'.') END
          FROM PORTAL.RADAR_TC_PAGINA WHERE id_pagina = @idPagina;
        SET @msg = ISNULL(@msg, N'La página no existe o está inactiva.');
        THROW 50011, @msg, 1;
    END;

    SELECT j.*
      INTO #r
      FROM OPENJSON(@json, '$.bloques')
      WITH (
        idBloque        BIGINT, idBloquePadre BIGINT, idTipoBloque INT,
        idVista         BIGINT, idSeccion     BIGINT, idGpoNoticia BIGINT,
        titulo          NVARCHAR(150), zona VARCHAR(10),
        columnaInicio   TINYINT, filaInicio INT, ancho TINYINT, altoPx INT, orden INT,
        esLienzo        BIT, ocultoMovil BIT, colorBorder VARCHAR(20), colorBackground VARCHAR(20)
      ) j;

    -- Baja de todo el borrador actual
    UPDATE PORTAL.RADAR_TC_DISENO_BLOQUE SET activo = 0, fec_act = @ahora, usr_act = @usuario
     WHERE id_pagina = @idPagina AND activo = 1;

    UPDATE PORTAL.RADAR_TC_DISENO_CONEXION SET activo = 0, fec_act = @ahora, usr_act = @usuario
     WHERE id_pagina = @idPagina AND activo = 1;

    -- Inserta la foto con ids nuevos y re-enlaza padres y conexiones
    DECLARE @mapa TABLE (id_viejo BIGINT NOT NULL PRIMARY KEY, id_real BIGINT NOT NULL);

    MERGE PORTAL.RADAR_TC_DISENO_BLOQUE AS tgt
    USING #r AS src ON 1 = 0
    WHEN NOT MATCHED THEN
        INSERT (id_pagina, id_bloque_padre, id_tipo_bloque, id_vista, id_seccion, id_gpo_noticia, titulo, zona,
                columna_inicio, fila_inicio, ancho, alto_px, orden, es_lienzo, oculto_movil, color_border, color_background,
                activo, fec_ini, fec_fin, fec_act, usr_act, fec_crea, usr_crea)
        VALUES (@idPagina, NULL, src.idTipoBloque, src.idVista, src.idSeccion, src.idGpoNoticia, src.titulo, src.zona,
                src.columnaInicio, src.filaInicio, src.ancho, src.altoPx, ISNULL(src.orden, 0), ISNULL(src.esLienzo, 0),
                ISNULL(src.ocultoMovil, 0), src.colorBorder, src.colorBackground,
                1, @ahora, '2999-12-31', @ahora, @usuario, @ahora, @usuario)
    OUTPUT src.idBloque, inserted.id_bloque INTO @mapa (id_viejo, id_real);

    UPDATE x SET id_bloque_padre = mp.id_real
      FROM PORTAL.RADAR_TC_DISENO_BLOQUE x
      JOIN @mapa m  ON m.id_real = x.id_bloque
      JOIN #r r     ON r.idBloque = m.id_viejo
      JOIN @mapa mp ON mp.id_viejo = r.idBloquePadre;

    INSERT INTO PORTAL.RADAR_TC_DISENO_CONEXION
        (id_pagina, id_bloque_origen, id_bloque_destino, etiqueta, orden,
         activo, fec_ini, fec_fin, fec_act, usr_act, fec_crea, usr_crea)
    SELECT @idPagina, mo.id_real, md.id_real, j.etiqueta, ISNULL(j.orden, 0),
           1, @ahora, '2999-12-31', @ahora, @usuario, @ahora, @usuario
      FROM OPENJSON(@json, '$.conexiones')
      WITH (origen BIGINT, destino BIGINT, etiqueta NVARCHAR(100), orden INT) j
      JOIN @mapa mo ON mo.id_viejo = j.origen
      JOIN @mapa md ON md.id_viejo = j.destino;

    COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;

    SELECT CAST(1 AS BIT) AS ok, CONCAT(N'Versión ', @numVersion, N' cargada como borrador.') AS mensaje;
END;
GO

--=============================================================================
-- Duplicar una página para otro puesto / estructura (P1)
--   Copia el BORRADOR actual (bloques y conexiones). La copia nace sin publicar.
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_DISENO_DUPLICAR_PAGINA]
    @idPagina     BIGINT,
    @nombre       NVARCHAR(150),
    @idEstructura BIGINT = NULL,
    @idNivel      BIGINT = NULL,
    @cvePuesto    INT    = 0,
    @usuario      VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @ahora DATETIME2 = GETDATE(), @idNueva BIGINT, @idOrigen BIGINT, @desc NVARCHAR(500), @anchoMax INT;

    SELECT @idOrigen = id_origen, @desc = desc_pagina, @anchoMax = ancho_max_px
      FROM PORTAL.RADAR_TC_PAGINA WHERE id_pagina = @idPagina AND activo = 1;

    IF @idOrigen IS NULL
        THROW 50002, N'La página no existe o está inactiva.', 1;

    SET @nombre    = LTRIM(RTRIM(ISNULL(@nombre, N'')));
    SET @cvePuesto = ISNULL(@cvePuesto, 0);
    IF @nombre = N''
        THROW 50001, N'El nombre de la página es obligatorio.', 1;

    BEGIN TRY
    BEGIN TRANSACTION;

    -- (Se repite aquí la validación de RADAR_SP_DISENO_SET_PAGINA porque
    --  SQL Server no permite anidar INSERT ... EXEC.)
    IF EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_PAGINA
                WHERE activo = 1 AND id_origen = @idOrigen
                  AND ((id_estructura = @idEstructura) OR (id_estructura IS NULL AND @idEstructura IS NULL))
                  AND ((id_nivel = @idNivel) OR (id_nivel IS NULL AND @idNivel IS NULL))
                  AND cve_puesto = @cvePuesto)
        THROW 50001, N'Ya existe una página para ese origen, estructura y puesto.', 1;

    INSERT INTO PORTAL.RADAR_TC_PAGINA
        (id_origen, id_estructura, id_nivel, cve_puesto, nombre_pagina, desc_pagina, ancho_max_px,
         activo, fec_ini, fec_fin, fec_act, usr_act, fec_crea, usr_crea)
    VALUES
        (@idOrigen, @idEstructura, @idNivel, @cvePuesto, @nombre, @desc, @anchoMax,
         1, @ahora, '2999-12-31', @ahora, @usuario, @ahora, @usuario);

    SET @idNueva = SCOPE_IDENTITY();

    SELECT * INTO #src FROM PORTAL.RADAR_TC_DISENO_BLOQUE WHERE id_pagina = @idPagina AND activo = 1;

    DECLARE @mapa TABLE (id_viejo BIGINT NOT NULL PRIMARY KEY, id_real BIGINT NOT NULL);

    MERGE PORTAL.RADAR_TC_DISENO_BLOQUE AS tgt
    USING #src AS src ON 1 = 0
    WHEN NOT MATCHED THEN
        INSERT (id_pagina, id_bloque_padre, id_tipo_bloque, id_vista, id_seccion, id_gpo_noticia, titulo, zona,
                columna_inicio, fila_inicio, ancho, alto_px, orden, es_lienzo, oculto_movil, color_border, color_background,
                activo, fec_ini, fec_fin, fec_act, usr_act, fec_crea, usr_crea)
        VALUES (@idNueva, NULL, src.id_tipo_bloque, src.id_vista, src.id_seccion, src.id_gpo_noticia, src.titulo, src.zona,
                src.columna_inicio, src.fila_inicio, src.ancho, src.alto_px, src.orden, src.es_lienzo, src.oculto_movil,
                src.color_border, src.color_background,
                1, @ahora, '2999-12-31', @ahora, @usuario, @ahora, @usuario)
    OUTPUT src.id_bloque, inserted.id_bloque INTO @mapa (id_viejo, id_real);

    UPDATE x SET id_bloque_padre = mp.id_real
      FROM PORTAL.RADAR_TC_DISENO_BLOQUE x
      JOIN @mapa m  ON m.id_real = x.id_bloque
      JOIN #src s   ON s.id_bloque = m.id_viejo
      JOIN @mapa mp ON mp.id_viejo = s.id_bloque_padre;

    INSERT INTO PORTAL.RADAR_TC_DISENO_CONEXION
        (id_pagina, id_bloque_origen, id_bloque_destino, etiqueta, orden,
         activo, fec_ini, fec_fin, fec_act, usr_act, fec_crea, usr_crea)
    SELECT @idNueva, mo.id_real, md.id_real, c.etiqueta, c.orden,
           1, @ahora, '2999-12-31', @ahora, @usuario, @ahora, @usuario
      FROM PORTAL.RADAR_TC_DISENO_CONEXION c
      JOIN @mapa mo ON mo.id_viejo = c.id_bloque_origen
      JOIN @mapa md ON md.id_viejo = c.id_bloque_destino
     WHERE c.id_pagina = @idPagina AND c.activo = 1;

    COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;

    SELECT id_pagina, id_origen, id_estructura, id_nivel, cve_puesto, nombre_pagina, desc_pagina, ancho_max_px
      FROM PORTAL.RADAR_TC_PAGINA WHERE id_pagina = @idNueva;
END;
GO

--=============================================================================
-- JSON publicado de una página (render y P4)
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_DISENO_GET_PUBLICADO]
    @idPagina BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT p.id_pagina, v.id_version, v.num_version, v.fec_crea AS fec_publicacion, v.diseno_json
      FROM PORTAL.RADAR_TC_PAGINA p WITH (NOLOCK)
      JOIN PORTAL.RADAR_TC_DISENO_VERSION v WITH (NOLOCK) ON v.id_version = p.id_version_publicada
     WHERE p.id_pagina = @idPagina AND p.activo = 1;
END;
GO

--=============================================================================
-- Qué página ve cada persona (sección 10.3, reemplaza RN-13)
--   Con el usuario efectivo (emulado o real) se busca la variante publicada
--   más específica:
--     1. Estructura + puesto
--     2. Estructura + nivel del puesto
--     3. Estructura sola
--     4. Puesto sin estructura (compatibilidad con la RN-13 original)
--     5. Página general
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_DISENO_GET_PAGINA_USUARIO]
    @idOrigen     BIGINT,
    @idEstructura BIGINT = NULL,
    @idNivel      BIGINT = NULL,
    @cvePuesto    INT    = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @hoy DATETIME2 = GETDATE();

    SELECT TOP (1) p.id_pagina, v.id_version, v.num_version, v.diseno_json,
           CASE
             WHEN p.id_estructura = @idEstructura AND p.cve_puesto = @cvePuesto                         THEN 1
             WHEN p.id_estructura = @idEstructura AND p.id_nivel = @idNivel AND p.cve_puesto = 0        THEN 2
             WHEN p.id_estructura = @idEstructura AND p.id_nivel IS NULL AND p.cve_puesto = 0           THEN 3
             WHEN p.id_estructura IS NULL AND p.id_nivel IS NULL AND p.cve_puesto = @cvePuesto           THEN 4
             ELSE 5
           END AS especificidad
      FROM PORTAL.RADAR_TC_PAGINA p WITH (NOLOCK)
      JOIN PORTAL.RADAR_TC_DISENO_VERSION v WITH (NOLOCK) ON v.id_version = p.id_version_publicada
     WHERE p.activo = 1
       AND p.id_origen = @idOrigen
       AND p.fec_ini <= @hoy AND ISNULL(p.fec_fin, '2999-12-31') >= @hoy
       AND (
            (p.id_estructura = @idEstructura AND p.cve_puesto = @cvePuesto)
         OR (p.id_estructura = @idEstructura AND p.id_nivel = @idNivel AND p.cve_puesto = 0)
         OR (p.id_estructura = @idEstructura AND p.id_nivel IS NULL AND p.cve_puesto = 0)
         OR (p.id_estructura IS NULL AND p.id_nivel IS NULL AND p.cve_puesto = @cvePuesto)
         OR (p.id_estructura IS NULL AND p.id_nivel IS NULL AND p.cve_puesto = 0)
       )
     ORDER BY especificidad;
END;
GO

--=============================================================================
-- Catálogos para la pantalla P1 (Nueva página / Duplicar)
--   RS1: orígenes activos.  RS2: puestos activos.
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_DISENO_CATALOGOS]
AS
BEGIN
    SET NOCOUNT ON;

    SELECT id_origen, nombre_origen
      FROM PORTAL.RADAR_TC_ORIGEN WITH (NOLOCK)
     WHERE activo = 1
     ORDER BY nombre_origen;

    -- Puestos de la sección 10 (no depende del catálogo RADAR_TC_PUESTO de los ejemplos v16)
    SELECT clave_puesto, MIN(nombre_puesto) AS nombre_puesto
      FROM PORTAL.RADAR_TC_ESTRUCTURA_PUESTO WITH (NOLOCK)
     WHERE activo = 1
     GROUP BY clave_puesto
     ORDER BY MIN(nombre_puesto);

    -- Sección 10: variantes por estructura + nivel + puesto
    SELECT id_estructura, nombre_estructura FROM PORTAL.RADAR_TC_ESTRUCTURA WITH (NOLOCK)
     WHERE activo = 1 AND es_staff = 0 ORDER BY posicion;

    SELECT id_nivel, nombre_nivel FROM PORTAL.RADAR_TC_NIVEL WITH (NOLOCK)
     WHERE activo = 1 ORDER BY orden;

    SELECT id_estructura, clave_puesto, nombre_puesto, id_nivel
      FROM PORTAL.RADAR_TC_ESTRUCTURA_PUESTO WITH (NOLOCK)
     WHERE activo = 1 ORDER BY id_estructura, posicion;
END;
GO

--=============================================================================
-- Diseño para la vista previa (P4) y "Ver" del historial (P3)
--   @numVersion NULL -> borrador actual (lo mismo que se publicaría).
--   @numVersion N    -> foto guardada de la versión N.
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_DISENO_GET_DISENO]
    @idPagina   BIGINT,
    @numVersion INT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_PAGINA WHERE id_pagina = @idPagina AND activo = 1)
        THROW 50002, N'La página no existe o está inactiva.', 1;

    IF @numVersion IS NULL
    BEGIN
        SELECT @idPagina AS id_pagina, CAST(NULL AS BIGINT) AS id_version, CAST(NULL AS INT) AS num_version,
               PORTAL.RADAR_FN_DISENO_JSON(@idPagina) AS diseno_json;
        RETURN;
    END;

    IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_DISENO_VERSION
                    WHERE id_pagina = @idPagina AND num_version = @numVersion AND activo = 1)
        THROW 50001, N'La versión solicitada no existe.', 1;

    SELECT id_pagina, id_version, num_version, diseno_json
      FROM PORTAL.RADAR_TC_DISENO_VERSION WITH (NOLOCK)
     WHERE id_pagina = @idPagina AND num_version = @numVersion AND activo = 1;
END;
GO

--=============================================================================
-- Empleados para "Ver como" en la vista previa (P4)
--   Desde 3 caracteres por registro, nombre, clave de promotor, sucursal o puesto;
--   máximo 20 resultados; una fila por persona y estructura.
--   Con @registro (+ @idEstructura) regresa esa persona.
--
--   Fuente: RADAR_TC_EMPLEADO_PLANTILLA (sección 10). Mientras la plantilla
--   esté vacía, usa RADAR_TC_USUARIO (sin nombre ni estructura).
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_DISENO_BUSCA_EMPLEADO]
    @texto        NVARCHAR(50) = NULL,
    @registro     INT          = NULL,
    @idEstructura BIGINT       = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @texto = LTRIM(RTRIM(ISNULL(@texto, N'')));

    DECLARE @r TABLE (registro INT, nombre NVARCHAR(200), id_estructura BIGINT, nombre_estructura NVARCHAR(100),
                      id_nivel BIGINT, cve_puesto INT, nombre_puesto NVARCHAR(150), cencos INT, sucursal NVARCHAR(150), posicion INT);

    IF @registro IS NULL AND LEN(@texto) < 3
    BEGIN
        SELECT registro, nombre, id_estructura, nombre_estructura, id_nivel, cve_puesto, nombre_puesto, cencos, sucursal FROM @r;
        RETURN;
    END;

    DECLARE @patron NVARCHAR(60) = REPLACE(REPLACE(REPLACE(@texto, N'[', N'[[]'), N'%', N'[%]'), N'_', N'[_]');

    IF EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA WHERE activo = 1)
        INSERT INTO @r
        SELECT TOP (20) p.registro, p.nombre, p.id_estructura, e.nombre_estructura, ep.id_nivel,
               p.clave_puesto, COALESCE(ep.nombre_puesto, pu.nombre_puesto), p.cencos, p.sucursal, e.posicion
          FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA p WITH (NOLOCK)
          JOIN PORTAL.RADAR_TC_ESTRUCTURA e WITH (NOLOCK) ON e.id_estructura = p.id_estructura
          LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA_PUESTO ep WITH (NOLOCK)
                 ON ep.id_estructura = p.id_estructura AND ep.clave_puesto = p.clave_puesto AND ep.activo = 1
          OUTER APPLY (SELECT TOP (1) cp.nombre_puesto FROM PORTAL.RADAR_TC_ESTRUCTURA_PUESTO cp WITH (NOLOCK)
                    WHERE cp.clave_puesto = p.clave_puesto ORDER BY cp.activo DESC, cp.id_estructura_puesto) pu
         WHERE p.activo = 1
           AND (
                (@registro IS NOT NULL AND p.registro = @registro AND (@idEstructura IS NULL OR p.id_estructura = @idEstructura))
             OR (@registro IS NULL AND (
                    CONVERT(NVARCHAR(20), p.registro) LIKE @patron + N'%'
                 OR p.nombre COLLATE Latin1_General_CI_AI LIKE N'%' + @patron + N'%'
                 OR p.clave_promotor LIKE @patron + N'%'
                 OR p.sucursal COLLATE Latin1_General_CI_AI LIKE N'%' + @patron + N'%'
                 OR CONVERT(NVARCHAR(20), p.clave_puesto) LIKE @patron + N'%'
                 OR COALESCE(ep.nombre_puesto, pu.nombre_puesto) COLLATE Latin1_General_CI_AI LIKE N'%' + @patron + N'%'))
           )
         ORDER BY p.nombre, e.posicion;
    ELSE
        INSERT INTO @r
        SELECT TOP (20) u.registro, NULL, NULL, NULL, NULL, u.cve_puesto, p.nombre_puesto, u.cencos, NULL, 0
          FROM PORTAL.RADAR_TC_USUARIO u WITH (NOLOCK)
          OUTER APPLY (SELECT TOP (1) cp.nombre_puesto FROM PORTAL.RADAR_TC_ESTRUCTURA_PUESTO cp WITH (NOLOCK)
                    WHERE cp.clave_puesto = u.cve_puesto ORDER BY cp.activo DESC, cp.id_estructura_puesto) p
         WHERE u.activo = 1
           AND u.registro IS NOT NULL
           AND (u.fec_fin IS NULL OR u.fec_fin >= GETDATE())
           AND (
                (@registro IS NOT NULL AND u.registro = @registro)
             OR (@registro IS NULL AND (
                    CONVERT(NVARCHAR(20), u.registro) LIKE @patron + N'%'
                 OR CONVERT(NVARCHAR(20), u.cencos)   LIKE @patron + N'%'
                 OR CONVERT(NVARCHAR(20), u.cve_puesto) LIKE @patron + N'%'
                 OR p.nombre_puesto LIKE N'%' + @patron + N'%'))
           )
         ORDER BY u.registro;

    SELECT registro, nombre, id_estructura, nombre_estructura, id_nivel, cve_puesto, nombre_puesto, cencos, sucursal
      FROM @r ORDER BY ISNULL(nombre, N''), posicion, registro;
END;
GO
