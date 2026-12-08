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
