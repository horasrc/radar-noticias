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
