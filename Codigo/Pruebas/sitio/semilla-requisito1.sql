-- ==========================================================================
-- Sitio de prueba · Requisito1 (solo RADAR_PRUEBA)
--   Activa el tipo de acción ENCUESTA DINAMICA (viene inactivo en EJEMPLO v16) y crea
--   la acción "Responder encuesta" para probar el selector de encuestas.
-- ==========================================================================
SET NOCOUNT ON;

UPDATE PORTAL.RADAR_TC_TIPO_OBJETO
   SET activo = 1, popup_tipo_objeto = ISNULL(popup_tipo_objeto, '#promptsModalHTML'), fec_act = GETDATE(), usr_act = 'semilla'
 WHERE nombre_tipo_objeto = 'ENCUESTA DINAMICA';

DECLARE @tipo BIGINT = (SELECT id_tipo_objeto FROM PORTAL.RADAR_TC_TIPO_OBJETO WHERE nombre_tipo_objeto = 'ENCUESTA DINAMICA');

IF @tipo IS NOT NULL AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_OBJETO WHERE id_tipo_objeto = @tipo AND nombre_objeto = N'Responder encuesta')
    EXEC PORTAL.RADAR_SP_ADM_GUARDAR_OBJETO @idTipoObjeto = @tipo, @nombre = N'Responder encuesta',
         @descripcion = N'divEncuestas', @comentario = 'Abre la encuesta elegida en la noticia',
         @icono = N'bi bi-ui-checks', @colorIcono = N'#1a56c4', @clase = N'card-link',
         @dataTarget = N'data-bs-toggle="modal" data-bs-target=', @vinculo = N'href="#"', @usuario = 'semilla';

SELECT o.id_objeto, o.nombre_objeto, t.nombre_tipo_objeto, t.activo
  FROM PORTAL.RADAR_TC_OBJETO o JOIN PORTAL.RADAR_TC_TIPO_OBJETO t ON t.id_tipo_objeto = o.id_tipo_objeto
 WHERE t.id_tipo_objeto = @tipo;
