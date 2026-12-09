--=============================================================================
-- RADAR · P8 · Versionamiento, publicación y roles
--
-- 2. Versionamiento y publicación
--   a. Una versión de página (RADAR_TC_DISENO_VERSION) guarda el LAYOUT (bloques y
--      conexiones). Desde este script además guarda una foto del contenido al que
--      apunta (vistas, secciones y grupos con su estado) y la población objetivo.
--      El contenido (vistas, secciones, grupos, noticias y acciones) se publica con
--      su propio historial: RADAR_TC_PUBLICACION_CONTENIDO.
--   c. Lo que se cambia en el administrador de noticias queda como CAMBIO PENDIENTE
--      (RADAR_TC_CAMBIO_CONTENIDO) y no toca producción hasta publicarlo.
--      Lo nuevo que todavía no se usa (una vista, sección, grupo, plantilla o acción
--      recién creada) se crea directo: nada publicado la usa. Una noticia nueva nace
--      inactiva y se activa al publicar.
--   d. Activar, desactivar y reemplazar (modificar) también quedan pendientes.
--   e. Antes de publicar: resumen de cambios, población y conflictos (elementos
--      faltantes, acciones rotas). Lo mismo al restaurar una versión anterior.
--   b. Al publicar se confirma la población objetivo.
--
-- 3. Seguridad y administración
--   Roles RADAR_TC_ROL: ADMIN (todo y publica), STAFF (edita contenido y páginas,
--   no publica), GESTOR (solo noticias de los grupos que tenga asignados).
--   Al final: los primeros administradores (lista @administradores). Cámbiala antes
--   de ejecutar en una instalación nueva.
--
-- Errores de negocio:
--   50120  Falta un dato del rol (usuario, rol).
--   50121  Esa persona ya tiene ese rol activo.
--   50122  El gestor de grupos necesita al menos un grupo activo.
--   50123  No puedes quitarte a ti mismo el rol de administrador.
--   50130  No hay cambios pendientes para publicar.
--   50131  Falta confirmar la población objetivo.
--   50132  Hay conflictos que impiden publicar.
--   50133  El cambio ya no está pendiente.
--
-- Requiere 01-07. SQL Server 2017+ (STRING_AGG). Se puede ejecutar varias veces.
--=============================================================================

-- USE [INT_COMER]
-- GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

--=============================================================================
-- Tablas
--=============================================================================
IF OBJECT_ID(N'[PORTAL].[RADAR_TC_PUBLICACION_CONTENIDO]', N'U') IS NULL
BEGIN
    CREATE TABLE [PORTAL].[RADAR_TC_PUBLICACION_CONTENIDO](
        [id_publicacion]  BIGINT IDENTITY(1,1) NOT NULL,
        [comentario]      NVARCHAR(500)  NOT NULL,
        [total_cambios]   INT            NOT NULL,
        [personas]        INT            NULL,
        [id_pagina]       BIGINT         NULL,          -- si se publicó junto con una página
        [resumen_json]    NVARCHAR(MAX)  NULL,
        [fec_crea]        DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_PUBLICACION_CONTENIDO_fec_crea] DEFAULT (GETDATE()),
        [usr_crea]        VARCHAR(50)    NOT NULL,
        CONSTRAINT [PK_RADAR_TC_PUBLICACION_CONTENIDO] PRIMARY KEY CLUSTERED ([id_publicacion] ASC),
        CONSTRAINT [CK_RADAR_TC_PUBLICACION_CONTENIDO_comentario] CHECK (LEN(LTRIM(RTRIM([comentario]))) > 0)
    );
END;
GO

IF OBJECT_ID(N'[PORTAL].[RADAR_TC_CAMBIO_CONTENIDO]', N'U') IS NULL
BEGIN
    CREATE TABLE [PORTAL].[RADAR_TC_CAMBIO_CONTENIDO](
        [id_cambio]       BIGINT IDENTITY(1,1) NOT NULL,
        [tipo]            VARCHAR(20)    NOT NULL,      -- vista, seccion, grupo, plantilla, tipo_objeto, objeto, noticia
        [id_elemento]     BIGINT         NULL,          -- NULL en 'accion' (lote de noticias)
        [operacion]       VARCHAR(12)    NOT NULL,
        [nombre]          NVARCHAR(250)  NULL,          -- cómo se llama el elemento (para el resumen)
        [detalle]         NVARCHAR(2000) NULL,          -- qué cambia, en palabras ("Nombre: A → B")
        [datos_json]      NVARCHAR(MAX)  NULL,          -- lo que se aplicará al publicar
        [estado]          VARCHAR(12)    NOT NULL CONSTRAINT [DF_RADAR_TC_CAMBIO_CONTENIDO_estado] DEFAULT ('pendiente'),
        [id_publicacion]  BIGINT         NULL,
        [fec_act]         DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_CAMBIO_CONTENIDO_fec_act]  DEFAULT (GETDATE()),
        [usr_act]         VARCHAR(50)    NULL,
        [fec_crea]        DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_CAMBIO_CONTENIDO_fec_crea] DEFAULT (GETDATE()),
        [usr_crea]        VARCHAR(50)    NOT NULL,
        CONSTRAINT [PK_RADAR_TC_CAMBIO_CONTENIDO] PRIMARY KEY CLUSTERED ([id_cambio] ASC),
        CONSTRAINT [CK_RADAR_TC_CAMBIO_CONTENIDO_tipo]
            CHECK ([tipo] IN ('vista','seccion','grupo','plantilla','tipo_objeto','objeto','noticia')),
        -- nuevo: ya creado y sin usar (solo informativo) · crear: noticia que nace inactiva
        CONSTRAINT [CK_RADAR_TC_CAMBIO_CONTENIDO_operacion]
            CHECK ([operacion] IN ('nuevo','crear','modificar','activar','desactivar','accion')),
        CONSTRAINT [CK_RADAR_TC_CAMBIO_CONTENIDO_estado]
            CHECK ([estado] IN ('pendiente','publicado','descartado')),
        CONSTRAINT [CK_RADAR_TC_CAMBIO_CONTENIDO_json] CHECK ([datos_json] IS NULL OR ISJSON([datos_json]) = 1)
    );
END;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_RADAR_CAMBIO_CONTENIDO_pendiente'
               AND object_id = OBJECT_ID(N'PORTAL.RADAR_TC_CAMBIO_CONTENIDO'))
    CREATE NONCLUSTERED INDEX [IX_RADAR_CAMBIO_CONTENIDO_pendiente]
    ON [PORTAL].[RADAR_TC_CAMBIO_CONTENIDO] ([tipo], [id_elemento])
    INCLUDE ([operacion], [datos_json])
    WHERE [estado] = 'pendiente';
GO

-- Foto del contenido y población en cada versión publicada (2a, 2b)
IF COL_LENGTH(N'PORTAL.RADAR_TC_DISENO_VERSION', N'contenido_json') IS NULL
    ALTER TABLE [PORTAL].[RADAR_TC_DISENO_VERSION] ADD [contenido_json] NVARCHAR(MAX) NULL;
GO
IF COL_LENGTH(N'PORTAL.RADAR_TC_DISENO_VERSION', N'poblacion') IS NULL
    ALTER TABLE [PORTAL].[RADAR_TC_DISENO_VERSION] ADD [poblacion] INT NULL;
GO
IF COL_LENGTH(N'PORTAL.RADAR_TC_DISENO_VERSION', N'resumen_json') IS NULL
    ALTER TABLE [PORTAL].[RADAR_TC_DISENO_VERSION] ADD [resumen_json] NVARCHAR(MAX) NULL;
GO

-- Roles (3a, 3b)
IF OBJECT_ID(N'[PORTAL].[RADAR_TC_ROL]', N'U') IS NULL
BEGIN
    CREATE TABLE [PORTAL].[RADAR_TC_ROL](
        [id_rol]      INT            NOT NULL,
        [clave_rol]   VARCHAR(20)    NOT NULL,
        [nombre_rol]  NVARCHAR(100)  NOT NULL,
        [desc_rol]    NVARCHAR(500)  NOT NULL,
        [activo]      BIT            NOT NULL CONSTRAINT [DF_RADAR_TC_ROL_activo]   DEFAULT (1),
        [fec_act]     DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_ROL_fec_act]  DEFAULT (GETDATE()),
        [usr_act]     VARCHAR(50)    NULL,
        CONSTRAINT [PK_RADAR_TC_ROL] PRIMARY KEY CLUSTERED ([id_rol] ASC),
        CONSTRAINT [UQ_RADAR_TC_ROL_clave] UNIQUE ([clave_rol])
    );
END;
GO

MERGE PORTAL.RADAR_TC_ROL AS t
USING (VALUES
    (1, 'ADMIN',  N'Administrador RADAR',
        N'Todo: páginas, contenido, permisos de emulación, carga de plantilla y roles. Es el único que publica.'),
    (2, 'STAFF',  N'Staff de contenidos',
        N'Crea y modifica páginas, vistas, secciones, grupos, noticias, plantillas y acciones. Sus cambios quedan pendientes hasta que un administrador los publica.'),
    (3, 'GESTOR', N'Gestor de grupos de noticias',
        N'Solo crea, modifica, activa y desactiva noticias (y su acción) de los grupos que tenga asignados. No cambia la estructura ni publica.')
) AS s (id_rol, clave_rol, nombre_rol, desc_rol)
ON t.id_rol = s.id_rol
WHEN MATCHED THEN UPDATE SET clave_rol = s.clave_rol, nombre_rol = s.nombre_rol, desc_rol = s.desc_rol
WHEN NOT MATCHED THEN INSERT (id_rol, clave_rol, nombre_rol, desc_rol) VALUES (s.id_rol, s.clave_rol, s.nombre_rol, s.desc_rol);
GO

IF OBJECT_ID(N'[PORTAL].[RADAR_TC_USUARIO_ROL]', N'U') IS NULL
BEGIN
    CREATE TABLE [PORTAL].[RADAR_TC_USUARIO_ROL](
        [id_usuario_rol] BIGINT IDENTITY(1,1) NOT NULL,
        [usuario]        VARCHAR(50)    NOT NULL,       -- como llega en User.Identity.Name (o solo el registro)
        [nombre]         NVARCHAR(200)  NULL,
        [id_rol]         INT            NOT NULL,
        [comentario]     NVARCHAR(500)  NULL,
        [activo]         BIT            NOT NULL CONSTRAINT [DF_RADAR_TC_USUARIO_ROL_activo]   DEFAULT (1),
        [fec_ini]        DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_USUARIO_ROL_fec_ini]  DEFAULT (GETDATE()),
        [fec_fin]        DATETIME2(7)   NULL     CONSTRAINT [DF_RADAR_TC_USUARIO_ROL_fec_fin]  DEFAULT ('2999-12-31'),
        [fec_act]        DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_USUARIO_ROL_fec_act]  DEFAULT (GETDATE()),
        [usr_act]        VARCHAR(50)    NULL,
        [fec_crea]       DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_USUARIO_ROL_fec_crea] DEFAULT (GETDATE()),
        [usr_crea]       VARCHAR(50)    NOT NULL,
        CONSTRAINT [PK_RADAR_TC_USUARIO_ROL] PRIMARY KEY CLUSTERED ([id_usuario_rol] ASC),
        CONSTRAINT [CK_RADAR_TC_USUARIO_ROL_fechas] CHECK ([fec_fin] >= [fec_ini]),
        CONSTRAINT [CK_RADAR_TC_USUARIO_ROL_usuario] CHECK (LEN(LTRIM(RTRIM([usuario]))) > 0)
    );
END;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UQ_RADAR_USUARIO_ROL_activo'
               AND object_id = OBJECT_ID(N'PORTAL.RADAR_TC_USUARIO_ROL'))
    CREATE UNIQUE NONCLUSTERED INDEX [UQ_RADAR_USUARIO_ROL_activo]
    ON [PORTAL].[RADAR_TC_USUARIO_ROL] ([usuario], [id_rol])
    WHERE [activo] = 1;
GO

IF OBJECT_ID(N'[PORTAL].[RADAR_TC_USUARIO_ROL_GRUPO]', N'U') IS NULL
BEGIN
    CREATE TABLE [PORTAL].[RADAR_TC_USUARIO_ROL_GRUPO](
        [id_usuario_rol] BIGINT        NOT NULL,
        [id_gpo_noticia] BIGINT        NOT NULL,
        [fec_crea]       DATETIME2(7)  NOT NULL CONSTRAINT [DF_RADAR_TC_USUARIO_ROL_GRUPO_fec_crea] DEFAULT (GETDATE()),
        [usr_crea]       VARCHAR(50)   NOT NULL,
        CONSTRAINT [PK_RADAR_TC_USUARIO_ROL_GRUPO] PRIMARY KEY CLUSTERED ([id_usuario_rol], [id_gpo_noticia])
    );
END;
GO

--=============================================================================
-- Estado "borrador" del contenido = producción + cambios pendientes
--=============================================================================

-- Último activar / desactivar / crear pendiente de cada elemento
CREATE OR ALTER FUNCTION [PORTAL].[RADAR_FN_CAMBIO_ESTADO] ()
RETURNS TABLE
AS
RETURN
    SELECT x.tipo, x.id_elemento AS id,
           CAST(CASE WHEN x.operacion IN ('activar', 'crear') THEN 1 ELSE 0 END AS BIT) AS activo
      FROM (SELECT c.tipo, c.id_elemento, c.operacion,
                   ROW_NUMBER() OVER (PARTITION BY c.tipo, c.id_elemento ORDER BY c.id_cambio DESC) AS rn
              FROM PORTAL.RADAR_TC_CAMBIO_CONTENIDO c
             WHERE c.estado = 'pendiente' AND c.operacion IN ('activar', 'desactivar', 'crear')) x
     WHERE x.rn = 1;
GO

-- Noticias con algún cambio pendiente: grupo, acción y plantilla que tendrán
CREATE OR ALTER FUNCTION [PORTAL].[RADAR_FN_CAMBIO_NOTICIA] ()
RETURNS TABLE
AS
RETURN
    WITH g AS (
        SELECT c.id_elemento AS id_noticia, c.id_cambio,
               TRY_CAST(JSON_VALUE(c.datos_json, '$.IdGrupo') AS BIGINT)     AS id_grupo,
               TRY_CAST(JSON_VALUE(c.datos_json, '$.IdObjeto') AS BIGINT)    AS id_objeto,
               TRY_CAST(JSON_VALUE(c.datos_json, '$.IdPlantilla') AS BIGINT) AS id_plantilla,
               ROW_NUMBER() OVER (PARTITION BY c.id_elemento ORDER BY c.id_cambio DESC) AS rn
          FROM PORTAL.RADAR_TC_CAMBIO_CONTENIDO c
         WHERE c.estado = 'pendiente' AND c.tipo = 'noticia' AND c.operacion IN ('crear', 'modificar')
    ),
    a AS (
        SELECT n.id_noticia, c.id_cambio,
               TRY_CAST(JSON_VALUE(c.datos_json, '$.IdObjeto') AS BIGINT) AS id_objeto,
               ROW_NUMBER() OVER (PARTITION BY n.id_noticia ORDER BY c.id_cambio DESC) AS rn
          FROM PORTAL.RADAR_TC_CAMBIO_CONTENIDO c
         CROSS APPLY (
               SELECT TRY_CAST(j.value AS BIGINT) AS id_noticia FROM OPENJSON(c.datos_json, '$.Ids') j
               UNION
               SELECT x.id_noticia FROM PORTAL.RADAR_TC_NOTICIA x
                WHERE x.id_grupo_noticia = TRY_CAST(JSON_VALUE(c.datos_json, '$.IdGrupo') AS BIGINT) AND x.activo = 1
                  AND NOT EXISTS (SELECT 1 FROM OPENJSON(c.datos_json, '$.Ids'))
         ) n
         WHERE c.estado = 'pendiente' AND c.operacion = 'accion'
    ),
    e AS (SELECT id, activo FROM PORTAL.RADAR_FN_CAMBIO_ESTADO() WHERE tipo = 'noticia'),
    ids AS (SELECT id_noticia FROM g WHERE rn = 1
            UNION SELECT id_noticia FROM a WHERE rn = 1
            UNION SELECT id FROM e)
    SELECT i.id_noticia, g.id_grupo,
           CASE WHEN a.id_cambio > ISNULL(g.id_cambio, 0) THEN a.id_objeto ELSE ISNULL(g.id_objeto, a.id_objeto) END AS id_objeto,
           g.id_plantilla, e.activo
      FROM ids i
      LEFT JOIN g ON g.id_noticia = i.id_noticia AND g.rn = 1
      LEFT JOIN a ON a.id_noticia = i.id_noticia AND a.rn = 1
      LEFT JOIN e ON e.id = i.id_noticia;
GO

-- Noticias como quedarían (@conPendientes = 1) o como están en producción (0)
CREATE OR ALTER FUNCTION [PORTAL].[RADAR_FN_NOTICIA_EF] (@conPendientes BIT)
RETURNS TABLE
AS
RETURN
    SELECT n.id_noticia, n.registro, n.fec_ini, n.fec_fin,
           COALESCE(CASE WHEN @conPendientes = 1 THEN p.id_grupo END, n.id_grupo_noticia) AS id_grupo,
           COALESCE(CASE WHEN @conPendientes = 1 THEN p.id_objeto END, n.id_objeto)       AS id_objeto,
           COALESCE(CASE WHEN @conPendientes = 1 THEN p.id_plantilla END, n.id_plantilla) AS id_plantilla,
           CAST(COALESCE(CASE WHEN @conPendientes = 1 THEN p.activo END, n.activo) AS BIT) AS activo
      FROM PORTAL.RADAR_TC_NOTICIA n
      LEFT JOIN PORTAL.RADAR_FN_CAMBIO_NOTICIA() p ON p.id_noticia = n.id_noticia;
GO

-- Vistas, secciones, grupos, plantillas, tipos y acciones con su "activo" efectivo
CREATE OR ALTER FUNCTION [PORTAL].[RADAR_FN_ELEMENTO_EF] (@conPendientes BIT)
RETURNS TABLE
AS
RETURN
    SELECT x.tipo, x.id, x.nombre, x.id_padre,
           CAST(COALESCE(CASE WHEN @conPendientes = 1 THEN e.activo END, x.activo) AS BIT) AS activo,
           CAST(CASE WHEN x.fec_ini <= GETDATE() AND ISNULL(x.fec_fin, '2999-12-31') >= GETDATE() THEN 1 ELSE 0 END AS BIT) AS vigente
      FROM (
        SELECT 'vista' AS tipo, id_vista AS id, CAST(nombre_vista AS NVARCHAR(1024)) AS nombre, CAST(NULL AS BIGINT) AS id_padre, activo, fec_ini, fec_fin FROM PORTAL.RADAR_TC_VISTA
        UNION ALL SELECT 'seccion', id_seccion, nombre_seccion, id_vista, activo, fec_ini, fec_fin FROM PORTAL.RADAR_TC_SECCION
        UNION ALL SELECT 'grupo', id_gpo_noticia, nombre_gpo_noticia, id_seccion, activo, fec_ini, fec_fin FROM PORTAL.RADAR_TC_GRUPO_NOTICIA
        UNION ALL SELECT 'plantilla', id_plantilla, nombre_plantilla, NULL, activo, fec_ini, fec_fin FROM PORTAL.RADAR_TC_PLANTILLA
        UNION ALL SELECT 'tipo_objeto', id_tipo_objeto, nombre_tipo_objeto, NULL, activo, fec_ini, fec_fin FROM PORTAL.RADAR_TC_TIPO_OBJETO
        UNION ALL SELECT 'objeto', id_objeto, nombre_objeto, id_tipo_objeto, activo, fec_ini, fec_fin FROM PORTAL.RADAR_TC_OBJETO
      ) x
      LEFT JOIN PORTAL.RADAR_FN_CAMBIO_ESTADO() e ON e.tipo = x.tipo AND e.id = x.id;
GO

-- Bloques de la versión PUBLICADA de cada página activa
CREATE OR ALTER FUNCTION [PORTAL].[RADAR_FN_PUBLICADO_BLOQUES] ()
RETURNS TABLE
AS
RETURN
    SELECT p.id_pagina, p.nombre_pagina, j.nivel, j.idVista AS id_vista, j.idSeccion AS id_seccion,
           j.idGpoNoticia AS id_gpo_noticia, j.titulo
      FROM PORTAL.RADAR_TC_PAGINA p
      JOIN PORTAL.RADAR_TC_DISENO_VERSION v ON v.id_version = p.id_version_publicada
     CROSS APPLY OPENJSON(v.diseno_json, '$.bloques')
           WITH (nivel VARCHAR(12), idVista BIGINT, idSeccion BIGINT, idGpoNoticia BIGINT, titulo NVARCHAR(250)) j
     WHERE p.activo = 1;
GO

-- Noticias que toca cada cambio pendiente (para personas y páginas afectadas).
-- Uniones de joins simples (con OR en el join el plan se volvía muy lento).
CREATE OR ALTER FUNCTION [PORTAL].[RADAR_FN_CAMBIO_NOTICIAS] ()
RETURNS TABLE
AS
RETURN
    SELECT c.id_cambio, c.id_elemento AS id_noticia
      FROM PORTAL.RADAR_TC_CAMBIO_CONTENIDO c
     WHERE c.estado = 'pendiente' AND c.tipo = 'noticia' AND c.operacion <> 'accion'
    UNION
    SELECT c.id_cambio, n.id_noticia
      FROM PORTAL.RADAR_TC_CAMBIO_CONTENIDO c
      JOIN PORTAL.RADAR_TC_NOTICIA n ON n.id_grupo_noticia = c.id_elemento AND n.activo = 1
     WHERE c.estado = 'pendiente' AND c.tipo = 'grupo'
    UNION
    SELECT c.id_cambio, n.id_noticia
      FROM PORTAL.RADAR_TC_CAMBIO_CONTENIDO c
      JOIN PORTAL.RADAR_TC_GRUPO_NOTICIA g ON g.id_seccion = c.id_elemento
      JOIN PORTAL.RADAR_TC_NOTICIA n ON n.id_grupo_noticia = g.id_gpo_noticia AND n.activo = 1
     WHERE c.estado = 'pendiente' AND c.tipo = 'seccion'
    UNION
    SELECT c.id_cambio, n.id_noticia
      FROM PORTAL.RADAR_TC_CAMBIO_CONTENIDO c
      JOIN PORTAL.RADAR_TC_SECCION s ON s.id_vista = c.id_elemento
      JOIN PORTAL.RADAR_TC_GRUPO_NOTICIA g ON g.id_seccion = s.id_seccion
      JOIN PORTAL.RADAR_TC_NOTICIA n ON n.id_grupo_noticia = g.id_gpo_noticia AND n.activo = 1
     WHERE c.estado = 'pendiente' AND c.tipo = 'vista'
    UNION
    SELECT c.id_cambio, n.id_noticia
      FROM PORTAL.RADAR_TC_CAMBIO_CONTENIDO c
      JOIN PORTAL.RADAR_TC_NOTICIA n ON n.id_objeto = c.id_elemento AND n.activo = 1
     WHERE c.estado = 'pendiente' AND c.tipo = 'objeto'
    UNION
    SELECT c.id_cambio, n.id_noticia
      FROM PORTAL.RADAR_TC_CAMBIO_CONTENIDO c
      JOIN PORTAL.RADAR_TC_NOTICIA n ON n.id_plantilla = c.id_elemento AND n.activo = 1
     WHERE c.estado = 'pendiente' AND c.tipo = 'plantilla'
    UNION
    SELECT c.id_cambio, n.id_noticia
      FROM PORTAL.RADAR_TC_CAMBIO_CONTENIDO c
      JOIN PORTAL.RADAR_TC_OBJETO o ON o.id_tipo_objeto = c.id_elemento
      JOIN PORTAL.RADAR_TC_NOTICIA n ON n.id_objeto = o.id_objeto AND n.activo = 1
     WHERE c.estado = 'pendiente' AND c.tipo = 'tipo_objeto'
    UNION
    SELECT c.id_cambio, TRY_CAST(j.value AS BIGINT)
      FROM PORTAL.RADAR_TC_CAMBIO_CONTENIDO c
     CROSS APPLY OPENJSON(c.datos_json, '$.Ids') j
     WHERE c.estado = 'pendiente' AND c.operacion = 'accion'
    UNION
    SELECT c.id_cambio, n.id_noticia
      FROM PORTAL.RADAR_TC_CAMBIO_CONTENIDO c
      JOIN PORTAL.RADAR_TC_NOTICIA n ON n.id_grupo_noticia = TRY_CAST(JSON_VALUE(c.datos_json, '$.IdGrupo') AS BIGINT) AND n.activo = 1
     WHERE c.estado = 'pendiente' AND c.operacion = 'accion'
       AND NOT EXISTS (SELECT 1 FROM OPENJSON(c.datos_json, '$.Ids'));
GO

-- (Se usaba en la versión anterior; la lógica vive ahora en RADAR_SP_CAMBIO_LISTA con tablas temporales)
IF OBJECT_ID(N'[PORTAL].[RADAR_FN_CAMBIO_TOCA]') IS NOT NULL DROP FUNCTION [PORTAL].[RADAR_FN_CAMBIO_TOCA];
GO

--=============================================================================
-- Quién ve qué página (2b · población objetivo)
--   Por cada persona de la plantilla vigente y cada origen, la página publicada más
--   específica (misma regla que RADAR_SP_DISENO_GET_PAGINA_USUARIO). Con
--   @idPaginaExtra se cuenta además esa página como si ya estuviera publicada.
--=============================================================================
CREATE OR ALTER FUNCTION [PORTAL].[RADAR_FN_PAGINA_PERSONAS] (@idPaginaExtra BIGINT)
RETURNS TABLE
AS
RETURN
    WITH o AS (
        SELECT DISTINCT id_origen FROM PORTAL.RADAR_TC_PAGINA
         WHERE activo = 1 AND (id_version_publicada IS NOT NULL OR id_pagina = @idPaginaExtra)
    ),
    e AS (
        SELECT e.registro, e.nombre, e.id_estructura, e.clave_puesto, ep.id_nivel, ep.nombre_puesto
          FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA e
          LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA_PUESTO ep
                 ON ep.id_estructura = e.id_estructura AND ep.clave_puesto = e.clave_puesto AND ep.activo = 1
         WHERE e.activo = 1
    )
    SELECT e.registro, e.nombre, e.id_estructura, e.clave_puesto, e.nombre_puesto, o.id_origen, b.id_pagina
      FROM e CROSS JOIN o
     CROSS APPLY (
        SELECT TOP (1) p.id_pagina
          FROM PORTAL.RADAR_TC_PAGINA p
         WHERE p.activo = 1 AND p.id_origen = o.id_origen
           AND (p.id_version_publicada IS NOT NULL OR p.id_pagina = @idPaginaExtra)
           AND p.fec_ini <= GETDATE() AND ISNULL(p.fec_fin, '2999-12-31') >= GETDATE()
           AND (   (p.id_estructura = e.id_estructura AND p.cve_puesto = e.clave_puesto)
                OR (p.id_estructura = e.id_estructura AND p.id_nivel = e.id_nivel AND p.cve_puesto = 0)
                OR (p.id_estructura = e.id_estructura AND p.id_nivel IS NULL AND p.cve_puesto = 0)
                OR (p.id_estructura IS NULL AND p.id_nivel IS NULL AND p.cve_puesto = e.clave_puesto)
                OR (p.id_estructura IS NULL AND p.id_nivel IS NULL AND p.cve_puesto = 0))
         ORDER BY CASE
                    WHEN p.id_estructura = e.id_estructura AND p.cve_puesto = e.clave_puesto                  THEN 1
                    WHEN p.id_estructura = e.id_estructura AND p.id_nivel = e.id_nivel AND p.cve_puesto = 0   THEN 2
                    WHEN p.id_estructura = e.id_estructura AND p.id_nivel IS NULL AND p.cve_puesto = 0        THEN 3
                    WHEN p.id_estructura IS NULL AND p.id_nivel IS NULL AND p.cve_puesto = e.clave_puesto      THEN 4
                    ELSE 5 END,
                  CASE WHEN p.id_pagina = @idPaginaExtra THEN 0 ELSE 1 END,
                  p.id_pagina
     ) b;
GO

--=============================================================================
-- Población de una página: quién la verá al publicarla
--   RS1: totales · RS2: por estructura y puesto · RS3: de qué página vienen · RS4: muestra
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_PUB_POBLACION_PAGINA]
    @idPagina BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT registro, nombre, id_estructura, clave_puesto, nombre_puesto, id_origen
      INTO #despues
      FROM PORTAL.RADAR_FN_PAGINA_PERSONAS(@idPagina)
     WHERE id_pagina = @idPagina;

    SELECT h.registro, h.id_estructura, h.id_origen, h.id_pagina
      INTO #hoy
      FROM PORTAL.RADAR_FN_PAGINA_PERSONAS(0) h
      JOIN #despues d ON d.registro = h.registro AND d.id_estructura = h.id_estructura AND d.id_origen = h.id_origen;

    SELECT p.id_pagina, p.nombre_pagina, p.id_version_publicada,
           ISNULL(es.nombre_estructura, N'Todas las estructuras') AS estructura,
           n.nombre_nivel AS nivel,
           CASE WHEN p.cve_puesto = 0 THEN N'Todos los puestos'
                ELSE ISNULL((SELECT TOP 1 nombre_puesto FROM PORTAL.RADAR_TC_ESTRUCTURA_PUESTO
                              WHERE clave_puesto = p.cve_puesto ORDER BY activo DESC), CONCAT(N'Puesto ', p.cve_puesto)) END AS puesto,
           o.nombre_origen AS origen,
           (SELECT COUNT(DISTINCT registro) FROM #despues) AS personas,
           (SELECT COUNT(DISTINCT d.registro) FROM #despues d
              WHERE EXISTS (SELECT 1 FROM #hoy h WHERE h.registro = d.registro AND h.id_estructura = d.id_estructura
                              AND h.id_origen = d.id_origen AND h.id_pagina = @idPagina)) AS ya_la_ven,
           (SELECT COUNT(DISTINCT d.registro) FROM #despues d
              WHERE NOT EXISTS (SELECT 1 FROM #hoy h WHERE h.registro = d.registro AND h.id_estructura = d.id_estructura
                                  AND h.id_origen = d.id_origen)) AS sin_pagina_hoy
      FROM PORTAL.RADAR_TC_PAGINA p
      LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA es ON es.id_estructura = p.id_estructura
      LEFT JOIN PORTAL.RADAR_TC_NIVEL n ON n.id_nivel = p.id_nivel
      LEFT JOIN PORTAL.RADAR_TC_ORIGEN o ON o.id_origen = p.id_origen
     WHERE p.id_pagina = @idPagina;

    SELECT TOP (20) es.nombre_estructura AS estructura, ISNULL(d.nombre_puesto, CONCAT(N'Puesto ', d.clave_puesto)) AS puesto,
           COUNT(DISTINCT d.registro) AS personas
      FROM #despues d
      JOIN PORTAL.RADAR_TC_ESTRUCTURA es ON es.id_estructura = d.id_estructura
     GROUP BY es.nombre_estructura, ISNULL(d.nombre_puesto, CONCAT(N'Puesto ', d.clave_puesto))
     ORDER BY COUNT(DISTINCT d.registro) DESC, es.nombre_estructura;

    SELECT p.id_pagina, p.nombre_pagina, COUNT(DISTINCT h.registro) AS personas
      FROM #hoy h
      JOIN PORTAL.RADAR_TC_PAGINA p ON p.id_pagina = h.id_pagina
     WHERE h.id_pagina <> @idPagina
     GROUP BY p.id_pagina, p.nombre_pagina
     ORDER BY COUNT(DISTINCT h.registro) DESC;

    -- Una vez por persona aunque esté en varias estructuras
    SELECT TOP (8) d.registro, MIN(d.nombre) AS nombre, MIN(es.nombre_estructura) AS estructura, MIN(d.nombre_puesto) AS puesto
      FROM #despues d
      JOIN PORTAL.RADAR_TC_ESTRUCTURA es ON es.id_estructura = d.id_estructura
     GROUP BY d.registro
     ORDER BY MIN(d.nombre);
END;
GO

--=============================================================================
-- Conflictos (2e): elementos faltantes y acciones rotas que afectan lo que se ve.
--   @numVersion: revisa esa versión (al restaurar) · @idPagina solo: su borrador ·
--   ninguno: todas las páginas publicadas.
--   @conPendientes = 1: como quedaría con los cambios de contenido pendientes.
--   RS: severidad ('error' bloquea publicar, 'aviso' no), página, elemento, motivo.
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_PUB_CONFLICTOS]
    @idPagina      BIGINT = NULL,
    @numVersion    INT = NULL,
    @conPendientes BIT = 1
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @json NVARCHAR(MAX), @hoy DATETIME2 = GETDATE();

    CREATE TABLE #b (id_pagina BIGINT, nombre_pagina NVARCHAR(150), nivel VARCHAR(12),
                     id_vista BIGINT, id_seccion BIGINT, id_gpo BIGINT, titulo NVARCHAR(250));

    IF @idPagina IS NOT NULL
    BEGIN
        IF @numVersion IS NOT NULL
            SELECT @json = diseno_json FROM PORTAL.RADAR_TC_DISENO_VERSION
             WHERE id_pagina = @idPagina AND num_version = @numVersion AND activo = 1;
        ELSE
            SET @json = PORTAL.RADAR_FN_DISENO_JSON(@idPagina);

        INSERT INTO #b
        SELECT @idPagina, p.nombre_pagina, j.nivel, j.idVista, j.idSeccion, j.idGpoNoticia, j.titulo
          FROM OPENJSON(ISNULL(@json, N'{}'), '$.bloques')
               WITH (nivel VARCHAR(12), idVista BIGINT, idSeccion BIGINT, idGpoNoticia BIGINT, titulo NVARCHAR(250)) j
          JOIN PORTAL.RADAR_TC_PAGINA p ON p.id_pagina = @idPagina;
    END
    ELSE
        INSERT INTO #b SELECT id_pagina, nombre_pagina, nivel, id_vista, id_seccion, id_gpo_noticia, titulo
          FROM PORTAL.RADAR_FN_PUBLICADO_BLOQUES();

    SELECT * INTO #e FROM PORTAL.RADAR_FN_ELEMENTO_EF(@conPendientes);
    CREATE CLUSTERED INDEX ix ON #e (tipo, id);

    CREATE TABLE #c (severidad VARCHAR(10), id_pagina BIGINT, nombre_pagina NVARCHAR(150),
                     tipo VARCHAR(20), id_elemento BIGINT, elemento NVARCHAR(1024), motivo NVARCHAR(500));

    -- 1. Bloques que apuntan a algo faltante, inactivo o fuera de vigencia
    INSERT INTO #c
    SELECT 'error', b.id_pagina, b.nombre_pagina, b.nivel, COALESCE(b.id_vista, b.id_seccion, b.id_gpo),
           COALESCE(e.nombre, b.titulo, N'(sin nombre)'),
           CASE WHEN e.id IS NULL THEN N'Ya no existe.'
                WHEN e.activo = 0 THEN N'Está inactivo: el bloque se quedaría vacío.'
                ELSE N'Está fuera de vigencia: el bloque se quedaría vacío.' END
      FROM #b b
      LEFT JOIN #e e ON e.tipo = b.nivel AND e.id = COALESCE(b.id_vista, b.id_seccion, b.id_gpo)
     WHERE b.nivel IN ('vista', 'seccion', 'grupo')
       AND (e.id IS NULL OR e.activo = 0 OR e.vigente = 0);

    -- Grupos que se pintan en cada página (el bloque del grupo o todos los de una sección colocada)
    SELECT DISTINCT b.id_pagina, b.nombre_pagina, g.id AS id_gpo, g.nombre
      INTO #g
      FROM #b b
      JOIN #e g ON g.tipo = 'grupo' AND g.activo = 1
               AND ((b.nivel = 'grupo' AND g.id = b.id_gpo) OR (b.nivel = 'seccion' AND g.id_padre = b.id_seccion));

    SELECT n.id_noticia, n.id_grupo, n.id_objeto, n.id_plantilla, n.registro
      INTO #n
      FROM PORTAL.RADAR_FN_NOTICIA_EF(@conPendientes) n
     WHERE n.activo = 1 AND n.fec_ini <= @hoy AND ISNULL(n.fec_fin, '2999-12-31') >= @hoy
       AND n.id_grupo IN (SELECT id_gpo FROM #g);

    -- 2. Noticias que dejarían de verse: acción, tipo de acción o plantilla inactiva
    INSERT INTO #c
    SELECT 'error', g.id_pagina, g.nombre_pagina, 'grupo', g.id_gpo, g.nombre,
           CONCAT(COUNT(*), N' noticia(s) usan ',
                  CASE WHEN MAX(CASE WHEN ISNULL(pl.activo, 0) = 0 THEN 1 ELSE 0 END) = 1 THEN N'una plantilla inactiva'
                       ELSE N'una acción inactiva (acción rota)' END,
                  N': no se mostrarían.')
      FROM #g g
      JOIN #n n ON n.id_grupo = g.id_gpo
      LEFT JOIN #e o  ON o.tipo = 'objeto' AND o.id = n.id_objeto
      LEFT JOIN #e t  ON t.tipo = 'tipo_objeto' AND t.id = o.id_padre
      LEFT JOIN #e pl ON pl.tipo = 'plantilla' AND pl.id = n.id_plantilla
     WHERE ISNULL(o.activo, 0) = 0 OR ISNULL(t.activo, 0) = 0 OR ISNULL(pl.activo, 0) = 0
     GROUP BY g.id_pagina, g.nombre_pagina, g.id_gpo, g.nombre;

    -- 3. Acciones rotas: Link sin liga, Vista sin contenedor destino, Modal sin destino
    INSERT INTO #c
    SELECT DISTINCT 'aviso', g.id_pagina, g.nombre_pagina, 'objeto', o.id_objeto, o.nombre_objeto,
           CASE t.clase_tipo_objeto
                WHEN 'Link'  THEN N'La acción es un Link sin liga: el clic no lleva a ningún lado.'
                WHEN 'Vista' THEN N'La acción es de tipo Vista sin contenedor destino (descripción).'
                ELSE N'La acción abre un modal sin destino (#id del modal).' END
      FROM #g g
      JOIN #n n ON n.id_grupo = g.id_gpo
      JOIN PORTAL.RADAR_TC_OBJETO o ON o.id_objeto = n.id_objeto
      JOIN PORTAL.RADAR_TC_TIPO_OBJETO t ON t.id_tipo_objeto = o.id_tipo_objeto
     WHERE (t.clase_tipo_objeto = 'Link' AND ISNULL(LTRIM(o.vinculo_objeto), N'') = N'')
        OR (t.clase_tipo_objeto = 'Vista' AND ISNULL(LTRIM(o.desc_objeto), N'') = N'')
        OR (t.clase_tipo_objeto IN ('Modal', 'Modal_Popup')
            AND ISNULL(LTRIM(o.data_target_objeto), N'') = N'' AND ISNULL(LTRIM(t.popup_tipo_objeto), N'') = N'');

    -- 4. Secciones o grupos colocados que no tienen noticias vigentes (se verían vacíos)
    INSERT INTO #c
    SELECT 'aviso', g.id_pagina, g.nombre_pagina, 'grupo', g.id_gpo, g.nombre,
           N'No tiene noticias activas y vigentes: se vería vacío.'
      FROM #g g
     WHERE NOT EXISTS (SELECT 1 FROM #n n WHERE n.id_grupo = g.id_gpo)
       AND EXISTS (SELECT 1 FROM #b b WHERE b.id_pagina = g.id_pagina AND b.nivel = 'grupo' AND b.id_gpo = g.id_gpo);

    -- 5. Hijas cuya noticia padre quedaría inactiva
    INSERT INTO #c
    SELECT 'aviso', g.id_pagina, g.nombre_pagina, 'noticia', n.id_noticia, CONCAT(N'Noticia #', n.id_noticia),
           CONCAT(N'Su noticia padre #', j.id_noticia_padre, N' está inactiva: la hija no se vería.')
      FROM #g g
      JOIN #n n ON n.id_grupo = g.id_gpo
      JOIN PORTAL.RADAR_TC_JERARQUIA_NOTICIA j ON j.id_noticia_hijo = n.id_noticia AND j.id_noticia_padre <> 0
     WHERE NOT EXISTS (SELECT 1 FROM #n p WHERE p.id_noticia = j.id_noticia_padre);

    -- 6. Requisito1: conexión con un destino o encuesta que ya no está activa
    INSERT INTO #c
    SELECT 'aviso', g.id_pagina, g.nombre_pagina, 'noticia', x.id_noticia, CONCAT(N'Noticia #', x.id_noticia),
           CASE WHEN x.IdVistaDestino IS NOT NULL AND ISNULL(ev.activo, 0) = 0 THEN N'Su vista destino está inactiva: la conexión no lleva a ningún lado.'
                WHEN x.IdSeccionDestino IS NOT NULL AND ISNULL(es.activo, 0) = 0 THEN N'Su sección destino está inactiva: la conexión no lleva a ningún lado.'
                WHEN x.IdGrupoNoticiaDestino IS NOT NULL AND ISNULL(eg.activo, 0) = 0 THEN N'Su grupo destino está inactivo: la conexión no lleva a ningún lado.'
                ELSE N'Su encuesta ya no está publicada o está fuera de vigencia.' END
      FROM #g g
      JOIN #n n ON n.id_grupo = g.id_gpo
      JOIN PORTAL.RADAR_TC_NOTICIA x ON x.id_noticia = n.id_noticia
      LEFT JOIN #e ev ON ev.tipo = 'vista' AND ev.id = x.IdVistaDestino
      LEFT JOIN #e es ON es.tipo = 'seccion' AND es.id = x.IdSeccionDestino
      LEFT JOIN #e eg ON eg.tipo = 'grupo' AND eg.id = x.IdGrupoNoticiaDestino
      LEFT JOIN PORTAL.RADAR_VW_ENCUESTA en ON en.id_encuesta = x.IdEncuesta
     WHERE (x.IdVistaDestino IS NOT NULL AND ISNULL(ev.activo, 0) = 0)
        OR (x.IdSeccionDestino IS NOT NULL AND ISNULL(es.activo, 0) = 0)
        OR (x.IdGrupoNoticiaDestino IS NOT NULL AND ISNULL(eg.activo, 0) = 0)
        OR (x.IdEncuesta IS NOT NULL AND (en.id_encuesta IS NULL OR en.vigente = 0));

    SELECT DISTINCT severidad, id_pagina, nombre_pagina, tipo, id_elemento, elemento, motivo
      FROM #c
     ORDER BY severidad DESC, nombre_pagina, tipo, elemento;
END;
GO

--=============================================================================
-- Cambios pendientes
--=============================================================================

-- Registra un cambio. Junta los repetidos: el último "modificar" de un elemento
-- reemplaza al anterior; activar + desactivar se cancelan; desactivar una noticia
-- que nació en el borrador la descarta. RS: id_cambio (0 = no quedó nada pendiente).
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_CAMBIO_REGISTRAR]
    @tipo       VARCHAR(20),
    @idElemento BIGINT = NULL,
    @operacion  VARCHAR(12),
    @nombre     NVARCHAR(250) = NULL,
    @detalle    NVARCHAR(2000) = NULL,
    @datos      NVARCHAR(MAX) = NULL,
    @usuario    VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @id BIGINT, @activoHoy BIT;

    BEGIN TRAN;

    IF @operacion = 'modificar'
    BEGIN
        SELECT @id = id_cambio FROM PORTAL.RADAR_TC_CAMBIO_CONTENIDO WITH (UPDLOCK)
         WHERE estado = 'pendiente' AND tipo = @tipo AND id_elemento = @idElemento AND operacion = 'crear';
        IF @id IS NOT NULL
        BEGIN
            UPDATE PORTAL.RADAR_TC_CAMBIO_CONTENIDO
               SET datos_json = @datos, nombre = @nombre, fec_act = GETDATE(), usr_act = @usuario
             WHERE id_cambio = @id;
            COMMIT;
            SELECT @id AS id_cambio;
            RETURN;
        END;
        DELETE FROM PORTAL.RADAR_TC_CAMBIO_CONTENIDO
         WHERE estado = 'pendiente' AND tipo = @tipo AND id_elemento = @idElemento AND operacion = 'modificar';
    END
    ELSE IF @operacion IN ('activar', 'desactivar')
    BEGIN
        IF @operacion = 'desactivar'
        BEGIN
            UPDATE PORTAL.RADAR_TC_CAMBIO_CONTENIDO
               SET estado = 'descartado', fec_act = GETDATE(), usr_act = @usuario
             WHERE estado = 'pendiente' AND tipo = @tipo AND id_elemento = @idElemento AND operacion = 'crear';
            IF @@ROWCOUNT > 0
            BEGIN
                COMMIT;
                SELECT CAST(0 AS BIGINT) AS id_cambio;
                RETURN;
            END;
        END;

        DELETE FROM PORTAL.RADAR_TC_CAMBIO_CONTENIDO
         WHERE estado = 'pendiente' AND tipo = @tipo AND id_elemento = @idElemento AND operacion IN ('activar', 'desactivar');

        SET @activoHoy = CASE @tipo
            WHEN 'vista'       THEN (SELECT activo FROM PORTAL.RADAR_TC_VISTA WHERE id_vista = @idElemento)
            WHEN 'seccion'     THEN (SELECT activo FROM PORTAL.RADAR_TC_SECCION WHERE id_seccion = @idElemento)
            WHEN 'grupo'       THEN (SELECT activo FROM PORTAL.RADAR_TC_GRUPO_NOTICIA WHERE id_gpo_noticia = @idElemento)
            WHEN 'plantilla'   THEN (SELECT activo FROM PORTAL.RADAR_TC_PLANTILLA WHERE id_plantilla = @idElemento)
            WHEN 'tipo_objeto' THEN (SELECT activo FROM PORTAL.RADAR_TC_TIPO_OBJETO WHERE id_tipo_objeto = @idElemento)
            WHEN 'objeto'      THEN (SELECT activo FROM PORTAL.RADAR_TC_OBJETO WHERE id_objeto = @idElemento)
            WHEN 'noticia'     THEN (SELECT activo FROM PORTAL.RADAR_TC_NOTICIA WHERE id_noticia = @idElemento)
        END;

        -- Regresa a como está en producción: no queda nada pendiente
        IF @activoHoy = CASE WHEN @operacion = 'activar' THEN 1 ELSE 0 END
        BEGIN
            COMMIT;
            SELECT CAST(0 AS BIGINT) AS id_cambio;
            RETURN;
        END;
    END;

    INSERT INTO PORTAL.RADAR_TC_CAMBIO_CONTENIDO (tipo, id_elemento, operacion, nombre, detalle, datos_json,
           estado, fec_act, usr_act, fec_crea, usr_crea)
    VALUES (@tipo, @idElemento, @operacion, @nombre, @detalle, @datos,
           'pendiente', GETDATE(), @usuario, GETDATE(), @usuario);
    SET @id = SCOPE_IDENTITY();

    COMMIT;
    SELECT @id AS id_cambio;
END;
GO

-- Lista de cambios con las páginas publicadas y las personas a las que les cambia lo que ven.
--   @estado 'pendiente' | 'publicado' | 'descartado' · @idPublicacion: los de esa publicación
--   @idPagina: solo los que tocan esa página (su borrador)
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_CAMBIO_LISTA]
    @estado        VARCHAR(12) = 'pendiente',
    @idPublicacion BIGINT = NULL,
    @idPagina      BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT c.id_cambio, c.tipo, c.id_elemento, c.operacion, c.datos_json INTO #c
      FROM PORTAL.RADAR_TC_CAMBIO_CONTENIDO c
     WHERE (@idPublicacion IS NOT NULL AND c.id_publicacion = @idPublicacion)
        OR (@idPublicacion IS NULL AND c.estado = @estado);

    -- Noticias tocadas por cada cambio (solo aplica a pendientes)
    SELECT cn.id_cambio, cn.id_noticia INTO #cn
      FROM PORTAL.RADAR_FN_CAMBIO_NOTICIAS() cn
     WHERE cn.id_cambio IN (SELECT id_cambio FROM #c);

    -- Secciones y grupos que toca cada cambio
    CREATE TABLE #t (id_cambio BIGINT, nivel VARCHAR(12), id BIGINT);
    INSERT INTO #t SELECT id_cambio, tipo, id_elemento FROM #c WHERE tipo IN ('vista', 'seccion', 'grupo');
    INSERT INTO #t SELECT c.id_cambio, 'grupo', g.id_gpo_noticia
                     FROM #c c JOIN PORTAL.RADAR_TC_GRUPO_NOTICIA g ON g.id_seccion = c.id_elemento WHERE c.tipo = 'seccion';
    INSERT INTO #t SELECT c.id_cambio, 'seccion', g.id_seccion
                     FROM #c c JOIN PORTAL.RADAR_TC_GRUPO_NOTICIA g ON g.id_gpo_noticia = c.id_elemento WHERE c.tipo = 'grupo';
    -- grupo de la noticia (el de producción y, si cambia, el nuevo)
    INSERT INTO #t SELECT cn.id_cambio, 'grupo', n.id_grupo_noticia
                     FROM #cn cn JOIN PORTAL.RADAR_TC_NOTICIA n ON n.id_noticia = cn.id_noticia;
    INSERT INTO #t SELECT c.id_cambio, 'grupo', TRY_CAST(JSON_VALUE(c.datos_json, '$.IdGrupo') AS BIGINT)
                     FROM #c c WHERE c.tipo = 'noticia' AND c.operacion IN ('crear', 'modificar')
                      AND TRY_CAST(JSON_VALUE(c.datos_json, '$.IdGrupo') AS BIGINT) IS NOT NULL;
    INSERT INTO #t SELECT DISTINCT t.id_cambio, 'seccion', g.id_seccion
                     FROM #t t JOIN PORTAL.RADAR_TC_GRUPO_NOTICIA g ON g.id_gpo_noticia = t.id
                    WHERE t.nivel = 'grupo' AND NOT EXISTS (SELECT 1 FROM #c c WHERE c.id_cambio = t.id_cambio AND c.tipo = 'seccion');

    SELECT id_pagina, nombre_pagina, nivel, id_vista, id_seccion, id_gpo_noticia INTO #b
      FROM PORTAL.RADAR_FN_PUBLICADO_BLOQUES();

    SELECT DISTINCT t.id_cambio, b.id_pagina, b.nombre_pagina INTO #p
      FROM #t t
      JOIN #b b ON b.nivel = t.nivel
               AND t.id = CASE t.nivel WHEN 'vista' THEN b.id_vista WHEN 'seccion' THEN b.id_seccion ELSE b.id_gpo_noticia END;

    SELECT DISTINCT cn.id_cambio, n.registro INTO #r
      FROM #cn cn JOIN PORTAL.RADAR_TC_NOTICIA n ON n.id_noticia = cn.id_noticia
     WHERE n.registro IS NOT NULL;

    -- Si se pide por página: los que tocan su borrador (aunque todavía no esté publicada)
    IF @idPagina IS NOT NULL
    BEGIN
        DECLARE @json NVARCHAR(MAX) = PORTAL.RADAR_FN_DISENO_JSON(@idPagina);
        SELECT j.nivel, COALESCE(j.idVista, j.idSeccion, j.idGpoNoticia) AS id INTO #bp
          FROM OPENJSON(ISNULL(@json, N'{}'), '$.bloques')
               WITH (nivel VARCHAR(12), idVista BIGINT, idSeccion BIGINT, idGpoNoticia BIGINT) j;
        DELETE FROM #c WHERE id_cambio NOT IN (SELECT t.id_cambio FROM #t t JOIN #bp b ON b.nivel = t.nivel AND b.id = t.id);
    END;

    SELECT c.id_cambio, c.tipo, c.id_elemento, c.operacion, c.nombre, c.detalle, c.datos_json, c.estado,
           c.id_publicacion, c.fec_crea, c.usr_crea, c.fec_act, c.usr_act,
           (SELECT STRING_AGG(CONVERT(NVARCHAR(MAX), p.nombre_pagina), N' · ') FROM #p p WHERE p.id_cambio = c.id_cambio) AS paginas,
           (SELECT COUNT(*) FROM #p p WHERE p.id_cambio = c.id_cambio) AS total_paginas,
           (SELECT COUNT(*) FROM #r r WHERE r.id_cambio = c.id_cambio) AS personas
      FROM PORTAL.RADAR_TC_CAMBIO_CONTENIDO c
     WHERE c.id_cambio IN (SELECT id_cambio FROM #c)
     ORDER BY c.id_cambio;

    -- Personas y páginas distintas entre todos los cambios listados
    SELECT (SELECT COUNT(DISTINCT registro) FROM #r WHERE id_cambio IN (SELECT id_cambio FROM #c)) AS personas,
           (SELECT COUNT(DISTINCT id_pagina) FROM #p WHERE id_cambio IN (SELECT id_cambio FROM #c)) AS paginas;
END;
GO

-- Pendientes por elemento (para marcar "sin publicar" en el administrador)
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_CAMBIO_PENDIENTES]
AS
BEGIN
    SET NOCOUNT ON;
    SELECT id_cambio, tipo, id_elemento, operacion, nombre, datos_json, usr_crea, fec_crea
      FROM PORTAL.RADAR_TC_CAMBIO_CONTENIDO WITH (NOLOCK)
     WHERE estado = 'pendiente'
     ORDER BY id_cambio;
END;
GO

CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_CAMBIO_DESCARTAR]
    @ids     NVARCHAR(MAX),
    @usuario VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE PORTAL.RADAR_TC_CAMBIO_CONTENIDO
       SET estado = 'descartado', fec_act = GETDATE(), usr_act = @usuario
     WHERE estado = 'pendiente'
       AND id_cambio IN (SELECT TRY_CAST(value AS BIGINT) FROM STRING_SPLIT(@ids, N','));
    SELECT @@ROWCOUNT AS descartados;
END;
GO

-- Revisa activar / desactivar contra el borrador (producción + pendientes) sin escribir.
-- Mismas reglas que RADAR_SP_ADM_ACTIVAR (50110 - 50114).
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_CAMBIO_VALIDAR_ACTIVAR]
    @tipo   VARCHAR(20),
    @id     BIGINT,
    @activo BIT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @n INT, @msg NVARCHAR(400);

    SELECT * INTO #e FROM PORTAL.RADAR_FN_ELEMENTO_EF(1);

    IF @tipo <> 'noticia' AND NOT EXISTS (SELECT 1 FROM #e WHERE tipo = @tipo AND id = @id)
        THROW 50107, N'El elemento ya no existe.', 1;

    IF @activo = 0
    BEGIN
        SET @n = CASE @tipo
            WHEN 'vista'       THEN (SELECT COUNT(*) FROM #e WHERE tipo = 'seccion' AND id_padre = @id AND activo = 1)
            WHEN 'seccion'     THEN (SELECT COUNT(*) FROM #e WHERE tipo = 'grupo' AND id_padre = @id AND activo = 1)
            WHEN 'grupo'       THEN (SELECT COUNT(*) FROM PORTAL.RADAR_FN_NOTICIA_EF(1) WHERE id_grupo = @id AND activo = 1)
            WHEN 'tipo_objeto' THEN (SELECT COUNT(*) FROM #e WHERE tipo = 'objeto' AND id_padre = @id AND activo = 1)
            ELSE 0 END;
        IF @n > 0
        BEGIN
            SET @msg = CONCAT(N'No se puede desactivar: tiene ', @n, CASE @tipo
                WHEN 'vista' THEN N' secciones activas' WHEN 'seccion' THEN N' grupos activos'
                WHEN 'grupo' THEN N' noticias activas' ELSE N' acciones activas' END,
                N' (contando los cambios pendientes). Desactívalas o muévelas primero.');
            THROW 50110, @msg, 1;
        END;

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

        SET @n = CASE @tipo
            WHEN 'plantilla' THEN (SELECT COUNT(*) FROM PORTAL.RADAR_FN_NOTICIA_EF(1) WHERE id_plantilla = @id AND activo = 1)
            WHEN 'objeto'    THEN (SELECT COUNT(*) FROM PORTAL.RADAR_FN_NOTICIA_EF(1) WHERE id_objeto = @id AND activo = 1)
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
                        JOIN PORTAL.RADAR_FN_NOTICIA_EF(1) n ON n.id_noticia = j.id_noticia_hijo AND n.activo = 1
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
        IF (@tipo IN ('seccion', 'grupo', 'objeto')
            AND NOT EXISTS (SELECT 1 FROM #e h JOIN #e p ON p.id = h.id_padre AND p.activo = 1
                                AND p.tipo = CASE @tipo WHEN 'seccion' THEN 'vista' WHEN 'grupo' THEN 'seccion' ELSE 'tipo_objeto' END
                             WHERE h.tipo = @tipo AND h.id = @id))
        OR (@tipo = 'noticia'
            AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_FN_NOTICIA_EF(1) n JOIN #e g ON g.tipo = 'grupo' AND g.id = n.id_grupo AND g.activo = 1
                             WHERE n.id_noticia = @id))
            THROW 50114, N'No se puede activar: el elemento al que pertenece está inactivo. Actívalo primero.', 1;

        IF EXISTS (SELECT 1 FROM #e a JOIN #e b ON b.tipo = a.tipo AND b.nombre = a.nombre AND b.id <> a.id AND b.activo = 1
                     AND ISNULL(b.id_padre, 0) = ISNULL(a.id_padre, 0)
                    WHERE a.tipo = @tipo AND a.id = @id AND @tipo IN ('vista', 'seccion', 'grupo', 'plantilla'))
            THROW 50102, N'No se puede activar: ya hay otro elemento activo con el mismo nombre.', 1;
    END;

    SELECT CAST(1 AS BIT) AS ok;
END;
GO

--=============================================================================
-- Publicación de contenido (se llama dentro de la transacción que aplica los cambios)
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_PUB_REGISTRAR]
    @comentario NVARCHAR(500),
    @ids        NVARCHAR(MAX),
    @personas   INT = NULL,
    @idPagina   BIGINT = NULL,
    @resumen    NVARCHAR(MAX) = NULL,
    @usuario    VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @id BIGINT, @n INT;

    SET @comentario = LTRIM(RTRIM(ISNULL(@comentario, N'')));
    IF @comentario = N'' THROW 50100, N'Escribe un comentario de la publicación.', 1;

    SELECT @n = COUNT(*) FROM STRING_SPLIT(ISNULL(@ids, N''), N',') WHERE TRY_CAST(value AS BIGINT) IS NOT NULL;
    IF @n = 0 THROW 50130, N'No hay cambios pendientes para publicar.', 1;
    IF EXISTS (SELECT 1 FROM STRING_SPLIT(@ids, N',') s
                LEFT JOIN PORTAL.RADAR_TC_CAMBIO_CONTENIDO c ON c.id_cambio = TRY_CAST(s.value AS BIGINT) AND c.estado = 'pendiente'
               WHERE TRY_CAST(s.value AS BIGINT) IS NOT NULL AND c.id_cambio IS NULL)
        THROW 50133, N'Alguno de los cambios ya no está pendiente (alguien más lo publicó o descartó). Recarga la lista.', 1;

    INSERT INTO PORTAL.RADAR_TC_PUBLICACION_CONTENIDO (comentario, total_cambios, personas, id_pagina, resumen_json, fec_crea, usr_crea)
    VALUES (@comentario, @n, @personas, @idPagina, @resumen, GETDATE(), @usuario);
    SET @id = SCOPE_IDENTITY();

    UPDATE PORTAL.RADAR_TC_CAMBIO_CONTENIDO
       SET estado = 'publicado', id_publicacion = @id, fec_act = GETDATE(), usr_act = @usuario
     WHERE id_cambio IN (SELECT TRY_CAST(value AS BIGINT) FROM STRING_SPLIT(@ids, N','));

    SELECT @id AS id_publicacion;
END;
GO

CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_PUB_HISTORIAL]
    @top INT = 50
AS
BEGIN
    SET NOCOUNT ON;
    SELECT TOP (@top) x.* FROM (
        SELECT 'contenido' AS tipo, p.id_publicacion AS id, p.fec_crea, p.usr_crea, p.comentario,
               p.total_cambios, p.personas, pg.nombre_pagina, CAST(NULL AS INT) AS num_version
          FROM PORTAL.RADAR_TC_PUBLICACION_CONTENIDO p
          LEFT JOIN PORTAL.RADAR_TC_PAGINA pg ON pg.id_pagina = p.id_pagina
        UNION ALL
        SELECT 'pagina', v.id_version, v.fec_crea, v.usr_crea, v.comentario,
               (SELECT COUNT(*) FROM OPENJSON(v.diseno_json, '$.bloques')), v.poblacion, pg.nombre_pagina, v.num_version
          FROM PORTAL.RADAR_TC_DISENO_VERSION v
          JOIN PORTAL.RADAR_TC_PAGINA pg ON pg.id_pagina = v.id_pagina
         WHERE v.activo = 1
    ) x
    ORDER BY x.fec_crea DESC;
END;
GO

-- Foto del contenido al que apunta la versión recién publicada (2a) y su población (2b)
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_PUB_FOTO_VERSION]
    @idPagina BIGINT,
    @personas INT = NULL,
    @resumen  NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @idVersion BIGINT, @json NVARCHAR(MAX);
    SELECT @idVersion = id_version_publicada FROM PORTAL.RADAR_TC_PAGINA WHERE id_pagina = @idPagina;
    SELECT @json = diseno_json FROM PORTAL.RADAR_TC_DISENO_VERSION WHERE id_version = @idVersion;

    UPDATE PORTAL.RADAR_TC_DISENO_VERSION
       SET poblacion = @personas, resumen_json = @resumen,
           contenido_json = (
               SELECT e.tipo, e.id, e.nombre, e.activo, e.vigente,
                      (SELECT COUNT(*) FROM PORTAL.RADAR_TC_NOTICIA n
                        WHERE n.activo = 1 AND ((e.tipo = 'grupo' AND n.id_grupo_noticia = e.id)
                           OR (e.tipo = 'seccion' AND n.id_grupo_noticia IN (SELECT id_gpo_noticia FROM PORTAL.RADAR_TC_GRUPO_NOTICIA WHERE id_seccion = e.id)))) AS noticias
                 FROM PORTAL.RADAR_FN_ELEMENTO_EF(0) e
                WHERE EXISTS (SELECT 1 FROM OPENJSON(@json, '$.bloques')
                                WITH (nivel VARCHAR(12), idVista BIGINT, idSeccion BIGINT, idGpoNoticia BIGINT) j
                               WHERE j.nivel = e.tipo AND COALESCE(j.idVista, j.idSeccion, j.idGpoNoticia) = e.id)
                  FOR JSON PATH)
     WHERE id_version = @idVersion;
END;
GO

-- Al restaurar: qué cambió desde que se publicó esa versión (además de los conflictos)
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_PUB_REVISAR_VERSION]
    @idPagina   BIGINT,
    @numVersion INT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @foto NVARCHAR(MAX), @fec DATETIME2;
    SELECT @foto = contenido_json, @fec = fec_crea FROM PORTAL.RADAR_TC_DISENO_VERSION
     WHERE id_pagina = @idPagina AND num_version = @numVersion AND activo = 1;

    SELECT @fec AS fec_publicacion, CAST(CASE WHEN @foto IS NULL THEN 0 ELSE 1 END AS BIT) AS tiene_foto;

    SELECT f.tipo, f.id, f.nombre AS nombre_antes, e.nombre AS nombre_hoy, f.activo AS activo_antes, e.activo AS activo_hoy,
           f.noticias AS noticias_antes,
           CASE WHEN e.id IS NULL THEN N'Ya no existe.'
                WHEN f.activo = 1 AND e.activo = 0 THEN N'Estaba activo y hoy está inactivo.'
                WHEN e.vigente = 0 THEN N'Hoy está fuera de vigencia.'
                WHEN f.nombre <> e.nombre THEN CONCAT(N'Cambió de nombre: antes "', f.nombre, N'".')
                ELSE NULL END AS cambio
      FROM OPENJSON(ISNULL(@foto, N'[]'))
           WITH (tipo VARCHAR(20), id BIGINT, nombre NVARCHAR(1024), activo BIT, vigente BIT, noticias INT) f
      LEFT JOIN PORTAL.RADAR_FN_ELEMENTO_EF(0) e ON e.tipo = f.tipo AND e.id = f.id
     WHERE e.id IS NULL OR (f.activo = 1 AND e.activo = 0) OR e.vigente = 0 OR f.nombre <> e.nombre;
END;
GO

-- Indicadores del panel lateral
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_PUB_INDICADORES]
AS
BEGIN
    SET NOCOUNT ON;
    SELECT
        (SELECT COUNT(*) FROM PORTAL.RADAR_TC_CAMBIO_CONTENIDO WITH (NOLOCK) WHERE estado = 'pendiente') AS cambios_pendientes,
        (SELECT COUNT(*) FROM PORTAL.RADAR_TC_PAGINA WITH (NOLOCK) WHERE activo = 1 AND id_version_publicada IS NOT NULL) AS paginas_publicadas,
        (SELECT COUNT(*) FROM PORTAL.RADAR_TC_PAGINA WITH (NOLOCK) WHERE activo = 1) AS paginas,
        (SELECT COUNT(*) FROM PORTAL.RADAR_TC_NOTICIA WITH (NOLOCK) WHERE activo = 1) AS noticias_activas,
        (SELECT COUNT(*) FROM PORTAL.RADAR_TC_GRUPO_NOTICIA WITH (NOLOCK) WHERE activo = 1) AS grupos_activos,
        (SELECT MAX(fec_crea) FROM PORTAL.RADAR_TC_PUBLICACION_CONTENIDO WITH (NOLOCK)) AS ultima_publicacion;
END;
GO

--=============================================================================
-- Roles (3a, 3b)
--=============================================================================

-- Roles vigentes de una persona. @usuario como llega en User.Identity.Name
-- (DOMINIO\12345678): también encuentra lo dado de alta solo con el registro.
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_ROL_PERFIL]
    @usuario VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @corto VARCHAR(50) = CASE WHEN CHARINDEX('\', @usuario) > 0
                                      THEN SUBSTRING(@usuario, CHARINDEX('\', @usuario) + 1, 50) ELSE @usuario END;

    SELECT ur.id_usuario_rol, r.clave_rol, r.nombre_rol
      INTO #r
      FROM PORTAL.RADAR_TC_USUARIO_ROL ur
      JOIN PORTAL.RADAR_TC_ROL r ON r.id_rol = ur.id_rol AND r.activo = 1
     WHERE ur.activo = 1 AND ur.fec_ini <= GETDATE() AND ISNULL(ur.fec_fin, '2999-12-31') >= GETDATE()
       AND (ur.usuario = @usuario OR ur.usuario = @corto);

    SELECT DISTINCT clave_rol, nombre_rol FROM #r;

    SELECT DISTINCT g.id_gpo_noticia, g.nombre_gpo_noticia, s.id_seccion, s.nombre_seccion
      FROM #r r
      JOIN PORTAL.RADAR_TC_USUARIO_ROL_GRUPO rg ON rg.id_usuario_rol = r.id_usuario_rol
      JOIN PORTAL.RADAR_TC_GRUPO_NOTICIA g ON g.id_gpo_noticia = rg.id_gpo_noticia
      JOIN PORTAL.RADAR_TC_SECCION s ON s.id_seccion = g.id_seccion
     WHERE r.clave_rol = 'GESTOR';
END;
GO

CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_ROL_CATALOGOS]
AS
BEGIN
    SET NOCOUNT ON;
    SELECT id_rol, clave_rol, nombre_rol, desc_rol FROM PORTAL.RADAR_TC_ROL WHERE activo = 1 ORDER BY id_rol;

    SELECT g.id_gpo_noticia, g.nombre_gpo_noticia, s.nombre_seccion, v.nombre_vista, g.activo
      FROM PORTAL.RADAR_TC_GRUPO_NOTICIA g
      JOIN PORTAL.RADAR_TC_SECCION s ON s.id_seccion = g.id_seccion
      JOIN PORTAL.RADAR_TC_VISTA v ON v.id_vista = s.id_vista
     ORDER BY g.activo DESC, v.nombre_vista, s.nombre_seccion, g.nombre_gpo_noticia;
END;
GO

CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_ROL_LISTA]
    @soloActivos BIT = 1
AS
BEGIN
    SET NOCOUNT ON;
    SELECT ur.id_usuario_rol, ur.usuario, ur.nombre, ur.id_rol, r.clave_rol, r.nombre_rol, ur.comentario,
           ur.activo, ur.fec_ini, ur.fec_fin, ur.fec_act, ur.usr_act,
           (SELECT STRING_AGG(CONVERT(NVARCHAR(MAX), CONCAT(s.nombre_seccion, N' › ', g.nombre_gpo_noticia)), N' · ')
              FROM PORTAL.RADAR_TC_USUARIO_ROL_GRUPO rg
              JOIN PORTAL.RADAR_TC_GRUPO_NOTICIA g ON g.id_gpo_noticia = rg.id_gpo_noticia
              JOIN PORTAL.RADAR_TC_SECCION s ON s.id_seccion = g.id_seccion
             WHERE rg.id_usuario_rol = ur.id_usuario_rol) AS grupos,
           (SELECT STRING_AGG(CONVERT(VARCHAR(MAX), rg.id_gpo_noticia), ',')
              FROM PORTAL.RADAR_TC_USUARIO_ROL_GRUPO rg WHERE rg.id_usuario_rol = ur.id_usuario_rol) AS ids_grupos
      FROM PORTAL.RADAR_TC_USUARIO_ROL ur
      JOIN PORTAL.RADAR_TC_ROL r ON r.id_rol = ur.id_rol
     WHERE @soloActivos = 0 OR ur.activo = 1
     ORDER BY ur.activo DESC, r.id_rol, ur.usuario;
END;
GO

CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_ROL_GUARDAR]
    @id         BIGINT = NULL,
    @usuarioRol VARCHAR(50),
    @nombre     NVARCHAR(200) = NULL,
    @claveRol   VARCHAR(20),
    @grupos     NVARCHAR(MAX) = NULL,
    @comentario NVARCHAR(500) = NULL,
    @fecIni     DATETIME2 = NULL,
    @fecFin     DATETIME2 = NULL,
    @usuario    VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @idRol INT;
    SET @usuarioRol = LTRIM(RTRIM(ISNULL(@usuarioRol, '')));
    SET @fecIni = ISNULL(@fecIni, CAST(GETDATE() AS DATE));
    SET @fecFin = ISNULL(@fecFin, '2999-12-31');

    IF @usuarioRol = '' THROW 50120, N'Escribe el usuario (como entra al portal, p. ej. DOMINIO\12345678, o solo su registro).', 1;
    SELECT @idRol = id_rol FROM PORTAL.RADAR_TC_ROL WHERE clave_rol = @claveRol AND activo = 1;
    IF @idRol IS NULL THROW 50120, N'Elige el rol.', 1;
    IF @fecFin < @fecIni THROW 50101, N'La fecha fin no puede ser anterior a la fecha inicio.', 1;

    DECLARE @g TABLE (id BIGINT PRIMARY KEY);
    INSERT INTO @g SELECT DISTINCT TRY_CAST(value AS BIGINT) FROM STRING_SPLIT(ISNULL(@grupos, N''), N',')
     WHERE TRY_CAST(value AS BIGINT) IS NOT NULL;

    IF @claveRol = 'GESTOR' AND NOT EXISTS (SELECT 1 FROM @g g JOIN PORTAL.RADAR_TC_GRUPO_NOTICIA x ON x.id_gpo_noticia = g.id AND x.activo = 1)
        THROW 50122, N'Elige al menos un grupo de noticias activo: el gestor solo puede modificar las noticias de sus grupos.', 1;
    IF EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_USUARIO_ROL WHERE activo = 1 AND usuario = @usuarioRol AND id_rol = @idRol
                AND (@id IS NULL OR id_usuario_rol <> @id))
        THROW 50121, N'Esa persona ya tiene ese rol activo. Edita el que ya existe.', 1;
    IF @id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_USUARIO_ROL WHERE id_usuario_rol = @id)
        THROW 50107, N'La asignación ya no existe.', 1;

    BEGIN TRAN;
    IF @id IS NULL
    BEGIN
        INSERT INTO PORTAL.RADAR_TC_USUARIO_ROL (usuario, nombre, id_rol, comentario, activo, fec_ini, fec_fin, fec_act, usr_act, fec_crea, usr_crea)
        VALUES (@usuarioRol, NULLIF(LTRIM(RTRIM(@nombre)), N''), @idRol, @comentario, 1, @fecIni, @fecFin, GETDATE(), @usuario, GETDATE(), @usuario);
        SET @id = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE PORTAL.RADAR_TC_USUARIO_ROL
           SET usuario = @usuarioRol, nombre = NULLIF(LTRIM(RTRIM(@nombre)), N''), id_rol = @idRol, comentario = @comentario,
               fec_ini = @fecIni, fec_fin = @fecFin, fec_act = GETDATE(), usr_act = @usuario
         WHERE id_usuario_rol = @id;

    DELETE FROM PORTAL.RADAR_TC_USUARIO_ROL_GRUPO WHERE id_usuario_rol = @id;
    IF @claveRol = 'GESTOR'
        INSERT INTO PORTAL.RADAR_TC_USUARIO_ROL_GRUPO (id_usuario_rol, id_gpo_noticia, fec_crea, usr_crea)
        SELECT @id, id, GETDATE(), @usuario FROM @g;
    COMMIT;

    SELECT @id AS id;
END;
GO

CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_ROL_ACTIVAR]
    @id      BIGINT,
    @activo  BIT,
    @usuario VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @corto VARCHAR(50) = CASE WHEN CHARINDEX('\', @usuario) > 0
                                      THEN SUBSTRING(@usuario, CHARINDEX('\', @usuario) + 1, 50) ELSE @usuario END;

    IF @activo = 0 AND EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_USUARIO_ROL ur JOIN PORTAL.RADAR_TC_ROL r ON r.id_rol = ur.id_rol
                                WHERE ur.id_usuario_rol = @id AND r.clave_rol = 'ADMIN' AND ur.usuario IN (@usuario, @corto))
        THROW 50123, N'No puedes quitarte a ti mismo el rol de administrador.', 1;

    IF @activo = 1 AND EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_USUARIO_ROL a
                                JOIN PORTAL.RADAR_TC_USUARIO_ROL b ON b.usuario = a.usuario AND b.id_rol = a.id_rol
                                     AND b.id_usuario_rol <> a.id_usuario_rol AND b.activo = 1
                               WHERE a.id_usuario_rol = @id)
        THROW 50121, N'Esa persona ya tiene ese rol activo.', 1;

    UPDATE PORTAL.RADAR_TC_USUARIO_ROL SET activo = @activo, fec_act = GETDATE(), usr_act = @usuario
     WHERE id_usuario_rol = @id;
    IF @@ROWCOUNT = 0 THROW 50107, N'La asignación ya no existe.', 1;
END;
GO

--=============================================================================
-- Primeros administradores
--   En una instalación nueva nadie tiene rol, así que nadie entra a las pantallas
--   de administración (/Diseno, /Noticias, /Roles...). Aquí se da el rol ADMIN a
--   quienes estén en la lista; a los demás se les da desde la pantalla /Roles.
--   Va solo el registro (sin dominio): el portal lo compara con lo que va después
--   de "\" en User.Identity.Name, así que HLAH\43700542 coincide con 43700542.
--   Solo se agrega a quien no tenga ya el rol ADMIN vigente (con o sin dominio).
--   Para no dar de alta a nadie, deja la lista vacía.
--=============================================================================
DECLARE @administradores TABLE (usuario VARCHAR(50) PRIMARY KEY, nombre NVARCHAR(200));
INSERT INTO @administradores (usuario, nombre) VALUES
    ('43700542', N'Abraham Flores Gonzalez'),
    ('43731857', NULL);

DECLARE @idRolAdmin INT = (SELECT id_rol FROM [PORTAL].[RADAR_TC_ROL] WHERE clave_rol = 'ADMIN');

INSERT INTO [PORTAL].[RADAR_TC_USUARIO_ROL] (usuario, nombre, id_rol, comentario, usr_crea)
SELECT a.usuario, a.nombre, @idRolAdmin, N'Primer administrador (script 08)', 'script 08'
  FROM @administradores a
 WHERE @idRolAdmin IS NOT NULL
   AND NOT EXISTS (SELECT 1 FROM [PORTAL].[RADAR_TC_USUARIO_ROL] ur
                    WHERE ur.id_rol = @idRolAdmin AND ur.activo = 1
                      AND GETDATE() BETWEEN ur.fec_ini AND ISNULL(ur.fec_fin, '2999-12-31')
                      AND (ur.usuario = a.usuario OR ur.usuario LIKE '%\' + a.usuario));

SELECT ur.id_usuario_rol, ur.usuario, ur.nombre, ur.comentario, ur.fec_ini
  FROM [PORTAL].[RADAR_TC_USUARIO_ROL] ur
 WHERE ur.id_rol = @idRolAdmin AND ur.activo = 1
 ORDER BY ur.id_usuario_rol;
GO
