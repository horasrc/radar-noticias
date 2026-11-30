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
