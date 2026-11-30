--=============================================================================
-- RADAR · Editor visual de secciones
-- 09 - Pruebas del editor (SOLO AMBIENTE DE PRUEBA)
--
-- Arma la página del mock "Mis oportunidades" con los datos EJEMPLO v16 (en puestos
-- de prueba 999001/999002 para no chocar con páginas reales) y
-- revisa las reglas RN-01..RN-12. Cada prueba imprime OK o FALLO.
-- Al final borra la página de prueba (borrado físico, solo de lo que creó).
--=============================================================================

SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;

DECLARE @u1 VARCHAR(50) = 'prueba_admin1', @u2 VARCHAR(50) = 'prueba_admin2';
DECLARE @idPagina BIGINT, @json NVARCHAR(MAX), @err NVARCHAR(2048), @n INT;
DECLARE @tVista INT, @tSeccion INT, @tGrupo INT, @tCont INT, @tEnc INT;
DECLARE @bOps BIGINT, @bTarjeta BIGINT, @bKpis BIGINT, @bTabla BIGINT;
DECLARE @pag TABLE (id_pagina BIGINT, id_origen BIGINT, id_estructura BIGINT, id_nivel BIGINT, cve_puesto INT,
                    nombre_pagina NVARCHAR(150), desc_pagina NVARCHAR(500), ancho_max_px INT);

SELECT @tVista = id_tipo_bloque FROM PORTAL.RADAR_TC_TIPO_BLOQUE WHERE clave_bloque = 'VISTA';
SELECT @tSeccion = id_tipo_bloque FROM PORTAL.RADAR_TC_TIPO_BLOQUE WHERE clave_bloque = 'SECCION';
SELECT @tGrupo = id_tipo_bloque FROM PORTAL.RADAR_TC_TIPO_BLOQUE WHERE clave_bloque = 'GRUPO';
SELECT @tCont = id_tipo_bloque FROM PORTAL.RADAR_TC_TIPO_BLOQUE WHERE clave_bloque = 'CONT_FILA';
SELECT @tEnc = id_tipo_bloque FROM PORTAL.RADAR_TC_TIPO_BLOQUE WHERE clave_bloque = 'CONT_ENCABEZADO';

DECLARE @vSuc BIGINT, @vOps BIGINT, @vTarjeta BIGINT;
DECLARE @sInd BIGINT, @sHerr BIGINT, @sAcc BIGINT, @sKpis BIGINT, @sTabs BIGINT, @sTabla BIGINT, @sPeriodo BIGINT,
        @sTTabs BIGINT, @sTIA BIGINT, @sTOf BIGINT, @sTAd BIGINT;
SELECT @vSuc = id_vista FROM PORTAL.RADAR_TC_VISTA WHERE nombre_vista = 'Sucursales';
SELECT @vOps = id_vista FROM PORTAL.RADAR_TC_VISTA WHERE nombre_vista = 'Vista Mis Oportunidades';
SELECT @vTarjeta = id_vista FROM PORTAL.RADAR_TC_VISTA WHERE nombre_vista = 'Vista Tarjeta';
SELECT @sInd = id_seccion FROM PORTAL.RADAR_TC_SECCION WHERE nombre_seccion = 'Indicadores';
SELECT @sHerr = id_seccion FROM PORTAL.RADAR_TC_SECCION WHERE nombre_seccion = 'Centro de Herramientas';
SELECT @sAcc = id_seccion FROM PORTAL.RADAR_TC_SECCION WHERE nombre_seccion = N'Accesos Rápidos';
SELECT @sKpis = id_seccion FROM PORTAL.RADAR_TC_SECCION WHERE nombre_seccion = 'Ops - KPIs Botonera';
SELECT @sTabs = id_seccion FROM PORTAL.RADAR_TC_SECCION WHERE nombre_seccion = 'Ops - Tabs Kpis';
SELECT @sTabla = id_seccion FROM PORTAL.RADAR_TC_SECCION WHERE nombre_seccion = 'Ops - Tabla Dinamica';
SELECT @sPeriodo = id_seccion FROM PORTAL.RADAR_TC_SECCION WHERE nombre_seccion = 'Ops - Periodo y Botonera';
SELECT @sTTabs = id_seccion FROM PORTAL.RADAR_TC_SECCION WHERE nombre_seccion = 'Ops - Tabs Tarjeta';
SELECT @sTIA = id_seccion FROM PORTAL.RADAR_TC_SECCION WHERE nombre_seccion = 'Ops - IA Tarjeta';
SELECT @sTOf = id_seccion FROM PORTAL.RADAR_TC_SECCION WHERE nombre_seccion = 'Ops - Ofertas Tarjeta';
SELECT @sTAd = id_seccion FROM PORTAL.RADAR_TC_SECCION WHERE nombre_seccion = 'Ops - Adicional Tarjeta';

PRINT '--- 1. Nueva página';
INSERT INTO @pag EXEC PORTAL.RADAR_SP_DISENO_SET_PAGINA
     @idOrigen = 1, @cvePuesto = 999001, @nombre = N'PRUEBA Portal Sucursal', @usuario = @u1;
SELECT @idPagina = id_pagina FROM @pag;
PRINT CONCAT(CASE WHEN @idPagina IS NOT NULL THEN 'OK   ' ELSE 'FALLO' END, ' página creada id=', @idPagina);

BEGIN TRY
    INSERT INTO @pag EXEC PORTAL.RADAR_SP_DISENO_SET_PAGINA @idOrigen = 1, @cvePuesto = 999001, @nombre = N'otra', @usuario = @u1;
    PRINT 'FALLO variante duplicada aceptada';
END TRY BEGIN CATCH PRINT CONCAT('OK    variante duplicada rechazada: ', ERROR_MESSAGE()); END CATCH;

PRINT '--- 2. Candado (RN-11)';
EXEC PORTAL.RADAR_SP_DISENO_BLOQUEO @idPagina = @idPagina, @usuario = @u1, @accion = 'TOMAR';
BEGIN TRY
    EXEC PORTAL.RADAR_SP_DISENO_SET_LIENZO @idPagina = @idPagina, @idPadre = NULL, @usuario = @u2, @json = N'{"bloques":[],"conexiones":[]}';
    PRINT 'FALLO otro usuario pudo guardar';
END TRY BEGIN CATCH PRINT CONCAT(CASE WHEN ERROR_NUMBER() = 50011 THEN 'OK    ' ELSE 'FALLO ' END, ERROR_MESSAGE()); END CATCH;

PRINT '--- 3. Lienzo raíz del mock';
SET @json = CONCAT(N'{"bloques":[',
  N'{"id":-1,"idTipoBloque":', @tEnc,    N',"titulo":"Encabezado","zona":"arriba","columnaInicio":1,"filaInicio":1,"ancho":12,"altoPx":64,"orden":1},',
  N'{"id":-2,"idTipoBloque":', @tSeccion,N',"idSeccion":', @sInd,  N',"zona":"arriba","columnaInicio":1,"filaInicio":2,"ancho":12,"orden":2},',
  N'{"id":-3,"idTipoBloque":', @tSeccion,N',"idSeccion":', @sHerr, N',"zona":"centro","columnaInicio":1,"filaInicio":1,"ancho":12,"orden":3},',
  N'{"id":-4,"idTipoBloque":', @tSeccion,N',"idSeccion":', @sAcc,  N',"zona":"centro","columnaInicio":1,"filaInicio":2,"ancho":12,"orden":4},',
  N'{"id":-5,"idTipoBloque":', @tVista,  N',"idVista":',   @vOps,  N',"zona":"centro","columnaInicio":1,"filaInicio":3,"ancho":12,"orden":5,"esLienzo":true}',
  N'],"conexiones":[{"origen":-3,"destino":-4},{"origen":-3,"destino":-4},{"origen":-3,"destino":-3}]}');
EXEC PORTAL.RADAR_SP_DISENO_SET_LIENZO @idPagina = @idPagina, @idPadre = NULL, @usuario = @u1, @json = @json;

SELECT @bOps = id_bloque FROM PORTAL.RADAR_TC_DISENO_BLOQUE WHERE id_pagina = @idPagina AND id_vista = @vOps AND activo = 1;
SELECT @n = COUNT(*) FROM PORTAL.RADAR_TC_DISENO_CONEXION WHERE id_pagina = @idPagina AND activo = 1;
PRINT CONCAT(CASE WHEN @n = 1 THEN 'OK   ' ELSE 'FALLO' END, ' conexiones repetidas/lazo ignoradas (RN-07): activas=', @n);

PRINT '--- 4. Lienzo hijo: Vista Mis Oportunidades';
SET @json = CONCAT(N'{"bloques":[',
  N'{"id":-1,"idTipoBloque":', @tSeccion,N',"idSeccion":', @sKpis,    N',"titulo":"KPIs semana","zona":"centro","columnaInicio":1,"filaInicio":1,"ancho":7,"orden":1},',
  N'{"id":-2,"idTipoBloque":', @tSeccion,N',"idSeccion":', @sPeriodo, N',"zona":"centro","columnaInicio":8,"filaInicio":1,"ancho":5,"orden":2},',
  N'{"id":-3,"idTipoBloque":', @tSeccion,N',"idSeccion":', @sTabs,    N',"zona":"centro","columnaInicio":1,"filaInicio":2,"ancho":7,"orden":3},',
  N'{"id":-4,"idTipoBloque":', @tSeccion,N',"idSeccion":', @sTabla,   N',"zona":"centro","columnaInicio":1,"filaInicio":3,"ancho":7,"orden":4},',
  N'{"id":-5,"idTipoBloque":', @tVista,  N',"idVista":',   @vTarjeta, N',"zona":"centro","columnaInicio":8,"filaInicio":2,"ancho":5,"orden":5,"esLienzo":true}',
  N'],"conexiones":[{"origen":-1,"destino":-3,"etiqueta":"botón KPI -> tabs"}]}');
EXEC PORTAL.RADAR_SP_DISENO_SET_LIENZO @idPagina = @idPagina, @idPadre = @bOps, @usuario = @u1, @json = @json;

SELECT @bTarjeta = id_bloque FROM PORTAL.RADAR_TC_DISENO_BLOQUE WHERE id_pagina = @idPagina AND id_vista = @vTarjeta AND activo = 1;
SELECT @bKpis = id_bloque FROM PORTAL.RADAR_TC_DISENO_BLOQUE WHERE id_pagina = @idPagina AND id_seccion = @sKpis AND activo = 1;

PRINT '--- 5. Lienzo nieto: Vista Tarjeta con sus 4 secciones';
SET @json = CONCAT(N'{"bloques":[',
  N'{"id":-1,"idTipoBloque":', @tSeccion,N',"idSeccion":', @sTTabs, N',"zona":"centro","columnaInicio":1,"filaInicio":1,"ancho":12,"orden":1},',
  N'{"id":-2,"idTipoBloque":', @tSeccion,N',"idSeccion":', @sTIA,   N',"zona":"centro","columnaInicio":1,"filaInicio":2,"ancho":12,"orden":2},',
  N'{"id":-3,"idTipoBloque":', @tSeccion,N',"idSeccion":', @sTOf,   N',"zona":"centro","columnaInicio":1,"filaInicio":3,"ancho":12,"orden":3},',
  N'{"id":-4,"idTipoBloque":', @tSeccion,N',"idSeccion":', @sTAd,   N',"zona":"centro","columnaInicio":1,"filaInicio":4,"ancho":12,"orden":4}',
  N'],"conexiones":[]}');
EXEC PORTAL.RADAR_SP_DISENO_SET_LIENZO @idPagina = @idPagina, @idPadre = @bTarjeta, @usuario = @u1, @json = @json;

SELECT @n = COUNT(*) FROM PORTAL.RADAR_TC_DISENO_BLOQUE WHERE id_pagina = @idPagina AND activo = 1;
PRINT CONCAT(CASE WHEN @n = 14 THEN 'OK   ' ELSE 'FALLO' END, ' bloques activos en la página: ', @n, ' (esperado 14)');

PRINT '--- 6. Validaciones';
-- RN-03
BEGIN TRY
    SET @json = CONCAT(N'{"bloques":[{"id":-1,"idTipoBloque":', @tCont, N',"zona":"centro","columnaInicio":8,"filaInicio":1,"ancho":7}]}');
    EXEC PORTAL.RADAR_SP_DISENO_SET_LIENZO @idPagina = @idPagina, @idPadre = @bTarjeta, @usuario = @u1, @json = @json;
    PRINT 'FALLO RN-03 aceptado';
END TRY BEGIN CATCH PRINT CONCAT('OK    RN-03: ', ERROR_MESSAGE()); END CATCH;

-- RN-02
BEGIN TRY
    SET @json = CONCAT(N'{"bloques":[{"id":-1,"idTipoBloque":', @tCont, N',"zona":"lateral","columnaInicio":1,"filaInicio":1,"ancho":7}]}');
    EXEC PORTAL.RADAR_SP_DISENO_SET_LIENZO @idPagina = @idPagina, @idPadre = @bTarjeta, @usuario = @u1, @json = @json;
    PRINT 'FALLO RN-02 aceptado';
END TRY BEGIN CATCH PRINT CONCAT('OK    RN-02: ', ERROR_MESSAGE()); END CATCH;

-- RN-05: sección de otra vista dentro de Vista Tarjeta
BEGIN TRY
    SET @json = CONCAT(N'{"bloques":[{"id":-1,"idTipoBloque":', @tSeccion, N',"idSeccion":', (SELECT id_seccion FROM PORTAL.RADAR_TC_SECCION WHERE nombre_seccion = N'Sección General'),
                       N',"zona":"centro","columnaInicio":1,"filaInicio":1,"ancho":12}]}');
    EXEC PORTAL.RADAR_SP_DISENO_SET_LIENZO @idPagina = @idPagina, @idPadre = @bTarjeta, @usuario = @u1, @json = @json;
    PRINT 'FALLO RN-05 aceptado';
END TRY BEGIN CATCH PRINT CONCAT('OK    RN-05: ', ERROR_MESSAGE()); END CATCH;

-- RN-05: grupo en la raíz
BEGIN TRY
    -- Basta un solo bloque: RN-05 se valida antes de quitar nada y el error deshace todo.
    SET @json = CONCAT(N'{"bloques":[{"id":-1,"idTipoBloque":', @tGrupo, N',"idGpoNoticia":1,"zona":"centro","columnaInicio":1,"filaInicio":9,"ancho":12}]}');
    EXEC PORTAL.RADAR_SP_DISENO_SET_LIENZO @idPagina = @idPagina, @idPadre = NULL, @usuario = @u1, @json = @json;
    PRINT 'FALLO RN-05 (grupo en raíz) aceptado';
END TRY BEGIN CATCH PRINT CONCAT('OK    RN-05: ', ERROR_MESSAGE()); END CATCH;

-- RN-06: Ops - KPIs Botonera ya está en otro lienzo.
-- Se manda el lienzo raíz COMPLETO (lo que no viene se quita) + el bloque repetido.
DECLARE @raiz NVARCHAR(MAX) = (
    SELECT id_bloque AS id, id_tipo_bloque AS idTipoBloque, id_vista AS idVista, id_seccion AS idSeccion,
           id_gpo_noticia AS idGpoNoticia, titulo, zona, columna_inicio AS columnaInicio, fila_inicio AS filaInicio,
           ancho, alto_px AS altoPx, orden, es_lienzo AS esLienzo
      FROM PORTAL.RADAR_TC_DISENO_BLOQUE
     WHERE id_pagina = @idPagina AND activo = 1 AND id_bloque_padre IS NULL
       FOR JSON PATH);
BEGIN TRY
    SET @json = CONCAT(N'{"bloques":', JSON_MODIFY(@raiz, 'append $', JSON_QUERY(CONCAT(
                N'{"id":-1,"idTipoBloque":', @tSeccion, N',"idSeccion":', @sKpis, N',"zona":"centro","columnaInicio":1,"filaInicio":9,"ancho":12}'))), N'}');
    EXEC PORTAL.RADAR_SP_DISENO_SET_LIENZO @idPagina = @idPagina, @idPadre = NULL, @usuario = @u1, @json = @json;
    PRINT 'FALLO RN-06 aceptado';
END TRY BEGIN CATCH PRINT CONCAT('OK    RN-06: ', ERROR_MESSAGE()); END CATCH;

-- RN-01: 21 contenedores
BEGIN TRY
    SET @json = N'{"bloques":[';
    SET @n = 1;
    WHILE @n <= 21
    BEGIN
        SET @json = CONCAT(@json, CASE WHEN @n > 1 THEN N',' ELSE N'' END,
                           N'{"id":', -@n, N',"idTipoBloque":', @tCont, N',"zona":"centro","columnaInicio":1,"filaInicio":', @n, N',"ancho":12}');
        SET @n = @n + 1;
    END;
    SET @json = CONCAT(@json, N']}');
    EXEC PORTAL.RADAR_SP_DISENO_SET_LIENZO @idPagina = @idPagina, @idPadre = @bTarjeta, @usuario = @u1, @json = @json;
    PRINT 'FALLO RN-01 aceptado';
END TRY BEGIN CATCH PRINT CONCAT('OK    RN-01: ', ERROR_MESSAGE()); END CATCH;

SELECT @n = COUNT(*) FROM PORTAL.RADAR_TC_DISENO_BLOQUE WHERE id_pagina = @idPagina AND activo = 1;
PRINT CONCAT(CASE WHEN @n = 14 THEN 'OK   ' ELSE 'FALLO' END, ' los errores no dejaron cambios: ', @n, ' bloques');

PRINT '--- 7. Publicar (RN-09/RN-10)';
BEGIN TRY
    EXEC PORTAL.RADAR_SP_DISENO_PUBLICAR @idPagina = @idPagina, @usuario = @u1, @comentario = N'  ';
    PRINT 'FALLO publicó sin comentario';
END TRY BEGIN CATCH PRINT CONCAT('OK    ', ERROR_MESSAGE()); END CATCH;

EXEC PORTAL.RADAR_SP_DISENO_PUBLICAR @idPagina = @idPagina, @usuario = @u1, @comentario = N'Primera versión del mock';

-- RN-10: vencer una sección y volver a publicar
DECLARE @iniOrig DATETIME2, @finOrig DATETIME2;
SELECT @iniOrig = fec_ini, @finOrig = fec_fin FROM PORTAL.RADAR_TC_SECCION WHERE id_seccion = @sTIA;
UPDATE PORTAL.RADAR_TC_SECCION SET fec_ini = DATEADD(DAY, -10, GETDATE()), fec_fin = DATEADD(DAY, -1, GETDATE()) WHERE id_seccion = @sTIA;
EXEC PORTAL.RADAR_SP_DISENO_PUBLICAR @idPagina = @idPagina, @usuario = @u1, @comentario = N'Debe fallar por RN-10';
UPDATE PORTAL.RADAR_TC_SECCION SET fec_ini = @iniOrig, fec_fin = @finOrig WHERE id_seccion = @sTIA;

PRINT '--- 8. Quitar la Vista Mis Oportunidades de la raíz (RN-08)';
SET @json = CONCAT(N'{"bloques":[',
  N'{"id":', (SELECT id_bloque FROM PORTAL.RADAR_TC_DISENO_BLOQUE WHERE id_pagina = @idPagina AND id_tipo_bloque = @tEnc AND activo = 1),
     N',"idTipoBloque":', @tEnc, N',"titulo":"Encabezado","zona":"arriba","columnaInicio":1,"filaInicio":1,"ancho":12,"altoPx":64,"orden":1}',
  N'],"conexiones":[]}');
EXEC PORTAL.RADAR_SP_DISENO_SET_LIENZO @idPagina = @idPagina, @idPadre = NULL, @usuario = @u1, @json = @json;
SELECT @n = COUNT(*) FROM PORTAL.RADAR_TC_DISENO_BLOQUE WHERE id_pagina = @idPagina AND activo = 1;
PRINT CONCAT(CASE WHEN @n = 1 THEN 'OK   ' ELSE 'FALLO' END, ' quedan ', @n, ' bloques (esperado 1)');

PRINT '--- 9. Restaurar versión 1 (RN-12)';
EXEC PORTAL.RADAR_SP_DISENO_RESTAURAR @idPagina = @idPagina, @numVersion = 1, @usuario = @u1;
SELECT @n = COUNT(*) FROM PORTAL.RADAR_TC_DISENO_BLOQUE WHERE id_pagina = @idPagina AND activo = 1;
PRINT CONCAT(CASE WHEN @n = 14 THEN 'OK   ' ELSE 'FALLO' END, ' restaurados ', @n, ' bloques (esperado 14)');
SELECT @n = COUNT(*)
  FROM PORTAL.RADAR_TC_DISENO_BLOQUE h
  JOIN PORTAL.RADAR_TC_DISENO_BLOQUE p ON p.id_bloque = h.id_bloque_padre
 WHERE h.id_pagina = @idPagina AND h.activo = 1 AND p.activo = 1;
PRINT CONCAT(CASE WHEN @n = 9 THEN 'OK   ' ELSE 'FALLO' END, ' padres re-enlazados: ', @n, ' (esperado 9)');
SELECT @n = COUNT(*) FROM PORTAL.RADAR_TC_DISENO_CONEXION WHERE id_pagina = @idPagina AND activo = 1;
PRINT CONCAT(CASE WHEN @n = 2 THEN 'OK   ' ELSE 'FALLO' END, ' conexiones restauradas: ', @n, ' (esperado 2)');
SELECT @n = es_publicada FROM PORTAL.RADAR_TC_DISENO_VERSION WHERE id_pagina = @idPagina AND num_version = 1;
PRINT CONCAT(CASE WHEN @n = 1 THEN 'OK   ' ELSE 'FALLO' END, ' la versión 1 sigue siendo la publicada');

PRINT '--- 10. Lectura';
SELECT @bOps = id_bloque FROM PORTAL.RADAR_TC_DISENO_BLOQUE WHERE id_pagina = @idPagina AND id_vista = @vOps AND activo = 1;
SELECT @bTarjeta = id_bloque FROM PORTAL.RADAR_TC_DISENO_BLOQUE WHERE id_pagina = @idPagina AND id_vista = @vTarjeta AND activo = 1;
EXEC PORTAL.RADAR_SP_DISENO_GET_LIENZO @idPagina = @idPagina, @idPadre = @bTarjeta;
EXEC PORTAL.RADAR_SP_DISENO_GET_VERSIONES @idPagina = @idPagina;
EXEC PORTAL.RADAR_SP_DISENO_GET_PAGINA_USUARIO @idOrigen = 1, @cvePuesto = 999001;

PRINT '--- 10b. Vista previa (paso 9)';
-- Color inválido en un bloque (llegaría a un atributo style)
BEGIN TRY
    SET @json = CONCAT(N'{"bloques":[{"id":-1,"idTipoBloque":', @tCont,
                       N',"zona":"centro","columnaInicio":1,"filaInicio":1,"ancho":12,"colorBorder":"red;background:url(x)"}]}');
    EXEC PORTAL.RADAR_SP_DISENO_SET_LIENZO @idPagina = @idPagina, @idPadre = @bTarjeta, @usuario = @u1, @json = @json;
    PRINT 'FALLO color inválido aceptado';
END TRY BEGIN CATCH PRINT CONCAT('OK    colores: ', ERROR_MESSAGE()); END CATCH;

-- El borrador restaurado es igual a la versión 1 (mismos bloques y conexiones)
DECLARE @borrador NVARCHAR(MAX) = PORTAL.RADAR_FN_DISENO_JSON(@idPagina);
DECLARE @v1 NVARCHAR(MAX) = (SELECT diseno_json FROM PORTAL.RADAR_TC_DISENO_VERSION WHERE id_pagina = @idPagina AND num_version = 1);
SELECT @n = COUNT(*) FROM OPENJSON(@borrador, '$.bloques');
DECLARE @n2 INT = (SELECT COUNT(*) FROM OPENJSON(@v1, '$.bloques'));
PRINT CONCAT(CASE WHEN @n = @n2 THEN 'OK   ' ELSE 'FALLO' END,
             ' borrador y versión 1 tienen los mismos bloques (', @n, ')');
SELECT @n = COUNT(*) FROM OPENJSON(@borrador, '$.conexiones');
PRINT CONCAT(CASE WHEN @n = 2 THEN 'OK   ' ELSE 'FALLO' END, ' el borrador trae ', @n, ' conexiones');

DECLARE @prev TABLE (id_pagina BIGINT, id_version BIGINT, num_version INT, diseno_json NVARCHAR(MAX));
INSERT INTO @prev EXEC PORTAL.RADAR_SP_DISENO_GET_DISENO @idPagina = @idPagina, @numVersion = NULL;
INSERT INTO @prev EXEC PORTAL.RADAR_SP_DISENO_GET_DISENO @idPagina = @idPagina, @numVersion = 1;
SELECT @n = COUNT(*) FROM @prev WHERE ISJSON(diseno_json) = 1;
PRINT CONCAT(CASE WHEN @n = 2 THEN 'OK   ' ELSE 'FALLO' END,
             ' GET_DISENO regresa borrador y versión');
BEGIN TRY
    INSERT INTO @prev EXEC PORTAL.RADAR_SP_DISENO_GET_DISENO @idPagina = @idPagina, @numVersion = 99;
    PRINT 'FALLO versión inexistente aceptada';
END TRY BEGIN CATCH PRINT CONCAT('OK    ', ERROR_MESSAGE()); END CATCH;

-- Búsqueda de empleado (usa un registro de prueba si la tabla no lo tiene)
DECLARE @regPrueba INT = 99999999, @insertado BIT = 0;
IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_USUARIO WHERE registro = @regPrueba)
BEGIN
    INSERT INTO PORTAL.RADAR_TC_USUARIO (registro, cve_puesto, cencos, fec_ini, fec_fin, activo, fec_act, usr_act)
    VALUES (@regPrueba, 200100, 99, GETDATE(), '2999-12-31', 1, GETDATE(), @u1);
    SET @insertado = 1;
END;
DECLARE @emp TABLE (registro INT, nombre NVARCHAR(200), id_estructura BIGINT, nombre_estructura NVARCHAR(100), id_nivel BIGINT,
                     cve_puesto INT, nombre_puesto NVARCHAR(150), cencos INT, sucursal NVARCHAR(150));
INSERT INTO @emp EXEC PORTAL.RADAR_SP_DISENO_BUSCA_EMPLEADO @texto = N'99';
SELECT @n = COUNT(*) FROM @emp;
PRINT CONCAT(CASE WHEN @n = 0 THEN 'OK   ' ELSE 'FALLO' END, ' búsqueda con menos de 3 caracteres no regresa nada');
INSERT INTO @emp EXEC PORTAL.RADAR_SP_DISENO_BUSCA_EMPLEADO @texto = N'9999';
SELECT @n = COUNT(*) FROM @emp WHERE registro = @regPrueba;
PRINT CONCAT(CASE WHEN @n = 1 THEN 'OK   ' ELSE 'FALLO' END, ' búsqueda por registro');
DELETE FROM @emp;
INSERT INTO @emp EXEC PORTAL.RADAR_SP_DISENO_BUSCA_EMPLEADO @texto = N'50%';
SELECT @n = COUNT(*) FROM @emp;
PRINT CONCAT(CASE WHEN @n = 0 THEN 'OK   ' ELSE 'FALLO' END, ' los comodines % del texto se buscan literal');
IF @insertado = 1 DELETE FROM PORTAL.RADAR_TC_USUARIO WHERE registro = @regPrueba AND usr_act = @u1;

PRINT '--- 11. Duplicar para Gerente (200103)';
DELETE FROM @pag;
INSERT INTO @pag EXEC PORTAL.RADAR_SP_DISENO_DUPLICAR_PAGINA @idPagina = @idPagina, @nombre = N'PRUEBA Portal Sucursal · copia', @cvePuesto = 999002, @usuario = @u1;
DECLARE @idCopia BIGINT = (SELECT id_pagina FROM @pag);
SELECT @n = COUNT(*) FROM PORTAL.RADAR_TC_DISENO_BLOQUE WHERE id_pagina = @idCopia AND activo = 1;
PRINT CONCAT(CASE WHEN @n = 14 THEN 'OK   ' ELSE 'FALLO' END, ' copia con ', @n, ' bloques');

EXEC PORTAL.RADAR_SP_DISENO_BLOQUEO @idPagina = @idPagina, @usuario = @u1, @accion = 'LIBERAR';
EXEC PORTAL.RADAR_SP_DISENO_LISTA_PAGINAS;

PRINT '--- Limpieza';
DELETE FROM PORTAL.RADAR_TC_DISENO_CONEXION WHERE id_pagina IN (@idPagina, @idCopia);
DELETE FROM PORTAL.RADAR_TC_DISENO_BLOQUE   WHERE id_pagina IN (@idPagina, @idCopia);
DELETE FROM PORTAL.RADAR_TC_DISENO_VERSION  WHERE id_pagina IN (@idPagina, @idCopia);
DELETE FROM PORTAL.RADAR_TC_PAGINA          WHERE id_pagina IN (@idPagina, @idCopia);
PRINT 'Fin de pruebas.';
