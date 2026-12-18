--=============================================================================
-- RADAR · Script único para PRODUCCIÓN
--
-- Junta, en este orden:
--   00_RADAR_catalogos_iconos_colores.sql
--   01_RADAR_editor_tablas.sql
--   02_RADAR_editor_datos.sql
--   03_RADAR_plantilla_tablas.sql
--   04_RADAR_editor_sp.sql
--   05_RADAR_plantilla_sp.sql
--   06_RADAR_noticias_estructura.sql
--   07_RADAR_admin_noticias.sql
--   08_RADAR_publicacion_roles.sql
--   11_RADAR_estructuras_puestos.sql
--   12_RADAR_home_tablero.sql
--   16_RADAR_home_consulta.sql
--   17_RADAR_jerarquia_estructura.sql
--   18_RADAR_jerarquia_uso.sql
--   19_RADAR_poblacion_congelada.sql
--   20_RADAR_jerarquia_admin.sql
--
-- NO se edita a mano: se arma con Codigo\SQL\armar_produccion.ps1 a partir de
-- los scripts de arriba. Si cambias uno, vuelve a armarlo.
-- No incluye 09 y 10 (pruebas), 13 (configuración), 14 (ejemplos) ni 15 (SP opcional).
--
-- Antes de ejecutar:
--   1. Respaldo de la base.
--   2. Deben existir las tablas y SP de RADAR v16 (PORTAL.RADAR_TC_NOTICIA...) y,
--      antes del 07, las tablas del módulo Captura Dinámica (encuestas).
--   3. Cambia [INT_COMER] abajo por el nombre de tu base.
--   4. Revisa la lista @administradores (sección del script 08, casi al final).
--
-- Se puede ejecutar varias veces: cada parte crea solo lo que falta.
-- Si no encuentra RADAR v16 no crea nada: sale primero "No encuentro
-- PORTAL.RADAR_TC_NOTICIA..." y luego varios "Invalid object name" que son
-- de esa misma causa (revisa la base en el USE).
--=============================================================================

USE [INT_COMER]
GO

IF OBJECT_ID(N'[PORTAL].[RADAR_TC_NOTICIA]', N'U') IS NULL
BEGIN
    DECLARE @bd NVARCHAR(128) = DB_NAME();
    RAISERROR(N'No encuentro PORTAL.RADAR_TC_NOTICIA en la base %s: ¿es la base correcta? No se ejecutó nada.', 16, 1, @bd);
    SET NOEXEC ON;
END
GO

--#############################################################################
--# 00_RADAR_catalogos_iconos_colores.sql
--#############################################################################
PRINT N'== 00_RADAR_catalogos_iconos_colores';
GO
--=============================================================================
-- RADAR · Catálogos de iconos y colores
-- 00 - Crea PORTAL.RADAR_TC_ICONO y PORTAL.RADAR_TC_COLOR si la base no los tiene
--
-- Estas dos tablas vienen de los ejemplos v16 "procesos" (EJEMPLO_procesos_v16).
-- El Administrador de noticias (07) las usa en los selectores de icono y color.
--
-- Es seguro en una base que ya las tenga: solo crea la tabla que falta y solo
-- llena una tabla si está vacía. Se puede ejecutar varias veces.
--
-- Al llenarlas pone el catálogo de los ejemplos v16 y, además, los iconos y
-- colores que ya usan las noticias y los objetos de la base, para que el
-- administrador los encuentre al editar.
--=============================================================================

SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
GO

--=============================================================================
-- Iconos (misma definición que v16)
--=============================================================================
IF OBJECT_ID(N'[PORTAL].[RADAR_TC_ICONO]', N'U') IS NULL
BEGIN
    CREATE TABLE [PORTAL].[RADAR_TC_ICONO](
        [id_icono]   INT IDENTITY(1,1) NOT NULL,
        [clave_ico]  NVARCHAR(50)  NOT NULL,
        [nombre_ico] VARCHAR(100)  NOT NULL,
        [desc_ico]   VARCHAR(255)  NULL,
        [ver_fmw]    VARCHAR(20)   NULL,
        [activo]     BIT           NOT NULL CONSTRAINT [DF_RADAR_TC_ICONO_activo]   DEFAULT (1),
        [fec_act]    DATETIME2(7)  NOT NULL CONSTRAINT [DF_RADAR_TC_ICONO_fec_act]  DEFAULT (GETDATE()),
        [usr_act]    VARCHAR(50)   NULL,
        [fec_crea]   DATETIME2(7)  NOT NULL CONSTRAINT [DF_RADAR_TC_ICONO_fec_crea] DEFAULT (GETDATE()),
        [usr_crea]   VARCHAR(50)   NOT NULL CONSTRAINT [DF_RADAR_TC_ICONO_usr_crea] DEFAULT (SUSER_SNAME()),
        CONSTRAINT [PK_RADAR_TC_ICONO] PRIMARY KEY CLUSTERED ([id_icono] ASC),
        CONSTRAINT [UQ_RADAR_TC_ICONO_clave_ico] UNIQUE ([clave_ico])
    );
    PRINT 'Creada PORTAL.RADAR_TC_ICONO';
END;
GO

IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_ICONO)
BEGIN
    DECLARE @u VARCHAR(50) = LEFT(SUSER_SNAME(), 50);
    DECLARE @ico TABLE (clave NVARCHAR(50) NOT NULL, nombre VARCHAR(100) NOT NULL, descr VARCHAR(255) NULL, orden INT NOT NULL);

    INSERT INTO @ico (clave, nombre, descr, orden)
    SELECT v.clave, v.nombre, NULL, 1
      FROM (VALUES
        (N'bi bi-speedometer2', 'Velocimetro'),      (N'bi bi-bar-chart', 'Grafica de Barras'),   (N'bi bi-people', 'Personas'),
        (N'bi bi-briefcase', 'Portafolio'),          (N'bi bi-chat-dots', 'Chat'),                (N'bi bi-piggy-bank', 'Cochinito'),
        (N'bi bi-cash-coin', 'Billete moneda'),      (N'bi bi-credit-card', 'Tarjeta de crédito'),(N'bi bi-calendar2-week', 'Calendario2'),
        (N'bi bi-mortarboard', 'Birrete'),           (N'bi bi-stars', 'Estrellas'),               (N'bi bi-megaphone', 'Megafono'),
        (N'bi bi-rocket-takeoff', 'Cohete despega'), (N'bi bi-book', 'Libro'),                    (N'bi bi-fire', 'Fuego'),
        (N'bi bi-calendar-week', 'Calendario'),      (N'bi bi-bag-plus', 'Bolsa'),                (N'bi bi-gift', 'Regalo'),
        (N'bi bi-caret-down-fill', 'Flecha abajo'),  (N'bi bi-caret-up-fill', 'Flecha arriba'),   (N'bi bi-chevron-right', 'Flecha derecha'),
        (N'bi bi-dot', 'Punto'),                     (N'bi bi-emoji-frown-fill', 'Cara triste'),  (N'bi bi-emoji-neutral-fill', 'Cara neutral'),
        (N'bi bi-emoji-smile-fill', 'Cara sonriente')
      ) v(clave, nombre);

    -- Iconos que ya usan las noticias y los objetos de esta base (SQL dinámico: las columnas pueden no existir)
    DECLARE @usados TABLE (clave NVARCHAR(200) NULL);
    IF COL_LENGTH(N'PORTAL.RADAR_TC_NOTICIA', N'icono') IS NOT NULL
        INSERT INTO @usados EXEC (N'SELECT icono FROM PORTAL.RADAR_TC_NOTICIA');
    IF COL_LENGTH(N'PORTAL.RADAR_TC_NOTICIA', N'icono_mini1') IS NOT NULL
        INSERT INTO @usados EXEC (N'SELECT icono_mini1 FROM PORTAL.RADAR_TC_NOTICIA UNION SELECT icono_mini2 FROM PORTAL.RADAR_TC_NOTICIA UNION SELECT icono_mini3 FROM PORTAL.RADAR_TC_NOTICIA');
    IF COL_LENGTH(N'PORTAL.RADAR_TC_OBJETO', N'icono_objeto') IS NOT NULL
        INSERT INTO @usados EXEC (N'SELECT icono_objeto FROM PORTAL.RADAR_TC_OBJETO');

    INSERT INTO @ico (clave, nombre, descr, orden)
    SELECT DISTINCT LTRIM(RTRIM(x.clave)),
           LEFT(LTRIM(REPLACE(REPLACE(LTRIM(RTRIM(x.clave)), N'bi bi-', N''), N'-', N' ')), 100),
           'Ya se usaba en la base', 2
      FROM @usados x
     WHERE LEN(LTRIM(RTRIM(x.clave))) BETWEEN 1 AND 50;

    INSERT INTO PORTAL.RADAR_TC_ICONO (clave_ico, nombre_ico, desc_ico, ver_fmw, activo, fec_act, usr_act, fec_crea, usr_crea)
    SELECT i.clave, i.nombre, i.descr, CASE WHEN i.clave LIKE N'bi bi-%' THEN 'Bootstrap v1.13.2' END, 1, GETDATE(), @u, GETDATE(), @u
      FROM @ico i
     WHERE i.orden = (SELECT MIN(i2.orden) FROM @ico i2 WHERE i2.clave = i.clave)
     ORDER BY i.orden, i.clave;

    PRINT 'RADAR_TC_ICONO llenada con ' + CAST(@@ROWCOUNT AS VARCHAR(10)) + ' iconos';
END;
GO

--=============================================================================
-- Colores (misma definición que v16)
--=============================================================================
IF OBJECT_ID(N'[PORTAL].[RADAR_TC_COLOR]', N'U') IS NULL
BEGIN
    CREATE TABLE [PORTAL].[RADAR_TC_COLOR](
        [id_color]   INT IDENTITY(1,1) NOT NULL,
        [clave_clr]  NVARCHAR(20)  NOT NULL,
        [nombre_clr] VARCHAR(50)   NOT NULL,
        [desc_clr]   VARCHAR(255)  NOT NULL,
        [ver_fmw]    VARCHAR(20)   NOT NULL,
        [activo]     BIT           NOT NULL CONSTRAINT [DF_RADAR_TC_COLOR_activo]   DEFAULT (1),
        [fec_act]    DATETIME2(7)  NOT NULL CONSTRAINT [DF_RADAR_TC_COLOR_fec_act]  DEFAULT (GETDATE()),
        [usr_act]    VARCHAR(50)   NULL,
        [fec_crea]   DATETIME2(7)  NOT NULL CONSTRAINT [DF_RADAR_TC_COLOR_fec_crea] DEFAULT (GETDATE()),
        [usr_crea]   VARCHAR(50)   NOT NULL CONSTRAINT [DF_RADAR_TC_COLOR_usr_crea] DEFAULT (SUSER_SNAME()),
        CONSTRAINT [PK_RADAR_TC_COLOR] PRIMARY KEY CLUSTERED ([id_color] ASC),
        CONSTRAINT [UQ_RADAR_TC_COLOR_clave_clr] UNIQUE ([clave_clr])
    );
    PRINT 'Creada PORTAL.RADAR_TC_COLOR';
END;
GO

IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_COLOR)
BEGIN
    DECLARE @u VARCHAR(50) = LEFT(SUSER_SNAME(), 50);
    DECLARE @clr TABLE (clave NVARCHAR(20) NOT NULL, nombre VARCHAR(50) NOT NULL, descr VARCHAR(255) NOT NULL, orden INT NOT NULL);

    INSERT INTO @clr (clave, nombre, descr, orden)
    SELECT v.clave, v.nombre, v.descr, 1
      FROM (VALUES
        (N'#ffecec', 'Rojo Borde',   'Borde del contenedor secciones 2 y 3'),
        (N'#c6c6c6', 'Gris Borde',   'Borde del contenedor secciones 2 y 3'),
        (N'#000000', 'Negro',        'Fondo y texto default'),
        (N'#ffffff', 'Blanco',       'Fondo y texto default'),
        (N'#ff8e8e', 'Rojo Kpi',     'Indicador sección 1'),
        (N'#a6f2c9', 'Verde Kpi',    'Indicador sección 2'),
        (N'#e2e20d', 'Amarillo Kpi', 'Indicador sección 3'),
        (N'#787878', 'Gris Icono',   'Icono sección 2')
      ) v(clave, nombre, descr);

    -- Colores #hex que ya usan las noticias, grupos y objetos de esta base
    DECLARE @usados TABLE (clave NVARCHAR(200) NULL);
    DECLARE @col SYSNAME, @tab SYSNAME, @sql NVARCHAR(400);
    DECLARE c CURSOR LOCAL FAST_FORWARD FOR
        SELECT t.name, cl.name
          FROM sys.columns cl
          JOIN sys.tables t ON t.object_id = cl.object_id
         WHERE SCHEMA_NAME(t.schema_id) = N'PORTAL'
           AND t.name IN (N'RADAR_TC_NOTICIA', N'RADAR_TC_GRUPO_NOTICIA', N'RADAR_TC_OBJETO')
           AND cl.name LIKE N'color[_]%';
    OPEN c;
    FETCH NEXT FROM c INTO @tab, @col;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @sql = N'SELECT DISTINCT ' + QUOTENAME(@col) + N' FROM PORTAL.' + QUOTENAME(@tab);
        INSERT INTO @usados EXEC (@sql);
        FETCH NEXT FROM c INTO @tab, @col;
    END;
    CLOSE c; DEALLOCATE c;

    INSERT INTO @clr (clave, nombre, descr, orden)
    SELECT DISTINCT LOWER(LTRIM(RTRIM(x.clave))), LOWER(LTRIM(RTRIM(x.clave))), 'Ya se usaba en la base', 2
      FROM @usados x
     WHERE LTRIM(RTRIM(x.clave)) LIKE N'#%'
       AND LEN(LTRIM(RTRIM(x.clave))) BETWEEN 4 AND 20;

    INSERT INTO PORTAL.RADAR_TC_COLOR (clave_clr, nombre_clr, desc_clr, ver_fmw, activo, fec_act, usr_act, fec_crea, usr_crea)
    SELECT c2.clave, c2.nombre, c2.descr, 'HEX', 1, GETDATE(), @u, GETDATE(), @u
      FROM @clr c2
     WHERE c2.orden = (SELECT MIN(c3.orden) FROM @clr c3 WHERE c3.clave = c2.clave)
     ORDER BY c2.orden, c2.clave;

    PRINT 'RADAR_TC_COLOR llenada con ' + CAST(@@ROWCOUNT AS VARCHAR(10)) + ' colores';
END;
GO

PRINT 'Catálogos de iconos y colores listos.';
GO
GO

--#############################################################################
--# 01_RADAR_editor_tablas.sql
--#############################################################################
PRINT N'== 01_RADAR_editor_tablas';
GO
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
GO

--#############################################################################
--# 02_RADAR_editor_datos.sql
--#############################################################################
PRINT N'== 02_RADAR_editor_datos';
GO
--=============================================================================
-- RADAR · Editor visual de secciones
-- 02 - Datos base: catálogo de la paleta (RADAR_TC_TIPO_BLOQUE)
--
-- Se inserta solo lo que falta (por clave_bloque); se puede ejecutar varias veces.
-- Iconos: clases de Bootstrap Icons (sin el prefijo "bi ").
--=============================================================================

-- USE [INT_COMER]
-- GO

SET NOCOUNT ON;

DECLARE @tipos TABLE (
    clave_bloque  VARCHAR(30),
    nombre_bloque NVARCHAR(100),
    desc_bloque   NVARCHAR(250),
    nivel         VARCHAR(12),
    icono         NVARCHAR(50),
    zona_default  VARCHAR(10),
    ancho_default TINYINT,
    alto_default  INT,
    es_lienzo     BIT,
    posicion      INT
);

INSERT INTO @tipos VALUES
 ('VISTA',          N'Vista',               N'Apunta a una Vista de RADAR; se abre como lienzo para acomodar sus secciones.',      'vista',      N'bi-window-stack',       'centro', 12, NULL, 1, 10),
 ('SECCION',        N'Sección',             N'Apunta a una Sección; pinta sus noticias con RADAR_SP_GET_NOTICIAS_SECCION.',          'seccion',    N'bi-layout-text-window', 'centro', 12, NULL, 1, 20),
 ('GRUPO',          N'Grupo de noticias',   N'Apunta a un Grupo de noticias dentro de una Sección.',                                 'grupo',      N'bi-collection',         'centro',  6, NULL, 0, 30),
 ('CONT_FILA',      N'Contenedor',          N'Caja libre para agrupar bloques; se abre como lienzo.',                                'contenedor', N'bi-bounding-box',       'centro', 12, NULL, 1, 40),
 ('CONT_ENCABEZADO',N'Encabezado',          N'Encabezado fijo del layout (logo, saludo, Ver como, notificaciones). No es noticia.', 'contenedor', N'bi-window-desktop',     'arriba', 12,   64, 0, 50),
 ('CONT_ESPACIO',   N'Espaciador',          N'Espacio vacío para separar bloques.',                                                  'contenedor', N'bi-arrows-expand',      'centro', 12,   24, 0, 60);

INSERT INTO [PORTAL].[RADAR_TC_TIPO_BLOQUE]
    (clave_bloque, nombre_bloque, desc_bloque, nivel, icono, zona_default, ancho_default, alto_default, es_lienzo, posicion,
     activo, fec_ini, fec_fin, fec_act, usr_act, fec_crea, usr_crea)
SELECT t.clave_bloque, t.nombre_bloque, t.desc_bloque, t.nivel, t.icono, t.zona_default, t.ancho_default, t.alto_default, t.es_lienzo, t.posicion,
       1, GETDATE(), '2999-12-31', GETDATE(), SUSER_SNAME(), GETDATE(), SUSER_SNAME()
FROM @tipos t
WHERE NOT EXISTS (SELECT 1 FROM [PORTAL].[RADAR_TC_TIPO_BLOQUE] x WHERE x.clave_bloque = t.clave_bloque);

PRINT CONCAT('Tipos de bloque insertados: ', @@ROWCOUNT);
GO
GO

--#############################################################################
--# 03_RADAR_plantilla_tablas.sql
--#############################################################################
PRINT N'== 03_RADAR_plantilla_tablas';
GO
--=============================================================================
-- RADAR · Sección 10 · Plantilla, estructuras, staff y emulación
-- 03 - Tablas nuevas (10.2, 10.8, 10.9) y catálogos iniciales
--
--   RADAR_TC_ESTRUCTURA            Sucursales, Seguros BDM, Seguros MIS, Premier, Patrimonial, Staff
--   RADAR_TC_NIVEL                 Nacional, Divisional, Subdirección, Sucursal
--   RADAR_TC_ESTRUCTURA_PUESTO     Qué puesto existe en qué estructura y nivel
--   RADAR_TC_EMPLEADO_PLANTILLA    Foto de la plantilla: una fila por persona y estructura
--   RADAR_TC_CARTERA_PROMOTOR      Promotores que cubre un BDM, MIS o gerente de otra estructura
--   RADAR_TC_PERMISO_EMULACION     Reglas "quién puede emular a quién" (P5)
--   RADAR_TC_BITACORA_EMULACION    Quién emuló a quién y cuándo (RN-18, RN-22)
--   RADAR_TC_CARGA_PLANTILLA       Historial de cargas ETL / CSV / XLSX (P6)
--   RADAR_TC_CARGA_ERROR           Errores de validación de una carga
--   RADAR_STG_EMPLEADO_PLANTILLA   Tabla de paso de la plantilla (ETL y carga manual)
--   RADAR_STG_CARTERA_PROMOTOR     Tabla de paso de la cartera
--
-- No se usa RADAR_TC_PLANTILLA porque ya existe para las plantillas HTML.
-- Mismas convenciones que 01_RADAR_editor_tablas: sin llaves foráneas, columnas estándar, re-ejecutable.
--=============================================================================

-- USE [INT_COMER]
-- GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

--=============================================================================
-- Catálogo de estructuras
--=============================================================================
IF OBJECT_ID(N'[PORTAL].[RADAR_TC_ESTRUCTURA]', N'U') IS NULL
BEGIN
    CREATE TABLE [PORTAL].[RADAR_TC_ESTRUCTURA](
        [id_estructura]     BIGINT IDENTITY(1,1) NOT NULL,
        [clave_estructura]  VARCHAR(30)    NOT NULL,
        [nombre_estructura] NVARCHAR(100)  NOT NULL,
        [posicion]          INT            NOT NULL CONSTRAINT [DF_RADAR_TC_ESTRUCTURA_posicion] DEFAULT (0),
        [es_staff]          BIT            NOT NULL CONSTRAINT [DF_RADAR_TC_ESTRUCTURA_es_staff] DEFAULT (0),
        [activo]            BIT            NOT NULL CONSTRAINT [DF_RADAR_TC_ESTRUCTURA_activo]   DEFAULT (1),
        [fec_ini]           DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_ESTRUCTURA_fec_ini]  DEFAULT (GETDATE()),
        [fec_fin]           DATETIME2(7)   NULL     CONSTRAINT [DF_RADAR_TC_ESTRUCTURA_fec_fin]  DEFAULT ('2999-12-31'),
        [fec_act]           DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_ESTRUCTURA_fec_act]  DEFAULT (GETDATE()),
        [usr_act]           VARCHAR(50)    NULL,
        [fec_crea]          DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_ESTRUCTURA_fec_crea] DEFAULT (GETDATE()),
        [usr_crea]          VARCHAR(50)    NOT NULL CONSTRAINT [DF_RADAR_TC_ESTRUCTURA_usr_crea] DEFAULT (SUSER_SNAME()),
        CONSTRAINT [PK_RADAR_TC_ESTRUCTURA] PRIMARY KEY CLUSTERED ([id_estructura] ASC),
        CONSTRAINT [UQ_RADAR_TC_ESTRUCTURA_clave] UNIQUE ([clave_estructura]),
        CONSTRAINT [CK_RADAR_TC_ESTRUCTURA_fechas] CHECK ([fec_fin] >= [fec_ini]),
        CONSTRAINT [CK_RADAR_TC_ESTRUCTURA_nombre_no_vacio] CHECK (LEN(LTRIM(RTRIM([nombre_estructura]))) > 0)
    );
END;
GO

--=============================================================================
-- Catálogo de niveles (orden: 1 = más alto)
--=============================================================================
IF OBJECT_ID(N'[PORTAL].[RADAR_TC_NIVEL]', N'U') IS NULL
BEGIN
    CREATE TABLE [PORTAL].[RADAR_TC_NIVEL](
        [id_nivel]      BIGINT IDENTITY(1,1) NOT NULL,
        [clave_nivel]   VARCHAR(30)    NOT NULL,
        [nombre_nivel]  NVARCHAR(100)  NOT NULL,
        [orden]         INT            NOT NULL,
        [activo]        BIT            NOT NULL CONSTRAINT [DF_RADAR_TC_NIVEL_activo]   DEFAULT (1),
        [fec_ini]       DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_NIVEL_fec_ini]  DEFAULT (GETDATE()),
        [fec_fin]       DATETIME2(7)   NULL     CONSTRAINT [DF_RADAR_TC_NIVEL_fec_fin]  DEFAULT ('2999-12-31'),
        [fec_act]       DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_NIVEL_fec_act]  DEFAULT (GETDATE()),
        [usr_act]       VARCHAR(50)    NULL,
        [fec_crea]      DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_NIVEL_fec_crea] DEFAULT (GETDATE()),
        [usr_crea]      VARCHAR(50)    NOT NULL CONSTRAINT [DF_RADAR_TC_NIVEL_usr_crea] DEFAULT (SUSER_SNAME()),
        CONSTRAINT [PK_RADAR_TC_NIVEL] PRIMARY KEY CLUSTERED ([id_nivel] ASC),
        CONSTRAINT [UQ_RADAR_TC_NIVEL_clave] UNIQUE ([clave_nivel]),
        CONSTRAINT [CK_RADAR_TC_NIVEL_fechas] CHECK ([fec_fin] >= [fec_ini])
    );
END;
GO

--=============================================================================
-- Puesto por estructura y nivel
--   Un mismo clave_puesto vive en varias estructuras (200103 en Sucursales,
--   BDM y Premier) y puede tener otro nombre en cada una.
--=============================================================================
IF OBJECT_ID(N'[PORTAL].[RADAR_TC_ESTRUCTURA_PUESTO]', N'U') IS NULL
BEGIN
    CREATE TABLE [PORTAL].[RADAR_TC_ESTRUCTURA_PUESTO](
        [id_estructura_puesto] BIGINT IDENTITY(1,1) NOT NULL,
        [id_estructura]        BIGINT         NOT NULL,
        [clave_puesto]         INT            NOT NULL,
        [nombre_puesto]        NVARCHAR(150)  NOT NULL,
        [id_nivel]             BIGINT         NOT NULL,
        [posicion]             INT            NOT NULL CONSTRAINT [DF_RADAR_TC_ESTRUCTURA_PUESTO_posicion] DEFAULT (0),
        [activo]               BIT            NOT NULL CONSTRAINT [DF_RADAR_TC_ESTRUCTURA_PUESTO_activo]   DEFAULT (1),
        [fec_ini]              DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_ESTRUCTURA_PUESTO_fec_ini]  DEFAULT (GETDATE()),
        [fec_fin]              DATETIME2(7)   NULL     CONSTRAINT [DF_RADAR_TC_ESTRUCTURA_PUESTO_fec_fin]  DEFAULT ('2999-12-31'),
        [fec_act]              DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_ESTRUCTURA_PUESTO_fec_act]  DEFAULT (GETDATE()),
        [usr_act]              VARCHAR(50)    NULL,
        [fec_crea]             DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_ESTRUCTURA_PUESTO_fec_crea] DEFAULT (GETDATE()),
        [usr_crea]             VARCHAR(50)    NOT NULL CONSTRAINT [DF_RADAR_TC_ESTRUCTURA_PUESTO_usr_crea] DEFAULT (SUSER_SNAME()),
        CONSTRAINT [PK_RADAR_TC_ESTRUCTURA_PUESTO] PRIMARY KEY CLUSTERED ([id_estructura_puesto] ASC),
        CONSTRAINT [CK_RADAR_TC_ESTRUCTURA_PUESTO_fechas] CHECK ([fec_fin] >= [fec_ini])
    );
END;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UQ_RADAR_TC_ESTRUCTURA_PUESTO'
               AND object_id = OBJECT_ID(N'PORTAL.RADAR_TC_ESTRUCTURA_PUESTO'))
    CREATE UNIQUE NONCLUSTERED INDEX [UQ_RADAR_TC_ESTRUCTURA_PUESTO]
    ON [PORTAL].[RADAR_TC_ESTRUCTURA_PUESTO] ([id_estructura], [clave_puesto])
    INCLUDE ([id_nivel], [nombre_puesto])
    WHERE [activo] = 1;
GO

--=============================================================================
-- Plantilla vigente (foto): una fila por persona y estructura
--   Vigente = activo = 1. Al aplicar una carga, las filas que cambian o se
--   van se cierran (activo = 0, fec_fin = fecha de la carga) y se insertan
--   las nuevas; así queda el historial.
--=============================================================================
IF OBJECT_ID(N'[PORTAL].[RADAR_TC_EMPLEADO_PLANTILLA]', N'U') IS NULL
BEGIN
    CREATE TABLE [PORTAL].[RADAR_TC_EMPLEADO_PLANTILLA](
        [id_empleado_plantilla] BIGINT IDENTITY(1,1) NOT NULL,
        [registro]              INT            NOT NULL,
        [nombre]                NVARCHAR(200)  NOT NULL,
        [clave_puesto]          INT            NOT NULL,
        [id_estructura]         BIGINT         NOT NULL,
        [clave_divisional]      VARCHAR(20)    NULL,
        [divisional]            NVARCHAR(150)  NULL,
        [clave_subdireccion]    VARCHAR(20)    NULL,
        [subdireccion]          NVARCHAR(150)  NULL,
        [clave_sucursal]        VARCHAR(20)    NULL,
        [sucursal]              NVARCHAR(150)  NULL,
        [cencos]                INT            NULL,
        [clave_promotor]        VARCHAR(20)    NULL,
        [es_staff]              BIT            NOT NULL CONSTRAINT [DF_RADAR_TC_EMPLEADO_PLANTILLA_staff]    DEFAULT (0),
        [id_carga]              BIGINT         NULL,
        [activo]                BIT            NOT NULL CONSTRAINT [DF_RADAR_TC_EMPLEADO_PLANTILLA_activo]   DEFAULT (1),
        [fec_ini]               DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_EMPLEADO_PLANTILLA_fec_ini]  DEFAULT (GETDATE()),
        [fec_fin]               DATETIME2(7)   NULL     CONSTRAINT [DF_RADAR_TC_EMPLEADO_PLANTILLA_fec_fin]  DEFAULT ('2999-12-31'),
        [fec_act]               DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_EMPLEADO_PLANTILLA_fec_act]  DEFAULT (GETDATE()),
        [usr_act]               VARCHAR(50)    NULL,
        [fec_crea]              DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_EMPLEADO_PLANTILLA_fec_crea] DEFAULT (GETDATE()),
        [usr_crea]              VARCHAR(50)    NOT NULL CONSTRAINT [DF_RADAR_TC_EMPLEADO_PLANTILLA_usr_crea] DEFAULT (SUSER_SNAME()),
        CONSTRAINT [PK_RADAR_TC_EMPLEADO_PLANTILLA] PRIMARY KEY CLUSTERED ([id_empleado_plantilla] ASC),
        CONSTRAINT [CK_RADAR_TC_EMPLEADO_PLANTILLA_fechas] CHECK ([fec_fin] >= [fec_ini])
    );
END;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UQ_RADAR_EMPLEADO_PLANTILLA_vigente'
               AND object_id = OBJECT_ID(N'PORTAL.RADAR_TC_EMPLEADO_PLANTILLA'))
    CREATE UNIQUE NONCLUSTERED INDEX [UQ_RADAR_EMPLEADO_PLANTILLA_vigente]
    ON [PORTAL].[RADAR_TC_EMPLEADO_PLANTILLA] ([registro], [id_estructura])
    INCLUDE ([nombre], [clave_puesto], [cencos], [clave_divisional], [clave_subdireccion], [clave_sucursal], [clave_promotor], [es_staff])
    WHERE [activo] = 1;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_RADAR_EMPLEADO_PLANTILLA_promotor'
               AND object_id = OBJECT_ID(N'PORTAL.RADAR_TC_EMPLEADO_PLANTILLA'))
    CREATE NONCLUSTERED INDEX [IX_RADAR_EMPLEADO_PLANTILLA_promotor]
    ON [PORTAL].[RADAR_TC_EMPLEADO_PLANTILLA] ([clave_promotor])
    WHERE [activo] = 1 AND [clave_promotor] IS NOT NULL;
GO

--=============================================================================
-- Cartera de promotores (D11)
--=============================================================================
IF OBJECT_ID(N'[PORTAL].[RADAR_TC_CARTERA_PROMOTOR]', N'U') IS NULL
BEGIN
    CREATE TABLE [PORTAL].[RADAR_TC_CARTERA_PROMOTOR](
        [id_cartera]            BIGINT IDENTITY(1,1) NOT NULL,
        [registro_responsable]  INT            NOT NULL,
        [id_estructura]         BIGINT         NOT NULL,
        [clave_promotor]        VARCHAR(20)    NOT NULL,
        [id_carga]              BIGINT         NULL,
        [activo]                BIT            NOT NULL CONSTRAINT [DF_RADAR_TC_CARTERA_PROMOTOR_activo]   DEFAULT (1),
        [fec_ini]               DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_CARTERA_PROMOTOR_fec_ini]  DEFAULT (GETDATE()),
        [fec_fin]               DATETIME2(7)   NULL     CONSTRAINT [DF_RADAR_TC_CARTERA_PROMOTOR_fec_fin]  DEFAULT ('2999-12-31'),
        [fec_act]               DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_CARTERA_PROMOTOR_fec_act]  DEFAULT (GETDATE()),
        [usr_act]               VARCHAR(50)    NULL,
        [fec_crea]              DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_CARTERA_PROMOTOR_fec_crea] DEFAULT (GETDATE()),
        [usr_crea]              VARCHAR(50)    NOT NULL CONSTRAINT [DF_RADAR_TC_CARTERA_PROMOTOR_usr_crea] DEFAULT (SUSER_SNAME()),
        CONSTRAINT [PK_RADAR_TC_CARTERA_PROMOTOR] PRIMARY KEY CLUSTERED ([id_cartera] ASC),
        CONSTRAINT [CK_RADAR_TC_CARTERA_PROMOTOR_fechas] CHECK ([fec_fin] >= [fec_ini])
    );
END;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UQ_RADAR_CARTERA_PROMOTOR_vigente'
               AND object_id = OBJECT_ID(N'PORTAL.RADAR_TC_CARTERA_PROMOTOR'))
    CREATE UNIQUE NONCLUSTERED INDEX [UQ_RADAR_CARTERA_PROMOTOR_vigente]
    ON [PORTAL].[RADAR_TC_CARTERA_PROMOTOR] ([registro_responsable], [id_estructura], [clave_promotor])
    WHERE [activo] = 1;
GO

--=============================================================================
-- Permisos de emulación (10.8)
--   quien_tipo:  registro | puesto | estructura | staff
--   quien_valor: registro, clave_puesto o clave_estructura (NULL si es staff)
--   obj_*:       a quién puede emular; NULL = cualquiera
--=============================================================================
IF OBJECT_ID(N'[PORTAL].[RADAR_TC_PERMISO_EMULACION]', N'U') IS NULL
BEGIN
    CREATE TABLE [PORTAL].[RADAR_TC_PERMISO_EMULACION](
        [id_permiso]              BIGINT IDENTITY(1,1) NOT NULL,
        [quien_tipo]              VARCHAR(15)    NOT NULL,
        [quien_valor]             VARCHAR(30)    NULL,
        [obj_id_estructura]       BIGINT         NULL,
        [obj_id_nivel]            BIGINT         NULL,
        [obj_clave_puesto]        INT            NULL,
        [obj_clave_divisional]    VARCHAR(20)    NULL,
        [obj_clave_subdireccion]  VARCHAR(20)    NULL,
        [obj_clave_sucursal]      VARCHAR(20)    NULL,
        [obj_registro]            INT            NULL,
        [solo_su_linea]           BIT            NOT NULL CONSTRAINT [DF_RADAR_TC_PERMISO_EMULACION_linea]    DEFAULT (0),
        [motivo]                  NVARCHAR(500)  NOT NULL,
        [autorizado_por]          VARCHAR(50)    NOT NULL,
        [activo]                  BIT            NOT NULL CONSTRAINT [DF_RADAR_TC_PERMISO_EMULACION_activo]   DEFAULT (1),
        [fec_ini]                 DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_PERMISO_EMULACION_fec_ini]  DEFAULT (GETDATE()),
        [fec_fin]                 DATETIME2(7)   NULL     CONSTRAINT [DF_RADAR_TC_PERMISO_EMULACION_fec_fin]  DEFAULT ('2999-12-31'),
        [fec_act]                 DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_PERMISO_EMULACION_fec_act]  DEFAULT (GETDATE()),
        [usr_act]                 VARCHAR(50)    NULL,
        [fec_crea]                DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_PERMISO_EMULACION_fec_crea] DEFAULT (GETDATE()),
        [usr_crea]                VARCHAR(50)    NOT NULL CONSTRAINT [DF_RADAR_TC_PERMISO_EMULACION_usr_crea] DEFAULT (SUSER_SNAME()),
        CONSTRAINT [PK_RADAR_TC_PERMISO_EMULACION] PRIMARY KEY CLUSTERED ([id_permiso] ASC),
        CONSTRAINT [CK_RADAR_TC_PERMISO_EMULACION_fechas] CHECK ([fec_fin] >= [fec_ini]),
        CONSTRAINT [CK_RADAR_TC_PERMISO_EMULACION_quien] CHECK (
               ([quien_tipo] = 'staff' AND [quien_valor] IS NULL)
            OR ([quien_tipo] IN ('registro', 'puesto', 'estructura') AND [quien_valor] IS NOT NULL)),
        CONSTRAINT [CK_RADAR_TC_PERMISO_EMULACION_motivo] CHECK (LEN(LTRIM(RTRIM([motivo]))) > 0)
    );
END;
GO

--=============================================================================
-- Bitácora de emulación (RN-18, RN-22)
--   origen: portal | vista_previa
--   motivo_fin: usuario | permiso | baja | nueva | sesion
--=============================================================================
IF OBJECT_ID(N'[PORTAL].[RADAR_TC_BITACORA_EMULACION]', N'U') IS NULL
BEGIN
    CREATE TABLE [PORTAL].[RADAR_TC_BITACORA_EMULACION](
        [id_bitacora]       BIGINT IDENTITY(1,1) NOT NULL,
        [registro_real]     INT            NULL,
        [usuario_real]      VARCHAR(50)    NOT NULL,
        [registro_emulado]  INT            NOT NULL,
        [id_estructura]     BIGINT         NULL,
        [id_permiso]        BIGINT         NULL,
        [es_administrador]  BIT            NOT NULL CONSTRAINT [DF_RADAR_TC_BITACORA_EMULACION_admin] DEFAULT (0),
        [origen]            VARCHAR(15)    NOT NULL CONSTRAINT [DF_RADAR_TC_BITACORA_EMULACION_origen] DEFAULT ('portal'),
        [fec_inicio]        DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_BITACORA_EMULACION_inicio] DEFAULT (GETDATE()),
        [fec_fin]           DATETIME2(7)   NULL,
        [motivo_fin]        VARCHAR(15)    NULL,
        [ip]                VARCHAR(45)    NULL,
        [pagina]            NVARCHAR(300)  NULL,
        [fec_crea]          DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_BITACORA_EMULACION_fec_crea] DEFAULT (GETDATE()),
        [usr_crea]          VARCHAR(50)    NOT NULL CONSTRAINT [DF_RADAR_TC_BITACORA_EMULACION_usr_crea] DEFAULT (SUSER_SNAME()),
        CONSTRAINT [PK_RADAR_TC_BITACORA_EMULACION] PRIMARY KEY CLUSTERED ([id_bitacora] ASC),
        CONSTRAINT [CK_RADAR_TC_BITACORA_EMULACION_fechas] CHECK ([fec_fin] IS NULL OR [fec_fin] >= [fec_inicio]),
        CONSTRAINT [CK_RADAR_TC_BITACORA_EMULACION_origen] CHECK ([origen] IN ('portal', 'vista_previa'))
    );
END;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_RADAR_BITACORA_EMULACION_fecha'
               AND object_id = OBJECT_ID(N'PORTAL.RADAR_TC_BITACORA_EMULACION'))
    CREATE NONCLUSTERED INDEX [IX_RADAR_BITACORA_EMULACION_fecha]
    ON [PORTAL].[RADAR_TC_BITACORA_EMULACION] ([fec_inicio])
    INCLUDE ([registro_real], [usuario_real], [registro_emulado], [fec_fin]);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_RADAR_BITACORA_EMULACION_abiertas'
               AND object_id = OBJECT_ID(N'PORTAL.RADAR_TC_BITACORA_EMULACION'))
    CREATE NONCLUSTERED INDEX [IX_RADAR_BITACORA_EMULACION_abiertas]
    ON [PORTAL].[RADAR_TC_BITACORA_EMULACION] ([registro_emulado])
    WHERE [fec_fin] IS NULL;
GO

--=============================================================================
-- Cargas de plantilla y cartera (P6)
--   estado: EnProceso | Validada | Aplicada | Rechazada | Cancelada
--=============================================================================
IF OBJECT_ID(N'[PORTAL].[RADAR_TC_CARGA_PLANTILLA]', N'U') IS NULL
BEGIN
    CREATE TABLE [PORTAL].[RADAR_TC_CARGA_PLANTILLA](
        [id_carga]          BIGINT IDENTITY(1,1) NOT NULL,
        [tipo_carga]        VARCHAR(10)    NOT NULL,
        [origen]            VARCHAR(5)     NOT NULL,
        [nombre_archivo]    NVARCHAR(260)  NULL,
        [total_filas]       INT            NOT NULL CONSTRAINT [DF_RADAR_TC_CARGA_PLANTILLA_total]   DEFAULT (0),
        [altas]             INT            NOT NULL CONSTRAINT [DF_RADAR_TC_CARGA_PLANTILLA_altas]   DEFAULT (0),
        [bajas]             INT            NOT NULL CONSTRAINT [DF_RADAR_TC_CARGA_PLANTILLA_bajas]   DEFAULT (0),
        [cambios]           INT            NOT NULL CONSTRAINT [DF_RADAR_TC_CARGA_PLANTILLA_cambios] DEFAULT (0),
        [errores]           INT            NOT NULL CONSTRAINT [DF_RADAR_TC_CARGA_PLANTILLA_errores] DEFAULT (0),
        [vigentes_antes]    INT            NOT NULL CONSTRAINT [DF_RADAR_TC_CARGA_PLANTILLA_antes]   DEFAULT (0),
        [estado]            VARCHAR(15)    NOT NULL CONSTRAINT [DF_RADAR_TC_CARGA_PLANTILLA_estado]  DEFAULT ('EnProceso'),
        [fec_aplicacion]    DATETIME2(7)   NULL,
        [usr_aplicacion]    VARCHAR(50)    NULL,
        [activo]            BIT            NOT NULL CONSTRAINT [DF_RADAR_TC_CARGA_PLANTILLA_activo]   DEFAULT (1),
        [fec_act]           DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_CARGA_PLANTILLA_fec_act]  DEFAULT (GETDATE()),
        [usr_act]           VARCHAR(50)    NULL,
        [fec_crea]          DATETIME2(7)   NOT NULL CONSTRAINT [DF_RADAR_TC_CARGA_PLANTILLA_fec_crea] DEFAULT (GETDATE()),
        [usr_crea]          VARCHAR(50)    NOT NULL CONSTRAINT [DF_RADAR_TC_CARGA_PLANTILLA_usr_crea] DEFAULT (SUSER_SNAME()),
        CONSTRAINT [PK_RADAR_TC_CARGA_PLANTILLA] PRIMARY KEY CLUSTERED ([id_carga] ASC),
        CONSTRAINT [CK_RADAR_TC_CARGA_PLANTILLA_tipo]   CHECK ([tipo_carga] IN ('PLANTILLA', 'CARTERA')),
        CONSTRAINT [CK_RADAR_TC_CARGA_PLANTILLA_origen] CHECK ([origen] IN ('ETL', 'CSV', 'XLSX')),
        CONSTRAINT [CK_RADAR_TC_CARGA_PLANTILLA_estado] CHECK ([estado] IN ('EnProceso', 'Validada', 'Aplicada', 'Rechazada', 'Cancelada'))
    );
END;
GO

IF OBJECT_ID(N'[PORTAL].[RADAR_TC_CARGA_ERROR]', N'U') IS NULL
BEGIN
    CREATE TABLE [PORTAL].[RADAR_TC_CARGA_ERROR](
        [id_error]   BIGINT IDENTITY(1,1) NOT NULL,
        [id_carga]   BIGINT         NOT NULL,
        [num_fila]   INT            NOT NULL,
        [columna]    VARCHAR(50)    NOT NULL,
        [valor]      NVARCHAR(200)  NULL,
        [mensaje]    NVARCHAR(300)  NOT NULL,
        CONSTRAINT [PK_RADAR_TC_CARGA_ERROR] PRIMARY KEY CLUSTERED ([id_error] ASC)
    );
    CREATE NONCLUSTERED INDEX [IX_RADAR_TC_CARGA_ERROR_carga] ON [PORTAL].[RADAR_TC_CARGA_ERROR] ([id_carga], [num_fila]);
END;
GO

--=============================================================================
-- Tablas de paso (las llena el ETL o la carga manual; mismo layout)
--   Todo llega como texto para poder reportar errores de formato por fila.
--=============================================================================
IF OBJECT_ID(N'[PORTAL].[RADAR_STG_EMPLEADO_PLANTILLA]', N'U') IS NULL
BEGIN
    CREATE TABLE [PORTAL].[RADAR_STG_EMPLEADO_PLANTILLA](
        [id_carga]            BIGINT         NOT NULL,
        [num_fila]            INT            NOT NULL,
        [registro]            NVARCHAR(50)   NULL,
        [nombre]              NVARCHAR(200)  NULL,
        [clave_puesto]        NVARCHAR(50)   NULL,
        [estructura]          NVARCHAR(100)  NULL,
        [clave_divisional]    NVARCHAR(50)   NULL,
        [divisional]          NVARCHAR(150)  NULL,
        [clave_subdireccion]  NVARCHAR(50)   NULL,
        [subdireccion]        NVARCHAR(150)  NULL,
        [clave_sucursal]      NVARCHAR(50)   NULL,
        [sucursal]            NVARCHAR(150)  NULL,
        [cencos]              NVARCHAR(50)   NULL,
        [clave_promotor]      NVARCHAR(50)   NULL,
        [es_staff]            NVARCHAR(10)   NULL,
        CONSTRAINT [PK_RADAR_STG_EMPLEADO_PLANTILLA] PRIMARY KEY CLUSTERED ([id_carga], [num_fila])
    );
END;
GO

IF OBJECT_ID(N'[PORTAL].[RADAR_STG_CARTERA_PROMOTOR]', N'U') IS NULL
BEGIN
    CREATE TABLE [PORTAL].[RADAR_STG_CARTERA_PROMOTOR](
        [id_carga]              BIGINT         NOT NULL,
        [num_fila]              INT            NOT NULL,
        [registro_responsable]  NVARCHAR(50)   NULL,
        [estructura]            NVARCHAR(100)  NULL,
        [clave_promotor]        NVARCHAR(50)   NULL,
        CONSTRAINT [PK_RADAR_STG_CARTERA_PROMOTOR] PRIMARY KEY CLUSTERED ([id_carga], [num_fila])
    );
END;
GO

--=============================================================================
-- Catálogos iniciales (se insertan solo los que faltan)
--   Claves leídas de la foto de la plantilla: VALIDAR contra la fuente oficial.
--=============================================================================
SET NOCOUNT ON;

INSERT INTO PORTAL.RADAR_TC_ESTRUCTURA (clave_estructura, nombre_estructura, posicion, es_staff, usr_act, usr_crea)
SELECT v.clave, v.nombre, v.posicion, v.staff, 'catalogo', 'catalogo'
  FROM (VALUES ('SUCURSALES',  N'Sucursales',   10, 0),
               ('SEGUROS_BDM', N'Seguros BDM',  20, 0),
               ('SEGUROS_MIS', N'Seguros MIS',  30, 0),
               ('PREMIER',     N'Premier',      40, 0),
               ('PATRIMONIAL', N'Patrimonial',  50, 0),
               ('STAFF',       N'Staff',        90, 1)) v (clave, nombre, posicion, staff)
 WHERE NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_ESTRUCTURA e WHERE e.clave_estructura = v.clave);

INSERT INTO PORTAL.RADAR_TC_NIVEL (clave_nivel, nombre_nivel, orden, usr_act, usr_crea)
SELECT v.clave, v.nombre, v.orden, 'catalogo', 'catalogo'
  FROM (VALUES ('NACIONAL',     N'Nacional',     1),
               ('DIVISIONAL',   N'Divisional',   2),
               ('SUBDIRECCION', N'Subdirección', 3),
               ('SUCURSAL',     N'Sucursal',     4)) v (clave, nombre, orden)
 WHERE NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_NIVEL n WHERE n.clave_nivel = v.clave);

-- Puestos por estructura (10.1). Faltan en la foto: Director General de Seguros BDM y
-- Ej Jr de Seguros BDM (sin clave legible); agregarlos cuando se confirmen.
INSERT INTO PORTAL.RADAR_TC_ESTRUCTURA_PUESTO (id_estructura, clave_puesto, nombre_puesto, id_nivel, posicion, usr_act, usr_crea)
SELECT e.id_estructura, v.puesto, v.nombre, n.id_nivel, v.posicion, 'catalogo', 'catalogo'
  FROM (VALUES
        ('SUCURSALES',  200111, N'Director General',              'NACIONAL',     10),
        ('SUCURSALES',  200158, N'Divisional',                    'DIVISIONAL',   20),
        ('SUCURSALES',  200134, N'Subdirector',                   'SUBDIRECCION', 30),
        ('SUCURSALES',  200103, N'Gerente',                       'SUCURSAL',     40),
        ('SUCURSALES',  500559, N'Ej Premier',                    'SUCURSAL',     50),
        ('SUCURSALES',  200068, N'Ej One',                        'SUCURSAL',     60),
        ('SUCURSALES',  501038, N'Ej Jr',                         'SUCURSAL',     70),
        ('SEGUROS_BDM', 200189, N'Subdirector Premier',           'DIVISIONAL',   20),
        ('SEGUROS_BDM', 200900, N'Gerente Premier',               'SUBDIRECCION', 30),
        ('SEGUROS_BDM', 200132, N'BDM',                           'SUBDIRECCION', 35),
        ('SEGUROS_BDM', 200103, N'Gerente',                       'SUCURSAL',     40),
        ('SEGUROS_BDM', 500559, N'Ej Premier',                    'SUCURSAL',     50),
        ('SEGUROS_BDM', 200068, N'Ej One',                        'SUCURSAL',     60),
        ('SEGUROS_MIS', 200131, N'Director General',              'NACIONAL',     10),
        ('SEGUROS_MIS', 200189, N'Subdirector Premier',           'DIVISIONAL',   20),
        ('SEGUROS_MIS', 200901, N'MIS Premier',                   'SUBDIRECCION', 30),
        ('SEGUROS_MIS', 500559, N'Ej Premier',                    'SUCURSAL',     40),
        ('PREMIER',     200419, N'Nacional',                      'NACIONAL',     10),
        ('PREMIER',     200158, N'Divisional',                    'DIVISIONAL',   20),
        ('PREMIER',     200189, N'Subdirector Premier',           'DIVISIONAL',   25),
        ('PREMIER',     501366, N'Gerente Premier',               'SUBDIRECCION', 30),
        ('PREMIER',     200103, N'Gerente',                       'SUCURSAL',     40),
        ('PREMIER',     500559, N'Ej Premier',                    'SUCURSAL',     50),
        ('PATRIMONIAL', 200121, N'Director Patrimonial',          'NACIONAL',     10),
        ('PATRIMONIAL', 200123, N'Gerente Patrimonial',           'NACIONAL',     15),
        ('PATRIMONIAL', 200124, N'Mis Patrimonial',               'DIVISIONAL',   20),
        ('PATRIMONIAL', 200125, N'Ej Premier Patrimonial',        'DIVISIONAL',   25)
       ) v (estructura, puesto, nombre, nivel, posicion)
  JOIN PORTAL.RADAR_TC_ESTRUCTURA e ON e.clave_estructura = v.estructura
  JOIN PORTAL.RADAR_TC_NIVEL n      ON n.clave_nivel = v.nivel
 WHERE NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_ESTRUCTURA_PUESTO x
                    WHERE x.id_estructura = e.id_estructura AND x.clave_puesto = v.puesto AND x.activo = 1);

PRINT 'Catálogos de estructura listos.';
GO
GO

--#############################################################################
--# 04_RADAR_editor_sp.sql
--#############################################################################
PRINT N'== 04_RADAR_editor_sp';
GO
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
GO

--#############################################################################
--# 05_RADAR_plantilla_sp.sql
--#############################################################################
PRINT N'== 05_RADAR_plantilla_sp';
GO
--=============================================================================
-- RADAR · Sección 10 · Plantilla, estructuras, staff y emulación
-- 05 - Funciones y procedimientos almacenados
--
--   Perfil y catálogos
--     RADAR_SP_PLANTILLA_CATALOGOS      estructuras, niveles y puestos por estructura
--     RADAR_SP_PLANTILLA_PERFIL         estructuras de una persona (10.3) y si puede emular
--   Emulación (10.4, 10.8)
--     RADAR_FN_EMULACION_REGLAS         reglas vigentes que incluyen a una persona como "quién"
--     RADAR_FN_EMULACION_PERMITIDOS     a quién puede emular una persona (y con qué regla)
--     RADAR_SP_EMULACION_BUSCAR         selector "Ver como" (RN-21): solo personas permitidas
--     RADAR_SP_EMULACION_VALIDAR        revalida en cada petición (RN-14, RN-19, RN-23)
--     RADAR_SP_EMULACION_INICIAR        valida y abre la bitácora (RN-18, RN-22)
--     RADAR_SP_EMULACION_TERMINAR       cierra la bitácora
--     RADAR_SP_BITACORA_CONSULTA        P5 · consulta de la bitácora
--   Permisos (P5)
--     RADAR_SP_PERMISO_LISTA / _GUARDAR / _DESACTIVAR / _PROBAR
--   Cargas de plantilla y cartera (P6, 10.9)
--     RADAR_FN_STG_PLANTILLA / RADAR_FN_STG_CARTERA   filas de paso ya convertidas
--     RADAR_SP_CARGA_CREAR / _VALIDAR / _DETALLE / _ERRORES / _APLICAR / _CANCELAR / _HISTORIAL
--
-- El ETL semanal y la carga manual usan los mismos SP:
--   CARGA_CREAR -> llenar la tabla de paso con id_carga -> CARGA_VALIDAR -> CARGA_APLICAR.
--
-- Errores de negocio: THROW 50020..50059 con el mensaje para el usuario.
-- Requiere 03_RADAR_plantilla_tablas.sql.
--=============================================================================

-- USE [INT_COMER]
-- GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

--=============================================================================
-- Catálogos (P1, P5, P6)
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_PLANTILLA_CATALOGOS]
AS
BEGIN
    SET NOCOUNT ON;

    SELECT id_estructura, clave_estructura, nombre_estructura, posicion, es_staff
      FROM PORTAL.RADAR_TC_ESTRUCTURA WITH (NOLOCK) WHERE activo = 1 ORDER BY posicion, nombre_estructura;

    SELECT id_nivel, clave_nivel, nombre_nivel, orden
      FROM PORTAL.RADAR_TC_NIVEL WITH (NOLOCK) WHERE activo = 1 ORDER BY orden;

    SELECT ep.id_estructura, ep.clave_puesto, ep.nombre_puesto, ep.id_nivel, ep.posicion
      FROM PORTAL.RADAR_TC_ESTRUCTURA_PUESTO ep WITH (NOLOCK)
     WHERE ep.activo = 1
     ORDER BY ep.id_estructura, ep.posicion;
END;
GO

--=============================================================================
-- Reglas de emulación vigentes que incluyen a @registroReal como "quién".
--   Las de tipo registro aplican aunque la persona no esté en la plantilla.
--   q_* = datos de la fila de plantilla que habilita la regla (para "solo su línea").
--=============================================================================
CREATE OR ALTER FUNCTION [PORTAL].[RADAR_FN_EMULACION_REGLAS] (@registroReal INT)
RETURNS TABLE
AS
RETURN
    WITH quien AS (
        SELECT p.registro, p.clave_puesto, e.clave_estructura,
               CAST(CASE WHEN p.es_staff = 1 OR e.es_staff = 1 THEN 1 ELSE 0 END AS BIT) AS es_staff,
               p.clave_divisional, p.clave_subdireccion, p.clave_sucursal, n.orden AS orden_nivel
          FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA p
          JOIN PORTAL.RADAR_TC_ESTRUCTURA e ON e.id_estructura = p.id_estructura
          LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA_PUESTO ep
                 ON ep.id_estructura = p.id_estructura AND ep.clave_puesto = p.clave_puesto AND ep.activo = 1
          LEFT JOIN PORTAL.RADAR_TC_NIVEL n ON n.id_nivel = ep.id_nivel
         WHERE p.activo = 1 AND p.registro = @registroReal
    )
    SELECT r.id_permiso, r.quien_tipo, r.quien_valor,
           r.obj_id_estructura, r.obj_id_nivel, r.obj_clave_puesto, r.obj_clave_divisional,
           r.obj_clave_subdireccion, r.obj_clave_sucursal, r.obj_registro, r.solo_su_linea,
           q.clave_divisional AS q_divisional, q.clave_subdireccion AS q_subdireccion,
           q.clave_sucursal AS q_sucursal, q.orden_nivel AS q_orden_nivel
      FROM PORTAL.RADAR_TC_PERMISO_EMULACION r
      LEFT JOIN quien q
             ON (r.quien_tipo = 'registro'   AND r.quien_valor = CONVERT(VARCHAR(30), q.registro))
             OR (r.quien_tipo = 'puesto'     AND r.quien_valor = CONVERT(VARCHAR(30), q.clave_puesto))
             OR (r.quien_tipo = 'estructura' AND r.quien_valor = q.clave_estructura)
             OR (r.quien_tipo = 'staff'      AND q.es_staff = 1)
     WHERE r.activo = 1
       AND r.fec_ini <= GETDATE() AND ISNULL(r.fec_fin, '2999-12-31') >= GETDATE()
       AND (q.registro IS NOT NULL
            OR (r.quien_tipo = 'registro' AND r.quien_valor = CONVERT(VARCHAR(30), @registroReal)));
GO

--=============================================================================
-- A quién puede emular @registroReal (sin contar el rol Administrador, D12).
--   Una fila por persona-estructura-regla que lo permite.
--   "Solo su línea": misma divisional / subdirección / sucursal según el nivel
--   del puesto con el que la regla lo incluye (Nacional = cualquiera).
--   El 18 vuelve a crear esta función y RADAR_FN_EMULACION_REGLAS para que "solo su línea" use la
--   jerarquía (script 17): si vuelves a ejecutar este, ejecuta después el 11 y el 18.
--=============================================================================
CREATE OR ALTER FUNCTION [PORTAL].[RADAR_FN_EMULACION_PERMITIDOS] (@registroReal INT, @registroObjetivo INT)
RETURNS TABLE
AS
RETURN
    SELECT o.registro, o.id_estructura, r.id_permiso
      FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA o
      LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA_PUESTO oep
             ON oep.id_estructura = o.id_estructura AND oep.clave_puesto = o.clave_puesto AND oep.activo = 1
      JOIN PORTAL.RADAR_FN_EMULACION_REGLAS(@registroReal) r
        ON (r.obj_id_estructura      IS NULL OR r.obj_id_estructura      = o.id_estructura)
       AND (r.obj_id_nivel           IS NULL OR r.obj_id_nivel           = oep.id_nivel)
       AND (r.obj_clave_puesto       IS NULL OR r.obj_clave_puesto       = o.clave_puesto)
       AND (r.obj_clave_divisional   IS NULL OR r.obj_clave_divisional   = o.clave_divisional)
       AND (r.obj_clave_subdireccion IS NULL OR r.obj_clave_subdireccion = o.clave_subdireccion)
       AND (r.obj_clave_sucursal     IS NULL OR r.obj_clave_sucursal     = o.clave_sucursal)
       AND (r.obj_registro           IS NULL OR r.obj_registro           = o.registro)
       AND (r.solo_su_linea = 0
            OR r.q_orden_nivel = 1
            OR (r.q_orden_nivel = 2 AND o.clave_divisional   = r.q_divisional)
            OR (r.q_orden_nivel = 3 AND o.clave_subdireccion = r.q_subdireccion)
            OR (r.q_orden_nivel = 4 AND o.clave_sucursal     = r.q_sucursal))
     WHERE o.activo = 1
       AND o.registro <> @registroReal
       AND (@registroObjetivo IS NULL OR o.registro = @registroObjetivo);
GO

--=============================================================================
-- Perfil de una persona (10.3)
--   RS1: una fila por estructura vigente, ordenadas por posición (la primera es la de entrada).
--   RS2: puede_emular (tiene al menos una regla vigente como "quién").
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_PLANTILLA_PERFIL]
    @registro INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT p.registro, p.nombre, p.id_estructura, e.clave_estructura, e.nombre_estructura, e.posicion,
           CAST(CASE WHEN p.es_staff = 1 OR e.es_staff = 1 THEN 1 ELSE 0 END AS BIT) AS es_staff,
           p.clave_puesto, COALESCE(ep.nombre_puesto, pu.nombre_puesto) AS nombre_puesto,
           ep.id_nivel, n.nombre_nivel,
           p.clave_divisional, p.divisional, p.clave_subdireccion, p.subdireccion,
           p.clave_sucursal, p.sucursal, p.cencos, p.clave_promotor
      FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA p WITH (NOLOCK)
      JOIN PORTAL.RADAR_TC_ESTRUCTURA e WITH (NOLOCK) ON e.id_estructura = p.id_estructura
      LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA_PUESTO ep WITH (NOLOCK)
             ON ep.id_estructura = p.id_estructura AND ep.clave_puesto = p.clave_puesto AND ep.activo = 1
      LEFT JOIN PORTAL.RADAR_TC_NIVEL n WITH (NOLOCK) ON n.id_nivel = ep.id_nivel
      OUTER APPLY (SELECT TOP (1) cp.nombre_puesto FROM PORTAL.RADAR_TC_ESTRUCTURA_PUESTO cp WITH (NOLOCK)
                    WHERE cp.clave_puesto = p.clave_puesto ORDER BY cp.activo DESC, cp.id_estructura_puesto) pu
     WHERE p.activo = 1 AND p.registro = @registro
     ORDER BY e.posicion, e.nombre_estructura;

    SELECT CAST(CASE WHEN EXISTS (SELECT 1 FROM PORTAL.RADAR_FN_EMULACION_REGLAS(@registro)) THEN 1 ELSE 0 END AS BIT) AS puede_emular;
END;
GO

--=============================================================================
-- Selector "Ver como" (10.4, RN-21)
--   Desde 3 caracteres; por registro, nombre, clave de promotor o sucursal;
--   máximo 20; filtros opcionales por estructura y nivel.
--   El administrador (D12) ve a cualquiera; los demás, solo a los permitidos.
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_EMULACION_BUSCAR]
    @registroReal INT,
    @esAdmin      BIT,
    @texto        NVARCHAR(100),
    @idEstructura BIGINT = NULL,
    @idNivel      BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @texto = LTRIM(RTRIM(ISNULL(@texto, N'')));

    DECLARE @patron NVARCHAR(120) = REPLACE(REPLACE(REPLACE(@texto, N'[', N'[[]'), N'%', N'[%]'), N'_', N'[_]');

    SELECT TOP (20)
           p.registro, p.nombre, p.id_estructura, e.nombre_estructura,
           p.clave_puesto, COALESCE(ep.nombre_puesto, pu.nombre_puesto) AS nombre_puesto,
           ep.id_nivel, n.nombre_nivel, p.clave_sucursal, p.sucursal, p.cencos, p.clave_promotor
      FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA p WITH (NOLOCK)
      JOIN PORTAL.RADAR_TC_ESTRUCTURA e WITH (NOLOCK) ON e.id_estructura = p.id_estructura
      LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA_PUESTO ep WITH (NOLOCK)
             ON ep.id_estructura = p.id_estructura AND ep.clave_puesto = p.clave_puesto AND ep.activo = 1
      LEFT JOIN PORTAL.RADAR_TC_NIVEL n WITH (NOLOCK) ON n.id_nivel = ep.id_nivel
      OUTER APPLY (SELECT TOP (1) cp.nombre_puesto FROM PORTAL.RADAR_TC_ESTRUCTURA_PUESTO cp WITH (NOLOCK)
                    WHERE cp.clave_puesto = p.clave_puesto ORDER BY cp.activo DESC, cp.id_estructura_puesto) pu
     WHERE p.activo = 1
       AND LEN(@texto) >= 3
       AND p.registro <> ISNULL(@registroReal, -1)
       AND (@idEstructura IS NULL OR p.id_estructura = @idEstructura)
       AND (@idNivel IS NULL OR ep.id_nivel = @idNivel)
       AND (   CONVERT(NVARCHAR(20), p.registro) LIKE @patron + N'%'
            OR p.nombre COLLATE Latin1_General_CI_AI LIKE N'%' + @patron + N'%'
            OR p.clave_promotor LIKE @patron + N'%'
            OR p.clave_sucursal = @texto
            OR p.sucursal COLLATE Latin1_General_CI_AI LIKE N'%' + @patron + N'%')
       AND (@esAdmin = 1 OR EXISTS (
               SELECT 1 FROM PORTAL.RADAR_FN_EMULACION_PERMITIDOS(@registroReal, p.registro) x
                WHERE x.id_estructura = p.id_estructura))
     ORDER BY p.nombre, e.posicion;
END;
GO

--=============================================================================
-- Valida una emulación (RN-14, RN-19, RN-23) · función en línea
--   La comparten EMULACION_VALIDAR, EMULACION_INICIAR y PERMISO_PROBAR, así
--   "Probar permiso" responde exactamente lo mismo que el comportamiento real.
--   La emulación siempre parte del usuario real (@registroReal), nunca en cadena.
--   Una fila: permitido, id_permiso, id_estructura (la pedida o la de menor posición), mensaje.
--=============================================================================
CREATE OR ALTER FUNCTION [PORTAL].[RADAR_FN_EMULACION_VALIDAR]
    (@registroReal INT, @esAdmin BIT, @registroEmulado INT, @idEstructura BIGINT)
RETURNS TABLE
AS
RETURN
    WITH obj AS (
        SELECT p.id_estructura, e.posicion
          FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA p
          JOIN PORTAL.RADAR_TC_ESTRUCTURA e ON e.id_estructura = p.id_estructura
         WHERE p.activo = 1 AND p.registro = @registroEmulado
           AND (@idEstructura IS NULL OR p.id_estructura = @idEstructura)
    ),
    perm AS (
        SELECT x.id_estructura, MIN(x.id_permiso) AS id_permiso
          FROM PORTAL.RADAR_FN_EMULACION_PERMITIDOS(@registroReal, @registroEmulado) x
         GROUP BY x.id_estructura
    ),
    cand AS (
        SELECT o.id_estructura, o.posicion, pm.id_permiso,
               CASE WHEN @esAdmin = 1 OR pm.id_estructura IS NOT NULL THEN 1 ELSE 0 END AS ok
          FROM obj o LEFT JOIN perm pm ON pm.id_estructura = o.id_estructura
    )
    SELECT CAST(CASE WHEN NOT EXISTS (SELECT 1 FROM obj) THEN 0
                     WHEN @registroEmulado = @registroReal THEN 0
                     WHEN EXISTS (SELECT 1 FROM cand WHERE ok = 1) THEN 1
                     ELSE 0 END AS BIT) AS permitido,
           CASE WHEN @esAdmin = 1 OR @registroEmulado = @registroReal THEN NULL
                ELSE (SELECT TOP (1) id_permiso FROM cand WHERE ok = 1 ORDER BY posicion) END AS id_permiso,
           CASE WHEN @registroEmulado = @registroReal THEN NULL
                ELSE (SELECT TOP (1) id_estructura FROM cand WHERE ok = 1 ORDER BY posicion) END AS id_estructura,
           CAST(CASE WHEN NOT EXISTS (SELECT 1 FROM obj) THEN N'La persona ya no está en la plantilla vigente.'
                     WHEN @registroEmulado = @registroReal THEN N'No puedes ver como tú mismo.'
                     WHEN EXISTS (SELECT 1 FROM cand WHERE ok = 1) THEN NULL
                     ELSE N'No tienes un permiso vigente para ver como esta persona.' END AS NVARCHAR(300)) AS mensaje;
GO

CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_EMULACION_VALIDAR]
    @registroReal     INT,
    @esAdmin          BIT,
    @registroEmulado  INT,
    @idEstructura     BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SELECT permitido, id_permiso, id_estructura, mensaje
      FROM PORTAL.RADAR_FN_EMULACION_VALIDAR(@registroReal, @esAdmin, @registroEmulado, @idEstructura);
END;
GO

--=============================================================================
-- Inicia una emulación (RN-14, RN-18, RN-19, RN-22)
--   Cierra la emulación abierta anterior del mismo usuario real.
--   La vista previa del editor (origen 'vista_previa', RN-20) queda en bitácora ya cerrada.
--   Una fila: id_bitacora, id_permiso y el perfil del emulado en la estructura elegida.
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_EMULACION_INICIAR]
    @registroReal     INT,
    @usuarioReal      VARCHAR(50),
    @esAdmin          BIT,
    @registroEmulado  INT,
    @idEstructura     BIGINT = NULL,
    @origen           VARCHAR(15) = 'portal',
    @ip               VARCHAR(45) = NULL,
    @pagina           NVARCHAR(300) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @permitido BIT, @idPermiso BIGINT, @idEst BIGINT, @mensaje NVARCHAR(300), @idBitacora BIGINT;
    SELECT @permitido = permitido, @idPermiso = id_permiso, @idEst = id_estructura, @mensaje = mensaje
      FROM PORTAL.RADAR_FN_EMULACION_VALIDAR(@registroReal, @esAdmin, @registroEmulado, @idEstructura);

    IF ISNULL(@permitido, 0) = 0
        THROW 50030, @mensaje, 1;

    BEGIN TRANSACTION;

    IF @origen = 'portal'
        UPDATE PORTAL.RADAR_TC_BITACORA_EMULACION
           SET fec_fin = GETDATE(), motivo_fin = 'nueva'
         WHERE usuario_real = @usuarioReal AND origen = 'portal' AND fec_fin IS NULL;

    INSERT INTO PORTAL.RADAR_TC_BITACORA_EMULACION
        (registro_real, usuario_real, registro_emulado, id_estructura, id_permiso, es_administrador,
         origen, fec_inicio, fec_fin, motivo_fin, ip, pagina, fec_crea, usr_crea)
    VALUES
        (@registroReal, @usuarioReal, @registroEmulado, @idEst, @idPermiso, @esAdmin,
         @origen, GETDATE(),
         CASE WHEN @origen = 'vista_previa' THEN GETDATE() END,      -- la vista previa es un solo vistazo
         CASE WHEN @origen = 'vista_previa' THEN 'usuario' END,
         @ip, @pagina, GETDATE(), @usuarioReal);

    SET @idBitacora = SCOPE_IDENTITY();
    COMMIT TRANSACTION;

    SELECT @idBitacora AS id_bitacora, @idPermiso AS id_permiso,
           p.registro, p.nombre, p.id_estructura, e.nombre_estructura,
           p.clave_puesto, COALESCE(ep.nombre_puesto, pu.nombre_puesto) AS nombre_puesto, ep.id_nivel,
           p.clave_sucursal, p.sucursal, p.cencos
      FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA p
      JOIN PORTAL.RADAR_TC_ESTRUCTURA e ON e.id_estructura = p.id_estructura
      LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA_PUESTO ep
             ON ep.id_estructura = p.id_estructura AND ep.clave_puesto = p.clave_puesto AND ep.activo = 1
      OUTER APPLY (SELECT TOP (1) cp.nombre_puesto FROM PORTAL.RADAR_TC_ESTRUCTURA_PUESTO cp WITH (NOLOCK)
                    WHERE cp.clave_puesto = p.clave_puesto ORDER BY cp.activo DESC, cp.id_estructura_puesto) pu
     WHERE p.activo = 1 AND p.registro = @registroEmulado AND p.id_estructura = @idEst;
END;
GO

CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_EMULACION_TERMINAR]
    @idBitacora BIGINT,
    @motivo     VARCHAR(15) = 'usuario'
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE PORTAL.RADAR_TC_BITACORA_EMULACION
       SET fec_fin = GETDATE(), motivo_fin = @motivo
     WHERE id_bitacora = @idBitacora AND fec_fin IS NULL;
    SELECT CAST(@@ROWCOUNT AS INT) AS cerradas;
END;
GO

--=============================================================================
-- P5 · Bitácora de emulación (fecha, persona real o emulada; máximo 5,000 filas)
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_BITACORA_CONSULTA]
    @desde            DATE = NULL,
    @hasta            DATE = NULL,
    @real             NVARCHAR(50) = NULL,     -- registro o usuario de quien emuló
    @registroEmulado  INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @desde = ISNULL(@desde, DATEADD(DAY, -30, CAST(GETDATE() AS DATE)));
    SET @hasta = ISNULL(@hasta, CAST(GETDATE() AS DATE));
    SET @real = NULLIF(LTRIM(RTRIM(@real)), N'');

    SELECT TOP (5000)
           b.id_bitacora, b.fec_inicio, b.fec_fin, b.motivo_fin,
           DATEDIFF(SECOND, b.fec_inicio, ISNULL(b.fec_fin, GETDATE())) AS segundos,
           b.registro_real, b.usuario_real, pr.nombre AS nombre_real,
           b.registro_emulado, pe.nombre AS nombre_emulado,
           e.nombre_estructura, b.id_permiso, b.es_administrador, b.origen, b.ip, b.pagina
      FROM PORTAL.RADAR_TC_BITACORA_EMULACION b WITH (NOLOCK)
      LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA e WITH (NOLOCK) ON e.id_estructura = b.id_estructura
      OUTER APPLY (SELECT TOP (1) x.nombre FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA x WITH (NOLOCK)
                    WHERE x.registro = b.registro_real ORDER BY x.activo DESC, x.fec_act DESC) pr
      OUTER APPLY (SELECT TOP (1) x.nombre FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA x WITH (NOLOCK)
                    WHERE x.registro = b.registro_emulado ORDER BY x.activo DESC, x.fec_act DESC) pe
     WHERE b.fec_inicio >= @desde AND b.fec_inicio < DATEADD(DAY, 1, @hasta)
       AND (@real IS NULL OR b.usuario_real = @real OR CONVERT(NVARCHAR(20), b.registro_real) = @real)
       AND (@registroEmulado IS NULL OR b.registro_emulado = @registroEmulado)
     ORDER BY b.fec_inicio DESC;
END;
GO

--=============================================================================
-- P5 · Permisos
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_PERMISO_LISTA]
    @estado     VARCHAR(10) = NULL,    -- NULL/todas | vigentes | vencidas
    @quienTipo  VARCHAR(15) = NULL,
    @idEstructura BIGINT = NULL        -- estructura del "a quién"
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @hoy DATETIME2 = GETDATE();

    ;WITH r AS (
        SELECT p.*,
               CASE WHEN p.activo = 0 THEN 'Inactiva'
                    WHEN p.fec_ini > @hoy THEN 'Programada'
                    WHEN ISNULL(p.fec_fin, '2999-12-31') < @hoy THEN 'Vencida'
                    ELSE 'Vigente' END AS estado
          FROM PORTAL.RADAR_TC_PERMISO_EMULACION p WITH (NOLOCK)
    )
    SELECT r.id_permiso, r.quien_tipo, r.quien_valor,
           CASE r.quien_tipo
                WHEN 'staff'      THEN N'Todo el staff'
                WHEN 'registro'   THEN CONCAT(N'Registro ', r.quien_valor, ISNULL(N' · ' + qp.nombre, N''))
                WHEN 'puesto'     THEN CONCAT(N'Puesto ', r.quien_valor, ISNULL(N' · ' + qpu.nombre_puesto, N''))
                WHEN 'estructura' THEN CONCAT(N'Estructura ', ISNULL(qe.nombre_estructura, r.quien_valor))
           END AS quien_descripcion,
           r.obj_id_estructura, oe.nombre_estructura AS obj_estructura,
           r.obj_id_nivel, onv.nombre_nivel AS obj_nivel,
           r.obj_clave_puesto, r.obj_clave_divisional, r.obj_clave_subdireccion, r.obj_clave_sucursal,
           r.obj_registro, op.nombre AS obj_nombre, r.solo_su_linea,
           NULLIF(CONCAT_WS(N' · ',
                oe.nombre_estructura,
                N'nivel ' + onv.nombre_nivel,
                N'puesto ' + CONVERT(NVARCHAR(20), r.obj_clave_puesto),
                N'divisional ' + r.obj_clave_divisional,
                N'subdirección ' + r.obj_clave_subdireccion,
                N'sucursal ' + r.obj_clave_sucursal,
                N'registro ' + CONVERT(NVARCHAR(20), r.obj_registro) + ISNULL(N' (' + op.nombre + N')', N''),
                CASE WHEN r.solo_su_linea = 1 THEN N'solo su línea' END), N'') AS obj_descripcion,
           r.motivo, r.autorizado_por, r.fec_ini, r.fec_fin, r.activo, r.estado, r.fec_crea
      FROM r
      LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA qe WITH (NOLOCK) ON r.quien_tipo = 'estructura' AND qe.clave_estructura = r.quien_valor
      OUTER APPLY (SELECT TOP (1) cp.nombre_puesto FROM PORTAL.RADAR_TC_ESTRUCTURA_PUESTO cp WITH (NOLOCK)
                    WHERE r.quien_tipo = 'puesto' AND CONVERT(VARCHAR(30), cp.clave_puesto) = r.quien_valor ORDER BY cp.activo DESC, cp.id_estructura_puesto) qpu
      OUTER APPLY (SELECT TOP (1) x.nombre FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA x WITH (NOLOCK)
                    WHERE r.quien_tipo = 'registro' AND CONVERT(VARCHAR(30), x.registro) = r.quien_valor AND x.activo = 1) qp
      LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA oe WITH (NOLOCK) ON oe.id_estructura = r.obj_id_estructura
      LEFT JOIN PORTAL.RADAR_TC_NIVEL onv WITH (NOLOCK) ON onv.id_nivel = r.obj_id_nivel
      OUTER APPLY (SELECT TOP (1) x.nombre FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA x WITH (NOLOCK)
                    WHERE x.registro = r.obj_registro AND x.activo = 1) op
     WHERE (@estado IS NULL OR @estado = 'todas'
            OR (@estado = 'vigentes' AND r.estado IN ('Vigente', 'Programada'))
            OR (@estado = 'vencidas' AND r.estado IN ('Vencida', 'Inactiva')))
       AND (@quienTipo IS NULL OR r.quien_tipo = @quienTipo)
       AND (@idEstructura IS NULL OR r.obj_id_estructura = @idEstructura)
     ORDER BY CASE r.estado WHEN 'Vigente' THEN 1 WHEN 'Programada' THEN 2 ELSE 3 END, r.fec_crea DESC;
END;
GO

CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_PERMISO_GUARDAR]
    @quienTipo             VARCHAR(15),
    @quienValor            VARCHAR(30) = NULL,
    @objIdEstructura       BIGINT = NULL,
    @objIdNivel            BIGINT = NULL,
    @objClavePuesto        INT = NULL,
    @objClaveDivisional    VARCHAR(20) = NULL,
    @objClaveSubdireccion  VARCHAR(20) = NULL,
    @objClaveSucursal      VARCHAR(20) = NULL,
    @objRegistro           INT = NULL,
    @soloSuLinea           BIT = 0,
    @fecIni                DATETIME2 = NULL,
    @fecFin                DATETIME2 = NULL,
    @motivo                NVARCHAR(500),
    @usuario               VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @msg NVARCHAR(400);

    SET @quienTipo = LOWER(LTRIM(RTRIM(ISNULL(@quienTipo, ''))));
    SET @quienValor = NULLIF(LTRIM(RTRIM(@quienValor)), '');
    SET @motivo = LTRIM(RTRIM(ISNULL(@motivo, N'')));
    SET @objClaveDivisional = NULLIF(LTRIM(RTRIM(@objClaveDivisional)), '');
    SET @objClaveSubdireccion = NULLIF(LTRIM(RTRIM(@objClaveSubdireccion)), '');
    SET @objClaveSucursal = NULLIF(LTRIM(RTRIM(@objClaveSucursal)), '');
    SET @fecIni = ISNULL(@fecIni, CAST(CAST(GETDATE() AS DATE) AS DATETIME2));
    SET @fecFin = ISNULL(@fecFin, '2999-12-31');

    IF @quienTipo NOT IN ('registro', 'puesto', 'estructura', 'staff')
        THROW 50050, N'Elige a quién se le da el permiso.', 1;
    IF @quienTipo = 'staff' SET @quienValor = NULL;
    IF @quienTipo <> 'staff' AND @quienValor IS NULL
        THROW 50050, N'Indica el registro, puesto o estructura que recibe el permiso.', 1;
    IF @quienTipo IN ('registro', 'puesto') AND TRY_CONVERT(INT, @quienValor) IS NULL
        THROW 50050, N'El registro o puesto debe ser numérico.', 1;
    IF @quienTipo = 'puesto' AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_ESTRUCTURA_PUESTO WHERE clave_puesto = TRY_CONVERT(INT, @quienValor) AND activo = 1)
        THROW 50050, N'El puesto no existe en ninguna estructura.', 1;
    IF @quienTipo = 'estructura' AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_ESTRUCTURA WHERE clave_estructura = @quienValor AND activo = 1)
        THROW 50050, N'La estructura que recibe el permiso no existe.', 1;
    IF @objIdEstructura IS NOT NULL AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_ESTRUCTURA WHERE id_estructura = @objIdEstructura AND activo = 1)
        THROW 50050, N'La estructura de "a quién" no existe.', 1;
    IF @objIdNivel IS NOT NULL AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_NIVEL WHERE id_nivel = @objIdNivel AND activo = 1)
        THROW 50050, N'El nivel de "a quién" no existe.', 1;
    IF @objRegistro IS NOT NULL AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA WHERE registro = @objRegistro AND activo = 1)
        THROW 50050, N'La persona de "a quién" no está en la plantilla vigente.', 1;
    IF @fecFin < @fecIni
        THROW 50050, N'La vigencia termina antes de empezar.', 1;
    IF @motivo = N''
        THROW 50050, N'El motivo es obligatorio.', 1;

    INSERT INTO PORTAL.RADAR_TC_PERMISO_EMULACION
        (quien_tipo, quien_valor, obj_id_estructura, obj_id_nivel, obj_clave_puesto, obj_clave_divisional,
         obj_clave_subdireccion, obj_clave_sucursal, obj_registro, solo_su_linea, motivo, autorizado_por,
         activo, fec_ini, fec_fin, fec_act, usr_act, fec_crea, usr_crea)
    VALUES
        (@quienTipo, @quienValor, @objIdEstructura, @objIdNivel, @objClavePuesto, @objClaveDivisional,
         @objClaveSubdireccion, @objClaveSucursal, @objRegistro, ISNULL(@soloSuLinea, 0), @motivo, @usuario,
         1, @fecIni, @fecFin, GETDATE(), @usuario, GETDATE(), @usuario);

    SELECT CAST(SCOPE_IDENTITY() AS BIGINT) AS id_permiso;
END;
GO

-- Borrado lógico: nunca se borra físicamente. Quien esté emulando con esta regla
-- regresa a su vista en la siguiente petición (RN-23).
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_PERMISO_DESACTIVAR]
    @idPermiso BIGINT,
    @usuario   VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE PORTAL.RADAR_TC_PERMISO_EMULACION
       SET activo = 0, fec_act = GETDATE(), usr_act = @usuario
     WHERE id_permiso = @idPermiso AND activo = 1;
    IF @@ROWCOUNT = 0
        THROW 50051, N'La regla no existe o ya estaba desactivada.', 1;
    SELECT CAST(1 AS BIT) AS ok;
END;
GO

--=============================================================================
-- P5 · Probar permiso: responde lo mismo que el comportamiento real (10.10)
--   RS1: permitido, mensaje.  RS2: reglas que lo permiten.
--   No considera el rol Administrador RADAR (ese emula a cualquiera, D12).
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_PERMISO_PROBAR]
    @registroReal     INT,
    @registroEmulado  INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT permitido,
           CASE WHEN permitido = 1 THEN N'Sí puede ver como esta persona.' ELSE mensaje END AS mensaje
      FROM PORTAL.RADAR_FN_EMULACION_VALIDAR(@registroReal, 0, @registroEmulado, NULL);

    SELECT DISTINCT x.id_permiso, e.nombre_estructura, p.motivo, p.fec_fin
      FROM PORTAL.RADAR_FN_EMULACION_PERMITIDOS(@registroReal, @registroEmulado) x
      JOIN PORTAL.RADAR_TC_PERMISO_EMULACION p ON p.id_permiso = x.id_permiso
      JOIN PORTAL.RADAR_TC_ESTRUCTURA e ON e.id_estructura = x.id_estructura
     ORDER BY x.id_permiso;
END;
GO

--=============================================================================
-- Filas de paso ya convertidas (las usan VALIDAR, DETALLE y APLICAR)
--=============================================================================
CREATE OR ALTER FUNCTION [PORTAL].[RADAR_FN_STG_PLANTILLA] (@idCarga BIGINT)
RETURNS TABLE
AS
RETURN
    SELECT s.num_fila,
           NULLIF(LTRIM(RTRIM(s.registro)), N'')      AS registro_txt,
           TRY_CONVERT(INT, LTRIM(RTRIM(s.registro))) AS registro,
           NULLIF(LTRIM(RTRIM(s.nombre)), N'')        AS nombre,
           NULLIF(LTRIM(RTRIM(s.clave_puesto)), N'')  AS clave_puesto_txt,
           TRY_CONVERT(INT, LTRIM(RTRIM(s.clave_puesto))) AS clave_puesto,
           NULLIF(LTRIM(RTRIM(s.estructura)), N'')    AS estructura_txt,
           e.id_estructura, e.nombre_estructura, e.es_staff AS estructura_staff,
           CONVERT(VARCHAR(20), NULLIF(LTRIM(RTRIM(s.clave_divisional)), N''))   AS clave_divisional,
           NULLIF(LTRIM(RTRIM(s.divisional)), N'')    AS divisional,
           CONVERT(VARCHAR(20), NULLIF(LTRIM(RTRIM(s.clave_subdireccion)), N'')) AS clave_subdireccion,
           NULLIF(LTRIM(RTRIM(s.subdireccion)), N'')  AS subdireccion,
           CONVERT(VARCHAR(20), NULLIF(LTRIM(RTRIM(s.clave_sucursal)), N''))     AS clave_sucursal,
           NULLIF(LTRIM(RTRIM(s.sucursal)), N'')      AS sucursal,
           NULLIF(LTRIM(RTRIM(s.cencos)), N'')        AS cencos_txt,
           TRY_CONVERT(INT, LTRIM(RTRIM(s.cencos)))   AS cencos,
           CONVERT(VARCHAR(20), UPPER(NULLIF(LTRIM(RTRIM(s.clave_promotor)), N''))) AS clave_promotor,
           NULLIF(LTRIM(RTRIM(s.es_staff)), N'')      AS es_staff_txt,
           CAST(CASE WHEN e.es_staff = 1 THEN 1
                     WHEN UPPER(LTRIM(RTRIM(s.es_staff))) IN (N'1', N'SI', N'SÍ', N'S', N'TRUE', N'VERDADERO', N'X') THEN 1
                     ELSE 0 END AS BIT)               AS es_staff
      FROM PORTAL.RADAR_STG_EMPLEADO_PLANTILLA s
      LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA e
             ON e.activo = 1
            AND (   e.clave_estructura = UPPER(REPLACE(LTRIM(RTRIM(s.estructura)), N' ', N'_'))
                 OR e.nombre_estructura = LTRIM(RTRIM(s.estructura)) COLLATE Latin1_General_CI_AI)
     WHERE s.id_carga = @idCarga;
GO

CREATE OR ALTER FUNCTION [PORTAL].[RADAR_FN_STG_CARTERA] (@idCarga BIGINT)
RETURNS TABLE
AS
RETURN
    SELECT s.num_fila,
           NULLIF(LTRIM(RTRIM(s.registro_responsable)), N'') AS registro_txt,
           TRY_CONVERT(INT, LTRIM(RTRIM(s.registro_responsable))) AS registro_responsable,
           NULLIF(LTRIM(RTRIM(s.estructura)), N'')   AS estructura_txt,
           e.id_estructura, e.nombre_estructura,
           CONVERT(VARCHAR(20), UPPER(NULLIF(LTRIM(RTRIM(s.clave_promotor)), N''))) AS clave_promotor
      FROM PORTAL.RADAR_STG_CARTERA_PROMOTOR s
      LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA e
             ON e.activo = 1
            AND (   e.clave_estructura = UPPER(REPLACE(LTRIM(RTRIM(s.estructura)), N' ', N'_'))
                 OR e.nombre_estructura = LTRIM(RTRIM(s.estructura)) COLLATE Latin1_General_CI_AI)
     WHERE s.id_carga = @idCarga;
GO

--=============================================================================
-- P6 · Crear una carga (RN-24: solo una en proceso a la vez)
--   Una carga "EnProceso" de más de 30 min se considera abandonada.
--   Una carga "Validada" sin aplicar del mismo tipo se cancela (su comparación ya no sirve).
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_CARGA_CREAR]
    @tipoCarga      VARCHAR(10),
    @origen         VARCHAR(5),
    @nombreArchivo  NVARCHAR(260) = NULL,
    @usuario        VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @msg NVARCHAR(400), @id BIGINT;

    IF @tipoCarga NOT IN ('PLANTILLA', 'CARTERA') THROW 50040, N'Tipo de carga no válido.', 1;
    IF @origen NOT IN ('ETL', 'CSV', 'XLSX') THROW 50040, N'Origen de carga no válido.', 1;

    -- El rechazo por RN-24 se lanza después de cerrar la transacción, para que el ETL
    -- pueda llamar este SP también con INSERT ... EXEC.
    BEGIN TRANSACTION;

    SELECT TOP (1) @msg = CONCAT(N'Hay una carga en proceso (', origen, N', ', usr_crea, N') desde las ',
                                 FORMAT(fec_crea, 'HH:mm'), N'. Espera a que termine e intenta de nuevo.')
      FROM PORTAL.RADAR_TC_CARGA_PLANTILLA WITH (UPDLOCK, HOLDLOCK)
     WHERE estado = 'EnProceso' AND fec_act > DATEADD(MINUTE, -30, GETDATE());

    IF @msg IS NULL
    BEGIN
        UPDATE PORTAL.RADAR_TC_CARGA_PLANTILLA
           SET estado = 'Cancelada', fec_act = GETDATE(), usr_act = @usuario
         WHERE tipo_carga = @tipoCarga AND estado IN ('Validada', 'EnProceso');

        INSERT INTO PORTAL.RADAR_TC_CARGA_PLANTILLA (tipo_carga, origen, nombre_archivo, estado, fec_act, usr_act, fec_crea, usr_crea)
        VALUES (@tipoCarga, @origen, @nombreArchivo, 'EnProceso', GETDATE(), @usuario, GETDATE(), @usuario);
        SET @id = SCOPE_IDENTITY();
    END;

    COMMIT TRANSACTION;

    IF @msg IS NOT NULL THROW 50041, @msg, 1;

    SELECT @id AS id_carga;
END;
GO

--=============================================================================
-- P6 · Detalle de una carga
--   RS1: resumen (con % de bajas y si requiere confirmación reforzada, RN-25)
--   RS2: errores (máx. 1,000)   RS3: diferencias contra la plantilla vigente (máx. 2,000)
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_CARGA_DETALLE]
    @idCarga BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @tipo VARCHAR(10), @estado VARCHAR(15);
    SELECT @tipo = tipo_carga, @estado = estado FROM PORTAL.RADAR_TC_CARGA_PLANTILLA WHERE id_carga = @idCarga;
    IF @tipo IS NULL THROW 50042, N'La carga no existe.', 1;

    SELECT c.id_carga, c.tipo_carga, c.origen, c.nombre_archivo, c.estado,
           c.total_filas, c.altas, c.bajas, c.cambios, c.errores, c.vigentes_antes,
           CAST(CASE WHEN c.vigentes_antes = 0 THEN 0 ELSE c.bajas * 100.0 / c.vigentes_antes END AS DECIMAL(6,2)) AS pct_bajas,
           CAST(CASE WHEN c.vigentes_antes > 0 AND c.bajas * 100.0 / c.vigentes_antes > 10 THEN 1 ELSE 0 END AS BIT) AS requiere_confirmacion,
           c.usr_crea, c.fec_crea, c.fec_aplicacion, c.usr_aplicacion
      FROM PORTAL.RADAR_TC_CARGA_PLANTILLA c WHERE c.id_carga = @idCarga;

    SELECT TOP (1000) num_fila, columna, valor, mensaje
      FROM PORTAL.RADAR_TC_CARGA_ERROR WHERE id_carga = @idCarga ORDER BY num_fila, id_error;

    IF @estado NOT IN ('Validada', 'EnProceso')
    BEGIN
        SELECT TOP (0) CAST('' AS VARCHAR(10)) AS tipo, CAST(0 AS INT) AS registro, CAST(N'' AS NVARCHAR(200)) AS nombre,
               CAST(N'' AS NVARCHAR(100)) AS estructura, CAST(N'' AS NVARCHAR(1000)) AS detalle;
        RETURN;
    END;

    IF @tipo = 'PLANTILLA'
    BEGIN
        ;WITH n AS (SELECT * FROM PORTAL.RADAR_FN_STG_PLANTILLA(@idCarga) WHERE registro IS NOT NULL AND id_estructura IS NOT NULL),
              v AS (SELECT p.*, e.nombre_estructura FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA p
                     JOIN PORTAL.RADAR_TC_ESTRUCTURA e ON e.id_estructura = p.id_estructura WHERE p.activo = 1)
        SELECT TOP (2000) d.tipo, d.registro, d.nombre, d.estructura, d.detalle
          FROM (
            SELECT 'alta' AS tipo, n.registro, n.nombre, n.nombre_estructura AS estructura,
                   CONCAT(N'Puesto ', n.clave_puesto, ISNULL(N' · ' + n.sucursal, N'')) AS detalle, 1 AS o
              FROM n WHERE NOT EXISTS (SELECT 1 FROM v WHERE v.registro = n.registro AND v.id_estructura = n.id_estructura)
            UNION ALL
            SELECT 'baja', v.registro, v.nombre, v.nombre_estructura,
                   CONCAT(N'Puesto ', v.clave_puesto, ISNULL(N' · ' + v.sucursal, N'')), 2
              FROM v WHERE NOT EXISTS (SELECT 1 FROM n WHERE n.registro = v.registro AND n.id_estructura = v.id_estructura)
            UNION ALL
            SELECT 'cambio', n.registro, n.nombre, n.nombre_estructura,
                   NULLIF(CONCAT_WS(N'; ',
                       CASE WHEN n.clave_puesto <> v.clave_puesto THEN CONCAT(N'Puesto ', v.clave_puesto, N' → ', n.clave_puesto) END,
                       CASE WHEN ISNULL(n.clave_sucursal, '') <> ISNULL(v.clave_sucursal, '') THEN CONCAT(N'Sucursal ', ISNULL(v.sucursal, v.clave_sucursal), N' → ', ISNULL(n.sucursal, n.clave_sucursal)) END,
                       CASE WHEN ISNULL(n.clave_subdireccion, '') <> ISNULL(v.clave_subdireccion, '') THEN CONCAT(N'Subdirección ', v.clave_subdireccion, N' → ', n.clave_subdireccion) END,
                       CASE WHEN ISNULL(n.clave_divisional, '') <> ISNULL(v.clave_divisional, '') THEN CONCAT(N'Divisional ', v.clave_divisional, N' → ', n.clave_divisional) END,
                       CASE WHEN n.nombre <> v.nombre THEN CONCAT(N'Nombre ', v.nombre, N' → ', n.nombre) END,
                       CASE WHEN ISNULL(n.cencos, -1) <> ISNULL(v.cencos, -1) THEN CONCAT(N'Cencos ', v.cencos, N' → ', n.cencos) END,
                       CASE WHEN ISNULL(n.clave_promotor, '') <> ISNULL(v.clave_promotor, '') THEN CONCAT(N'Promotor ', v.clave_promotor, N' → ', n.clave_promotor) END,
                       CASE WHEN n.es_staff <> v.es_staff THEN N'Staff' END,
                       CASE WHEN ISNULL(n.divisional, N'') <> ISNULL(v.divisional, N'')
                              OR ISNULL(n.subdireccion, N'') <> ISNULL(v.subdireccion, N'')
                              OR (ISNULL(n.sucursal, N'') <> ISNULL(v.sucursal, N'') AND ISNULL(n.clave_sucursal, '') = ISNULL(v.clave_sucursal, ''))
                            THEN N'Nombres de divisional/subdirección/sucursal' END), N''), 3
              FROM n JOIN v ON v.registro = n.registro AND v.id_estructura = n.id_estructura
             WHERE EXISTS (SELECT n.nombre, n.clave_puesto, n.clave_divisional, n.divisional, n.clave_subdireccion, n.subdireccion,
                                  n.clave_sucursal, n.sucursal, n.cencos, n.clave_promotor, n.es_staff
                           EXCEPT
                           SELECT v.nombre, v.clave_puesto, v.clave_divisional, v.divisional, v.clave_subdireccion, v.subdireccion,
                                  v.clave_sucursal, v.sucursal, v.cencos, v.clave_promotor, v.es_staff)
          ) d
         ORDER BY d.o, d.nombre;
    END
    ELSE
    BEGIN
        ;WITH n AS (SELECT * FROM PORTAL.RADAR_FN_STG_CARTERA(@idCarga) WHERE registro_responsable IS NOT NULL AND id_estructura IS NOT NULL AND clave_promotor IS NOT NULL),
              v AS (SELECT c.*, e.nombre_estructura FROM PORTAL.RADAR_TC_CARTERA_PROMOTOR c
                     JOIN PORTAL.RADAR_TC_ESTRUCTURA e ON e.id_estructura = c.id_estructura WHERE c.activo = 1)
        SELECT TOP (2000) d.tipo, d.registro, d.nombre, d.estructura, d.detalle
          FROM (
            SELECT 'alta' AS tipo, n.registro_responsable AS registro, pr.nombre, n.nombre_estructura AS estructura,
                   CONCAT(N'Promotor ', n.clave_promotor) AS detalle, 1 AS o
              FROM n OUTER APPLY (SELECT TOP (1) nombre FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA x WHERE x.registro = n.registro_responsable AND x.activo = 1) pr
             WHERE NOT EXISTS (SELECT 1 FROM v WHERE v.registro_responsable = n.registro_responsable AND v.id_estructura = n.id_estructura AND v.clave_promotor = n.clave_promotor)
            UNION ALL
            SELECT 'baja', v.registro_responsable, pr.nombre, v.nombre_estructura, CONCAT(N'Promotor ', v.clave_promotor), 2
              FROM v OUTER APPLY (SELECT TOP (1) nombre FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA x WHERE x.registro = v.registro_responsable AND x.activo = 1) pr
             WHERE NOT EXISTS (SELECT 1 FROM n WHERE n.registro_responsable = v.registro_responsable AND n.id_estructura = v.id_estructura AND n.clave_promotor = v.clave_promotor)
          ) d
         ORDER BY d.o, d.nombre;
    END;
END;
GO

--=============================================================================
-- P6 · Validar (mismo SP para ETL y carga manual)
--   Llena RADAR_TC_CARGA_ERROR, cuenta altas/bajas/cambios y deja la carga "Validada".
--   Regresa lo mismo que CARGA_DETALLE.
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_CARGA_VALIDAR]
    @idCarga BIGINT,
    @usuario VARCHAR(50) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @tipo VARCHAR(10), @estado VARCHAR(15), @total INT, @altas INT = 0, @bajas INT = 0, @cambios INT = 0, @vigentes INT = 0;

    SELECT @tipo = tipo_carga, @estado = estado FROM PORTAL.RADAR_TC_CARGA_PLANTILLA WHERE id_carga = @idCarga;
    IF @tipo IS NULL THROW 50042, N'La carga no existe.', 1;
    IF @estado NOT IN ('EnProceso', 'Validada') THROW 50043, N'La carga ya no se puede validar (fue aplicada o cancelada).', 1;

    DELETE FROM PORTAL.RADAR_TC_CARGA_ERROR WHERE id_carga = @idCarga;

    IF @tipo = 'PLANTILLA'
    BEGIN
        SELECT * INTO #p FROM PORTAL.RADAR_FN_STG_PLANTILLA(@idCarga);
        SET @total = (SELECT COUNT(*) FROM #p);

        INSERT INTO PORTAL.RADAR_TC_CARGA_ERROR (id_carga, num_fila, columna, valor, mensaje)
        SELECT @idCarga, num_fila, 'registro', registro_txt, N'El registro es obligatorio.' FROM #p WHERE registro_txt IS NULL
        UNION ALL
        SELECT @idCarga, num_fila, 'registro', registro_txt, N'El registro debe ser numérico.' FROM #p WHERE registro_txt IS NOT NULL AND (registro IS NULL OR registro <= 0)
        UNION ALL
        SELECT @idCarga, num_fila, 'nombre', NULL, N'El nombre es obligatorio.' FROM #p WHERE nombre IS NULL
        UNION ALL
        SELECT @idCarga, num_fila, 'estructura', estructura_txt,
               CASE WHEN estructura_txt IS NULL THEN N'La estructura es obligatoria.' ELSE N'La estructura no existe.' END
          FROM #p WHERE id_estructura IS NULL
        UNION ALL
        SELECT @idCarga, num_fila, 'clave_puesto', clave_puesto_txt,
               CASE WHEN clave_puesto_txt IS NULL THEN N'La clave de puesto es obligatoria.' ELSE N'La clave de puesto debe ser numérica.' END
          FROM #p WHERE clave_puesto IS NULL
        UNION ALL
        SELECT @idCarga, p.num_fila, 'clave_puesto', p.clave_puesto_txt,
               CONCAT(N'El puesto ', p.clave_puesto, N' no existe en la estructura ', p.nombre_estructura, N'.')
          FROM #p p
         WHERE p.clave_puesto IS NOT NULL AND p.id_estructura IS NOT NULL AND p.estructura_staff = 0
           AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_ESTRUCTURA_PUESTO ep
                            WHERE ep.id_estructura = p.id_estructura AND ep.clave_puesto = p.clave_puesto AND ep.activo = 1)
        UNION ALL
        SELECT @idCarga, num_fila, 'cencos', cencos_txt, N'El centro de costos debe ser numérico.' FROM #p WHERE cencos_txt IS NOT NULL AND cencos IS NULL
        UNION ALL
        SELECT @idCarga, num_fila, 'es_staff', es_staff_txt, N'Usa 1/0 o Sí/No.'
          FROM #p WHERE es_staff_txt IS NOT NULL
           AND UPPER(es_staff_txt) NOT IN (N'1', N'0', N'SI', N'SÍ', N'NO', N'S', N'N', N'TRUE', N'FALSE', N'VERDADERO', N'FALSO', N'X')
        UNION ALL
        SELECT @idCarga, p.num_fila, 'registro', p.registro_txt,
               CONCAT(N'Registro repetido en la estructura ', p.nombre_estructura, N' (filas ', d.filas, N').')
          FROM #p p
          JOIN (SELECT registro, id_estructura, STRING_AGG(CONVERT(NVARCHAR(10), num_fila), N', ') WITHIN GROUP (ORDER BY num_fila) AS filas
                  FROM #p WHERE registro IS NOT NULL AND id_estructura IS NOT NULL
                 GROUP BY registro, id_estructura HAVING COUNT(*) > 1) d
            ON d.registro = p.registro AND d.id_estructura = p.id_estructura;

        IF @total = 0
            INSERT INTO PORTAL.RADAR_TC_CARGA_ERROR (id_carga, num_fila, columna, valor, mensaje)
            VALUES (@idCarga, 0, 'archivo', NULL, N'El archivo no trae filas.');

        SELECT @vigentes = COUNT(*) FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA WHERE activo = 1;

        ;WITH n AS (SELECT * FROM #p WHERE registro IS NOT NULL AND id_estructura IS NOT NULL),
              v AS (SELECT * FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA WHERE activo = 1)
        SELECT @altas = (SELECT COUNT(*) FROM n WHERE NOT EXISTS (SELECT 1 FROM v WHERE v.registro = n.registro AND v.id_estructura = n.id_estructura)),
               @bajas = (SELECT COUNT(*) FROM v WHERE NOT EXISTS (SELECT 1 FROM n WHERE n.registro = v.registro AND n.id_estructura = v.id_estructura)),
               @cambios = (SELECT COUNT(*) FROM n JOIN v ON v.registro = n.registro AND v.id_estructura = n.id_estructura
                            WHERE EXISTS (SELECT n.nombre, n.clave_puesto, n.clave_divisional, n.divisional, n.clave_subdireccion, n.subdireccion,
                                                 n.clave_sucursal, n.sucursal, n.cencos, n.clave_promotor, n.es_staff
                                          EXCEPT
                                          SELECT v.nombre, v.clave_puesto, v.clave_divisional, v.divisional, v.clave_subdireccion, v.subdireccion,
                                                 v.clave_sucursal, v.sucursal, v.cencos, v.clave_promotor, v.es_staff));
    END
    ELSE
    BEGIN
        SELECT * INTO #c FROM PORTAL.RADAR_FN_STG_CARTERA(@idCarga);
        SET @total = (SELECT COUNT(*) FROM #c);

        INSERT INTO PORTAL.RADAR_TC_CARGA_ERROR (id_carga, num_fila, columna, valor, mensaje)
        SELECT @idCarga, num_fila, 'registro_responsable', registro_txt,
               CASE WHEN registro_txt IS NULL THEN N'El registro del responsable es obligatorio.' ELSE N'El registro del responsable debe ser numérico.' END
          FROM #c WHERE registro_responsable IS NULL
        UNION ALL
        SELECT @idCarga, c.num_fila, 'registro_responsable', c.registro_txt, N'El responsable no está en la plantilla vigente.'
          FROM #c c WHERE c.registro_responsable IS NOT NULL
           AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA p WHERE p.registro = c.registro_responsable AND p.activo = 1)
        UNION ALL
        SELECT @idCarga, num_fila, 'estructura', estructura_txt,
               CASE WHEN estructura_txt IS NULL THEN N'La estructura es obligatoria.' ELSE N'La estructura no existe.' END
          FROM #c WHERE id_estructura IS NULL
        UNION ALL
        SELECT @idCarga, num_fila, 'clave_promotor', NULL, N'La clave de promotor es obligatoria.' FROM #c WHERE clave_promotor IS NULL
        UNION ALL
        SELECT @idCarga, c.num_fila, 'clave_promotor', c.clave_promotor, CONCAT(N'El promotor ', c.clave_promotor, N' no existe en la plantilla vigente.')
          FROM #c c WHERE c.clave_promotor IS NOT NULL
           AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA p WHERE p.clave_promotor = c.clave_promotor AND p.activo = 1)
        UNION ALL
        SELECT @idCarga, c.num_fila, 'clave_promotor', c.clave_promotor, CONCAT(N'Fila repetida (filas ', d.filas, N').')
          FROM #c c
          JOIN (SELECT registro_responsable, id_estructura, clave_promotor,
                       STRING_AGG(CONVERT(NVARCHAR(10), num_fila), N', ') WITHIN GROUP (ORDER BY num_fila) AS filas
                  FROM #c WHERE registro_responsable IS NOT NULL AND id_estructura IS NOT NULL AND clave_promotor IS NOT NULL
                 GROUP BY registro_responsable, id_estructura, clave_promotor HAVING COUNT(*) > 1) d
            ON d.registro_responsable = c.registro_responsable AND d.id_estructura = c.id_estructura AND d.clave_promotor = c.clave_promotor;

        IF @total = 0
            INSERT INTO PORTAL.RADAR_TC_CARGA_ERROR (id_carga, num_fila, columna, valor, mensaje)
            VALUES (@idCarga, 0, 'archivo', NULL, N'El archivo no trae filas.');

        SELECT @vigentes = COUNT(*) FROM PORTAL.RADAR_TC_CARTERA_PROMOTOR WHERE activo = 1;

        ;WITH n AS (SELECT DISTINCT registro_responsable, id_estructura, clave_promotor FROM #c
                     WHERE registro_responsable IS NOT NULL AND id_estructura IS NOT NULL AND clave_promotor IS NOT NULL),
              v AS (SELECT * FROM PORTAL.RADAR_TC_CARTERA_PROMOTOR WHERE activo = 1)
        SELECT @altas = (SELECT COUNT(*) FROM n WHERE NOT EXISTS (SELECT 1 FROM v WHERE v.registro_responsable = n.registro_responsable AND v.id_estructura = n.id_estructura AND v.clave_promotor = n.clave_promotor)),
               @bajas = (SELECT COUNT(*) FROM v WHERE NOT EXISTS (SELECT 1 FROM n WHERE n.registro_responsable = v.registro_responsable AND n.id_estructura = v.id_estructura AND n.clave_promotor = v.clave_promotor));
    END;

    UPDATE PORTAL.RADAR_TC_CARGA_PLANTILLA
       SET total_filas = @total, altas = @altas, bajas = @bajas, cambios = @cambios, vigentes_antes = @vigentes,
           errores = (SELECT COUNT(*) FROM PORTAL.RADAR_TC_CARGA_ERROR WHERE id_carga = @idCarga),
           estado = 'Validada', fec_act = GETDATE(), usr_act = ISNULL(@usuario, usr_act)
     WHERE id_carga = @idCarga;

    EXEC PORTAL.RADAR_SP_CARGA_DETALLE @idCarga;
END;
GO

--=============================================================================
-- P6 · Todos los errores (para descargarlos)
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_CARGA_ERRORES]
    @idCarga BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT num_fila, columna, valor, mensaje
      FROM PORTAL.RADAR_TC_CARGA_ERROR WHERE id_carga = @idCarga ORDER BY num_fila, id_error;
END;
GO

--=============================================================================
-- P6 · Aplicar (una transacción)
--   - No se aplica si hay errores.
--   - RN-25: si las bajas pasan del 10 % de lo vigente, @confirmacion debe ser 'CONFIRMAR'.
--   - Cierra con fec_fin las filas que cambian o se van e inserta las nuevas.
--   - RN-26: cierra las emulaciones abiertas de personas dadas de baja.
--     (La caché de páginas la refresca la aplicación al terminar.)
--   - RN-24: un candado de aplicación evita dos aplicaciones al mismo tiempo.
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_CARGA_APLICAR]
    @idCarga      BIGINT,
    @usuario      VARCHAR(50),
    @confirmacion NVARCHAR(20) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @tipo VARCHAR(10), @estado VARCHAR(15), @errores INT, @ahora DATETIME2 = GETDATE(),
            @altas INT = 0, @bajas INT = 0, @cambios INT = 0, @vigentes INT = 0, @r INT, @cerradas INT = 0;

    BEGIN TRY
    BEGIN TRANSACTION;

    EXEC @r = sp_getapplock @Resource = 'RADAR_CARGA_PLANTILLA', @LockMode = 'Exclusive', @LockOwner = 'Transaction', @LockTimeout = 0;
    IF @r < 0 THROW 50041, N'Otra carga se está aplicando en este momento. Intenta en unos minutos.', 1;

    SELECT @tipo = tipo_carga, @estado = estado, @errores = errores
      FROM PORTAL.RADAR_TC_CARGA_PLANTILLA WITH (UPDLOCK) WHERE id_carga = @idCarga;

    IF @tipo IS NULL THROW 50042, N'La carga no existe.', 1;
    IF @estado <> 'Validada' THROW 50043, N'Solo se puede aplicar una carga validada.', 1;
    IF @errores > 0 THROW 50044, N'La carga tiene errores; corrige el archivo y vuelve a cargarlo.', 1;

    IF @tipo = 'PLANTILLA'
    BEGIN
        SELECT * INTO #n FROM PORTAL.RADAR_FN_STG_PLANTILLA(@idCarga);
        SELECT @vigentes = COUNT(*) FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA WHERE activo = 1;

        -- Filas vigentes que se van o cambian
        SELECT v.id_empleado_plantilla,
               CASE WHEN n.num_fila IS NULL THEN 'baja' ELSE 'cambio' END AS tipo
          INTO #cerrar
          FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA v
          LEFT JOIN #n n ON n.registro = v.registro AND n.id_estructura = v.id_estructura
         WHERE v.activo = 1
           AND (n.num_fila IS NULL
                OR EXISTS (SELECT n.nombre, n.clave_puesto, n.clave_divisional, n.divisional, n.clave_subdireccion, n.subdireccion,
                                  n.clave_sucursal, n.sucursal, n.cencos, n.clave_promotor, n.es_staff
                           EXCEPT
                           SELECT v.nombre, v.clave_puesto, v.clave_divisional, v.divisional, v.clave_subdireccion, v.subdireccion,
                                  v.clave_sucursal, v.sucursal, v.cencos, v.clave_promotor, v.es_staff));

        SELECT @bajas = COUNT(*) FROM #cerrar WHERE tipo = 'baja';
        SELECT @cambios = COUNT(*) FROM #cerrar WHERE tipo = 'cambio';
        SELECT @altas = COUNT(*) FROM #n n
         WHERE NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA v WHERE v.activo = 1 AND v.registro = n.registro AND v.id_estructura = n.id_estructura);

        IF @vigentes > 0 AND @bajas * 100.0 / @vigentes > 10 AND ISNULL(UPPER(LTRIM(RTRIM(@confirmacion))), N'') <> N'CONFIRMAR'
        BEGIN
            DECLARE @msgBajas NVARCHAR(300) = CONCAT(N'Las bajas (', @bajas, N' de ', @vigentes, N', ',
                CAST(CAST(@bajas * 100.0 / @vigentes AS DECIMAL(6,1)) AS NVARCHAR(10)), N' %%) pasan del 10 %%. Escribe CONFIRMAR para aplicar.');  -- %% porque THROW interpreta el %
            THROW 50045, @msgBajas, 1;
        END;

        UPDATE v SET activo = 0, fec_fin = @ahora, fec_act = @ahora, usr_act = @usuario
          FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA v JOIN #cerrar c ON c.id_empleado_plantilla = v.id_empleado_plantilla;

        INSERT INTO PORTAL.RADAR_TC_EMPLEADO_PLANTILLA
            (registro, nombre, clave_puesto, id_estructura, clave_divisional, divisional, clave_subdireccion, subdireccion,
             clave_sucursal, sucursal, cencos, clave_promotor, es_staff, id_carga,
             activo, fec_ini, fec_fin, fec_act, usr_act, fec_crea, usr_crea)
        SELECT n.registro, n.nombre, n.clave_puesto, n.id_estructura, n.clave_divisional, n.divisional, n.clave_subdireccion, n.subdireccion,
               n.clave_sucursal, n.sucursal, n.cencos, n.clave_promotor, n.es_staff, @idCarga,
               1, @ahora, '2999-12-31', @ahora, @usuario, @ahora, @usuario
          FROM #n n
         WHERE NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA v
                            WHERE v.activo = 1 AND v.registro = n.registro AND v.id_estructura = n.id_estructura);

        -- RN-26: emulaciones abiertas de personas que ya no están en ninguna estructura
        UPDATE b SET fec_fin = @ahora, motivo_fin = 'baja'
          FROM PORTAL.RADAR_TC_BITACORA_EMULACION b
         WHERE b.fec_fin IS NULL
           AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA p WHERE p.activo = 1 AND p.registro = b.registro_emulado);
        SET @cerradas = @@ROWCOUNT;

        DELETE FROM PORTAL.RADAR_STG_EMPLEADO_PLANTILLA WHERE id_carga = @idCarga;
    END
    ELSE
    BEGIN
        SELECT DISTINCT registro_responsable, id_estructura, clave_promotor INTO #nc FROM PORTAL.RADAR_FN_STG_CARTERA(@idCarga);
        SELECT @vigentes = COUNT(*) FROM PORTAL.RADAR_TC_CARTERA_PROMOTOR WHERE activo = 1;

        SELECT v.id_cartera INTO #cerrarc
          FROM PORTAL.RADAR_TC_CARTERA_PROMOTOR v
         WHERE v.activo = 1
           AND NOT EXISTS (SELECT 1 FROM #nc n WHERE n.registro_responsable = v.registro_responsable
                              AND n.id_estructura = v.id_estructura AND n.clave_promotor = v.clave_promotor);
        SELECT @bajas = COUNT(*) FROM #cerrarc;
        SELECT @altas = COUNT(*) FROM #nc n
         WHERE NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_CARTERA_PROMOTOR v WHERE v.activo = 1
                              AND v.registro_responsable = n.registro_responsable AND v.id_estructura = n.id_estructura AND v.clave_promotor = n.clave_promotor);

        IF @vigentes > 0 AND @bajas * 100.0 / @vigentes > 10 AND ISNULL(UPPER(LTRIM(RTRIM(@confirmacion))), N'') <> N'CONFIRMAR'
        BEGIN
            DECLARE @msgBajasC NVARCHAR(300) = CONCAT(N'Las bajas (', @bajas, N' de ', @vigentes, N', ',
                CAST(CAST(@bajas * 100.0 / @vigentes AS DECIMAL(6,1)) AS NVARCHAR(10)), N' %%) pasan del 10 %%. Escribe CONFIRMAR para aplicar.');  -- %% porque THROW interpreta el %
            THROW 50045, @msgBajasC, 1;
        END;

        UPDATE v SET activo = 0, fec_fin = @ahora, fec_act = @ahora, usr_act = @usuario
          FROM PORTAL.RADAR_TC_CARTERA_PROMOTOR v JOIN #cerrarc c ON c.id_cartera = v.id_cartera;

        INSERT INTO PORTAL.RADAR_TC_CARTERA_PROMOTOR
            (registro_responsable, id_estructura, clave_promotor, id_carga, activo, fec_ini, fec_fin, fec_act, usr_act, fec_crea, usr_crea)
        SELECT n.registro_responsable, n.id_estructura, n.clave_promotor, @idCarga, 1, @ahora, '2999-12-31', @ahora, @usuario, @ahora, @usuario
          FROM #nc n
         WHERE NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_CARTERA_PROMOTOR v WHERE v.activo = 1
                              AND v.registro_responsable = n.registro_responsable AND v.id_estructura = n.id_estructura AND v.clave_promotor = n.clave_promotor);

        DELETE FROM PORTAL.RADAR_STG_CARTERA_PROMOTOR WHERE id_carga = @idCarga;
    END;

    UPDATE PORTAL.RADAR_TC_CARGA_PLANTILLA
       SET estado = 'Aplicada', altas = @altas, bajas = @bajas, cambios = @cambios, vigentes_antes = @vigentes,
           fec_aplicacion = @ahora, usr_aplicacion = @usuario, fec_act = @ahora, usr_act = @usuario
     WHERE id_carga = @idCarga;

    COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;

    SELECT CAST(1 AS BIT) AS ok, @altas AS altas, @bajas AS bajas, @cambios AS cambios, @cerradas AS emulaciones_cerradas,
           CONCAT(N'Carga aplicada: ', @altas, N' altas, ', @bajas, N' bajas, ', @cambios, N' cambios.') AS mensaje;
END;
GO

CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_CARGA_CANCELAR]
    @idCarga BIGINT,
    @usuario VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE PORTAL.RADAR_TC_CARGA_PLANTILLA
       SET estado = 'Rechazada', fec_act = GETDATE(), usr_act = @usuario
     WHERE id_carga = @idCarga AND estado IN ('EnProceso', 'Validada');
    DELETE FROM PORTAL.RADAR_STG_EMPLEADO_PLANTILLA WHERE id_carga = @idCarga;
    DELETE FROM PORTAL.RADAR_STG_CARTERA_PROMOTOR WHERE id_carga = @idCarga;
    SELECT CAST(1 AS BIT) AS ok;
END;
GO

CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_CARGA_HISTORIAL]
    @tipoCarga VARCHAR(10) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SELECT TOP (100) id_carga, tipo_carga, origen, nombre_archivo, estado, total_filas, altas, bajas, cambios, errores,
           usr_crea, fec_crea, usr_aplicacion, fec_aplicacion
      FROM PORTAL.RADAR_TC_CARGA_PLANTILLA WITH (NOLOCK)
     WHERE @tipoCarga IS NULL OR tipo_carga = @tipoCarga
     ORDER BY id_carga DESC;
END;
GO
GO

--#############################################################################
--# 06_RADAR_noticias_estructura.sql
--#############################################################################
PRINT N'== 06_RADAR_noticias_estructura';
GO
--=============================================================================
-- RADAR · Sección 10 · Noticias por estructura (10.2)
-- 06 - Cambios a tablas de contenido existentes
--
--   RADAR_TC_NOTICIA, RADAR_TC_PATRON_NOTICIA, RADAR_STG_NOTICIA: + id_estructura (NULL = todas)
--   Requisito1: RADAR_TC_NOTICIA + [IdVistaDestino], [IdSeccionDestino], [IdGrupoNoticiaDestino], [IdEncuesta]
--   (int NULL) y la tabla de ejemplo RADAR_TC_ENCUESTA; el SP del portal las regresa y reemplaza
--   los comodines {id_vista_destino} {id_seccion_destino} {id_grupo_destino} {id_encuesta}.
--   RADAR_SP_GET_NOTICIAS_SECCION: + @estructuraID opcional. Copia exacta de la versión v16
--   con un solo cambio en el WHERE; quien no mande el parámetro obtiene lo mismo que antes.
--
-- Pendiente para el equipo de procesos (fuera del alcance del editor, sección 1):
--   en RADAR_SP_STG_ACTUALIZA_NOTICIAS agregar [id_estructura] a la lista del INSERT y
--   "b.id_estructura" al SELECT, para que cada noticia herede la estructura de su patrón.
--=============================================================================

-- USE [INT_COMER]
-- GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

IF COL_LENGTH(N'PORTAL.RADAR_TC_NOTICIA', N'id_estructura') IS NULL
    ALTER TABLE [PORTAL].[RADAR_TC_NOTICIA] ADD [id_estructura] BIGINT NULL;
GO
-- Las tablas de los procesos (patrón y paso) pueden no existir en algunos ambientes: si no están, se omiten.
IF OBJECT_ID(N'PORTAL.RADAR_TC_PATRON_NOTICIA', N'U') IS NOT NULL
   AND COL_LENGTH(N'PORTAL.RADAR_TC_PATRON_NOTICIA', N'id_estructura') IS NULL
    ALTER TABLE [PORTAL].[RADAR_TC_PATRON_NOTICIA] ADD [id_estructura] BIGINT NULL;
GO
IF OBJECT_ID(N'PORTAL.RADAR_STG_NOTICIA', N'U') IS NOT NULL
   AND COL_LENGTH(N'PORTAL.RADAR_STG_NOTICIA', N'id_estructura') IS NULL
    ALTER TABLE [PORTAL].[RADAR_STG_NOTICIA] ADD [id_estructura] BIGINT NULL;
GO

--=============================================================================
-- Requisito1 · punto 1: una noticia puede conectarse con una vista, una sección y/o
-- un grupo de noticias cualquiera (no tienen que ser los suyos en la jerarquía
-- VISTA-SECCION-GRUPO-NOTICIA). Cada columna es opcional e independiente.
-- Requisito1 · punto 2: la encuesta elegida cuando la acción es ENCUESTA DINAMICA.
--=============================================================================
IF COL_LENGTH(N'PORTAL.RADAR_TC_NOTICIA', N'IdVistaDestino') IS NULL
    ALTER TABLE [PORTAL].[RADAR_TC_NOTICIA] ADD [IdVistaDestino] [int] NULL;
GO
IF COL_LENGTH(N'PORTAL.RADAR_TC_NOTICIA', N'IdSeccionDestino') IS NULL
    ALTER TABLE [PORTAL].[RADAR_TC_NOTICIA] ADD [IdSeccionDestino] [int] NULL;
GO
IF COL_LENGTH(N'PORTAL.RADAR_TC_NOTICIA', N'IdGrupoNoticiaDestino') IS NULL
    ALTER TABLE [PORTAL].[RADAR_TC_NOTICIA] ADD [IdGrupoNoticiaDestino] [int] NULL;
GO
IF COL_LENGTH(N'PORTAL.RADAR_TC_NOTICIA', N'IdEncuesta') IS NULL
    ALTER TABLE [PORTAL].[RADAR_TC_NOTICIA] ADD [IdEncuesta] [int] NULL;
GO

--=============================================================================
-- Requisito1 · punto 2: catálogo de encuestas.
--   TABLA DE EJEMPLO: solo se usa si no está el módulo Captura Dinámica.
--   RADAR lee las encuestas por la vista PORTAL.RADAR_VW_ENCUESTA (07), que toma
--   las del módulo (portal.capturadinamica_tp_encuesta) cuando sus tablas existen.
--=============================================================================
IF OBJECT_ID(N'[PORTAL].[RADAR_TC_ENCUESTA]', N'U') IS NULL
BEGIN
    CREATE TABLE [PORTAL].[RADAR_TC_ENCUESTA](
        [id_encuesta]     [int] IDENTITY(1,1) NOT NULL,
        [nombre_encuesta] [nvarchar](250) NOT NULL,
        [desc_encuesta]   [nvarchar](500) NULL,
        [activo]          [bit] NOT NULL CONSTRAINT [DF_RADAR_TC_ENCUESTA_activo]   DEFAULT (1),
        [fec_ini]         [datetime2](7) NOT NULL CONSTRAINT [DF_RADAR_TC_ENCUESTA_fec_ini]  DEFAULT (GETDATE()),
        [fec_fin]         [datetime2](7) NULL     CONSTRAINT [DF_RADAR_TC_ENCUESTA_fec_fin]  DEFAULT ('2999-12-31'),
        [fec_act]         [datetime2](7) NOT NULL CONSTRAINT [DF_RADAR_TC_ENCUESTA_fec_act]  DEFAULT (GETDATE()),
        [usr_act]         [varchar](50) NULL,
        [fec_crea]        [datetime2](7) NOT NULL CONSTRAINT [DF_RADAR_TC_ENCUESTA_fec_crea] DEFAULT (GETDATE()),
        [usr_crea]        [varchar](50) NOT NULL CONSTRAINT [DF_RADAR_TC_ENCUESTA_usr_crea] DEFAULT (SUSER_SNAME()),
        CONSTRAINT [PK_RADAR_TC_ENCUESTA] PRIMARY KEY CLUSTERED ([id_encuesta] ASC),
        CONSTRAINT [CK_RADAR_TC_ENCUESTA_nombre_no_vacio] CHECK (LEN(LTRIM(RTRIM([nombre_encuesta]))) > 0)
    );
    INSERT INTO [PORTAL].[RADAR_TC_ENCUESTA] (nombre_encuesta, desc_encuesta) VALUES
        (N'Satisfacción del cliente en sucursal', N'Ejemplo: 5 preguntas al cierre de la atención'),
        (N'Clima laboral trimestral', N'Ejemplo: encuesta interna para colaboradores'),
        (N'Evaluación de la campaña Navidad', N'Ejemplo: qué tan útil fue la campaña'),
        (N'Necesidades de capacitación', N'Ejemplo: temas que el equipo quiere reforzar');
END;
GO

--=============================================================================
-- RADAR_SP_GET_NOTICIAS_SECCION (v16 + @estructuraID + Requisito1)
--   @estructuraID NULL           -> igual que antes (todas las noticias del usuario).
--   @estructuraID con valor      -> noticias de esa estructura y las que no tienen estructura.
--
-- El SP llama a PORTAL.fn_obtieneOnclic y esa función cambia según la base:
--   7 parámetros  -> versión v16 de los scripts de ejemplo (Requisitos_Final).
--   8 parámetros  -> versión de INT_COMER: + id_vista de la sección y MostrarEnIDSeccion del grupo.
-- Por eso el SP se crea con SQL dinámico: el texto es uno solo y __ONCLIC__ se cambia por la
-- llamada que corresponde. Con otra firma NO se toca el SP del portal y se avisa.
-- Encuestas (módulo Captura Dinámica): si la acción es de tipo ENCUESTA DINAMICA y la noticia tiene
-- IdEncuesta, {onClic} abre esa encuesta en un modal (RadarEncuesta.abrir, Scripts/radar-portal/
-- radar-encuesta.js) en lugar de lo que regresa fn_obtieneOnclic.
-- (Dentro del texto las comillas van dobles: '' = ').
--=============================================================================
DECLARE @nOnclic INT = (SELECT COUNT(*) FROM sys.parameters
                         WHERE object_id = OBJECT_ID(N'PORTAL.fn_obtieneOnclic') AND parameter_id > 0);
IF @nOnclic NOT IN (7, 8)
BEGIN
    RAISERROR(N'AVISO: PORTAL.fn_obtieneOnclic tiene %d parámetro(s) (se esperan 7 u 8). No se modificó RADAR_SP_GET_NOTICIAS_SECCION. Las columnas y la tabla de encuestas sí quedaron.', 10, 1, @nOnclic) WITH NOWAIT;
    RETURN;
END;

DECLARE @onclic NVARCHAR(2000) = CASE @nOnclic
    WHEN 7 THEN N'PORTAL.fn_obtieneOnclic(d.id_tipo_objeto,1,a.id_noticia,f.clase_tipo_objeto,d.nombre_objeto,d.desc_objeto,a.accion_persona)'
    ELSE        N'PORTAL.fn_obtieneOnclic(d.id_tipo_objeto,b.id_vista,a.id_noticia,f.clase_tipo_objeto,d.nombre_objeto,d.desc_objeto,a.accion_persona,e.MostrarEnIDSeccion)'
END;
SET @onclic = N'CASE WHEN a.IdEncuesta IS NOT NULL
                    AND REPLACE(REPLACE(UPPER(f.nombre_tipo_objeto), ''_'', '' ''), N''Á'', ''A'') = N''ENCUESTA DINAMICA''
                   THEN CONCAT(''onclick="return window.RadarEncuesta ? RadarEncuesta.abrir(this, '', a.IdEncuesta, '', event) : false;"'')
                   ELSE ' + @onclic + N' END';

DECLARE @sql NVARCHAR(MAX) = N'
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_GET_NOTICIAS_SECCION]
@numEmpleadoReal int = null,
@numEmpleadoEmulado int= null,
@cvePuesto int, 
@cencos int,
@seccionID int,
@origenID int,
@estructuraID bigint = NULL     -- sección 10: NULL = todas las estructuras
 
AS
BEGIN
SET NOCOUNT ON;
 
SELECT DISTINCT
  e.id_seccion,
  b.nombre_seccion,
  b.desc_seccion,
  a.id_grupo_noticia,
  a.id_noticia,
  d.id_tipo_objeto,
  d.nombre_objeto,
  d.desc_objeto,
  REPLACE(REPLACE(REPLACE(REPLACE(   -- Requisito1: {id_vista_destino} {id_seccion_destino} {id_grupo_destino} {id_encuesta}
  REPLACE(
  REPLACE(
		  REPLACE( 
		  REPLACE( 
		  REPLACE( 
		  REPLACE( 
		  REPLACE( 
				  REPLACE( 
				  REPLACE( 
				  REPLACE( 
						  REPLACE( 
								  REPLACE(
								  REPLACE(
								  REPLACE(
								  REPLACE(
								  REPLACE(
										  REPLACE(
  										  REPLACE(
	 									  REPLACE(
    											  REPLACE(
														  REPLACE(
														  REPLACE(
														  REPLACE(
	 													  REPLACE(
														  REPLACE(
														  REPLACE( 
														         REPLACE(c.detalle_plantilla, ''{noticia_nom}'', isnull(c.nombre_plantilla,'''')), 
														  ''{fila}'', row_number() over (order by a.id_noticia)), 
														  ''{target_objeto}'', isnull(d.target_objeto,'''')), 
														  ''{href-target}'', isnull(d.vinculo_objeto,'''')), 
														  ''{clases}'', isnull(d.clase_objeto,'''')), 
														  ''{onClic}'', isnull(__ONCLIC__,'''')), 
														  ''{elementoModal}'', isnull(PORTAL.fn_obtieneModal(d.data_target_objeto, f.popup_tipo_objeto, d.vinculo_objeto, f.clase_tipo_objeto),'''')), 
                								  ''{ico}'', isnull(a.icono,'''')), 
        								  ''{ico_mini1}'', isnull(a.icono_mini1,'''')),
       									  ''{ico_mini2}'', isnull(a.icono_mini2,'''')), 
										  ''{ico_mini3}'', isnull(a.icono_mini3,'''')), 
								  ''{txt1}'', isnull(a.val1,'''')),
								  ''{txt2}'', isnull(a.val2,'''')),
								  ''{txt3}'', isnull(a.val3,'''')),
								  ''{txt4}'', isnull(a.val4,'''')),
								  ''{txt5}'', isnull(a.val5,'''')),
						 ''{clr_ico}'', isnull(a.color_icono,'''')), 
				 ''{clr_ico_mini1}'', isnull(a.color_icono_mini1,'''')), 
				 ''{clr_ico_mini2}'', isnull(a.color_icono_mini2,'''')), 
				 ''{clr_ico_mini3}'', isnull(a.color_icono_mini3,'''')), 
		  ''{clr_txt1}'', isnull(a.color_val1,'''')), 
		  ''{clr_txt2}'', isnull(a.color_val2,'''')), 
		  ''{clr_txt3}'', isnull(a.color_val3,'''')), 
		  ''{clr_txt4}'', isnull(a.color_val4,'''')), 
		  ''{clr_txt5}'', isnull(a.color_val5,'''')),
  ''{clr_brd}'', isnull(a.color_border,'''')), 
  ''{clr_bkg}'', isnull(a.color_background,'''')),
  -- Requisito1: conexión con otros elementos y encuesta (para data-atributos de la plantilla)
  ''{id_vista_destino}'', isnull(CAST(a.IdVistaDestino AS varchar(20)),'''')),
  ''{id_seccion_destino}'', isnull(CAST(a.IdSeccionDestino AS varchar(20)),'''')),
  ''{id_grupo_destino}'', isnull(CAST(a.IdGrupoNoticiaDestino AS varchar(20)),'''')),
  ''{id_encuesta}'', isnull(CAST(a.IdEncuesta AS varchar(20)),'''')) AS detalle_plantilla,
   g.id_noticia_padre as noticia_padre,
   b.color_border as brd_seccion,
   b.color_background as bkg_seccion,
   a.IdVistaDestino,
   a.IdSeccionDestino,
   a.IdGrupoNoticiaDestino,
   a.IdEncuesta
FROM	 	 
	PORTAL.RADAR_TC_NOTICIA  A WITH(NOLOCK)
    INNER JOIN PORTAL.RADAR_TC_PLANTILLA C WITH (NOLOCK) ON a.id_plantilla = c.id_plantilla
	INNER JOIN PORTAL.RADAR_TC_OBJETO D WITH (NOLOCK) ON d.id_objeto = a.id_objeto
	INNER JOIN PORTAL.RADAR_TC_GRUPO_NOTICIA E WITH(NOLOCK) ON a.id_grupo_noticia = e.id_gpo_noticia 
	INNER JOIN PORTAL.RADAR_TC_SECCION B WITH(NOLOCK) ON b.id_seccion = e.id_seccion
	INNER JOIN PORTAL.RADAR_TC_TIPO_OBJETO F WITH (NOLOCK) ON d.id_tipo_objeto = f.id_tipo_objeto
	INNER JOIN PORTAL.RADAR_TC_JERARQUIA_NOTICIA G WITH (NOLOCK) ON a.id_noticia = g.id_noticia_hijo
WHERE	
	a.registro = ISNULL(@numEmpleadoEmulado, @numEmpleadoReal)
	AND a.cve_puesto = @cvePuesto
	AND a.cencos = @cencos
    AND b.id_seccion = @seccionID	
	AND a.activo = 1
	AND c.activo = 1	 
	AND d.activo = 1
	AND e.activo = 1
	AND a.id_origen = @origenID
	AND (@estructuraID IS NULL OR a.id_estructura IS NULL OR a.id_estructura = @estructuraID)
END;';

SET @sql = REPLACE(@sql, N'__ONCLIC__', @onclic);
EXEC (@sql);
PRINT N'RADAR_SP_GET_NOTICIAS_SECCION creado para fn_obtieneOnclic de ' + CAST(@nOnclic AS NVARCHAR(2)) + N' parámetros.';
GO
GO

--#############################################################################
--# 07_RADAR_admin_noticias.sql
--#############################################################################
PRINT N'== 07_RADAR_admin_noticias';
GO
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
GO

--#############################################################################
--# 08_RADAR_publicacion_roles.sql
--#############################################################################
PRINT N'== 08_RADAR_publicacion_roles';
GO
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
GO

--#############################################################################
--# 11_RADAR_estructuras_puestos.sql
--#############################################################################
PRINT N'== 11_RADAR_estructuras_puestos';
GO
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
GO

--#############################################################################
--# 12_RADAR_home_tablero.sql
--#############################################################################
PRINT N'== 12_RADAR_home_tablero';
GO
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
GO

--#############################################################################
--# 16_RADAR_home_consulta.sql
--#############################################################################
PRINT N'== 16_RADAR_home_consulta';
GO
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
GO

--#############################################################################
--# 17_RADAR_jerarquia_estructura.sql
--#############################################################################
PRINT N'== 17_RADAR_jerarquia_estructura';
GO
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
GO

--#############################################################################
--# 18_RADAR_jerarquia_uso.sql
--#############################################################################
PRINT N'== 18_RADAR_jerarquia_uso';
GO
--=============================================================================
-- RADAR · Jerarquía de las estructuras, fase 2: el portal la usa
-- 18 - "Mi equipo" (RADAR_SP_HOME_PERSONA) y la emulación "solo su línea"
--      (RADAR_FN_EMULACION_PERMITIDOS) leen la tabla de cierre del script 17
--
--   RADAR_TC_ESTRUCTURA.usa_jerarquia      1 = usar la jerarquía publicada (0 = interruptor para apagarla)
--   RADAR_FN_JERARQUIA_VIGENTE             mes de la jerarquía que se puede usar hoy, o NULL
--   RADAR_SP_HOME_PERSONA                  (se vuelve a crear) equipo = dependientes en la jerarquía
--   RADAR_FN_EMULACION_REGLAS              (se vuelve a crear) agrega q_id_estructura
--   RADAR_FN_EMULACION_PERMITIDOS          (se vuelve a crear) "solo su línea" con la jerarquía
--
-- Respaldo: si la estructura no tiene jerarquía usable, todo sigue con la regla de antes (claves de
-- divisional, subdirección y sucursal de la plantilla). No es usable si:
--   - usa_jerarquia = 0, o no hay mes publicado <= el actual, o su cierre está SUCIA;
--   - la estructura se genera desde la plantilla (fuente_jerarquia NULL) y la plantilla cambió después
--     de la última carga de jerarquía (PUBLICADA o SIN_CAMBIOS): mientras no corra
--     RADAR_SP_CARGA_ESTRUCTURA_EJECUTAR, manda la plantilla. Correrlo al final del ETL de plantilla.
--
-- Con la jerarquía generada desde la plantilla el resultado es el mismo que antes (lo comprueba
-- Pruebas/sitio/prueba-jerarquia.sql); cambia cuando la jerarquía viene de otra fuente o se corrige.
--
-- Requiere 05, 11, 12 y 17. Si vuelves a ejecutar 05 o 12, ejecuta después 11 y este. Re-ejecutable.
--=============================================================================

-- USE [INT_COMER]
-- GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

IF COL_LENGTH(N'PORTAL.RADAR_TC_ESTRUCTURA', N'usa_jerarquia') IS NULL
    ALTER TABLE [PORTAL].[RADAR_TC_ESTRUCTURA]
        ADD [usa_jerarquia] BIT NOT NULL CONSTRAINT [DF_RADAR_TC_ESTRUCTURA_usa_jerarquia] DEFAULT (1);
GO

--=============================================================================
-- Mes de la jerarquía que se puede usar hoy para la estructura (NULL = usar la regla de antes)
--=============================================================================
CREATE OR ALTER FUNCTION [PORTAL].[RADAR_FN_JERARQUIA_VIGENTE] (@idEstructura BIGINT)
RETURNS INT
AS
BEGIN
    DECLARE @mes INT, @usa BIT, @fuente SYSNAME, @carga DATETIME2, @plantilla DATETIME2;
    IF @idEstructura IS NULL RETURN NULL;

    SELECT @usa = usa_jerarquia, @fuente = NULLIF(LTRIM(RTRIM(fuente_jerarquia)), '')
      FROM PORTAL.RADAR_TC_ESTRUCTURA WHERE id_estructura = @idEstructura AND activo = 1;
    IF ISNULL(@usa, 0) = 0 RETURN NULL;

    SET @mes = PORTAL.RADAR_FN_JERARQUIA_MES(@idEstructura, YEAR(GETDATE()) * 100 + MONTH(GETDATE()));
    IF @mes IS NULL RETURN NULL;
    IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TB_CIERRE_CONTROL
                    WHERE cve_mes = @mes AND id_estructura = @idEstructura AND estado = 'LISTA') RETURN NULL;

    IF @fuente IS NULL
    BEGIN
        SELECT @carga = MAX(fec_fin) FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA
         WHERE id_estructura = @idEstructura AND estado IN ('PUBLICADA', 'SIN_CAMBIOS');
        SELECT @plantilla = MAX(f) FROM (
            SELECT MAX(fec_aplicacion) FROM PORTAL.RADAR_TC_CARGA_PLANTILLA WHERE tipo_carga = 'PLANTILLA' AND estado = 'Aplicada'
            UNION ALL
            SELECT MAX(fec_act) FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA WHERE id_estructura = @idEstructura) x (f);
        IF @carga IS NULL OR @plantilla > @carga RETURN NULL;
    END;
    RETURN @mes;
END;
GO

--=============================================================================
-- RADAR_SP_HOME_PERSONA: la persona (encabezado de la página) y su equipo.
--   Con jerarquía usable: equipo = dependientes operativos (es_titular = 0) de la persona en su
--   estructura (cualquier profundidad). Sin ella, como antes: personas con alcance PROPIO dentro
--   del alcance del puesto. En ambos casos, alguien de la plantilla cuyo puesto no está activo en
--   la estructura no cuenta (no entra a Radar).
--   Resultados: 1) persona (0 o 1 fila; origen_equipo = JERARQUIA | PLANTILLA)  2) equipo
--   @resultados = 1: solo la persona; 2: solo el equipo (para pruebas con INSERT ... EXEC).
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_HOME_PERSONA]
    @registro     INT,
    @estructuraID BIGINT  = NULL,
    @resultados   TINYINT = 0
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @hoy DATETIME2 = SYSDATETIME(), @mes INT;

    DECLARE @p TABLE (registro INT, nombre NVARCHAR(200), clave_puesto INT, nombre_puesto NVARCHAR(150),
                      id_estructura BIGINT, nombre_estructura NVARCHAR(150), clave_divisional VARCHAR(20), clave_subdireccion VARCHAR(20),
                      clave_sucursal VARCHAR(20), sucursal NVARCHAR(150), subdireccion NVARCHAR(150), divisional NVARCHAR(150),
                      alcance VARCHAR(20), origen_equipo VARCHAR(10));

    INSERT INTO @p
    SELECT TOP (1) e.registro, e.nombre, e.clave_puesto,
           COALESCE(ep.nombre_puesto, pu.nombre_puesto),
           e.id_estructura, es.nombre_estructura, e.clave_divisional, e.clave_subdireccion,
           e.clave_sucursal, e.sucursal, e.subdireccion, e.divisional,
           ISNULL(ep.alcance, 'PROPIO'), 'PLANTILLA'
      FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA e
      JOIN PORTAL.RADAR_TC_ESTRUCTURA es ON es.id_estructura = e.id_estructura
      LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA_PUESTO ep ON ep.id_estructura = e.id_estructura
                AND ep.clave_puesto = e.clave_puesto AND ep.activo = 1
      LEFT JOIN PORTAL.RADAR_TC_PUESTO pu ON pu.clave_puesto = e.clave_puesto
     WHERE e.registro = @registro AND e.activo = 1 AND @hoy BETWEEN e.fec_ini AND e.fec_fin
       AND (@estructuraID IS NULL OR e.id_estructura = @estructuraID)
     ORDER BY es.posicion, e.id_estructura;

    SET @mes = PORTAL.RADAR_FN_JERARQUIA_VIGENTE((SELECT id_estructura FROM @p));
    IF @mes IS NOT NULL UPDATE @p SET origen_equipo = 'JERARQUIA';

    IF @resultados <> 2 SELECT * FROM @p;
    IF @resultados = 1 RETURN;

    IF @mes IS NOT NULL
    BEGIN
        -- Dependientes operativos: lo que cuelga de su unidad (si es titular) o de ella, sin co-titulares
        ;WITH yo AS (
            SELECT h.id_nodo, h.cve_mes, h.id_estructura,
                   CASE WHEN h.es_titular = 1 AND h.id_nodo_padre IS NOT NULL THEN h.id_nodo_padre ELSE h.id_nodo END AS ambito
              FROM @p p
              JOIN PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA h ON h.cve_mes = @mes AND h.id_estructura = p.id_estructura
                   AND h.num_empleado = p.registro AND h.tipo_nodo = 'P' AND h.activo = 1)
        SELECT CAST(d.num_empleado AS INT) AS registro, ISNULL(e.nombre, d.nom_nodo) AS nombre, e.clave_puesto,
               COALESCE(ep.nombre_puesto, pu.nombre_puesto) AS nombre_puesto, e.clave_promotor,
               ISNULL(e.sucursal, u.nom_nodo) AS sucursal
          FROM yo
          JOIN PORTAL.RADAR_TC_JERARQUIA_CIERRE c ON c.cve_mes = yo.cve_mes AND c.id_estructura = yo.id_estructura
               AND c.id_antecesor = yo.ambito AND c.distancia > 0
          JOIN PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA d ON d.id_nodo = c.id_descendiente
               AND d.tipo_nodo = 'P' AND d.es_titular = 0 AND d.id_nodo <> yo.id_nodo
          LEFT JOIN PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA u ON u.id_nodo = d.id_nodo_padre
          LEFT JOIN PORTAL.RADAR_TC_EMPLEADO_PLANTILLA e ON e.id_estructura = yo.id_estructura AND e.registro = d.num_empleado
               AND e.activo = 1 AND @hoy BETWEEN e.fec_ini AND e.fec_fin
          LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA_PUESTO ep ON ep.id_estructura = e.id_estructura
               AND ep.clave_puesto = e.clave_puesto AND ep.activo = 1
          LEFT JOIN PORTAL.RADAR_TC_PUESTO pu ON pu.clave_puesto = e.clave_puesto
         WHERE e.registro IS NULL OR ep.id_estructura_puesto IS NOT NULL
         ORDER BY ISNULL(e.nombre, d.nom_nodo);
    END
    ELSE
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

--=============================================================================
-- Reglas de emulación vigentes que incluyen a @registroReal como "quién" (igual que en 05,
-- más q_id_estructura: la estructura de la fila de plantilla que habilita la regla).
--=============================================================================
CREATE OR ALTER FUNCTION [PORTAL].[RADAR_FN_EMULACION_REGLAS] (@registroReal INT)
RETURNS TABLE
AS
RETURN
    WITH quien AS (
        SELECT p.registro, p.clave_puesto, e.clave_estructura, p.id_estructura,
               CAST(CASE WHEN p.es_staff = 1 OR e.es_staff = 1 THEN 1 ELSE 0 END AS BIT) AS es_staff,
               p.clave_divisional, p.clave_subdireccion, p.clave_sucursal, n.orden AS orden_nivel
          FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA p
          JOIN PORTAL.RADAR_TC_ESTRUCTURA e ON e.id_estructura = p.id_estructura
          LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA_PUESTO ep
                 ON ep.id_estructura = p.id_estructura AND ep.clave_puesto = p.clave_puesto AND ep.activo = 1
          LEFT JOIN PORTAL.RADAR_TC_NIVEL n ON n.id_nivel = ep.id_nivel
         WHERE p.activo = 1 AND p.registro = @registroReal
    )
    SELECT r.id_permiso, r.quien_tipo, r.quien_valor,
           r.obj_id_estructura, r.obj_id_nivel, r.obj_clave_puesto, r.obj_clave_divisional,
           r.obj_clave_subdireccion, r.obj_clave_sucursal, r.obj_registro, r.solo_su_linea,
           q.clave_divisional AS q_divisional, q.clave_subdireccion AS q_subdireccion,
           q.clave_sucursal AS q_sucursal, q.orden_nivel AS q_orden_nivel, q.id_estructura AS q_id_estructura
      FROM PORTAL.RADAR_TC_PERMISO_EMULACION r
      LEFT JOIN quien q
             ON (r.quien_tipo = 'registro'   AND r.quien_valor = CONVERT(VARCHAR(30), q.registro))
             OR (r.quien_tipo = 'puesto'     AND r.quien_valor = CONVERT(VARCHAR(30), q.clave_puesto))
             OR (r.quien_tipo = 'estructura' AND r.quien_valor = q.clave_estructura)
             OR (r.quien_tipo = 'staff'      AND q.es_staff = 1)
     WHERE r.activo = 1
       AND r.fec_ini <= GETDATE() AND ISNULL(r.fec_fin, '2999-12-31') >= GETDATE()
       AND (q.registro IS NOT NULL
            OR (r.quien_tipo = 'registro' AND r.quien_valor = CONVERT(VARCHAR(30), @registroReal)));
GO

--=============================================================================
-- A quién puede emular @registroReal (sin contar el rol Administrador, D12).
--   "Solo su línea":
--     - Nacional (nivel 1): cualquiera, como antes.
--     - Objetivo en la MISMA estructura de la fila que habilita la regla y esa estructura con
--       jerarquía usable: el objetivo cuelga de la unidad de quien emula (gerente → su sucursal,
--       subdirector → su subdirección...), a cualquier profundidad.
--     - Si no (sin jerarquía, u objetivo en otra estructura): como antes, misma divisional /
--       subdirección / sucursal según el nivel del puesto de quien emula.
--=============================================================================
CREATE OR ALTER FUNCTION [PORTAL].[RADAR_FN_EMULACION_PERMITIDOS] (@registroReal INT, @registroObjetivo INT)
RETURNS TABLE
AS
RETURN
    SELECT o.registro, o.id_estructura, r.id_permiso
      FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA o
      LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA_PUESTO oep
             ON oep.id_estructura = o.id_estructura AND oep.clave_puesto = o.clave_puesto AND oep.activo = 1
      JOIN PORTAL.RADAR_FN_EMULACION_REGLAS(@registroReal) r
        ON (r.obj_id_estructura      IS NULL OR r.obj_id_estructura      = o.id_estructura)
       AND (r.obj_id_nivel           IS NULL OR r.obj_id_nivel           = oep.id_nivel)
       AND (r.obj_clave_puesto       IS NULL OR r.obj_clave_puesto       = o.clave_puesto)
       AND (r.obj_clave_divisional   IS NULL OR r.obj_clave_divisional   = o.clave_divisional)
       AND (r.obj_clave_subdireccion IS NULL OR r.obj_clave_subdireccion = o.clave_subdireccion)
       AND (r.obj_clave_sucursal     IS NULL OR r.obj_clave_sucursal     = o.clave_sucursal)
       AND (r.obj_registro           IS NULL OR r.obj_registro           = o.registro)
     OUTER APPLY (SELECT CASE WHEN r.solo_su_linea = 1 AND o.id_estructura = r.q_id_estructura
                              THEN PORTAL.RADAR_FN_JERARQUIA_VIGENTE(r.q_id_estructura) END AS mes) j
     WHERE o.activo = 1
       AND o.registro <> @registroReal
       AND (@registroObjetivo IS NULL OR o.registro = @registroObjetivo)
       AND (r.solo_su_linea = 0
            OR r.q_orden_nivel = 1
            OR (j.mes IS NOT NULL
                AND EXISTS (SELECT 1
                              FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA q
                              JOIN PORTAL.RADAR_TC_JERARQUIA_CIERRE c ON c.cve_mes = q.cve_mes AND c.id_estructura = q.id_estructura
                                   AND c.id_antecesor = q.id_nodo_padre
                              JOIN PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA d ON d.id_nodo = c.id_descendiente
                             WHERE q.cve_mes = j.mes AND q.id_estructura = r.q_id_estructura AND q.num_empleado = @registroReal
                               AND q.tipo_nodo = 'P' AND q.activo = 1
                               AND d.num_empleado = o.registro AND d.tipo_nodo = 'P' AND d.activo = 1))
            OR (j.mes IS NULL
                AND (   (r.q_orden_nivel = 2 AND o.clave_divisional   = r.q_divisional)
                     OR (r.q_orden_nivel = 3 AND o.clave_subdireccion = r.q_subdireccion)
                     OR (r.q_orden_nivel = 4 AND o.clave_sucursal     = r.q_sucursal))));
GO

PRINT N'18_RADAR_jerarquia_uso: Mi equipo y "solo su línea" leen la jerarquía (con respaldo en la plantilla).';
GO
GO

--#############################################################################
--# 19_RADAR_poblacion_congelada.sql
--#############################################################################
PRINT N'== 19_RADAR_poblacion_congelada';
GO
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
GO

--#############################################################################
--# 20_RADAR_jerarquia_admin.sql
--#############################################################################
PRINT N'== 20_RADAR_jerarquia_admin';
GO
--=============================================================================
-- RADAR · Jerarquía de las estructuras, fase 4: pantalla de administración (/Jerarquia)
-- 20 - SP que usa la pantalla. La lógica de cargas, cierre y población es la de 17, 18 y 19.
--
--   RADAR_SP_JERARQUIA_ADM_RESUMEN     estado de cada estructura: mes, cierre, si se usa, última carga
--   RADAR_SP_JERARQUIA_ADM_ARBOL       nodos publicados de un mes (con puesto y personas debajo)
--   RADAR_SP_JERARQUIA_ADM_MOVER       mueve un nodo a otro padre: carga manual validada, lista para publicar
--   RADAR_SP_JERARQUIA_ADM_USA         prende o apaga usa_jerarquia de una estructura
--   RADAR_SP_JERARQUIA_ADM_CARGAS      historial de cargas
--   RADAR_SP_EJECUCION_ADM_LISTA       ejecuciones (poblaciones congeladas)
--   RADAR_SP_EJECUCION_ADM_ENCUESTAS   versiones de encuesta de Captura Dinámica para elegir
--
-- Situación de una estructura (columna situacion de RESUMEN):
--   VIGENTE        el portal usa su jerarquía
--   SIN_JERARQUIA  no hay mes publicado
--   SUCIA          el cierre está pendiente de regenerar
--   DESACTUALIZADA se genera desde la plantilla y la plantilla cambió después de la última carga
--   APAGADA        usa_jerarquia = 0
--   INACTIVA       la estructura está inactiva
--
-- Errores de negocio: THROW 50210..50215. Requiere 17, 18 y 19. Re-ejecutable.
--=============================================================================

-- USE [INT_COMER]
-- GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

--=============================================================================
-- Estado de cada estructura
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_JERARQUIA_ADM_RESUMEN]
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @mesActual INT = YEAR(GETDATE()) * 100 + MONTH(GETDATE());

    ;WITH b AS (
        SELECT e.id_estructura, e.clave_estructura, e.nombre_estructura, e.posicion, e.activo, e.usa_jerarquia,
               NULLIF(LTRIM(RTRIM(e.fuente_jerarquia)), '') AS fuente_jerarquia,
               PORTAL.RADAR_FN_JERARQUIA_MES(e.id_estructura, @mesActual) AS cve_mes,
               PORTAL.RADAR_FN_JERARQUIA_VIGENTE(e.id_estructura) AS mes_vigente
          FROM PORTAL.RADAR_TC_ESTRUCTURA e)
    SELECT b.id_estructura, b.clave_estructura, b.nombre_estructura, b.activo, b.usa_jerarquia, b.fuente_jerarquia,
           b.cve_mes, b.mes_vigente, c.estado AS estado_cierre, c.relaciones, c.fec_generacion,
           (SELECT COUNT(*) FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA h
             WHERE h.cve_mes = b.cve_mes AND h.id_estructura = b.id_estructura AND h.activo = 1 AND h.tipo_nodo = 'P') AS personas,
           (SELECT COUNT(*) FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA h
             WHERE h.cve_mes = b.cve_mes AND h.id_estructura = b.id_estructura AND h.activo = 1 AND h.tipo_nodo = 'U') AS unidades,
           u.id_carga AS ultima_carga, u.estado AS estado_carga, u.origen AS origen_carga,
           ISNULL(u.fec_fin, u.fec_inicio) AS fec_carga, u.usr_act AS usr_carga, u.mensaje AS mensaje_carga,
           CASE WHEN b.activo = 0 THEN 'INACTIVA'
                WHEN b.cve_mes IS NULL THEN 'SIN_JERARQUIA'
                WHEN ISNULL(c.estado, 'SUCIA') <> 'LISTA' THEN 'SUCIA'
                WHEN b.usa_jerarquia = 0 THEN 'APAGADA'
                WHEN b.mes_vigente IS NULL THEN 'DESACTUALIZADA'
                ELSE 'VIGENTE' END AS situacion
      FROM b
      LEFT JOIN PORTAL.RADAR_TB_CIERRE_CONTROL c ON c.cve_mes = b.cve_mes AND c.id_estructura = b.id_estructura
      OUTER APPLY (SELECT TOP (1) x.id_carga, x.estado, x.origen, x.fec_inicio, x.fec_fin, x.usr_act, x.mensaje
                     FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA x
                    WHERE x.id_estructura = b.id_estructura
                    ORDER BY x.id_carga DESC) u
     ORDER BY b.activo DESC, b.posicion, b.id_estructura;
END;
GO

--=============================================================================
-- Árbol publicado de un mes (@cveMes NULL = el último publicado hasta el mes actual)
--   1) mes, estado del cierre y fuente  2) nodos activos
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_JERARQUIA_ADM_ARBOL]
    @idEstructura BIGINT,
    @cveMes       INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @hoy DATETIME2 = SYSDATETIME(),
            @mes INT = PORTAL.RADAR_FN_JERARQUIA_MES(@idEstructura, ISNULL(@cveMes, YEAR(GETDATE()) * 100 + MONTH(GETDATE())));

    SELECT @mes AS cve_mes, c.estado AS estado_cierre, NULLIF(LTRIM(RTRIM(e.fuente_jerarquia)), '') AS fuente_jerarquia,
           e.nombre_estructura
      FROM PORTAL.RADAR_TC_ESTRUCTURA e
      LEFT JOIN PORTAL.RADAR_TB_CIERRE_CONTROL c ON c.cve_mes = @mes AND c.id_estructura = e.id_estructura
     WHERE e.id_estructura = @idEstructura;

    SELECT h.id_nodo, h.id_nodo_padre, h.clave_nodo, h.clave_nodo_padre, h.nom_nodo, h.tipo_nodo, h.es_titular,
           h.num_empleado, h.nivel, COALESCE(ep.nombre_puesto, pu.nombre_puesto) AS nombre_puesto, e.clave_puesto,
           CAST(CASE WHEN e.registro IS NOT NULL AND ep.id_estructura_puesto IS NULL THEN 0 ELSE 1 END AS BIT) AS puesto_activo,
           (SELECT COUNT(*) FROM PORTAL.RADAR_TC_JERARQUIA_CIERRE c
              JOIN PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA d ON d.id_nodo = c.id_descendiente AND d.tipo_nodo = 'P'
             WHERE c.cve_mes = h.cve_mes AND c.id_estructura = h.id_estructura AND c.id_antecesor = h.id_nodo
               AND c.distancia > 0) AS personas_debajo
      FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA h
      LEFT JOIN PORTAL.RADAR_TC_EMPLEADO_PLANTILLA e ON e.id_estructura = h.id_estructura AND e.registro = h.num_empleado
           AND e.activo = 1 AND @hoy BETWEEN e.fec_ini AND e.fec_fin
      LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA_PUESTO ep ON ep.id_estructura = e.id_estructura
           AND ep.clave_puesto = e.clave_puesto AND ep.activo = 1
      LEFT JOIN PORTAL.RADAR_TC_PUESTO pu ON pu.clave_puesto = e.clave_puesto
     WHERE h.cve_mes = @mes AND h.id_estructura = @idEstructura AND h.activo = 1
     ORDER BY CASE h.tipo_nodo WHEN 'R' THEN 0 WHEN 'U' THEN 2 ELSE 1 END, h.es_titular DESC, h.nom_nodo;
END;
GO

--=============================================================================
-- Mover un nodo (persona o unidad) a otro padre en el mes actual.
--   Crea una carga MANUAL con el árbol publicado y el cambio, y la valida. No publica: la pantalla
--   muestra las diferencias y publica con RADAR_SP_CARGA_ESTRUCTURA_PUBLICAR.
--   Resultados: 1) la carga (estado VALIDADA, INVALIDA o SIN_CAMBIOS)
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_JERARQUIA_ADM_MOVER]
    @idEstructura     BIGINT,
    @claveNodo        VARCHAR(20),
    @claveNuevoPadre  VARCHAR(20),
    @usuario          VARCHAR(50),
    @idCarga          BIGINT = NULL OUTPUT,
    @devolver         BIT    = 1
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @mes INT = PORTAL.RADAR_FN_JERARQUIA_MES(@idEstructura, YEAR(GETDATE()) * 100 + MONTH(GETDATE())),
            @nodo BIGINT, @tipo CHAR(1), @padreActual VARCHAR(20), @nuevo BIGINT, @tipoNuevo CHAR(1);
    SET @idCarga = NULL;
    SET @claveNodo = LTRIM(RTRIM(@claveNodo));
    SET @claveNuevoPadre = LTRIM(RTRIM(@claveNuevoPadre));

    IF @mes IS NULL THROW 50210, N'La estructura no tiene jerarquía publicada. Genérala primero.', 1;
    SELECT @nodo = id_nodo, @tipo = tipo_nodo, @padreActual = clave_nodo_padre
      FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA
     WHERE cve_mes = @mes AND id_estructura = @idEstructura AND clave_nodo = @claveNodo AND activo = 1;
    IF @nodo IS NULL THROW 50211, N'El nodo a mover no está en la jerarquía publicada.', 1;
    IF @tipo = 'R' THROW 50211, N'La raíz no se puede mover.', 1;
    SELECT @nuevo = id_nodo, @tipoNuevo = tipo_nodo
      FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA
     WHERE cve_mes = @mes AND id_estructura = @idEstructura AND clave_nodo = @claveNuevoPadre AND activo = 1;
    IF @nuevo IS NULL THROW 50212, N'El nuevo lugar no está en la jerarquía publicada.', 1;
    IF @tipoNuevo = 'P' THROW 50212, N'El nuevo lugar debe ser una unidad o la raíz, no una persona.', 1;
    IF @claveNuevoPadre = @padreActual THROW 50213, N'Ya cuelga de ahí: no hay nada que mover.', 1;
    IF EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_JERARQUIA_CIERRE
                WHERE cve_mes = @mes AND id_estructura = @idEstructura AND id_antecesor = @nodo AND id_descendiente = @nuevo)
        THROW 50213, N'Una unidad no puede quedar debajo de sí misma.', 1;

    EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_CREAR @idEstructura = @idEstructura, @usuario = @usuario, @manual = 1,
         @idCarga = @idCarga OUTPUT, @devolver = 0;
    INSERT INTO PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA
        (id_carga, clave_nodo, clave_nodo_padre, nom_nodo, tipo_nodo, nivel, num_empleado, es_titular)
    SELECT @idCarga, clave_nodo, CASE WHEN clave_nodo = @claveNodo THEN @claveNuevoPadre ELSE clave_nodo_padre END,
           nom_nodo, tipo_nodo, nivel, num_empleado, es_titular
      FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA
     WHERE cve_mes = @mes AND id_estructura = @idEstructura AND activo = 1;
    EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_VALIDAR @idCarga = @idCarga, @usuario = @usuario, @devolver = 0;

    IF @devolver = 1 SELECT * FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA WHERE id_carga = @idCarga;
END;
GO

--=============================================================================
-- Prende o apaga el uso de la jerarquía en el portal (Mi equipo, "solo su línea")
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_JERARQUIA_ADM_USA]
    @idEstructura BIGINT,
    @usa          BIT,
    @usuario      VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    IF @usa IS NULL THROW 50214, N'Indica si se usa (1) o no (0).', 1;
    UPDATE PORTAL.RADAR_TC_ESTRUCTURA SET usa_jerarquia = @usa, fec_act = SYSDATETIME(), usr_act = @usuario
     WHERE id_estructura = @idEstructura;
    IF @@ROWCOUNT = 0 THROW 50214, N'La estructura no existe.', 1;
END;
GO

--=============================================================================
-- Historial de cargas (@idEstructura NULL = todas)
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_JERARQUIA_ADM_CARGAS]
    @idEstructura BIGINT = NULL,
    @top          INT    = 100
AS
BEGIN
    SET NOCOUNT ON;
    SELECT TOP (ISNULL(@top, 100)) c.id_carga, c.cve_mes, c.id_estructura, e.nombre_estructura, c.origen, c.estado,
           c.total_recibidos, c.total_altas, c.total_cambios, c.total_transferencias, c.total_bajas, c.total_errores,
           c.mensaje, c.fec_inicio, c.fec_fin, ISNULL(c.usr_act, c.usr_crea) AS usuario
      FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA c
      LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA e ON e.id_estructura = c.id_estructura
     WHERE @idEstructura IS NULL OR c.id_estructura = @idEstructura
     ORDER BY c.id_carga DESC;
END;
GO

--=============================================================================
-- Ejecuciones (poblaciones congeladas), las más recientes primero
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_EJECUCION_ADM_LISTA]
    @estado VARCHAR(10) = NULL,
    @top    INT         = 200
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @x TABLE (id_ejecucion BIGINT PRIMARY KEY, tipo_ejecucion VARCHAR(10), id_version BIGINT, nombre NVARCHAR(150),
                      cve_mes INT, id_estructura BIGINT, nombre_estructura NVARCHAR(150), clave_nodo_raiz VARCHAR(20),
                      registro_raiz INT, nom_raiz NVARCHAR(200), profundidad_max INT, solo_operativos BIT, clave_puesto INT,
                      estado VARCHAR(10), total_usuarios INT, motivo_cancela NVARCHAR(300), fec_congelado DATETIME2,
                      fec_cancela DATETIME2, usr_crea VARCHAR(50), nombre_encuesta NVARCHAR(200));
    INSERT INTO @x
    SELECT TOP (ISNULL(@top, 200)) x.id_ejecucion, x.tipo_ejecucion, x.id_version, x.nombre, x.cve_mes, x.id_estructura,
           e.nombre_estructura, x.clave_nodo_raiz, x.registro_raiz, r.nom_nodo, x.profundidad_max, x.solo_operativos,
           x.clave_puesto, x.estado, x.total_usuarios, x.motivo_cancela, x.fec_congelado, x.fec_cancela, x.usr_crea, NULL
      FROM PORTAL.RADAR_TB_EJECUCION_NOTICIA x
      LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA e ON e.id_estructura = x.id_estructura
      LEFT JOIN PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA r ON r.id_nodo = x.id_nodo_raiz
     WHERE @estado IS NULL OR x.estado = @estado
     ORDER BY x.id_ejecucion DESC;

    IF OBJECT_ID(N'portal.capturadinamica_tp_encuestaversion', N'U') IS NOT NULL
        UPDATE x SET nombre_encuesta = CONCAT(en.Nombre, N' · v', v.NumeroVersion)
          FROM @x x
          JOIN portal.capturadinamica_tp_encuestaversion v ON v.IdVersion = x.id_version
          JOIN portal.capturadinamica_tp_encuesta en ON en.IdEncuesta = v.IdEncuesta
         WHERE x.tipo_ejecucion = 'ENCUESTA';

    SELECT * FROM @x ORDER BY id_ejecucion DESC;
END;
GO

--=============================================================================
-- Versiones de encuesta para congelar su población (vacío si no está Captura Dinámica)
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_EJECUCION_ADM_ENCUESTAS]
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @v TABLE (id_version BIGINT, id_encuesta INT, nombre NVARCHAR(150), numero_version INT, estatus NVARCHAR(20),
                      poblacion_objetivo INT, respuestas INT);
    IF OBJECT_ID(N'portal.capturadinamica_tp_encuestaversion', N'U') IS NOT NULL
        INSERT INTO @v
        SELECT v.IdVersion, v.IdEncuesta, en.Nombre, v.NumeroVersion, ISNULL(s.Clave, CAST(v.IdEstatus AS VARCHAR(5))),
               v.PoblacionObjetivo,
               (SELECT COUNT(*) FROM portal.capturadinamica_tp_respuestaencuesta r WHERE r.IdVersion = v.IdVersion)
          FROM portal.capturadinamica_tp_encuestaversion v
          JOIN portal.capturadinamica_tp_encuesta en ON en.IdEncuesta = v.IdEncuesta
          LEFT JOIN portal.capturadinamica_tc_estatus s ON s.IdEstatus = v.IdEstatus
         WHERE en.Activo = 1;
    SELECT * FROM @v ORDER BY nombre, numero_version DESC;
END;
GO
GO

SET NOEXEC OFF;
GO
PRINT N'== RADAR listo.';
GO