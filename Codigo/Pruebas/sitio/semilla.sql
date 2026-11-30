-- SITIO DE PRUEBA (solo base RADAR_PRUEBA): página del mock publicada y datos para probar el portal
SET NOCOUNT ON; SET QUOTED_IDENTIFIER ON;
DELETE FROM PORTAL.RADAR_TC_DISENO_CONEXION; DELETE FROM PORTAL.RADAR_TC_DISENO_BLOQUE;
DELETE FROM PORTAL.RADAR_TC_DISENO_VERSION; DELETE FROM PORTAL.RADAR_TC_PAGINA;
IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_USUARIO WHERE registro = 99999999)
  INSERT INTO PORTAL.RADAR_TC_USUARIO (registro, cve_puesto, cencos, fec_ini, fec_fin, activo, fec_act, usr_act)
  VALUES (99999999, 200100, 99, GETDATE(), '2999-12-31', 1, GETDATE(), 'semilla');
IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_USUARIO WHERE registro = 55555558)
  INSERT INTO PORTAL.RADAR_TC_USUARIO (registro, cve_puesto, cencos, fec_ini, fec_fin, activo, fec_act, usr_act)
  VALUES (55555558, 501038, 3, GETDATE(), '2999-12-31', 1, GETDATE(), 'semilla');

DECLARE @u VARCHAR(50) = 'semilla', @id BIGINT, @json NVARCHAR(MAX), @bOps BIGINT, @bTar BIGINT;
DECLARE @p TABLE (id_pagina BIGINT, id_origen BIGINT, id_estructura BIGINT, id_nivel BIGINT, cve_puesto INT, nombre_pagina NVARCHAR(150), desc_pagina NVARCHAR(500), ancho_max_px INT);
INSERT INTO @p EXEC PORTAL.RADAR_SP_DISENO_SET_PAGINA @idOrigen = 1, @cvePuesto = 0, @nombre = N'Portal Sucursal', @descripcion = N'Distribución del mock Mis oportunidades', @usuario = @u;
SELECT @id = id_pagina FROM @p;

DECLARE @t TABLE (k VARCHAR(30), id INT); INSERT INTO @t SELECT clave_bloque, id_tipo_bloque FROM PORTAL.RADAR_TC_TIPO_BLOQUE;
DECLARE @tV INT = (SELECT id FROM @t WHERE k='VISTA'), @tS INT = (SELECT id FROM @t WHERE k='SECCION'), @tE INT = (SELECT id FROM @t WHERE k='CONT_ENCABEZADO');
DECLARE @r TABLE (ok BIT, mensaje NVARCHAR(200), fec DATETIME2, q INT);

SET @json = CONCAT(N'{"bloques":[',
 N'{"id":-1,"idTipoBloque":',@tE,N',"titulo":"Encabezado","zona":"arriba","columnaInicio":1,"filaInicio":1,"ancho":12,"altoPx":64},',
 N'{"id":-2,"idTipoBloque":',@tS,N',"idSeccion":2,"titulo":"Franja de KPIs","zona":"arriba","columnaInicio":1,"filaInicio":2,"ancho":12,"colorBackground":"#000000"},',
 N'{"id":-3,"idTipoBloque":',@tS,N',"idSeccion":3,"zona":"centro","columnaInicio":1,"filaInicio":1,"ancho":12},',
 N'{"id":-4,"idTipoBloque":',@tS,N',"idSeccion":4,"zona":"centro","columnaInicio":1,"filaInicio":2,"ancho":12},',
 N'{"id":-5,"idTipoBloque":',@tV,N',"idVista":4,"titulo":"Mis oportunidades","zona":"centro","columnaInicio":1,"filaInicio":3,"ancho":12,"esLienzo":true}',
 N'],"conexiones":[]}');
EXEC PORTAL.RADAR_SP_DISENO_SET_LIENZO @idPagina = @id, @idPadre = NULL, @usuario = @u, @json = @json;
SELECT @bOps = id_bloque FROM PORTAL.RADAR_TC_DISENO_BLOQUE WHERE id_pagina = @id AND id_vista = 4 AND activo = 1;

SET @json = CONCAT(N'{"bloques":[',
 N'{"id":-1,"idTipoBloque":',@tS,N',"idSeccion":5,"titulo":"KPIs semana","zona":"centro","columnaInicio":1,"filaInicio":1,"ancho":7,"colorBackground":"#fbe9b4"},',
 N'{"id":-2,"idTipoBloque":',@tS,N',"idSeccion":8,"zona":"centro","columnaInicio":8,"filaInicio":1,"ancho":5,"colorBackground":"#fbe9b4"},',
 N'{"id":-3,"idTipoBloque":',@tS,N',"idSeccion":6,"zona":"centro","columnaInicio":1,"filaInicio":2,"ancho":7},',
 N'{"id":-4,"idTipoBloque":',@tS,N',"idSeccion":7,"zona":"centro","columnaInicio":1,"filaInicio":3,"ancho":7},',
 N'{"id":-5,"idTipoBloque":',@tV,N',"idVista":5,"zona":"centro","columnaInicio":8,"filaInicio":2,"ancho":5,"esLienzo":true,"colorBorder":"#c6c6c6"}',
 N'],"conexiones":[{"origen":-1,"destino":-3,"etiqueta":"botón KPI -> tabs"}]}');
EXEC PORTAL.RADAR_SP_DISENO_SET_LIENZO @idPagina = @id, @idPadre = @bOps, @usuario = @u, @json = @json;
SELECT @bTar = id_bloque FROM PORTAL.RADAR_TC_DISENO_BLOQUE WHERE id_pagina = @id AND id_vista = 5 AND activo = 1;

SET @json = CONCAT(N'{"bloques":[',
 N'{"id":-1,"idTipoBloque":',@tS,N',"idSeccion":9,"zona":"centro","columnaInicio":1,"filaInicio":1,"ancho":12},',
 N'{"id":-2,"idTipoBloque":',@tS,N',"idSeccion":10,"zona":"centro","columnaInicio":1,"filaInicio":2,"ancho":12},',
 N'{"id":-3,"idTipoBloque":',@tS,N',"idSeccion":11,"zona":"centro","columnaInicio":1,"filaInicio":3,"ancho":12},',
 N'{"id":-4,"idTipoBloque":',@tS,N',"idSeccion":12,"zona":"centro","columnaInicio":1,"filaInicio":4,"ancho":12}',
 N'],"conexiones":[]}');
EXEC PORTAL.RADAR_SP_DISENO_SET_LIENZO @idPagina = @id, @idPadre = @bTar, @usuario = @u, @json = @json;

EXEC PORTAL.RADAR_SP_DISENO_PUBLICAR @idPagina = @id, @usuario = @u, @comentario = N'Distribución inicial del mock';
EXEC PORTAL.RADAR_SP_DISENO_BLOQUEO @idPagina = @id, @usuario = @u, @accion = 'LIBERAR';
PRINT CONCAT('PAGINA=', @id);

-- Gerente Plaza (99999999): las noticias de EJEMPLO v16 están con puesto 200100 y cencos 99.
-- Se le pone ese puesto en Sucursales para que el portal le muestre noticias reales (solo prueba).
DECLARE @eSuc BIGINT = (SELECT id_estructura FROM PORTAL.RADAR_TC_ESTRUCTURA WHERE clave_estructura = 'SUCURSALES');
DECLARE @nSuc BIGINT = (SELECT id_nivel FROM PORTAL.RADAR_TC_NIVEL WHERE clave_nivel = 'SUCURSAL');
IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_ESTRUCTURA_PUESTO WHERE id_estructura = @eSuc AND clave_puesto = 200100 AND activo = 1)
    INSERT INTO PORTAL.RADAR_TC_ESTRUCTURA_PUESTO (id_estructura, clave_puesto, nombre_puesto, id_nivel, posicion, usr_act, usr_crea)
    VALUES (@eSuc, 200100, N'Gerente de Plaza (prueba)', @nSuc, 45, 'semilla', 'semilla');
UPDATE PORTAL.RADAR_TC_EMPLEADO_PLANTILLA
   SET id_estructura = @eSuc, clave_puesto = 200100, cencos = 99, fec_act = GETDATE(), usr_act = 'semilla'
 WHERE registro = 99999999 AND activo = 1;
PRINT 'Semilla del sitio lista.';
