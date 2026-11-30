--=============================================================================
-- RADAR · Editor visual de secciones
-- 01 - Tablas nuevas (sección 6 del diseño funcional v1)
--
--   RADAR_TC_PAGINA            Página armable (variante por origen/estructura/nivel/puesto)
--   RADAR_TC_TIPO_BLOQUE       Catálogo de la paleta
--   RADAR_TC_DISENO_BLOQUE     Cada bloque colocado (borrador de trabajo)
--   RADAR_TC_DISENO_CONEXION   Flechas entre bloques del mismo lienzo
--   RADAR_TC_DISENO_VERSION    Foto JSON de la página en cada publicación
--
-- Convenciones RADAR: esquema PORTAL, snake_case, columnas estándar
-- (activo, fec_ini, fec_fin, fec_act, usr_act, fec_crea, usr_crea),
-- constraints DF_/CK_/UQ_ y SIN llaves foráneas (la integridad la cuidan los SP).
--
-- El script NO borra tablas existentes: solo crea lo que falta. Se puede
-- ejecutar varias veces.
--
-- Requiere SQL Server 2016+ (índices filtrados, ISJSON). Probado en 2019.
--=============================================================================

-- USE [INT_COMER]
-- GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

IF SCHEMA_ID(N'PORTAL') IS NULL
    EXEC (N'CREATE SCHEMA [PORTAL]');
GO

--=============================================================================
-- Tabla TC PAGINA
--   cve_puesto   = 0    -> la página aplica a cualquier puesto.
--   id_estructura NULL  -> aplica a cualquier estructura (sección 10.2).
--   id_nivel      NULL  -> aplica a cualquier nivel (paso 2 de la sección 10.3).
--   bloqueo_usr / bloqueo_fec -> candado de edición de 30 min (RN-11).
--=============================================================================

IF OBJECT_ID(N'[PORTAL].[RADAR_TC_PAGINA]', N'U') IS NULL
BEGIN
    CREATE TABLE [PORTAL].[RADAR_TC_PAGINA](
        [id_pagina]             BIGINT IDENTITY(1,1) NOT NULL,
        [id_origen]             BIGINT         NOT NULL,
        [id_estructura]         BIGINT         NULL,
        [id_nivel]              BIGINT         NULL,
        [cve_puesto]            INT            NOT NULL CONSTRAINT [DF_RADAR_TC_PAGINA_cve_puesto] DEFAULT (0),
        [nombre_pagina]         NVARCHAR(150)  NOT NULL,
        [desc_pagina]           NVARCHAR(500)  NULL,
        [columnas]              TINYINT        NOT NULL CONSTRAINT [DF_RADAR_TC_PAGINA_columnas] DEFAULT (12),
        [ancho_max_px]          INT            NULL,
        [id_version_publicada]  BIGINT         NULL,
        [bloqueo_usr]           VARCHAR(50)    NULL,
        [bloqueo_fec]           DATETIME2(7)   NULL,
        [activo]                BIT            NOT NULL CONSTRAINT [DF_RADAR_TC_PAGINA_activo]   DEFAULT (1),
        [fec_ini]               DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_PAGINA_fec_ini]  DEFAULT (GETDATE()),
        [fec_fin]               DATETIME2(7)   NULL     CONSTRAINT [DF_RADAR_TC_PAGINA_fec_fin]  DEFAULT ('2999-12-31'),
        [fec_act]               DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_PAGINA_fec_act]  DEFAULT (GETDATE()),
        [usr_act]               VARCHAR(50)    NULL,
        [fec_crea]              DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_PAGINA_fec_crea] DEFAULT (GETDATE()),
        [usr_crea]              VARCHAR(50)    NOT NULL CONSTRAINT [DF_RADAR_TC_PAGINA_usr_crea] DEFAULT (SUSER_SNAME()),
        CONSTRAINT [PK_RADAR_TC_PAGINA] PRIMARY KEY CLUSTERED ([id_pagina] ASC),
        CONSTRAINT [CK_RADAR_TC_PAGINA_fechas]           CHECK ([fec_fin] >= [fec_ini]),
        CONSTRAINT [CK_RADAR_TC_PAGINA_nombre_no_vacio]  CHECK (LEN(LTRIM(RTRIM([nombre_pagina]))) > 0),
        CONSTRAINT [CK_RADAR_TC_PAGINA_columnas]         CHECK ([columnas] = 12),
        CONSTRAINT [CK_RADAR_TC_PAGINA_ancho_max]        CHECK ([ancho_max_px] IS NULL OR [ancho_max_px] BETWEEN 320 AND 3840)
    );
END;
GO

-- Una sola variante activa por origen + estructura + nivel + puesto.
-- (En un índice único filtrado SQL Server trata los NULL como iguales.)
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UQ_RADAR_TC_PAGINA_variante'
               AND object_id = OBJECT_ID(N'PORTAL.RADAR_TC_PAGINA'))
    CREATE UNIQUE NONCLUSTERED INDEX [UQ_RADAR_TC_PAGINA_variante]
    ON [PORTAL].[RADAR_TC_PAGINA] ([id_origen], [id_estructura], [id_nivel], [cve_puesto])
    WHERE [activo] = 1;
GO


--=============================================================================
-- Tabla TC TIPO BLOQUE (paleta)
--   nivel: vista | seccion | grupo | contenedor
--=============================================================================

IF OBJECT_ID(N'[PORTAL].[RADAR_TC_TIPO_BLOQUE]', N'U') IS NULL
BEGIN
    CREATE TABLE [PORTAL].[RADAR_TC_TIPO_BLOQUE](
        [id_tipo_bloque]  INT IDENTITY(1,1) NOT NULL,
        [clave_bloque]    VARCHAR(30)    NOT NULL,
        [nombre_bloque]   NVARCHAR(100)  NOT NULL,
        [desc_bloque]     NVARCHAR(250)  NULL,
        [nivel]           VARCHAR(12)    NOT NULL,
        [icono]           NVARCHAR(50)   NULL,
        [zona_default]    VARCHAR(10)    NOT NULL CONSTRAINT [DF_RADAR_TC_TIPO_BLOQUE_zona]   DEFAULT ('centro'),
        [ancho_default]   TINYINT        NOT NULL CONSTRAINT [DF_RADAR_TC_TIPO_BLOQUE_ancho]  DEFAULT (12),
        [alto_default]    INT            NULL,
        [es_lienzo]       BIT            NOT NULL CONSTRAINT [DF_RADAR_TC_TIPO_BLOQUE_lienzo] DEFAULT (0),
        [posicion]        INT            NOT NULL CONSTRAINT [DF_RADAR_TC_TIPO_BLOQUE_posicion] DEFAULT (0),
        [activo]          BIT            NOT NULL CONSTRAINT [DF_RADAR_TC_TIPO_BLOQUE_activo]   DEFAULT (1),
        [fec_ini]         DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_TIPO_BLOQUE_fec_ini]  DEFAULT (GETDATE()),
        [fec_fin]         DATETIME2(7)   NULL     CONSTRAINT [DF_RADAR_TC_TIPO_BLOQUE_fec_fin]  DEFAULT ('2999-12-31'),
        [fec_act]         DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_TIPO_BLOQUE_fec_act]  DEFAULT (GETDATE()),
        [usr_act]         VARCHAR(50)    NULL,
        [fec_crea]        DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_TIPO_BLOQUE_fec_crea] DEFAULT (GETDATE()),
        [usr_crea]        VARCHAR(50)    NOT NULL CONSTRAINT [DF_RADAR_TC_TIPO_BLOQUE_usr_crea] DEFAULT (SUSER_SNAME()),
        CONSTRAINT [PK_RADAR_TC_TIPO_BLOQUE] PRIMARY KEY CLUSTERED ([id_tipo_bloque] ASC),
        CONSTRAINT [UQ_RADAR_TC_TIPO_BLOQUE_clave] UNIQUE ([clave_bloque]),
        CONSTRAINT [CK_RADAR_TC_TIPO_BLOQUE_fechas] CHECK ([fec_fin] >= [fec_ini]),
        CONSTRAINT [CK_RADAR_TC_TIPO_BLOQUE_nivel]  CHECK ([nivel] IN ('vista','seccion','grupo','contenedor')),
        CONSTRAINT [CK_RADAR_TC_TIPO_BLOQUE_zona]   CHECK ([zona_default] IN ('arriba','abajo','izquierda','derecha','centro')),
        CONSTRAINT [CK_RADAR_TC_TIPO_BLOQUE_ancho]  CHECK ([ancho_default] BETWEEN 1 AND 12),
        CONSTRAINT [CK_RADAR_TC_TIPO_BLOQUE_alto]   CHECK ([alto_default] IS NULL OR [alto_default] BETWEEN 20 AND 4000)
    );
END;
GO


--=============================================================================
-- Tabla TC DISENO BLOQUE (borrador de trabajo)
--   id_bloque_padre NULL = lienzo raíz de la página.
--   Solo una referencia (id_vista / id_seccion / id_gpo_noticia) llena;
--   ninguna si el tipo es contenedor. El SP valida que coincida con el nivel.
--   Ancho siempre en columnas (1-12); alto_px NULL = automático.
--=============================================================================

IF OBJECT_ID(N'[PORTAL].[RADAR_TC_DISENO_BLOQUE]', N'U') IS NULL
BEGIN
    CREATE TABLE [PORTAL].[RADAR_TC_DISENO_BLOQUE](
        [id_bloque]         BIGINT IDENTITY(1,1) NOT NULL,
        [id_pagina]         BIGINT         NOT NULL,
        [id_bloque_padre]   BIGINT         NULL,
        [id_tipo_bloque]    INT            NOT NULL,
        [id_vista]          BIGINT         NULL,
        [id_seccion]        BIGINT         NULL,
        [id_gpo_noticia]    BIGINT         NULL,
        [titulo]            NVARCHAR(150)  NULL,
        [zona]              VARCHAR(10)    NOT NULL,
        [columna_inicio]    TINYINT        NOT NULL,
        [fila_inicio]       INT            NOT NULL,
        [ancho]             TINYINT        NOT NULL,
        [alto_px]           INT            NULL,
        [orden]             INT            NOT NULL CONSTRAINT [DF_RADAR_TC_DISENO_BLOQUE_orden]   DEFAULT (0),
        [es_lienzo]         BIT            NOT NULL CONSTRAINT [DF_RADAR_TC_DISENO_BLOQUE_lienzo]  DEFAULT (0),
        [oculto_movil]      BIT            NOT NULL CONSTRAINT [DF_RADAR_TC_DISENO_BLOQUE_movil]   DEFAULT (0),
        [color_border]      VARCHAR(20)    NULL,
        [color_background]  VARCHAR(20)    NULL,
        [activo]            BIT            NOT NULL CONSTRAINT [DF_RADAR_TC_DISENO_BLOQUE_activo]   DEFAULT (1),
        [fec_ini]           DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_DISENO_BLOQUE_fec_ini]  DEFAULT (GETDATE()),
        [fec_fin]           DATETIME2(7)   NULL     CONSTRAINT [DF_RADAR_TC_DISENO_BLOQUE_fec_fin]  DEFAULT ('2999-12-31'),
        [fec_act]           DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_DISENO_BLOQUE_fec_act]  DEFAULT (GETDATE()),
        [usr_act]           VARCHAR(50)    NULL,
        [fec_crea]          DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_DISENO_BLOQUE_fec_crea] DEFAULT (GETDATE()),
        [usr_crea]          VARCHAR(50)    NOT NULL CONSTRAINT [DF_RADAR_TC_DISENO_BLOQUE_usr_crea] DEFAULT (SUSER_SNAME()),
        CONSTRAINT [PK_RADAR_TC_DISENO_BLOQUE] PRIMARY KEY CLUSTERED ([id_bloque] ASC),
        CONSTRAINT [CK_RADAR_TC_DISENO_BLOQUE_fechas] CHECK ([fec_fin] >= [fec_ini]),
        -- RN-02
        CONSTRAINT [CK_RADAR_TC_DISENO_BLOQUE_zona]   CHECK ([zona] IN ('arriba','abajo','izquierda','derecha','centro')),
        -- RN-03
        CONSTRAINT [CK_RADAR_TC_DISENO_BLOQUE_ancho]  CHECK ([ancho] BETWEEN 1 AND 12
                                                             AND [columna_inicio] BETWEEN 1 AND 12
                                                             AND [columna_inicio] + [ancho] - 1 <= 12),
        CONSTRAINT [CK_RADAR_TC_DISENO_BLOQUE_fila]   CHECK ([fila_inicio] >= 1),
        CONSTRAINT [CK_RADAR_TC_DISENO_BLOQUE_alto]   CHECK ([alto_px] IS NULL OR [alto_px] BETWEEN 20 AND 4000),
        CONSTRAINT [CK_RADAR_TC_DISENO_BLOQUE_padre]  CHECK ([id_bloque_padre] IS NULL OR [id_bloque_padre] <> [id_bloque]),
        -- A lo más una referencia llena (el SP valida que sea exactamente la del nivel).
        CONSTRAINT [CK_RADAR_TC_DISENO_BLOQUE_nivel]  CHECK (
              CASE WHEN [id_vista]       IS NULL THEN 0 ELSE 1 END
            + CASE WHEN [id_seccion]     IS NULL THEN 0 ELSE 1 END
            + CASE WHEN [id_gpo_noticia] IS NULL THEN 0 ELSE 1 END <= 1)
    );
END;
GO

-- Cargar un lienzo y contar sus 20 bloques (RN-01)
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_RADAR_DISENO_BLOQUE_Lienzo'
               AND object_id = OBJECT_ID(N'PORTAL.RADAR_TC_DISENO_BLOQUE'))
    CREATE NONCLUSTERED INDEX [IX_RADAR_DISENO_BLOQUE_Lienzo]
    ON [PORTAL].[RADAR_TC_DISENO_BLOQUE] ([id_pagina], [id_bloque_padre], [orden])
    INCLUDE ([id_tipo_bloque], [id_vista], [id_seccion], [id_gpo_noticia], [zona], [columna_inicio], [fila_inicio], [ancho])
    WHERE [activo] = 1;
GO

-- RN-06: una misma Vista, Sección o Grupo una sola vez por página
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UQ_RADAR_DISENO_BLOQUE_vista'
               AND object_id = OBJECT_ID(N'PORTAL.RADAR_TC_DISENO_BLOQUE'))
    CREATE UNIQUE NONCLUSTERED INDEX [UQ_RADAR_DISENO_BLOQUE_vista]
    ON [PORTAL].[RADAR_TC_DISENO_BLOQUE] ([id_pagina], [id_vista])
    WHERE [activo] = 1 AND [id_vista] IS NOT NULL;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UQ_RADAR_DISENO_BLOQUE_seccion'
               AND object_id = OBJECT_ID(N'PORTAL.RADAR_TC_DISENO_BLOQUE'))
    CREATE UNIQUE NONCLUSTERED INDEX [UQ_RADAR_DISENO_BLOQUE_seccion]
    ON [PORTAL].[RADAR_TC_DISENO_BLOQUE] ([id_pagina], [id_seccion])
    WHERE [activo] = 1 AND [id_seccion] IS NOT NULL;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UQ_RADAR_DISENO_BLOQUE_grupo'
               AND object_id = OBJECT_ID(N'PORTAL.RADAR_TC_DISENO_BLOQUE'))
    CREATE UNIQUE NONCLUSTERED INDEX [UQ_RADAR_DISENO_BLOQUE_grupo]
    ON [PORTAL].[RADAR_TC_DISENO_BLOQUE] ([id_pagina], [id_gpo_noticia])
    WHERE [activo] = 1 AND [id_gpo_noticia] IS NOT NULL;
GO


--=============================================================================
-- Tabla TC DISENO CONEXION
--   Flechas entre bloques del mismo lienzo (D5: solo se ven en el editor).
--=============================================================================

IF OBJECT_ID(N'[PORTAL].[RADAR_TC_DISENO_CONEXION]', N'U') IS NULL
BEGIN
    CREATE TABLE [PORTAL].[RADAR_TC_DISENO_CONEXION](
        [id_conexion]        BIGINT IDENTITY(1,1) NOT NULL,
        [id_pagina]          BIGINT         NOT NULL,
        [id_bloque_origen]   BIGINT         NOT NULL,
        [id_bloque_destino]  BIGINT         NOT NULL,
        [etiqueta]           NVARCHAR(100)  NULL,
        [orden]              INT            NOT NULL CONSTRAINT [DF_RADAR_TC_DISENO_CONEXION_orden]    DEFAULT (0),
        [activo]             BIT            NOT NULL CONSTRAINT [DF_RADAR_TC_DISENO_CONEXION_activo]   DEFAULT (1),
        [fec_ini]            DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_DISENO_CONEXION_fec_ini]  DEFAULT (GETDATE()),
        [fec_fin]            DATETIME2(7)   NULL     CONSTRAINT [DF_RADAR_TC_DISENO_CONEXION_fec_fin]  DEFAULT ('2999-12-31'),
        [fec_act]            DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_DISENO_CONEXION_fec_act]  DEFAULT (GETDATE()),
        [usr_act]            VARCHAR(50)    NULL,
        [fec_crea]           DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_DISENO_CONEXION_fec_crea] DEFAULT (GETDATE()),
        [usr_crea]           VARCHAR(50)    NOT NULL CONSTRAINT [DF_RADAR_TC_DISENO_CONEXION_usr_crea] DEFAULT (SUSER_SNAME()),
        CONSTRAINT [PK_RADAR_TC_DISENO_CONEXION] PRIMARY KEY CLUSTERED ([id_conexion] ASC),
        CONSTRAINT [CK_RADAR_TC_DISENO_CONEXION_fechas]   CHECK ([fec_fin] >= [fec_ini]),
        -- RN-07
        CONSTRAINT [CK_RADAR_TC_DISENO_CONEXION_conexion] CHECK ([id_bloque_origen] <> [id_bloque_destino])
    );
END;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UQ_RADAR_DISENO_CONEXION_par'
               AND object_id = OBJECT_ID(N'PORTAL.RADAR_TC_DISENO_CONEXION'))
    CREATE UNIQUE NONCLUSTERED INDEX [UQ_RADAR_DISENO_CONEXION_par]
    ON [PORTAL].[RADAR_TC_DISENO_CONEXION] ([id_bloque_origen], [id_bloque_destino])
    WHERE [activo] = 1;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_RADAR_DISENO_CONEXION_Pagina'
               AND object_id = OBJECT_ID(N'PORTAL.RADAR_TC_DISENO_CONEXION'))
    CREATE NONCLUSTERED INDEX [IX_RADAR_DISENO_CONEXION_Pagina]
    ON [PORTAL].[RADAR_TC_DISENO_CONEXION] ([id_pagina])
    INCLUDE ([id_bloque_origen], [id_bloque_destino], [etiqueta], [orden])
    WHERE [activo] = 1;
GO


--=============================================================================
-- Tabla TC DISENO VERSION
--   Foto JSON completa de la página en cada Publicar (P6 / RN-09 / RN-12).
--=============================================================================

IF OBJECT_ID(N'[PORTAL].[RADAR_TC_DISENO_VERSION]', N'U') IS NULL
BEGIN
    CREATE TABLE [PORTAL].[RADAR_TC_DISENO_VERSION](
        [id_version]    BIGINT IDENTITY(1,1) NOT NULL,
        [id_pagina]     BIGINT         NOT NULL,
        [num_version]   INT            NOT NULL,
        [diseno_json]   NVARCHAR(MAX)  NOT NULL,
        [comentario]    NVARCHAR(500)  NOT NULL,
        [es_publicada]  BIT            NOT NULL CONSTRAINT [DF_RADAR_TC_DISENO_VERSION_publicada] DEFAULT (0),
        [activo]        BIT            NOT NULL CONSTRAINT [DF_RADAR_TC_DISENO_VERSION_activo]    DEFAULT (1),
        [fec_ini]       DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_DISENO_VERSION_fec_ini]   DEFAULT (GETDATE()),
        [fec_fin]       DATETIME2(7)   NULL     CONSTRAINT [DF_RADAR_TC_DISENO_VERSION_fec_fin]   DEFAULT ('2999-12-31'),
        [fec_act]       DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_DISENO_VERSION_fec_act]   DEFAULT (GETDATE()),
        [usr_act]       VARCHAR(50)    NULL,
        [fec_crea]      DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_DISENO_VERSION_fec_crea]  DEFAULT (GETDATE()),
        [usr_crea]      VARCHAR(50)    NOT NULL CONSTRAINT [DF_RADAR_TC_DISENO_VERSION_usr_crea]  DEFAULT (SUSER_SNAME()),
        CONSTRAINT [PK_RADAR_TC_DISENO_VERSION] PRIMARY KEY CLUSTERED ([id_version] ASC),
        CONSTRAINT [UQ_RADAR_TC_DISENO_VERSION_num] UNIQUE ([id_pagina], [num_version]),
        CONSTRAINT [CK_RADAR_TC_DISENO_VERSION_fechas] CHECK ([fec_fin] >= [fec_ini]),
        CONSTRAINT [CK_RADAR_TC_DISENO_VERSION_json]   CHECK (ISJSON([diseno_json]) = 1),
        CONSTRAINT [CK_RADAR_TC_DISENO_VERSION_comentario] CHECK (LEN(LTRIM(RTRIM([comentario]))) > 0)
    );
END;
GO

-- Solo una versión publicada por página
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UQ_RADAR_DISENO_VERSION_publicada'
               AND object_id = OBJECT_ID(N'PORTAL.RADAR_TC_DISENO_VERSION'))
    CREATE UNIQUE NONCLUSTERED INDEX [UQ_RADAR_DISENO_VERSION_publicada]
    ON [PORTAL].[RADAR_TC_DISENO_VERSION] ([id_pagina])
    WHERE [es_publicada] = 1;
GO
