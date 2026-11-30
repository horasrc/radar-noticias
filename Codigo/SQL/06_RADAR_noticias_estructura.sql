--=============================================================================
-- RADAR · Sección 10 · Noticias por estructura (10.2)
-- 06 - Cambios a tablas de contenido existentes
--
--   RADAR_TC_NOTICIA, RADAR_TC_PATRON_NOTICIA, RADAR_STG_NOTICIA: + id_estructura (NULL = todas)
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
IF COL_LENGTH(N'PORTAL.RADAR_TC_PATRON_NOTICIA', N'id_estructura') IS NULL
    ALTER TABLE [PORTAL].[RADAR_TC_PATRON_NOTICIA] ADD [id_estructura] BIGINT NULL;
GO
IF COL_LENGTH(N'PORTAL.RADAR_STG_NOTICIA', N'id_estructura') IS NULL
    ALTER TABLE [PORTAL].[RADAR_STG_NOTICIA] ADD [id_estructura] BIGINT NULL;
GO

--=============================================================================
-- RADAR_SP_GET_NOTICIAS_SECCION (v16 + @estructuraID)
--   @estructuraID NULL           -> igual que antes (todas las noticias del usuario).
--   @estructuraID con valor      -> noticias de esa estructura y las que no tienen estructura.
--=============================================================================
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
														         REPLACE(c.detalle_plantilla, '{noticia_nom}', isnull(c.nombre_plantilla,'')), 
														  '{fila}', row_number() over (order by a.id_noticia)), 
														  '{target_objeto}', isnull(d.target_objeto,'')), 
														  '{href-target}', isnull(d.vinculo_objeto,'')), 
														  '{clases}', isnull(d.clase_objeto,'')), 
														  '{onClic}', isnull(PORTAL.fn_obtieneOnclic(d.id_tipo_objeto,1,a.id_noticia,f.clase_tipo_objeto,d.nombre_objeto,d.desc_objeto,a.accion_persona),'')), 
														  '{elementoModal}', isnull(PORTAL.fn_obtieneModal(d.data_target_objeto, f.popup_tipo_objeto, d.vinculo_objeto, f.clase_tipo_objeto),'')), 
                								  '{ico}', isnull(a.icono,'')), 
        								  '{ico_mini1}', isnull(a.icono_mini1,'')),
       									  '{ico_mini2}', isnull(a.icono_mini2,'')), 
										  '{ico_mini3}', isnull(a.icono_mini3,'')), 
								  '{txt1}', isnull(a.val1,'')),
								  '{txt2}', isnull(a.val2,'')),
								  '{txt3}', isnull(a.val3,'')),
								  '{txt4}', isnull(a.val4,'')),
								  '{txt5}', isnull(a.val5,'')),
						 '{clr_ico}', isnull(a.color_icono,'')), 
				 '{clr_ico_mini1}', isnull(a.color_icono_mini1,'')), 
				 '{clr_ico_mini2}', isnull(a.color_icono_mini2,'')), 
				 '{clr_ico_mini3}', isnull(a.color_icono_mini3,'')), 
		  '{clr_txt1}', isnull(a.color_val1,'')), 
		  '{clr_txt2}', isnull(a.color_val2,'')), 
		  '{clr_txt3}', isnull(a.color_val3,'')), 
		  '{clr_txt4}', isnull(a.color_val4,'')), 
		  '{clr_txt5}', isnull(a.color_val5,'')),
  '{clr_brd}', isnull(a.color_border,'')), 
  '{clr_bkg}', isnull(a.color_background,'')) AS detalle_plantilla,
   g.id_noticia_padre as noticia_padre,
   b.color_border as brd_seccion,
   b.color_background as bkg_seccion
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
END;
GO
