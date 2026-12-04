--=============================================================================
-- RADAR · Sección 10
-- 10 - Pruebas de plantilla, cargas, permisos y emulación (SOLO AMBIENTE DE PRUEBA)
--
-- ¡Borra la plantilla, la cartera, los permisos y la bitácora antes de empezar!
-- Al final deja cargada una plantilla de ejemplo (la de la foto) y dos permisos,
-- útiles para probar las pantallas P5 y P6. Cada prueba imprime OK o FALLO.
--=============================================================================

SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;

DELETE FROM PORTAL.RADAR_TC_BITACORA_EMULACION;
DELETE FROM PORTAL.RADAR_TC_PERMISO_EMULACION;
DELETE FROM PORTAL.RADAR_TC_CARTERA_PROMOTOR;
DELETE FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA;
DELETE FROM PORTAL.RADAR_TC_CARGA_ERROR;
DELETE FROM PORTAL.RADAR_STG_EMPLEADO_PLANTILLA;
DELETE FROM PORTAL.RADAR_STG_CARTERA_PROMOTOR;
DELETE FROM PORTAL.RADAR_TC_CARGA_PLANTILLA;

DECLARE @u VARCHAR(50) = 'prueba_plantilla', @n INT, @c BIGINT, @err NVARCHAR(2048), @ok BIT, @idPerm BIGINT, @idB BIGINT;
DECLARE @tc TABLE (id_carga BIGINT);
DECLARE @eSuc BIGINT = (SELECT id_estructura FROM PORTAL.RADAR_TC_ESTRUCTURA WHERE clave_estructura = 'SUCURSALES');
DECLARE @ePre BIGINT = (SELECT id_estructura FROM PORTAL.RADAR_TC_ESTRUCTURA WHERE clave_estructura = 'PREMIER');
DECLARE @nSuc BIGINT = (SELECT id_nivel FROM PORTAL.RADAR_TC_NIVEL WHERE clave_nivel = 'SUCURSAL');
-- resultados de SP con varios conjuntos: se leen con tablas variables del primer conjunto
DECLARE @val TABLE (permitido BIT, id_permiso BIGINT, id_estructura BIGINT, mensaje NVARCHAR(300));
DECLARE @bus TABLE (registro INT, nombre NVARCHAR(200), id_estructura BIGINT, nombre_estructura NVARCHAR(100), clave_puesto INT,
                    nombre_puesto NVARCHAR(150), id_nivel BIGINT, nombre_nivel NVARCHAR(100), clave_sucursal VARCHAR(20),
                    sucursal NVARCHAR(150), cencos INT, clave_promotor VARCHAR(20));

-- Layout de la plantilla (10.9): registro, nombre, clave_puesto, estructura, clave_divisional, divisional,
-- clave_subdireccion, subdireccion, clave_sucursal, sucursal, cencos, clave_promotor, es_staff
DECLARE @plantilla TABLE (f INT, registro NVARCHAR(50), nombre NVARCHAR(200), puesto NVARCHAR(50), estructura NVARCHAR(100),
                          cdiv NVARCHAR(50), dv NVARCHAR(150), csub NVARCHAR(50), sb NVARCHAR(150), csuc NVARCHAR(50), sc NVARCHAR(150),
                          cencos NVARCHAR(50), prom NVARCHAR(50), staff NVARCHAR(10));
INSERT INTO @plantilla VALUES
 ( 1, N'11111555', N'Rubén Torres',     N'200111', N'Sucursales',  NULL, NULL,        NULL, NULL,               NULL, NULL,          N'10', NULL,    NULL),
 ( 2, N'22222555', N'Antonio Pérez',    N'200158', N'Sucursales',  N'1', N'Metro Sur', NULL, NULL,               NULL, NULL,          N'11', NULL,    NULL),
 ( 3, N'33333555', N'Rigoberto Díaz',   N'200134', N'Sucursales',  N'1', N'Metro Sur', N'2', N'Centro Histórico', NULL, NULL,          N'12', NULL,    NULL),
 ( 4, N'55555555', N'Juan López',       N'200103', N'Sucursales',  N'1', N'Metro Sur', N'2', N'Centro Histórico', N'3', N'Nuevo León', N'99', N'W1151', NULL),
 ( 5, N'55555556', N'Pedro Ramírez',    N'500559', N'Sucursales',  N'1', N'Metro Sur', N'2', N'Centro Histórico', N'3', N'Nuevo León', N'99', N'V0448', NULL),
 ( 6, N'55555557', N'Pablo Gómez',      N'200068', N'Sucursales',  N'1', N'Metro Sur', N'2', N'Centro Histórico', N'3', N'Nuevo León', N'99', N'W1932', NULL),
 ( 7, N'55555558', N'Leticia Hernández',N'501038', N'Sucursales',  N'1', N'Metro Sur', N'2', N'Centro Histórico', N'3', N'Nuevo León', N'99', N'X9368', N'no'),
 ( 8, N'55555556', N'Pedro Ramírez',    N'200132', N'Seguros BDM', N'1', N'Metro Sur', N'2', N'Centro Histórico', NULL, NULL,          N'99', NULL,    NULL),
 ( 9, N'55555556', N'Pedro Ramírez',    N'500559', N'Seguros MIS', N'1', N'Metro Sur', N'2', N'Centro Histórico', N'3', N'Nuevo León', N'99', N'V0448', NULL),
 (10, N'55555556', N'Pedro Ramírez',    N'500559', N'Premier',     N'1', N'Metro Sur', N'2', N'Centro Histórico', N'3', N'Nuevo León', N'99', N'V0448', NULL),
 (11, N'44444444', N'Sofía Staff',      N'999999', N'Staff',       NULL, NULL,        NULL, NULL,               NULL, NULL,          N'50', NULL,    N'1'),
 (12, N'66666666', N'Mario Ruiz',       N'200103', N'Sucursales',  N'1', N'Metro Sur', N'9', N'Coyoacán',         N'7', N'Tlalpan',    N'70', N'Z0001', NULL),
 (13, N'77777777', N'Laura Méndez',     N'200134', N'Sucursales',  N'1', N'Metro Sur', N'9', N'Coyoacán',         NULL, NULL,          N'71', NULL,    NULL),
 (14, N'99999999', N'Gerente Plaza',    N'200103', N'Premier',     N'1', N'Metro Sur', N'2', N'Centro Histórico', N'3', N'Nuevo León', N'99', NULL,    NULL);

--------------------------------------------------------------------------------
PRINT '--- 1. Carga con errores (no se puede aplicar)';
INSERT INTO @tc EXEC PORTAL.RADAR_SP_CARGA_CREAR @tipoCarga = 'PLANTILLA', @origen = 'CSV', @nombreArchivo = N'con_errores.csv', @usuario = @u;
SELECT @c = id_carga FROM @tc; DELETE FROM @tc;
INSERT INTO PORTAL.RADAR_STG_EMPLEADO_PLANTILLA VALUES
 (@c, 1, N'55555555', N'Juan López', N'200103', N'Sucursales', N'1', NULL, NULL, NULL, NULL, NULL, N'99', NULL, NULL),
 (@c, 2, N'55555555', N'Juan López', N'200103', N'Sucursales', N'1', NULL, NULL, NULL, NULL, NULL, N'99', NULL, NULL),  -- repetido
 (@c, 3, N'ABC',      N'Sin número', N'200103', N'Sucursales', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL),  -- registro
 (@c, 4, N'12345678', N'Puesto mal', N'200901', N'Sucursales', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL),  -- 200901 es de MIS
 (@c, 5, N'12345679', NULL,          N'200103', N'Marte',      NULL, NULL, NULL, NULL, NULL, NULL, N'x', NULL, N'tal vez');
EXEC PORTAL.RADAR_SP_CARGA_VALIDAR @idCarga = @c, @usuario = @u;
SELECT @n = errores FROM PORTAL.RADAR_TC_CARGA_PLANTILLA WHERE id_carga = @c;
PRINT CONCAT(CASE WHEN @n = 8 THEN 'OK   ' ELSE 'FALLO' END, ' errores detectados: ', @n, ' (esperado 8)');
IF EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_CARGA_ERROR WHERE id_carga = @c AND num_fila = 4 AND mensaje LIKE N'%200901 no existe en la estructura Sucursales%')
    PRINT 'OK    puesto inexistente en la estructura: error en su fila (10.10)';
ELSE PRINT 'FALLO puesto inexistente en la estructura';
BEGIN TRY
    EXEC PORTAL.RADAR_SP_CARGA_APLICAR @idCarga = @c, @usuario = @u;
    PRINT 'FALLO se aplicó con errores';
END TRY BEGIN CATCH PRINT CONCAT('OK    ', ERROR_MESSAGE()); END CATCH;

PRINT '--- 2. RN-24: una carga en proceso a la vez';
INSERT INTO @tc EXEC PORTAL.RADAR_SP_CARGA_CREAR @tipoCarga = 'PLANTILLA', @origen = 'ETL', @usuario = 'etl';
SELECT @c = id_carga FROM @tc; DELETE FROM @tc;
SELECT @n = COUNT(*) FROM PORTAL.RADAR_TC_CARGA_PLANTILLA WHERE estado = 'Cancelada';
PRINT CONCAT(CASE WHEN @n = 1 THEN 'OK   ' ELSE 'FALLO' END, ' la carga validada anterior se cancela al empezar otra');
BEGIN TRY
    INSERT INTO @tc EXEC PORTAL.RADAR_SP_CARGA_CREAR @tipoCarga = 'PLANTILLA', @origen = 'CSV', @usuario = @u;
    PRINT 'FALLO se creó una segunda carga en proceso';
END TRY BEGIN CATCH PRINT CONCAT('OK    ', ERROR_MESSAGE()); END CATCH;

PRINT '--- 3. Carga válida (la del ETL) y aplicación';
INSERT INTO PORTAL.RADAR_STG_EMPLEADO_PLANTILLA
SELECT @c, f, registro, nombre, puesto, estructura, cdiv, dv, csub, sb, csuc, sc, cencos, prom, staff FROM @plantilla;
EXEC PORTAL.RADAR_SP_CARGA_VALIDAR @idCarga = @c, @usuario = 'etl';
SELECT @n = errores FROM PORTAL.RADAR_TC_CARGA_PLANTILLA WHERE id_carga = @c;
PRINT CONCAT(CASE WHEN @n = 0 THEN 'OK   ' ELSE 'FALLO' END, ' plantilla de la foto sin errores (', @n, ')');
EXEC PORTAL.RADAR_SP_CARGA_APLICAR @idCarga = @c, @usuario = 'etl';
SELECT @n = COUNT(*) FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA WHERE activo = 1;
PRINT CONCAT(CASE WHEN @n = 14 THEN 'OK   ' ELSE 'FALLO' END, ' plantilla vigente: ', @n, ' filas (14)');
SELECT @n = COUNT(*) FROM PORTAL.RADAR_STG_EMPLEADO_PLANTILLA WHERE id_carga = @c;
PRINT CONCAT(CASE WHEN @n = 0 THEN 'OK   ' ELSE 'FALLO' END, ' la tabla de paso se limpia al aplicar');

PRINT '--- 4. Perfil (10.3): Pedro en 4 estructuras';
DECLARE @perfil TABLE (registro INT, nombre NVARCHAR(200), id_estructura BIGINT, clave_estructura VARCHAR(30), nombre_estructura NVARCHAR(100),
                       posicion INT, es_staff BIT, clave_puesto INT, nombre_puesto NVARCHAR(150), id_nivel BIGINT, nombre_nivel NVARCHAR(100),
                       clave_divisional VARCHAR(20), divisional NVARCHAR(150), clave_subdireccion VARCHAR(20), subdireccion NVARCHAR(150),
                       clave_sucursal VARCHAR(20), sucursal NVARCHAR(150), cencos INT, clave_promotor VARCHAR(20));
-- (RADAR_SP_PLANTILLA_PERFIL regresa dos conjuntos; aquí se consulta igual que su primer conjunto)
INSERT INTO @perfil
SELECT p.registro, p.nombre, p.id_estructura, e.clave_estructura, e.nombre_estructura, e.posicion, p.es_staff, p.clave_puesto, ep.nombre_puesto,
       ep.id_nivel, NULL, p.clave_divisional, p.divisional, p.clave_subdireccion, p.subdireccion, p.clave_sucursal, p.sucursal, p.cencos, p.clave_promotor
  FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA p JOIN PORTAL.RADAR_TC_ESTRUCTURA e ON e.id_estructura = p.id_estructura
  LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA_PUESTO ep ON ep.id_estructura = p.id_estructura AND ep.clave_puesto = p.clave_puesto AND ep.activo = 1
 WHERE p.activo = 1 AND p.registro = 55555556;
SELECT @n = COUNT(*) FROM @perfil;
DECLARE @primera NVARCHAR(100) = (SELECT TOP (1) nombre_estructura FROM @perfil ORDER BY posicion);
PRINT CONCAT(CASE WHEN @n = 4 AND @primera = N'Sucursales' THEN 'OK   ' ELSE 'FALLO' END, ' ', @n, ' estructuras; entra a ', @primera, ' (menor posición)');
SELECT @n = es_staff FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA WHERE registro = 44444444 AND activo = 1;
PRINT CONCAT(CASE WHEN @n = 1 THEN 'OK   ' ELSE 'FALLO' END, ' Sofía queda marcada como staff');

PRINT '--- 5. Cartera del BDM';
INSERT INTO @tc EXEC PORTAL.RADAR_SP_CARGA_CREAR @tipoCarga = 'CARTERA', @origen = 'XLSX', @nombreArchivo = N'cartera.xlsx', @usuario = @u;
SELECT @c = id_carga FROM @tc; DELETE FROM @tc;
INSERT INTO PORTAL.RADAR_STG_CARTERA_PROMOTOR VALUES
 (@c, 1, N'55555556', N'Seguros BDM', N'W1151'), (@c, 2, N'55555556', N'Seguros BDM', N'V0448'),
 (@c, 3, N'55555556', N'Seguros BDM', N'w1932'), (@c, 4, N'55555556', N'SEGUROS_BDM', N'X9368'),
 (@c, 5, N'55555556', N'Seguros BDM', N'Q0000');   -- no existe
EXEC PORTAL.RADAR_SP_CARGA_VALIDAR @idCarga = @c, @usuario = @u;
SELECT @n = errores FROM PORTAL.RADAR_TC_CARGA_PLANTILLA WHERE id_carga = @c;
PRINT CONCAT(CASE WHEN @n = 1 THEN 'OK   ' ELSE 'FALLO' END, ' promotor inexistente detectado (', @n, ' error)');
EXEC PORTAL.RADAR_SP_CARGA_CANCELAR @idCarga = @c, @usuario = @u;
INSERT INTO @tc EXEC PORTAL.RADAR_SP_CARGA_CREAR @tipoCarga = 'CARTERA', @origen = 'CSV', @usuario = @u;
SELECT @c = id_carga FROM @tc; DELETE FROM @tc;
INSERT INTO PORTAL.RADAR_STG_CARTERA_PROMOTOR VALUES
 (@c, 1, N'55555556', N'Seguros BDM', N'W1151'), (@c, 2, N'55555556', N'Seguros BDM', N'V0448'),
 (@c, 3, N'55555556', N'Seguros BDM', N'w1932'), (@c, 4, N'55555556', N'SEGUROS_BDM', N'X9368');
EXEC PORTAL.RADAR_SP_CARGA_VALIDAR @idCarga = @c, @usuario = @u;
EXEC PORTAL.RADAR_SP_CARGA_APLICAR @idCarga = @c, @usuario = @u;
SELECT @n = COUNT(*) FROM PORTAL.RADAR_TC_CARTERA_PROMOTOR WHERE activo = 1 AND registro_responsable = 55555556;
PRINT CONCAT(CASE WHEN @n = 4 THEN 'OK   ' ELSE 'FALLO' END, ' cartera de Pedro: ', @n, ' promotores (clave en mayúsculas)');

PRINT '--- 6. Permisos (10.8)';
EXEC PORTAL.RADAR_SP_PERMISO_GUARDAR @quienTipo = 'staff', @objIdEstructura = @eSuc, @objIdNivel = @nSuc,
     @motivo = N'Soporte ve a cualquier ejecutivo de Sucursales', @usuario = @u;
EXEC PORTAL.RADAR_SP_PERMISO_GUARDAR @quienTipo = 'puesto', @quienValor = '200134', @soloSuLinea = 1,
     @motivo = N'Un Subdirector ve a su gente', @usuario = @u;
DECLARE @hoy DATETIME2 = CAST(CAST(GETDATE() AS DATE) AS DATETIME2), @en7 DATETIME2 = DATEADD(DAY, 7, CAST(CAST(GETDATE() AS DATE) AS DATETIME2));
EXEC PORTAL.RADAR_SP_PERMISO_GUARDAR @quienTipo = 'registro', @quienValor = '45314453', @objRegistro = 55555558,
     @fecIni = @hoy, @fecFin = @en7, @motivo = N'Un analista revisa a una persona por una semana', @usuario = @u;
BEGIN TRY
    EXEC PORTAL.RADAR_SP_PERMISO_GUARDAR @quienTipo = 'puesto', @quienValor = '123', @motivo = N'x', @usuario = @u;
    PRINT 'FALLO regla con puesto inexistente aceptada';
END TRY BEGIN CATCH PRINT CONCAT('OK    ', ERROR_MESSAGE()); END CATCH;
BEGIN TRY
    EXEC PORTAL.RADAR_SP_PERMISO_GUARDAR @quienTipo = 'staff', @motivo = N'  ', @usuario = @u;
    PRINT 'FALLO regla sin motivo aceptada';
END TRY BEGIN CATCH PRINT CONCAT('OK    ', ERROR_MESSAGE()); END CATCH;

-- Casos: quién, a quién, esperado
DECLARE @casos TABLE (real INT, emulado INT, esperado BIT, txt NVARCHAR(150));
INSERT INTO @casos VALUES
 (44444444, 55555558, 1, N'staff -> Ej Jr de Sucursales'),
 (44444444, 33333555, 0, N'staff -> Subdirector (nivel Subdirección, fuera de la regla)'),
 (33333555, 55555555, 1, N'Subdirector -> Gerente de su subdirección'),
 (33333555, 66666666, 0, N'Subdirector -> Gerente de otra subdirección (solo su línea)'),
 (77777777, 66666666, 1, N'Subdirectora Coyoacán -> Gerente de Coyoacán'),
 (77777777, 55555555, 0, N'Subdirectora Coyoacán -> Gerente de Centro Histórico'),
 (45314453, 55555558, 1, N'analista (fuera de plantilla) -> persona puntual'),
 (45314453, 55555555, 0, N'analista -> otra persona'),
 (55555555, 55555558, 0, N'sin regla'),
 (33333555, 33333555, 0, N'a sí mismo');
DECLARE @r INT, @e INT, @esp BIT, @txt NVARCHAR(150);
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT real, emulado, esperado, txt FROM @casos;
OPEN cur; FETCH NEXT FROM cur INTO @r, @e, @esp, @txt;
WHILE @@FETCH_STATUS = 0
BEGIN
    DELETE FROM @val;
    INSERT INTO @val EXEC PORTAL.RADAR_SP_EMULACION_VALIDAR @registroReal = @r, @esAdmin = 0, @registroEmulado = @e;
    SELECT @ok = permitido FROM @val;
    PRINT CONCAT(CASE WHEN @ok = @esp THEN 'OK   ' ELSE 'FALLO' END, ' ', @txt, ': ', CASE WHEN @ok = 1 THEN N'sí' ELSE N'no' END);
    FETCH NEXT FROM cur INTO @r, @e, @esp, @txt;
END;
CLOSE cur; DEALLOCATE cur;

DELETE FROM @val;
INSERT INTO @val EXEC PORTAL.RADAR_SP_EMULACION_VALIDAR @registroReal = 55555555, @esAdmin = 1, @registroEmulado = 66666666;
SELECT @ok = permitido FROM @val;
PRINT CONCAT(CASE WHEN @ok = 1 THEN 'OK   ' ELSE 'FALLO' END, ' D12: el administrador emula sin regla');

PRINT '--- 7. Selector "Ver como" (RN-21)';
INSERT INTO @bus EXEC PORTAL.RADAR_SP_EMULACION_BUSCAR @registroReal = 33333555, @esAdmin = 0, @texto = N'lopez';
SELECT @n = COUNT(*) FROM @bus WHERE registro = 55555555;
PRINT CONCAT(CASE WHEN @n = 1 THEN 'OK   ' ELSE 'FALLO' END, ' el Subdirector encuentra a Juan (sin acento: "lopez")');
DELETE FROM @bus;
INSERT INTO @bus EXEC PORTAL.RADAR_SP_EMULACION_BUSCAR @registroReal = 33333555, @esAdmin = 0, @texto = N'Mario';
SELECT @n = COUNT(*) FROM @bus;
PRINT CONCAT(CASE WHEN @n = 0 THEN 'OK   ' ELSE 'FALLO' END, ' "solo su línea": no encuentra a personas de otra subdirección (10.10)');
DELETE FROM @bus;
INSERT INTO @bus EXEC PORTAL.RADAR_SP_EMULACION_BUSCAR @registroReal = 44444444, @esAdmin = 0, @texto = N'V0448';
SELECT @n = COUNT(*) FROM @bus;
PRINT CONCAT(CASE WHEN @n = 1 THEN 'OK   ' ELSE 'FALLO' END, ' staff busca por clave de promotor: solo la fila de Sucursales (', @n, ')');
DELETE FROM @bus;
INSERT INTO @bus EXEC PORTAL.RADAR_SP_EMULACION_BUSCAR @registroReal = 44444444, @esAdmin = 0, @texto = N'Nu';
SELECT @n = COUNT(*) FROM @bus;
PRINT CONCAT(CASE WHEN @n = 0 THEN 'OK   ' ELSE 'FALLO' END, ' menos de 3 caracteres no busca');

PRINT '--- 8. Probar permiso = comportamiento real';
DECLARE @prob TABLE (permitido BIT, mensaje NVARCHAR(300));
EXEC PORTAL.RADAR_SP_PERMISO_PROBAR @registroReal = 33333555, @registroEmulado = 66666666;   -- lo que ve P5
INSERT INTO @prob SELECT permitido, mensaje FROM PORTAL.RADAR_FN_EMULACION_VALIDAR(33333555, 0, 66666666, NULL);
SELECT @ok = permitido FROM @prob;
PRINT CONCAT(CASE WHEN @ok = 0 THEN 'OK   ' ELSE 'FALLO' END, ' Probar (Subdirector -> otra subdirección) responde no');

PRINT '--- 9. Bitácora y RN-23';
DECLARE @ini TABLE (id_bitacora BIGINT, id_permiso BIGINT, registro INT, nombre NVARCHAR(200), id_estructura BIGINT, nombre_estructura NVARCHAR(100),
                    clave_puesto INT, nombre_puesto NVARCHAR(150), id_nivel BIGINT, clave_sucursal VARCHAR(20), sucursal NVARCHAR(150), cencos INT);
INSERT INTO @ini EXEC PORTAL.RADAR_SP_EMULACION_INICIAR @registroReal = 44444444, @usuarioReal = 'sofia', @esAdmin = 0,
     @registroEmulado = 55555558, @ip = '10.0.0.1', @pagina = N'/Radar';
SELECT @idB = id_bitacora, @idPerm = id_permiso FROM @ini;
PRINT CONCAT(CASE WHEN @idB IS NOT NULL AND @idPerm IS NOT NULL THEN 'OK   ' ELSE 'FALLO' END,
             ' RN-18/RN-22: bitácora ', @idB, ' con el permiso ', @idPerm);
BEGIN TRY
    INSERT INTO @ini EXEC PORTAL.RADAR_SP_EMULACION_INICIAR @registroReal = 55555555, @usuarioReal = 'juan', @esAdmin = 0, @registroEmulado = 55555558;
    PRINT 'FALLO emulación sin permiso aceptada';
END TRY BEGIN CATCH PRINT CONCAT('OK    RN-14: ', ERROR_MESSAGE()); END CATCH;

EXEC PORTAL.RADAR_SP_PERMISO_DESACTIVAR @idPermiso = @idPerm, @usuario = @u;
DELETE FROM @val;
INSERT INTO @val EXEC PORTAL.RADAR_SP_EMULACION_VALIDAR @registroReal = 44444444, @esAdmin = 0, @registroEmulado = 55555558;
SELECT @ok = permitido FROM @val;
PRINT CONCAT(CASE WHEN @ok = 0 THEN 'OK   ' ELSE 'FALLO' END, ' RN-23: al desactivar la regla, la siguiente validación falla');
EXEC PORTAL.RADAR_SP_EMULACION_TERMINAR @idBitacora = @idB, @motivo = 'permiso';
SELECT @n = COUNT(*) FROM PORTAL.RADAR_TC_BITACORA_EMULACION WHERE id_bitacora = @idB AND fec_fin IS NOT NULL AND motivo_fin = 'permiso';
PRINT CONCAT(CASE WHEN @n = 1 THEN 'OK   ' ELSE 'FALLO' END, ' la bitácora queda cerrada con motivo');
-- se vuelve a dar el permiso al staff para las pruebas siguientes y para P5
EXEC PORTAL.RADAR_SP_PERMISO_GUARDAR @quienTipo = 'staff', @objIdEstructura = @eSuc, @objIdNivel = @nSuc,
     @motivo = N'Soporte ve a cualquier ejecutivo de Sucursales', @usuario = @u;

PRINT '--- 10. RN-25 y RN-26: archivo con muchas bajas';
DELETE FROM @ini;
INSERT INTO @ini EXEC PORTAL.RADAR_SP_EMULACION_INICIAR @registroReal = 44444444, @usuarioReal = 'sofia', @esAdmin = 0, @registroEmulado = 55555557;
SELECT @idB = id_bitacora FROM @ini;
INSERT INTO @tc EXEC PORTAL.RADAR_SP_CARGA_CREAR @tipoCarga = 'PLANTILLA', @origen = 'CSV', @nombreArchivo = N'incompleto.csv', @usuario = @u;
SELECT @c = id_carga FROM @tc; DELETE FROM @tc;
INSERT INTO PORTAL.RADAR_STG_EMPLEADO_PLANTILLA
SELECT @c, f, registro, nombre, puesto, estructura, cdiv, dv, csub, sb, csuc, sc, cencos, prom, staff
  FROM @plantilla WHERE f NOT IN (6, 12, 13, 14);          -- 4 de 14 = 28.6 % de bajas
EXEC PORTAL.RADAR_SP_CARGA_VALIDAR @idCarga = @c, @usuario = @u;
DECLARE @det TABLE (id_carga BIGINT, tipo VARCHAR(10), origen VARCHAR(5), archivo NVARCHAR(260), estado VARCHAR(15), total INT, altas INT,
                    bajas INT, cambios INT, errores INT, vigentes INT, pct DECIMAL(6,2), requiere BIT, usr VARCHAR(50), fec DATETIME2,
                    fec_ap DATETIME2, usr_ap VARCHAR(50));
SELECT @n = bajas FROM PORTAL.RADAR_TC_CARGA_PLANTILLA WHERE id_carga = @c;
PRINT CONCAT(CASE WHEN @n = 4 THEN 'OK   ' ELSE 'FALLO' END, ' diferencias: ', @n, ' bajas');
BEGIN TRY
    EXEC PORTAL.RADAR_SP_CARGA_APLICAR @idCarga = @c, @usuario = @u;
    PRINT 'FALLO se aplicó sin confirmación reforzada';
END TRY BEGIN CATCH PRINT CONCAT('OK    RN-25: ', ERROR_MESSAGE()); END CATCH;
EXEC PORTAL.RADAR_SP_CARGA_APLICAR @idCarga = @c, @usuario = @u, @confirmacion = N'confirmar';
SELECT @n = COUNT(*) FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA WHERE activo = 1;
PRINT CONCAT(CASE WHEN @n = 10 THEN 'OK   ' ELSE 'FALLO' END, ' con CONFIRMAR se aplica: ', @n, ' vigentes');
SELECT @n = COUNT(*) FROM PORTAL.RADAR_TC_BITACORA_EMULACION WHERE id_bitacora = @idB AND motivo_fin = 'baja';
PRINT CONCAT(CASE WHEN @n = 1 THEN 'OK   ' ELSE 'FALLO' END, ' RN-26: se cerró la emulación de la persona dada de baja');
SELECT @n = COUNT(*) FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA WHERE activo = 0 AND registro = 55555557 AND fec_fin <= GETDATE();
PRINT CONCAT(CASE WHEN @n = 1 THEN 'OK   ' ELSE 'FALLO' END, ' la baja queda en historial con fec_fin');

PRINT '--- 11. ETL y CSV dejan los mismos datos (10.10)';
DECLARE @foto1 TABLE (h INT);
DECLARE @foto2 TABLE (h INT);
INSERT INTO @tc EXEC PORTAL.RADAR_SP_CARGA_CREAR @tipoCarga = 'PLANTILLA', @origen = 'CSV', @usuario = @u;
SELECT @c = id_carga FROM @tc; DELETE FROM @tc;
INSERT INTO PORTAL.RADAR_STG_EMPLEADO_PLANTILLA SELECT @c, f, registro, nombre, puesto, estructura, cdiv, dv, csub, sb, csuc, sc, cencos, prom, staff FROM @plantilla;
EXEC PORTAL.RADAR_SP_CARGA_VALIDAR @idCarga = @c;
EXEC PORTAL.RADAR_SP_CARGA_APLICAR @idCarga = @c, @usuario = @u, @confirmacion = N'CONFIRMAR';
INSERT INTO @foto1 SELECT CHECKSUM(registro, nombre, clave_puesto, id_estructura, clave_divisional, clave_subdireccion, clave_sucursal, sucursal, cencos, clave_promotor, es_staff)
  FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA WHERE activo = 1;
INSERT INTO @tc EXEC PORTAL.RADAR_SP_CARGA_CREAR @tipoCarga = 'PLANTILLA', @origen = 'ETL', @usuario = 'etl';
SELECT @c = id_carga FROM @tc; DELETE FROM @tc;
INSERT INTO PORTAL.RADAR_STG_EMPLEADO_PLANTILLA SELECT @c, f, registro, nombre, puesto, estructura, cdiv, dv, csub, sb, csuc, sc, cencos, prom, staff FROM @plantilla;
EXEC PORTAL.RADAR_SP_CARGA_VALIDAR @idCarga = @c;
SELECT @n = altas + bajas + cambios FROM PORTAL.RADAR_TC_CARGA_PLANTILLA WHERE id_carga = @c;
PRINT CONCAT(CASE WHEN @n = 0 THEN 'OK   ' ELSE 'FALLO' END, ' la misma plantilla otra vez: 0 altas, bajas y cambios');
EXEC PORTAL.RADAR_SP_CARGA_APLICAR @idCarga = @c, @usuario = 'etl';
INSERT INTO @foto2 SELECT CHECKSUM(registro, nombre, clave_puesto, id_estructura, clave_divisional, clave_subdireccion, clave_sucursal, sucursal, cencos, clave_promotor, es_staff)
  FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA WHERE activo = 1;
SELECT @n = (SELECT COUNT(*) FROM (SELECT h FROM @foto1 EXCEPT SELECT h FROM @foto2) a)
          + (SELECT COUNT(*) FROM (SELECT h FROM @foto2 EXCEPT SELECT h FROM @foto1) b);
PRINT CONCAT(CASE WHEN @n = 0 THEN 'OK   ' ELSE 'FALLO' END, ' CSV y ETL dejan exactamente los mismos datos');

PRINT '--- 12. Página por estructura + puesto (10.3, 10.7)';
DECLARE @pag TABLE (id_pagina BIGINT, a BIGINT, b BIGINT, c BIGINT, d INT, e NVARCHAR(150), f NVARCHAR(500), g INT);
DECLARE @p1 BIGINT, @p2 BIGINT, @tS INT = (SELECT id_tipo_bloque FROM PORTAL.RADAR_TC_TIPO_BLOQUE WHERE clave_bloque = 'SECCION');
DECLARE @json NVARCHAR(MAX) = CONCAT(N'{"bloques":[{"id":-1,"idTipoBloque":', @tS, N',"idSeccion":2,"zona":"centro","columnaInicio":1,"filaInicio":1,"ancho":12}]}');
INSERT INTO @pag EXEC PORTAL.RADAR_SP_DISENO_SET_PAGINA @idOrigen = 1, @idEstructura = @eSuc, @cvePuesto = 200103, @nombre = N'PRUEBA10 Gerente Sucursales', @usuario = @u;
SELECT @p1 = id_pagina FROM @pag; DELETE FROM @pag;
INSERT INTO @pag EXEC PORTAL.RADAR_SP_DISENO_SET_PAGINA @idOrigen = 1, @idEstructura = @ePre, @cvePuesto = 200103, @nombre = N'PRUEBA10 Gerente Premier', @usuario = @u;
SELECT @p2 = id_pagina FROM @pag;
EXEC PORTAL.RADAR_SP_DISENO_SET_LIENZO @idPagina = @p1, @usuario = @u, @json = @json;
EXEC PORTAL.RADAR_SP_DISENO_PUBLICAR @idPagina = @p1, @usuario = @u, @comentario = N'prueba';
EXEC PORTAL.RADAR_SP_DISENO_SET_LIENZO @idPagina = @p2, @usuario = @u, @json = @json;
EXEC PORTAL.RADAR_SP_DISENO_PUBLICAR @idPagina = @p2, @usuario = @u, @comentario = N'prueba';
DECLARE @vp TABLE (id_pagina BIGINT, id_version BIGINT, num_version INT, diseno_json NVARCHAR(MAX), especificidad INT);
INSERT INTO @vp EXEC PORTAL.RADAR_SP_DISENO_GET_PAGINA_USUARIO @idOrigen = 1, @idEstructura = @eSuc, @cvePuesto = 200103;
INSERT INTO @vp EXEC PORTAL.RADAR_SP_DISENO_GET_PAGINA_USUARIO @idOrigen = 1, @idEstructura = @ePre, @cvePuesto = 200103;
IF EXISTS (SELECT 1 FROM @vp WHERE id_pagina = @p1) AND EXISTS (SELECT 1 FROM @vp WHERE id_pagina = @p2)
    PRINT 'OK    un Gerente (200103) de Sucursales y uno de Premier ven variantes distintas';
ELSE PRINT 'FALLO variantes por estructura';
DELETE FROM PORTAL.RADAR_TC_DISENO_BLOQUE  WHERE id_pagina IN (@p1, @p2);
DELETE FROM PORTAL.RADAR_TC_DISENO_VERSION WHERE id_pagina IN (@p1, @p2);
DELETE FROM PORTAL.RADAR_TC_PAGINA         WHERE id_pagina IN (@p1, @p2);

PRINT '--- 13. Noticias por estructura (compatibilidad)';
DECLARE @not TABLE (id_seccion BIGINT, nombre_seccion NVARCHAR(150), desc_seccion NVARCHAR(150), id_grupo_noticia BIGINT, id_noticia BIGINT,
                    id_tipo_objeto BIGINT, nombre_objeto NVARCHAR(250), desc_objeto NVARCHAR(500), detalle_plantilla NVARCHAR(MAX),
                    noticia_padre BIGINT, brd_seccion NVARCHAR(20), bkg_seccion VARCHAR(20),
                    id_vista_destino INT, id_seccion_destino INT, id_grupo_destino INT, id_encuesta INT);   -- Requisito1
DECLARE @n1 INT, @n2 INT;
INSERT INTO @not EXEC PORTAL.RADAR_SP_GET_NOTICIAS_SECCION @numEmpleadoReal = 99999999, @cvePuesto = 200100, @cencos = 99, @seccionID = 2, @origenID = 1;
SELECT @n1 = COUNT(*) FROM @not; DELETE FROM @not;
INSERT INTO @not EXEC PORTAL.RADAR_SP_GET_NOTICIAS_SECCION @numEmpleadoReal = 99999999, @cvePuesto = 200100, @cencos = 99, @seccionID = 2, @origenID = 1, @estructuraID = @ePre;
SELECT @n2 = COUNT(*) FROM @not;
PRINT CONCAT(CASE WHEN @n1 > 0 AND @n1 = @n2 THEN 'OK   ' ELSE 'FALLO' END, ' sin estructura en la noticia se ve en cualquier estructura (', @n1, '/', @n2, ')');

PRINT 'Fin de pruebas. Quedan cargados: plantilla de ejemplo, cartera del BDM y permisos.';
