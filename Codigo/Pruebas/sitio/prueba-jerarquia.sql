--=============================================================================
-- RADAR · Pruebas de los scripts 17 a 20 (jerarquía, su uso, población congelada y pantalla de administración) — SOLO AMBIENTE DE PRUEBA
--
-- ¡Borra toda la jerarquía publicada antes de empezar! Usa la plantilla del 10 y una
-- estructura temporal "PRUEBA_JERARQUIA" (se borra al final). Al terminar deja publicadas
-- todas las estructuras del mes actual desde la plantilla. Cada prueba imprime OK o FALLO.
--=============================================================================

SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;

DELETE FROM PORTAL.RADAR_TC_JERARQUIA_CIERRE;
DELETE FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA;
DELETE FROM PORTAL.RADAR_TB_CIERRE_CONTROL;
DELETE FROM PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA;
DELETE FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA;
DELETE FROM PORTAL.RADAR_TC_ESTRUCTURA WHERE clave_estructura = 'PRUEBA_JERARQUIA';
IF OBJECT_ID(N'PORTAL.RADAR_SP_FUENTE_ESTRUCTURA_PRUEBA_FALLA', N'P') IS NOT NULL
    DROP PROCEDURE PORTAL.RADAR_SP_FUENTE_ESTRUCTURA_PRUEBA_FALLA;
GO
CREATE PROCEDURE PORTAL.RADAR_SP_FUENTE_ESTRUCTURA_PRUEBA_FALLA @idCarga BIGINT
AS
BEGIN
    INSERT INTO PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA (id_carga, clave_nodo, nom_nodo, tipo_nodo) VALUES (@idCarga, 'R', N'R', 'R');
    THROW 51000, N'la fuente no respondió', 1;
END;
GO

DECLARE @u VARCHAR(50) = 'prueba_jerarquia', @n INT, @n2 INT, @c BIGINT, @c2 BIGINT, @id BIGINT, @id2 BIGINT,
        @estado VARCHAR(15), @ok VARCHAR(5), @msg NVARCHAR(2048), @gen DATETIME2, @reg INT,
        @mes INT = YEAR(GETDATE()) * 100 + MONTH(GETDATE());
DECLARE @eSuc BIGINT = (SELECT id_estructura FROM PORTAL.RADAR_TC_ESTRUCTURA WHERE clave_estructura = 'SUCURSALES');
DECLARE @r TABLE (cve_mes INT, id_nodo BIGINT, clave_nodo VARCHAR(60), nom_nodo NVARCHAR(200), tipo_nodo CHAR(1),
                  num_empleado BIGINT, es_titular BIT, nivel INT, distancia INT, clave_unidad VARCHAR(60), nom_unidad NVARCHAR(200));

--------------------------------------------------------------------------------
PRINT '--- 1. Estructura Sucursales desde la plantilla';
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_EJECUTAR @idEstructura = @eSuc, @usuario = @u, @devolver = 0;
SELECT TOP 1 @estado = estado, @c = id_carga FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA WHERE id_estructura = @eSuc ORDER BY id_carga DESC;
SELECT @ok = CASE WHEN @estado = 'PUBLICADA' THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' primera carga publicada (', @estado, ')');
SELECT @n = COUNT(*) FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA WHERE id_estructura = @eSuc AND cve_mes = @mes AND activo = 1;
SELECT @n2 = 1 + COUNT(DISTINCT clave_divisional) + COUNT(DISTINCT clave_subdireccion) + COUNT(DISTINCT clave_sucursal) + COUNT(*)
  FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA WHERE id_estructura = @eSuc AND activo = 1;
SELECT @ok = CASE WHEN @n = @n2 THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' nodos: raíz + unidades + personas = ', @n, ' (', @n2, ')');
SELECT @ok = CASE WHEN (SELECT estado FROM PORTAL.RADAR_TB_CIERRE_CONTROL WHERE id_estructura = @eSuc AND cve_mes = @mes) = 'LISTA'
                   AND (SELECT COUNT(*) FROM PORTAL.RADAR_TC_JERARQUIA_CIERRE WHERE id_estructura = @eSuc AND cve_mes = @mes AND distancia = 0) = @n
             THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' cierre LISTA con cada nodo consigo mismo');

-- "Mis dependientes" operativos (es_titular = 0) = el equipo de RADAR_SP_HOME_PERSONA, para cada persona
DECLARE @dif INT = 0, @personas INT = 0;
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT registro FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA WHERE id_estructura = @eSuc AND activo = 1;
OPEN cur; FETCH NEXT FROM cur INTO @reg;
WHILE @@FETCH_STATUS = 0
BEGIN
    DELETE FROM @r;
    INSERT INTO @r EXEC PORTAL.RADAR_SP_CONSULTA_JERARQUIA_CIERRE @idEstructura = @eSuc, @numEmpleado = @reg;
    ;WITH p AS (SELECT e.registro, e.id_estructura, e.clave_divisional, e.clave_subdireccion, e.clave_sucursal,
                       ISNULL(ep.alcance, 'PROPIO') AS alcance
                  FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA e
                  LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA_PUESTO ep ON ep.id_estructura = e.id_estructura
                            AND ep.clave_puesto = e.clave_puesto AND ep.activo = 1
                 WHERE e.registro = @reg AND e.id_estructura = @eSuc AND e.activo = 1),
     equipo AS (SELECT e.registro
                  FROM p JOIN PORTAL.RADAR_TC_EMPLEADO_PLANTILLA e ON e.id_estructura = p.id_estructura AND e.registro <> p.registro
                  JOIN PORTAL.RADAR_TC_ESTRUCTURA_PUESTO ep ON ep.id_estructura = e.id_estructura
                       AND ep.clave_puesto = e.clave_puesto AND ep.activo = 1 AND ep.alcance = 'PROPIO'
                 WHERE e.activo = 1
                   AND (   p.alcance = 'ESTRUCTURA'
                        OR (p.alcance = 'DIVISIONAL'   AND e.clave_divisional   = p.clave_divisional)
                        OR (p.alcance = 'SUBDIRECCION' AND e.clave_subdireccion = p.clave_subdireccion)
                        OR (p.alcance = 'SUCURSAL'     AND e.clave_sucursal     = p.clave_sucursal)))
    SELECT @n = COUNT(*) FROM (
        (SELECT CAST(registro AS BIGINT) AS x FROM equipo EXCEPT SELECT num_empleado FROM @r WHERE es_titular = 0)
        UNION ALL
        (SELECT num_empleado FROM @r WHERE es_titular = 0 EXCEPT SELECT registro FROM equipo)) d;
    IF @n > 0 BEGIN SET @dif = @dif + 1; PRINT CONCAT('      diferencia en el equipo de ', @reg); END;
    SET @personas = @personas + 1;
    FETCH NEXT FROM cur INTO @reg;
END;
CLOSE cur; DEALLOCATE cur;
SELECT @ok = CASE WHEN @dif = 0 THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' dependientes = equipo de RADAR_SP_HOME_PERSONA en ', @personas, ' personas');

DELETE FROM @r;
INSERT INTO @r EXEC PORTAL.RADAR_SP_CONSULTA_JERARQUIA_CIERRE @idEstructura = @eSuc, @numEmpleado = 55555558, @modo = 'SUPERIORES';
SELECT @ok = CASE WHEN (SELECT COUNT(*) FROM @r) = 5
                   AND NOT EXISTS (SELECT 1 FROM @r WHERE num_empleado = 55555558)
                   AND EXISTS (SELECT 1 FROM @r WHERE num_empleado = 99999999 AND distancia = 1)
                   AND EXISTS (SELECT 1 FROM @r WHERE num_empleado = 11111555 AND distancia = 4)
             THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' superiores de una ejecutiva: 2 gerentes, subdirector, divisional y nacional');

SELECT @gen = fec_generacion FROM PORTAL.RADAR_TB_CIERRE_CONTROL WHERE id_estructura = @eSuc AND cve_mes = @mes;
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_EJECUTAR @idEstructura = @eSuc, @usuario = @u, @devolver = 0;
SELECT TOP 1 @estado = estado FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA WHERE id_estructura = @eSuc ORDER BY id_carga DESC;
SELECT @ok = CASE WHEN @estado = 'SIN_CAMBIOS'
                   AND @gen = (SELECT fec_generacion FROM PORTAL.RADAR_TB_CIERRE_CONTROL WHERE id_estructura = @eSuc AND cve_mes = @mes)
             THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' segunda carga igual: SIN_CAMBIOS y no se reconstruye (', @estado, ')');

--------------------------------------------------------------------------------
PRINT '--- 2. Árbol de personas de 8 niveles (estructura temporal, carga manual)';
INSERT INTO PORTAL.RADAR_TC_ESTRUCTURA (clave_estructura, nombre_estructura, posicion, usr_crea)
VALUES ('PRUEBA_JERARQUIA', N'Prueba jerarquía', 999, @u);
DECLARE @t BIGINT = SCOPE_IDENTITY();

EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_CREAR @idEstructura = @t, @cveMes = 209001, @usuario = @u, @manual = 1, @idCarga = @c OUTPUT, @devolver = 0;
INSERT INTO PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA (id_carga, clave_nodo, clave_nodo_padre, nom_nodo, tipo_nodo, num_empleado, es_titular)
VALUES (@c, 'R', NULL, N'Dirección', 'R', NULL, 0),
       (@c, 'P:1', 'R',   N'Uno',    'P', 1, 0), (@c, 'P:2', 'P:1', N'Dos',   'P', 2, 0),
       (@c, 'P:3', 'P:2', N'Tres',   'P', 3, 0), (@c, 'P:4', 'P:3', N'Cuatro','P', 4, 0),
       (@c, 'P:5', 'P:4', N'Cinco',  'P', 5, 0), (@c, 'P:6', 'P:5', N'Seis',  'P', 6, 0),
       (@c, 'P:7', 'P:6', N'Siete',  'P', 7, 0), (@c, 'P:8', 'P:7', N'Ocho',  'P', 8, 0),
       (@c, 'U:A', 'R',   N'Área A', 'U', NULL, 0),
       (@c, 'P:100', 'U:A', N'Jefa A', 'P', 100, 1), (@c, 'P:101', 'U:A', N'Analista A', 'P', 101, 0);
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_VALIDAR @idCarga = @c, @usuario = @u, @devolver = 0;
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_PUBLICAR @idCarga = @c, @usuario = @u, @devolver = 0;
SELECT @estado = estado FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA WHERE id_carga = @c;
SELECT @ok = CASE WHEN @estado = 'PUBLICADA' THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' carga manual publicada (', @estado, ')');

DELETE FROM @r;
INSERT INTO @r EXEC PORTAL.RADAR_SP_CONSULTA_JERARQUIA_CIERRE @idEstructura = @t, @numEmpleado = 1, @cveMes = 209001;
SELECT @ok = CASE WHEN (SELECT COUNT(*) FROM @r) = 7 AND (SELECT MAX(distancia) FROM @r) = 7 THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok,
             ' dependientes de Uno: 7, hasta distancia 7');
DELETE FROM @r;
INSERT INTO @r EXEC PORTAL.RADAR_SP_CONSULTA_JERARQUIA_CIERRE @idEstructura = @t, @numEmpleado = 8, @modo = 'SUPERIORES', @cveMes = 209001;
SELECT @ok = CASE WHEN (SELECT COUNT(*) FROM @r) = 7 THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' superiores de Ocho: 7');
DELETE FROM @r;
INSERT INTO @r EXEC PORTAL.RADAR_SP_CONSULTA_JERARQUIA_CIERRE @idEstructura = @t, @numEmpleado = 101, @modo = 'SUPERIORES', @cveMes = 209001;
SELECT @ok = CASE WHEN (SELECT COUNT(*) FROM @r) = 1 AND (SELECT num_empleado FROM @r) = 100 THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok,
             ' superior del analista: su jefa titular');
DELETE FROM @r;
INSERT INTO @r EXEC PORTAL.RADAR_SP_CONSULTA_JERARQUIA_CIERRE @idEstructura = @t, @numEmpleado = 999, @cveMes = 209001;
SELECT @ok = CASE WHEN (SELECT COUNT(*) FROM @r) = 0 THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' persona que no está en la estructura: sin filas');

--------------------------------------------------------------------------------
PRINT '--- 3. Carga con errores';
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_CREAR @idEstructura = @t, @cveMes = 209001, @usuario = @u, @manual = 1, @idCarga = @c2 OUTPUT, @devolver = 0;
INSERT INTO PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA (id_carga, clave_nodo, clave_nodo_padre, nom_nodo, tipo_nodo, num_empleado)
VALUES (@c2, 'R',  NULL, N'Dirección', 'R', NULL),
       (@c2, 'R2', NULL, N'Otra raíz', 'R', NULL),     -- dos raíces (las dos con error)
       (@c2, 'X',  'Y',  N'Equis', 'U', NULL),         -- ciclo X ↔ Y
       (@c2, 'Y',  'X',  N'Ye',    'U', NULL),
       (@c2, 'P:1', 'Z', N'Uno',   'P', 1),            -- padre inexistente
       (@c2, 'P:2', 'R', N'Dos',   'P', NULL),         -- persona sin num_empleado
       (@c2, 'P:3', 'R', N'Tres',  'P', 3),            -- clave repetida (las dos)
       (@c2, 'P:3', 'R', N'Tres',  'P', 33),
       (@c2, 'U:B', 'R', NULL,     'U', NULL);         -- sin nombre
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_VALIDAR @idCarga = @c2, @usuario = @u, @devolver = 0;
SELECT @estado = estado, @n = total_errores FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA WHERE id_carga = @c2;
SELECT @ok = CASE WHEN @estado = 'INVALIDA' AND @n = 9 THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' INVALIDA con 9 nodos con error (', @estado, ', ', @n, ')');
SELECT @ok = CASE WHEN EXISTS (SELECT 1 FROM PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA WHERE id_carga = @c2 AND clave_nodo = 'X' AND error LIKE N'%ciclo%')
             THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' el ciclo se detecta');
BEGIN TRY
    EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_PUBLICAR @idCarga = @c2, @usuario = @u, @devolver = 0;
    PRINT 'FALLO se publicó una carga inválida';
END TRY BEGIN CATCH PRINT CONCAT(CASE WHEN ERROR_NUMBER() = 50183 THEN 'OK    ' ELSE 'FALLO ' END, ERROR_MESSAGE()); END CATCH;

--------------------------------------------------------------------------------
PRINT '--- 4. Altas, cambios, transferencias y bajas en el mismo mes';
SELECT @id = id_nodo FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA WHERE id_estructura = @t AND cve_mes = 209001 AND clave_nodo = 'P:8';
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_CREAR @idEstructura = @t, @cveMes = 209001, @usuario = @u, @manual = 1, @idCarga = @c2 OUTPUT, @devolver = 0;
INSERT INTO PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA (id_carga, clave_nodo, clave_nodo_padre, nom_nodo, tipo_nodo, num_empleado, es_titular)
SELECT @c2, clave_nodo,
       CASE clave_nodo WHEN 'P:8' THEN 'P:2' ELSE clave_nodo_padre END,                 -- transferencia
       CASE clave_nodo WHEN 'U:A' THEN N'Área A (nueva)' ELSE nom_nodo END,             -- cambio
       tipo_nodo, num_empleado, es_titular
  FROM PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA WHERE id_carga = @c AND clave_nodo <> 'P:101'   -- baja
UNION ALL SELECT @c2, 'P:102', 'U:A', N'Analista B', 'P', 102, 0;                     -- alta
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_VALIDAR @idCarga = @c2, @usuario = @u, @devolver = 0;
SELECT @estado = estado, @msg = CONCAT(total_altas, '/', total_cambios, '/', total_transferencias, '/', total_bajas)
  FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA WHERE id_carga = @c2;
SELECT @ok = CASE WHEN @estado = 'VALIDADA' AND @msg = '1/1/1/1' THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok,
             ' VALIDADA con 1 alta / 1 cambio / 1 transferencia / 1 baja (', @msg, ')');
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_PUBLICAR @idCarga = @c2, @usuario = @u, @devolver = 0;
SELECT @ok = CASE WHEN (SELECT activo FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA WHERE id_estructura = @t AND cve_mes = 209001 AND clave_nodo = 'P:101') = 0
                   AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_JERARQUIA_CIERRE c JOIN PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA h ON h.id_nodo = c.id_descendiente
                                    WHERE h.clave_nodo = 'P:101' AND h.id_estructura = @t)
             THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' la baja queda inactiva y fuera del cierre');
SELECT @ok = CASE WHEN (SELECT id_nodo FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA WHERE id_estructura = @t AND cve_mes = 209001 AND clave_nodo = 'P:8') = @id
             THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' la transferencia conserva el id_nodo');
DELETE FROM @r;
INSERT INTO @r EXEC PORTAL.RADAR_SP_CONSULTA_JERARQUIA_CIERRE @idEstructura = @t, @numEmpleado = 2, @cveMes = 209001;
SELECT @ok = CASE WHEN EXISTS (SELECT 1 FROM @r WHERE num_empleado = 8 AND distancia = 1) THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok,
             ' Ocho ahora depende directo de Dos');

--------------------------------------------------------------------------------
PRINT '--- 5. Historia mensual';
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_CREAR @idEstructura = @t, @cveMes = 209002, @usuario = @u, @manual = 1, @idCarga = @c OUTPUT, @devolver = 0;
INSERT INTO PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA (id_carga, clave_nodo, clave_nodo_padre, nom_nodo, tipo_nodo, num_empleado, es_titular)
SELECT @c, clave_nodo, clave_nodo_padre, nom_nodo, tipo_nodo, num_empleado, es_titular
  FROM PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA WHERE id_carga = @c2
UNION ALL SELECT @c, 'P:103', 'U:A', N'Analista C', 'P', 103, 0;
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_VALIDAR @idCarga = @c, @usuario = @u, @devolver = 0;
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_PUBLICAR @idCarga = @c, @usuario = @u, @devolver = 0;
SELECT @n = COUNT(*) FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA WHERE id_estructura = @t AND cve_mes = 209002;
SELECT @n2 = COUNT(*) FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA WHERE id_estructura = @t AND cve_mes = 209001;
SELECT @ok = CASE WHEN @n = @n2 + 1 THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' el mes nuevo copia el anterior (con inactivos) y agrega el alta: ', @n, ' / ', @n2);
DELETE FROM @r;
INSERT INTO @r EXEC PORTAL.RADAR_SP_CONSULTA_JERARQUIA_CIERRE @idEstructura = @t, @numEmpleado = 100, @cveMes = 209001;
SET @n = (SELECT COUNT(*) FROM @r WHERE num_empleado = 103);
DELETE FROM @r;
INSERT INTO @r EXEC PORTAL.RADAR_SP_CONSULTA_JERARQUIA_CIERRE @idEstructura = @t, @numEmpleado = 100, @cveMes = 209005;
SELECT @n2 = COUNT(*), @reg = MAX(cve_mes) FROM @r WHERE num_empleado = 103;
SELECT @ok = CASE WHEN @n = 0 AND @n2 = 1 AND @reg = 209002 THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok,
             ' 209001 no tiene el alta; 209005 (sin carga) usa 209002 y sí la tiene');

EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_CREAR @idEstructura = @t, @cveMes = 209001, @usuario = @u, @manual = 1, @idCarga = @c2 OUTPUT, @devolver = 0;
INSERT INTO PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA (id_carga, clave_nodo, clave_nodo_padre, nom_nodo, tipo_nodo, num_empleado, es_titular)
SELECT @c2, clave_nodo, clave_nodo_padre, nom_nodo, tipo_nodo, num_empleado, es_titular
  FROM PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA WHERE id_carga = @c AND clave_nodo <> 'P:103'
UNION ALL SELECT @c2, 'P:104', 'U:A', N'Analista D', 'P', 104, 0;
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_VALIDAR @idCarga = @c2, @usuario = @u, @devolver = 0;
BEGIN TRY
    EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_PUBLICAR @idCarga = @c2, @usuario = @u, @devolver = 0;
    PRINT 'FALLO se publicó un mes anterior al último publicado';
END TRY BEGIN CATCH PRINT CONCAT(CASE WHEN ERROR_NUMBER() = 50184 THEN 'OK    ' ELSE 'FALLO ' END, ERROR_MESSAGE()); END CATCH;
SELECT @ok = CASE WHEN NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA WHERE id_estructura = @t AND clave_nodo = 'P:104')
                   AND (SELECT estado FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA WHERE id_carga = @c2) = 'ERROR'
             THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' se deshizo todo y la carga queda en ERROR');

--------------------------------------------------------------------------------
PRINT '--- 6. Cambio a mano: SUCIA hasta regenerar';
UPDATE PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA SET clave_nodo_padre = 'R'
 WHERE id_estructura = @t AND cve_mes = 209002 AND clave_nodo = 'P:8';
SELECT @ok = CASE WHEN (SELECT estado FROM PORTAL.RADAR_TB_CIERRE_CONTROL WHERE id_estructura = @t AND cve_mes = 209002) = 'SUCIA'
             THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' el trigger marca SUCIA');
BEGIN TRY
    DELETE FROM @r;
    INSERT INTO @r EXEC PORTAL.RADAR_SP_CONSULTA_JERARQUIA_CIERRE @idEstructura = @t, @numEmpleado = 2, @cveMes = 209002;
    PRINT 'FALLO se consultó un cierre SUCIA';
END TRY BEGIN CATCH PRINT CONCAT(CASE WHEN ERROR_NUMBER() = 50188 THEN 'OK    ' ELSE 'FALLO ' END, ERROR_MESSAGE()); END CATCH;
DECLARE @ctl TABLE (cve_mes INT, id_estructura BIGINT, resultado NVARCHAR(400));
INSERT INTO @ctl EXEC PORTAL.RADAR_SP_CONTROLA_ACTUALIZACION_CIERRE @idEstructura = @t;
DELETE FROM @r;
INSERT INTO @r EXEC PORTAL.RADAR_SP_CONSULTA_JERARQUIA_CIERRE @idEstructura = @t, @numEmpleado = 2, @cveMes = 209002;
SELECT @ok = CASE WHEN (SELECT resultado FROM @ctl) = N'LISTA' AND NOT EXISTS (SELECT 1 FROM @r WHERE num_empleado = 8)
             THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' regenerado: LISTA y Ocho ya no depende de Dos');

--------------------------------------------------------------------------------
PRINT '--- 7. Lo publicado cambió después de validar';
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_CREAR @idEstructura = @t, @cveMes = 209002, @usuario = @u, @manual = 1, @idCarga = @c2 OUTPUT, @devolver = 0;
INSERT INTO PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA (id_carga, clave_nodo, clave_nodo_padre, nom_nodo, tipo_nodo, num_empleado, es_titular)
SELECT @c2, clave_nodo, clave_nodo_padre, nom_nodo, tipo_nodo, num_empleado, es_titular
  FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA WHERE id_estructura = @t AND cve_mes = 209002 AND activo = 1
UNION ALL SELECT @c2, 'P:105', 'U:A', N'Analista E', 'P', 105, 0;
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_VALIDAR @idCarga = @c2, @usuario = @u, @devolver = 0;
WAITFOR DELAY '00:00:00.010';
UPDATE PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA SET nom_nodo = N'Dirección General', fec_act = SYSDATETIME()
 WHERE id_estructura = @t AND cve_mes = 209002 AND clave_nodo = 'R';
DELETE FROM @ctl;
INSERT INTO @ctl EXEC PORTAL.RADAR_SP_CONTROLA_ACTUALIZACION_CIERRE @idEstructura = @t;
SELECT @n = COUNT(*) FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA WHERE id_estructura = @t AND cve_mes = 209002;
BEGIN TRY
    EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_PUBLICAR @idCarga = @c2, @usuario = @u, @devolver = 0;
    PRINT 'FALLO se publicó una validación vieja';
END TRY BEGIN CATCH PRINT CONCAT(CASE WHEN ERROR_NUMBER() = 50190 THEN 'OK    ' ELSE 'FALLO ' END, ERROR_MESSAGE()); END CATCH;
SELECT @ok = CASE WHEN @n = (SELECT COUNT(*) FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA WHERE id_estructura = @t AND cve_mes = 209002)
                   AND (SELECT estado FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA WHERE id_carga = @c2) = 'VALIDADA'
             THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' sin cambios y la carga sigue VALIDADA (hay que volver a validarla)');
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_VALIDAR @idCarga = @c2, @usuario = @u, @devolver = 0;
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_PUBLICAR @idCarga = @c2, @usuario = @u, @devolver = 0;
SELECT @ok = CASE WHEN (SELECT estado FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA WHERE id_carga = @c2) = 'PUBLICADA' THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok,
             ' revalidada y publicada');

--------------------------------------------------------------------------------
PRINT '--- 8. Generadores';
UPDATE PORTAL.RADAR_TC_ESTRUCTURA SET fuente_jerarquia = 'xp_cmdshell' WHERE id_estructura = @t;
BEGIN TRY
    EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_CREAR @idEstructura = @t, @usuario = @u, @idCarga = @c OUTPUT, @devolver = 0;
    PRINT 'FALLO se aceptó un generador fuera del contrato';
END TRY BEGIN CATCH PRINT CONCAT(CASE WHEN ERROR_NUMBER() = 50182 THEN 'OK    ' ELSE 'FALLO ' END, ERROR_MESSAGE()); END CATCH;
UPDATE PORTAL.RADAR_TC_ESTRUCTURA SET fuente_jerarquia = 'RADAR_SP_FUENTE_ESTRUCTURA_PRUEBA_FALLA' WHERE id_estructura = @t;
SET @c = NULL;
BEGIN TRY
    EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_CREAR @idEstructura = @t, @cveMes = 209003, @usuario = @u, @idCarga = @c OUTPUT, @devolver = 0;
    PRINT 'FALLO no se reportó la falla del generador';
END TRY BEGIN CATCH PRINT CONCAT(CASE WHEN ERROR_NUMBER() = 50185 THEN 'OK    ' ELSE 'FALLO ' END, ERROR_MESSAGE()); END CATCH;
SELECT TOP 1 @c = id_carga, @estado = estado FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA WHERE id_estructura = @t ORDER BY id_carga DESC;
SELECT @ok = CASE WHEN @estado = 'ERROR' AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA WHERE id_carga = @c)
             THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' la carga queda en ERROR y sin nodos a medias');
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_EJECUTAR @usuario = @u, @cveMes = 209003, @devolver = 0;
SELECT @n = COUNT(*), @n2 = SUM(CASE WHEN estado IN ('PUBLICADA', 'SIN_CAMBIOS') THEN 1 ELSE 0 END)
  FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA WHERE cve_mes = 209003 AND id_estructura <> @t;
SELECT @ok = CASE WHEN (SELECT COUNT(*) FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA WHERE cve_mes = 209003 AND id_estructura = @t
                         AND estado = 'ERROR' AND mensaje LIKE N'%no respondió%') = 2
                   AND @n = (SELECT COUNT(*) FROM PORTAL.RADAR_TC_ESTRUCTURA WHERE activo = 1) - 1 AND @n2 = @n
             THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' EJECUTAR: una estructura con error no detiene a las demás (', @n2, '/', @n, ')');

--------------------------------------------------------------------------------
-- Limpieza: fuera la estructura temporal y los meses de prueba; queda el mes actual publicado
DELETE FROM PORTAL.RADAR_TC_JERARQUIA_CIERRE;
DELETE FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA;
DELETE FROM PORTAL.RADAR_TB_CIERRE_CONTROL;
DELETE FROM PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA;
DELETE FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA;
DELETE FROM PORTAL.RADAR_TC_ESTRUCTURA WHERE id_estructura = @t;
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_EJECUTAR @usuario = 'semilla-jerarquia', @devolver = 0;
SELECT @n = COUNT(*), @n2 = SUM(CASE WHEN estado = 'PUBLICADA' THEN 1 ELSE 0 END) FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA;
SELECT @ok = CASE WHEN @n = @n2 AND @n = (SELECT COUNT(*) FROM PORTAL.RADAR_TC_ESTRUCTURA WHERE activo = 1) THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok,
             ' quedan publicadas ', @n2, ' estructuras del mes ', @mes, ' desde la plantilla');

--------------------------------------------------------------------------------
PRINT '--- 9. Fase 2 (script 18): Mi equipo y "solo su línea" con la jerarquía';
DECLARE @eqA TABLE (yo INT, registro INT, nombre NVARCHAR(200), clave_puesto INT, nombre_puesto NVARCHAR(150), clave_promotor VARCHAR(20), sucursal NVARCHAR(150));
DECLARE @eqB TABLE (yo INT, registro INT, nombre NVARCHAR(200), clave_puesto INT, nombre_puesto NVARCHAR(150), clave_promotor VARCHAR(20), sucursal NVARCHAR(150));
DECLARE @eqT TABLE (registro INT, nombre NVARCHAR(200), clave_puesto INT, nombre_puesto NVARCHAR(150), clave_promotor VARCHAR(20), sucursal NVARCHAR(150));
DECLARE @emA TABLE (yo INT, registro INT, id_estructura BIGINT, id_permiso BIGINT);
DECLARE @emB TABLE (yo INT, registro INT, id_estructura BIGINT, id_permiso BIGINT);
DECLARE @per TABLE (registro INT, nombre NVARCHAR(200), clave_puesto INT, nombre_puesto NVARCHAR(150), id_estructura BIGINT,
                    nombre_estructura NVARCHAR(150), clave_divisional VARCHAR(20), clave_subdireccion VARCHAR(20), clave_sucursal VARCHAR(20),
                    sucursal NVARCHAR(150), subdireccion NVARCHAR(150), divisional NVARCHAR(150), alcance VARCHAR(20), origen_equipo VARCHAR(10));
DECLARE @quienes TABLE (registro INT);
INSERT INTO @quienes SELECT DISTINCT registro FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA WHERE activo = 1;

-- Mismo resultado con y sin jerarquía (la jerarquía sale de la plantilla)
DECLARE @modo INT = 0;
WHILE @modo <= 1
BEGIN
    UPDATE PORTAL.RADAR_TC_ESTRUCTURA SET usa_jerarquia = @modo;
    DECLARE cq CURSOR LOCAL FAST_FORWARD FOR SELECT registro FROM @quienes;
    OPEN cq; FETCH NEXT FROM cq INTO @reg;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        DELETE FROM @eqT;
        INSERT INTO @eqT EXEC PORTAL.RADAR_SP_HOME_PERSONA @registro = @reg, @resultados = 2;
        IF @modo = 0 INSERT INTO @eqA SELECT @reg, * FROM @eqT; ELSE INSERT INTO @eqB SELECT @reg, * FROM @eqT;
        IF @modo = 0 INSERT INTO @emA SELECT @reg, * FROM PORTAL.RADAR_FN_EMULACION_PERMITIDOS(@reg, NULL);
        ELSE INSERT INTO @emB SELECT @reg, * FROM PORTAL.RADAR_FN_EMULACION_PERMITIDOS(@reg, NULL);
        FETCH NEXT FROM cq INTO @reg;
    END;
    CLOSE cq; DEALLOCATE cq;
    SET @modo = @modo + 1;
END;
SELECT @n = (SELECT COUNT(*) FROM (SELECT * FROM @eqA EXCEPT SELECT * FROM @eqB) x) + (SELECT COUNT(*) FROM (SELECT * FROM @eqB EXCEPT SELECT * FROM @eqA) x),
       @n2 = (SELECT COUNT(*) FROM @eqA);
SELECT @ok = CASE WHEN @n = 0 AND @n2 > 0 THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' Mi equipo igual con y sin jerarquía (', @n2, ' integrantes en total, ', @n, ' diferencias)');
SELECT @n = (SELECT COUNT(*) FROM (SELECT * FROM @emA EXCEPT SELECT * FROM @emB) x) + (SELECT COUNT(*) FROM (SELECT * FROM @emB EXCEPT SELECT * FROM @emA) x),
       @n2 = (SELECT COUNT(*) FROM @emA);
SELECT @ok = CASE WHEN @n = 0 AND @n2 > 0 THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' a quién puede emular cada persona, igual con y sin jerarquía (', @n2, ' permisos, ', @n, ' diferencias)');

INSERT INTO @per EXEC PORTAL.RADAR_SP_HOME_PERSONA @registro = 99999999, @resultados = 1;
SELECT @ok = CASE WHEN (SELECT origen_equipo FROM @per) = 'JERARQUIA' THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' con jerarquía publicada el equipo sale de ella');

-- La jerarquía manda: Leticia (55555558) se mueve a Tlalpan solo en la jerarquía
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_CREAR @idEstructura = @eSuc, @usuario = @u, @manual = 1, @idCarga = @c OUTPUT, @devolver = 0;
INSERT INTO PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA (id_carga, clave_nodo, clave_nodo_padre, nom_nodo, tipo_nodo, nivel, num_empleado, es_titular)
SELECT @c, clave_nodo, CASE clave_nodo WHEN 'P:55555558' THEN 'U:U7' ELSE clave_nodo_padre END, nom_nodo, tipo_nodo, nivel, num_empleado, es_titular
  FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA WHERE id_estructura = @eSuc AND cve_mes = @mes AND activo = 1;
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_VALIDAR @idCarga = @c, @usuario = @u, @devolver = 0;
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_PUBLICAR @idCarga = @c, @usuario = @u, @devolver = 0;
DELETE FROM @eqT; INSERT INTO @eqT EXEC PORTAL.RADAR_SP_HOME_PERSONA @registro = 66666666, @resultados = 2;
SET @n = (SELECT COUNT(*) FROM @eqT WHERE registro = 55555558);
DELETE FROM @eqT; INSERT INTO @eqT EXEC PORTAL.RADAR_SP_HOME_PERSONA @registro = 99999999, @resultados = 2;
SET @n2 = (SELECT COUNT(*) FROM @eqT WHERE registro = 55555558);
SELECT @ok = CASE WHEN @n = 1 AND @n2 = 0 THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' movida en la jerarquía: ahora es del equipo de Tlalpan y no del de Nuevo León');
SELECT @ok = CASE WHEN NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_FN_EMULACION_PERMITIDOS(33333555, 55555558) WHERE id_estructura = @eSuc)
                   AND EXISTS (SELECT 1 FROM PORTAL.RADAR_FN_EMULACION_PERMITIDOS(77777777, 55555558) WHERE id_estructura = @eSuc)
             THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' "solo su línea": ya la emula el subdirector de Coyoacán, no el de Centro Histórico');

-- Respaldos: la plantilla cambió después, interruptor apagado, cierre SUCIA
WAITFOR DELAY '00:00:00.010';
UPDATE PORTAL.RADAR_TC_EMPLEADO_PLANTILLA SET fec_act = SYSDATETIME() WHERE registro = 55555557 AND id_estructura = @eSuc AND activo = 1;
DELETE FROM @eqT; INSERT INTO @eqT EXEC PORTAL.RADAR_SP_HOME_PERSONA @registro = 99999999, @resultados = 2;
SELECT @ok = CASE WHEN PORTAL.RADAR_FN_JERARQUIA_VIGENTE(@eSuc) IS NULL AND EXISTS (SELECT 1 FROM @eqT WHERE registro = 55555558)
             THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' la plantilla cambió después de la jerarquía: manda la plantilla');
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_EJECUTAR @idEstructura = @eSuc, @usuario = @u, @devolver = 0;
SELECT TOP 1 @msg = CONCAT(estado, ' ', total_transferencias) FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA WHERE id_estructura = @eSuc ORDER BY id_carga DESC;
DELETE FROM @eqT; INSERT INTO @eqT EXEC PORTAL.RADAR_SP_HOME_PERSONA @registro = 99999999, @resultados = 2;
SELECT @ok = CASE WHEN @msg = 'PUBLICADA 1' AND PORTAL.RADAR_FN_JERARQUIA_VIGENTE(@eSuc) = @mes AND EXISTS (SELECT 1 FROM @eqT WHERE registro = 55555558)
             THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' al regenerar desde la plantilla vuelve a Nuevo León y la jerarquía se usa otra vez (', @msg, ')');
UPDATE PORTAL.RADAR_TC_ESTRUCTURA SET usa_jerarquia = 0 WHERE id_estructura = @eSuc;
DELETE FROM @per; INSERT INTO @per EXEC PORTAL.RADAR_SP_HOME_PERSONA @registro = 99999999, @resultados = 1;
SELECT @ok = CASE WHEN (SELECT origen_equipo FROM @per) = 'PLANTILLA' THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' usa_jerarquia = 0: se usa la plantilla');
UPDATE PORTAL.RADAR_TC_ESTRUCTURA SET usa_jerarquia = 1 WHERE id_estructura = @eSuc;
UPDATE PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA SET fec_act = fec_act WHERE id_estructura = @eSuc AND cve_mes = @mes AND clave_nodo = 'R';
DELETE FROM @per; INSERT INTO @per EXEC PORTAL.RADAR_SP_HOME_PERSONA @registro = 99999999, @resultados = 1;
SELECT @ok = CASE WHEN (SELECT origen_equipo FROM @per) = 'PLANTILLA' THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' cierre SUCIA: se usa la plantilla (sin error para la persona)');
INSERT INTO @ctl EXEC PORTAL.RADAR_SP_CONTROLA_ACTUALIZACION_CIERRE;
DELETE FROM @per; INSERT INTO @per EXEC PORTAL.RADAR_SP_HOME_PERSONA @registro = 99999999, @resultados = 1;
SELECT @ok = CASE WHEN (SELECT origen_equipo FROM @per) = 'JERARQUIA' THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' regenerado el cierre: otra vez con jerarquía');
GO
DROP PROCEDURE PORTAL.RADAR_SP_FUENTE_ESTRUCTURA_PRUEBA_FALLA;
GO

--------------------------------------------------------------------------------
-- 10. Fase 3 (script 19): población congelada de ejecuciones de noticias y encuestas
--------------------------------------------------------------------------------
SET NOCOUNT ON;
DECLARE @u VARCHAR(50) = 'prueba_poblacion', @ok VARCHAR(5), @n INT, @n2 INT, @err INT, @c BIGINT,
        @eA BIGINT, @eB BIGINT, @eE BIGINT, @eN BIGINT, @eM BIGINT, @x BIGINT,
        @mes INT = YEAR(GETDATE()) * 100 + MONTH(GETDATE());
DECLARE @eSuc BIGINT = (SELECT id_estructura FROM PORTAL.RADAR_TC_ESTRUCTURA WHERE clave_estructura = 'SUCURSALES'),
        @eStaff BIGINT = (SELECT id_estructura FROM PORTAL.RADAR_TC_ESTRUCTURA WHERE clave_estructura = 'STAFF'),
        @pobAnt INT = (SELECT PoblacionObjetivo FROM portal.capturadinamica_tp_encuestaversion WHERE IdVersion = 6);
DECLARE @av TABLE (id_ejecucion BIGINT, id_version BIGINT, total_usuarios INT, contestaron INT, pendientes INT,
                   porcentaje DECIMAL(5, 1), fuera_poblacion INT);
DECLARE @eqT TABLE (registro INT, nombre NVARCHAR(200), clave_puesto INT, nombre_puesto NVARCHAR(150), clave_promotor VARCHAR(20), sucursal NVARCHAR(150));
DECLARE @r TABLE (cve_mes INT, id_nodo BIGINT, clave_nodo VARCHAR(60), nom_nodo NVARCHAR(200), tipo_nodo CHAR(1),
                  num_empleado BIGINT, es_titular BIT, nivel INT, distancia INT, clave_unidad VARCHAR(60), nom_unidad NVARCHAR(200));
DECLARE @ctl TABLE (cve_mes INT, id_estructura BIGINT, resultado NVARCHAR(400));

PRINT '--- 10. Población congelada (script 19)';
-- Limpia ejecuciones de corridas anteriores de esta prueba
UPDATE PORTAL.RADAR_TB_EJECUCION_NOTICIA SET estado = 'CANCELADA' WHERE usr_crea = @u;
WHILE EXISTS (SELECT 1 FROM PORTAL.RADAR_TB_EJECUCION_NOTICIA WHERE usr_crea = @u)
BEGIN
    SET @x = (SELECT MIN(id_ejecucion) FROM PORTAL.RADAR_TB_EJECUCION_NOTICIA WHERE usr_crea = @u);
    EXEC PORTAL.RADAR_SP_EJECUCION_DEPURAR @idEjecucion = @x, @devolver = 0;
END;

-- Toda la estructura, encuesta "Ventas cantadas" (versión 6)
EXEC PORTAL.RADAR_SP_EJECUCION_CONGELAR @tipo = 'ENCUESTA', @idVersion = 6, @idEstructura = @eSuc, @usuario = @u,
     @nombre = N'Ventas cantadas · toda la estructura', @idEjecucion = @eA OUTPUT, @devolver = 0;
SELECT @n = total_usuarios FROM PORTAL.RADAR_TB_EJECUCION_NOTICIA WHERE id_ejecucion = @eA;
SELECT @n2 = PoblacionObjetivo FROM portal.capturadinamica_tp_encuestaversion WHERE IdVersion = 6;
SELECT @ok = CASE WHEN @n = 10 AND @n2 = 10 AND (SELECT COUNT(*) FROM PORTAL.RADAR_FN_EJECUCION_POBLACION(@eA)) = 10
             THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' toda Sucursales: 10 personas y PoblacionObjetivo de la encuesta = 10 (', @n, ', ', @n2, ')');
INSERT INTO @av EXEC PORTAL.RADAR_SP_EJECUCION_AVANCE @idEjecucion = @eA, @resultados = 1;
SELECT @ok = CASE WHEN contestaron = 4 AND pendientes = 6 AND porcentaje = 40.0 AND fuera_poblacion = 0 THEN 'OK   ' ELSE 'FALLO' END FROM @av;
PRINT CONCAT(@ok, ' avance: 4 de 10 contestaron (40 %)');

-- Equipo del gerente = Mi equipo
EXEC PORTAL.RADAR_SP_EJECUCION_CONGELAR @tipo = 'NOTICIA', @idVersion = 900, @idEstructura = @eSuc, @registroRaiz = 99999999,
     @soloOperativos = 1, @usuario = @u, @idEjecucion = @eE OUTPUT, @devolver = 0;
INSERT INTO @eqT EXEC PORTAL.RADAR_SP_HOME_PERSONA @registro = 99999999, @resultados = 2;
SELECT @n = (SELECT COUNT(*) FROM (SELECT registro FROM PORTAL.RADAR_FN_EJECUCION_POBLACION(@eE) EXCEPT SELECT registro FROM @eqT) d)
          + (SELECT COUNT(*) FROM (SELECT registro FROM @eqT EXCEPT SELECT registro FROM PORTAL.RADAR_FN_EJECUCION_POBLACION(@eE)) d);
SELECT @ok = CASE WHEN @n = 0 AND (SELECT COUNT(*) FROM @eqT) = 3 THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' dependientes operativos de Gerente Plaza = su Mi equipo (3, ', @n, ' diferencias)');

-- Dependientes del subdirector = consulta de la jerarquía
EXEC PORTAL.RADAR_SP_EJECUCION_CONGELAR @tipo = 'NOTICIA', @idEstructura = @eSuc, @registroRaiz = 33333555, @usuario = @u, @idEjecucion = @x OUTPUT, @devolver = 0;
INSERT INTO @r EXEC PORTAL.RADAR_SP_CONSULTA_JERARQUIA_CIERRE @idEstructura = @eSuc, @numEmpleado = 33333555, @modo = 'DEPENDIENTES';
SELECT @n = (SELECT COUNT(*) FROM (SELECT registro FROM PORTAL.RADAR_FN_EJECUCION_POBLACION(@x) EXCEPT SELECT CAST(num_empleado AS INT) AS registro FROM @r) d)
          + (SELECT COUNT(*) FROM (SELECT CAST(num_empleado AS INT) AS registro FROM @r EXCEPT SELECT registro FROM PORTAL.RADAR_FN_EJECUCION_POBLACION(@x)) d);
SELECT @ok = CASE WHEN @n = 0 AND (SELECT COUNT(*) FROM @r) = 5 THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' dependientes de Rigoberto = consulta DEPENDIENTES (5, ', @n, ' diferencias)');
SELECT @ok = CASE WHEN (SELECT COUNT(*) FROM PORTAL.RADAR_FN_EJECUCION_POBLACION(@x) WHERE profundidad = 2) = 5 THEN 'OK   ' ELSE 'FALLO' END;
PRINT CONCAT(@ok, ' profundidad = niveles debajo de su subdirección (2)');

-- Raíz por nodo, profundidad máxima y puesto
EXEC PORTAL.RADAR_SP_EJECUCION_CONGELAR @tipo = 'NOTICIA', @idEstructura = @eSuc, @claveNodoRaiz = 'U:S2', @profundidadMax = 1, @usuario = @u, @idEjecucion = @x OUTPUT, @devolver = 0;
SET @n = (SELECT COUNT(*) FROM PORTAL.RADAR_FN_EJECUCION_POBLACION(@x));
EXEC PORTAL.RADAR_SP_EJECUCION_CONGELAR @tipo = 'NOTICIA', @idEstructura = @eSuc, @claveNodoRaiz = 'U:S2', @usuario = @u, @idEjecucion = @x OUTPUT, @devolver = 0;
SET @n2 = (SELECT COUNT(*) FROM PORTAL.RADAR_FN_EJECUCION_POBLACION(@x));
SELECT @ok = CASE WHEN @n = 1 AND @n2 = 6 THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' nodo U:S2: 1 persona a un nivel, 6 en total (', @n, ', ', @n2, ')');
EXEC PORTAL.RADAR_SP_EJECUCION_CONGELAR @tipo = 'NOTICIA', @idEstructura = @eSuc, @clavePuesto = 500559, @usuario = @u, @idEjecucion = @x OUTPUT, @devolver = 0;
SELECT @ok = CASE WHEN (SELECT STRING_AGG(registro, ',') FROM PORTAL.RADAR_FN_EJECUCION_POBLACION(@x)) = '55555556' THEN 'OK   ' ELSE 'FALLO' END;
PRINT CONCAT(@ok, ' filtro por puesto 500559: solo Pedro Ramírez');

-- La población no cambia si la jerarquía cambia después
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_CREAR @idEstructura = @eSuc, @usuario = @u, @manual = 1, @idCarga = @c OUTPUT, @devolver = 0;
INSERT INTO PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA (id_carga, clave_nodo, clave_nodo_padre, nom_nodo, tipo_nodo, nivel, num_empleado, es_titular)
SELECT @c, clave_nodo, CASE clave_nodo WHEN 'P:55555558' THEN 'U:U7' ELSE clave_nodo_padre END, nom_nodo, tipo_nodo, nivel, num_empleado, es_titular
  FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA WHERE id_estructura = @eSuc AND cve_mes = @mes AND activo = 1;
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_VALIDAR @idCarga = @c, @usuario = @u, @devolver = 0;
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_PUBLICAR @idCarga = @c, @usuario = @u, @devolver = 0;
EXEC PORTAL.RADAR_SP_EJECUCION_CONGELAR @tipo = 'NOTICIA', @idEstructura = @eSuc, @registroRaiz = 99999999, @soloOperativos = 1, @usuario = @u, @idEjecucion = @x OUTPUT, @devolver = 0;
SELECT @ok = CASE WHEN EXISTS (SELECT 1 FROM PORTAL.RADAR_FN_EJECUCION_POBLACION(@eE) WHERE registro = 55555558)
                   AND (SELECT COUNT(*) FROM PORTAL.RADAR_FN_EJECUCION_POBLACION(@eE)) = 3
                   AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_FN_EJECUCION_POBLACION(@x) WHERE registro = 55555558)
                   AND (SELECT COUNT(*) FROM PORTAL.RADAR_FN_EJECUCION_POBLACION(@x)) = 2
             THEN 'OK   ' ELSE 'FALLO' END;
PRINT CONCAT(@ok, ' Leticia se movió a Tlalpan: la ejecución congelada la conserva, una nueva ya no');
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_EJECUTAR @idEstructura = @eSuc, @usuario = @u, @devolver = 0;   -- regresa a la plantilla

SET @err = 0;
BEGIN TRY UPDATE PORTAL.RADAR_TD_EJECUCION_USUARIO SET nombre = N'x' WHERE id_ejecucion = @eE; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK; END CATCH;
SET @n = @err; SET @err = 0;
BEGIN TRY DELETE FROM PORTAL.RADAR_TD_EJECUCION_USUARIO WHERE id_ejecucion = @eE; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK; END CATCH;
SELECT @ok = CASE WHEN @n = 50208 AND @err = 50208 AND (SELECT COUNT(*) FROM PORTAL.RADAR_TD_EJECUCION_USUARIO WHERE id_ejecucion = @eE) = 3
             THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' la población no se puede modificar ni borrar (', @n, ', ', @err, ')');

-- Errores
SET @n = (SELECT COUNT(*) FROM PORTAL.RADAR_TB_EJECUCION_NOTICIA);
SET @err = 0; BEGIN TRY EXEC PORTAL.RADAR_SP_EJECUCION_CONGELAR @tipo = 'NOTICIA', @idEstructura = @eSuc, @registroRaiz = 55555558, @usuario = @u, @idEjecucion = @x OUTPUT, @devolver = 0; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH;
SELECT @ok = CASE WHEN @err = 50206 AND (SELECT COUNT(*) FROM PORTAL.RADAR_TB_EJECUCION_NOTICIA) = @n THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' población vacía (ejecutiva sin dependientes): 50206 y no queda ejecución (', @err, ')');
SET @err = 0; BEGIN TRY EXEC PORTAL.RADAR_SP_EJECUCION_CONGELAR @tipo = 'NOTICIA', @idEstructura = @eStaff, @usuario = @u, @idEjecucion = @x OUTPUT, @devolver = 0; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH;
SELECT @ok = CASE WHEN @err = 50206 THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' Staff: su única persona tiene el puesto inactivo, población vacía (', @err, ')');
SET @err = 0; BEGIN TRY EXEC PORTAL.RADAR_SP_EJECUCION_CONGELAR @tipo = 'NOTICIA', @idEstructura = @eSuc, @claveNodoRaiz = 'U:X99', @usuario = @u, @idEjecucion = @x OUTPUT, @devolver = 0; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH;
SET @n = @err;
SET @err = 0; BEGIN TRY EXEC PORTAL.RADAR_SP_EJECUCION_CONGELAR @tipo = 'ENCUESTA', @idVersion = 999999, @idEstructura = @eSuc, @usuario = @u, @idEjecucion = @x OUTPUT, @devolver = 0; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH;
SET @n2 = @err;
SET @err = 0; BEGIN TRY EXEC PORTAL.RADAR_SP_EJECUCION_CONGELAR @tipo = 'OTRO', @idEstructura = @eSuc, @usuario = @u, @idEjecucion = @x OUTPUT, @devolver = 0; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH;
SELECT @ok = CASE WHEN @n = 50204 AND @n2 = 50205 AND @err = 50200 THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' raíz inexistente, versión de encuesta inexistente y tipo inválido (', @n, ', ', @n2, ', ', @err, ')');
SET @err = 0; BEGIN TRY EXEC PORTAL.RADAR_SP_EJECUCION_CONGELAR @tipo = 'NOTICIA', @idEstructura = @eSuc, @cveMes = 190001, @usuario = @u, @idEjecucion = @x OUTPUT, @devolver = 0; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH;
SELECT @ok = CASE WHEN @err = 50201 THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' mes sin jerarquía publicada: 50201 (', @err, ')');
UPDATE PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA SET fec_act = fec_act WHERE id_estructura = @eSuc AND cve_mes = @mes AND clave_nodo = 'R';
SET @err = 0; BEGIN TRY EXEC PORTAL.RADAR_SP_EJECUCION_CONGELAR @tipo = 'NOTICIA', @idEstructura = @eSuc, @usuario = @u, @idEjecucion = @x OUTPUT, @devolver = 0; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH;
INSERT INTO @ctl EXEC PORTAL.RADAR_SP_CONTROLA_ACTUALIZACION_CIERRE;
SELECT @ok = CASE WHEN @err = 50202 THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' cierre SUCIA: no congela (', @err, ')');
WAITFOR DELAY '00:00:00.010';
UPDATE PORTAL.RADAR_TC_EMPLEADO_PLANTILLA SET fec_act = SYSDATETIME() WHERE registro = 55555557 AND id_estructura = @eSuc AND activo = 1;
SET @err = 0; BEGIN TRY EXEC PORTAL.RADAR_SP_EJECUCION_CONGELAR @tipo = 'NOTICIA', @idEstructura = @eSuc, @usuario = @u, @idEjecucion = @x OUTPUT, @devolver = 0; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH;
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_EJECUTAR @idEstructura = @eSuc, @usuario = @u, @devolver = 0;
SELECT @ok = CASE WHEN @err = 50203 THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' plantilla más nueva que la jerarquía: pide regenerarla (', @err, ')');

-- PoblacionObjetivo con dos ejecuciones de la misma encuesta, cancelar y depurar
EXEC PORTAL.RADAR_SP_EJECUCION_CONGELAR @tipo = 'ENCUESTA', @idVersion = 6, @idEstructura = @eSuc, @registroRaiz = 77777777, @usuario = @u, @idEjecucion = @eB OUTPUT, @devolver = 0;
SET @n = (SELECT PoblacionObjetivo FROM portal.capturadinamica_tp_encuestaversion WHERE IdVersion = 6);
EXEC PORTAL.RADAR_SP_EJECUCION_CANCELAR @idEjecucion = @eA, @usuario = @u, @motivo = N'prueba';
SET @n2 = (SELECT PoblacionObjetivo FROM portal.capturadinamica_tp_encuestaversion WHERE IdVersion = 6);
SELECT @ok = CASE WHEN @n = 10 AND @n2 = 1 AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_FN_EJECUCION_POBLACION(@eA))
                   AND (SELECT COUNT(*) FROM PORTAL.RADAR_TD_EJECUCION_USUARIO WHERE id_ejecucion = @eA) = 10
             THEN 'OK   ' ELSE 'FALLO' END;
PRINT CONCAT(@ok, ' cancelar: ya no da población, la lista queda y PoblacionObjetivo baja a la otra ejecución (', @n, ' → ', @n2, ')');
DELETE FROM @av; INSERT INTO @av EXEC PORTAL.RADAR_SP_EJECUCION_AVANCE @idEjecucion = @eB, @resultados = 1;
SELECT @ok = CASE WHEN total_usuarios = 1 AND contestaron = 0 AND fuera_poblacion = 4 THEN 'OK   ' ELSE 'FALLO' END FROM @av;
PRINT CONCAT(@ok, ' avance del equipo de Laura: Mario falta, 4 respuestas son de fuera de la población');
SET @err = 0; BEGIN TRY EXEC PORTAL.RADAR_SP_EJECUCION_AVANCE @idEjecucion = @eE, @resultados = 1; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH;
SET @n = @err;
SET @err = 0; BEGIN TRY EXEC PORTAL.RADAR_SP_EJECUCION_CANCELAR @idEjecucion = @eA, @usuario = @u; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH;
SELECT @ok = CASE WHEN @n = 50207 AND @err = 50207 THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' avance de una noticia y doble cancelación: 50207 (', @n, ', ', @err, ')');
SET @err = 0; BEGIN TRY EXEC PORTAL.RADAR_SP_EJECUCION_DEPURAR @idEjecucion = @eB, @devolver = 0; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH;
EXEC PORTAL.RADAR_SP_EJECUCION_DEPURAR @idEjecucion = @eA, @devolver = 0;
SELECT @ok = CASE WHEN @err = 50209 AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TB_EJECUCION_NOTICIA WHERE id_ejecucion = @eA)
                   AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TD_EJECUCION_USUARIO WHERE id_ejecucion = @eA)
                   AND EXISTS (SELECT 1 FROM PORTAL.RADAR_TB_EJECUCION_NOTICIA WHERE id_ejecucion = @eB)
                   AND CAST(SESSION_CONTEXT(N'RADAR_EJECUCION_DEPURA') AS INT) IS NULL
             THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' depurar: una congelada no se borra (', @err, '); la cancelada sí, con su población');

-- Deja todo como estaba: sin ejecuciones de esta prueba y la PoblacionObjetivo original
UPDATE PORTAL.RADAR_TB_EJECUCION_NOTICIA SET estado = 'CANCELADA' WHERE usr_crea = @u;
WHILE EXISTS (SELECT 1 FROM PORTAL.RADAR_TB_EJECUCION_NOTICIA WHERE usr_crea = @u)
BEGIN
    SET @x = (SELECT MIN(id_ejecucion) FROM PORTAL.RADAR_TB_EJECUCION_NOTICIA WHERE usr_crea = @u);
    EXEC PORTAL.RADAR_SP_EJECUCION_DEPURAR @idEjecucion = @x, @devolver = 0;
END;
UPDATE portal.capturadinamica_tp_encuestaversion SET PoblacionObjetivo = @pobAnt WHERE IdVersion = 6;
SELECT @ok = CASE WHEN PORTAL.RADAR_FN_JERARQUIA_VIGENTE(@eSuc) = @mes THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' al terminar, la jerarquía de Sucursales vuelve a estar vigente');
GO

--------------------------------------------------------------------------------
PRINT '--- 11. Pantalla de administración (script 20): mover a mano, vista previa e interruptor';
DECLARE @u VARCHAR(50) = 'prueba_jerarquia', @ok VARCHAR(5), @err INT, @n INT, @n2 INT, @c BIGINT, @estado VARCHAR(15),
        @mes INT = YEAR(GETDATE()) * 100 + MONTH(GETDATE());
DECLARE @eSuc BIGINT = (SELECT id_estructura FROM PORTAL.RADAR_TC_ESTRUCTURA WHERE clave_estructura = 'SUCURSALES');
DECLARE @sim TABLE (registro BIGINT, nombre NVARCHAR(200), clave_puesto BIGINT, clave_unidad VARCHAR(60), nom_unidad NVARCHAR(200),
                    es_titular BIT, profundidad INT);
DECLARE @r TABLE (cve_mes INT, id_nodo BIGINT, clave_nodo VARCHAR(60), nom_nodo NVARCHAR(200), tipo_nodo CHAR(1),
                  num_empleado BIGINT, es_titular BIT, nivel INT, distancia INT, clave_unidad VARCHAR(60), nom_unidad NVARCHAR(200));

-- Vista previa: la misma lista que congelaría, sin crear la ejecución
SET @n = (SELECT COUNT(*) FROM PORTAL.RADAR_TB_EJECUCION_NOTICIA);
INSERT INTO @sim EXEC PORTAL.RADAR_SP_EJECUCION_CONGELAR @tipo = 'ENCUESTA', @idVersion = 6, @idEstructura = @eSuc,
     @registroRaiz = 99999999, @soloOperativos = 1, @usuario = @u, @simular = 1;
SELECT @ok = CASE WHEN (SELECT COUNT(*) FROM @sim) = 3 AND (SELECT COUNT(*) FROM PORTAL.RADAR_TB_EJECUCION_NOTICIA) = @n
                   AND EXISTS (SELECT 1 FROM @sim WHERE registro = 55555558)
             THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' vista previa: 3 personas del Gerente Plaza y no se crea ejecución');

-- Mover: deja una carga VALIDADA con una transferencia; no cambia nada hasta publicar
EXEC PORTAL.RADAR_SP_JERARQUIA_ADM_MOVER @idEstructura = @eSuc, @claveNodo = 'P:55555558', @claveNuevoPadre = 'U:U7',
     @usuario = @u, @idCarga = @c OUTPUT, @devolver = 0;
SELECT @estado = estado, @n = total_transferencias, @n2 = total_altas + total_cambios + total_bajas + total_errores
  FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA WHERE id_carga = @c;
SELECT @ok = CASE WHEN @estado = 'VALIDADA' AND @n = 1 AND @n2 = 0
                   AND (SELECT clave_nodo_padre FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA
                         WHERE id_estructura = @eSuc AND cve_mes = @mes AND clave_nodo = 'P:55555558') = 'U:U3'
             THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' mover: carga ', @estado, ' con 1 transferencia; lo publicado sigue igual');
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_PUBLICAR @idCarga = @c, @usuario = @u, @devolver = 0;
INSERT INTO @r EXEC PORTAL.RADAR_SP_CONSULTA_JERARQUIA_CIERRE @idEstructura = @eSuc, @numEmpleado = 55555558, @modo = 'SUPERIORES';
SELECT @ok = CASE WHEN (SELECT TOP 1 clave_unidad FROM @r ORDER BY distancia) = 'U:U7' THEN 'OK   ' ELSE 'FALLO' END;
PRINT CONCAT(@ok, ' publicado: Leticia ya cuelga de Tlalpan');
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_EJECUTAR @idEstructura = @eSuc, @usuario = @u, @devolver = 0;   -- regresa a la plantilla

-- Errores de mover
SET @err = 0; BEGIN TRY EXEC PORTAL.RADAR_SP_JERARQUIA_ADM_MOVER @idEstructura = @eSuc, @claveNodo = 'R', @claveNuevoPadre = 'U:U7', @usuario = @u, @devolver = 0; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH;
SET @n = @err;
SET @err = 0; BEGIN TRY EXEC PORTAL.RADAR_SP_JERARQUIA_ADM_MOVER @idEstructura = @eSuc, @claveNodo = 'P:55555558', @claveNuevoPadre = 'P:99999999', @usuario = @u, @devolver = 0; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH;
SET @n2 = @err;
SET @err = 0; BEGIN TRY EXEC PORTAL.RADAR_SP_JERARQUIA_ADM_MOVER @idEstructura = @eSuc, @claveNodo = 'U:S2', @claveNuevoPadre = 'U:U3', @usuario = @u, @devolver = 0; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH;
SELECT @ok = CASE WHEN @n = 50211 AND @n2 = 50212 AND @err = 50213 THEN 'OK   ' ELSE 'FALLO' END;
PRINT CONCAT(@ok, ' no se mueve la raíz, no se cuelga de una persona ni de un descendiente (', @n, ', ', @n2, ', ', @err, ')');
SET @err = 0; BEGIN TRY EXEC PORTAL.RADAR_SP_JERARQUIA_ADM_MOVER @idEstructura = @eSuc, @claveNodo = 'P:55555558', @claveNuevoPadre = 'U:U3', @usuario = @u, @devolver = 0; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH;
SELECT @ok = CASE WHEN @err = 50213 THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' mover a donde ya cuelga: 50213 (', @err, ')');

-- Interruptor: apagado, Mi equipo usa la plantilla; encendido, la jerarquía
EXEC PORTAL.RADAR_SP_JERARQUIA_ADM_USA @idEstructura = @eSuc, @usa = 0, @usuario = @u;
SET @n = (SELECT CAST(usa_jerarquia AS INT) FROM PORTAL.RADAR_TC_ESTRUCTURA WHERE id_estructura = @eSuc);
EXEC PORTAL.RADAR_SP_JERARQUIA_ADM_USA @idEstructura = @eSuc, @usa = 1, @usuario = @u;
SELECT @ok = CASE WHEN @n = 0 AND (SELECT usa_jerarquia FROM PORTAL.RADAR_TC_ESTRUCTURA WHERE id_estructura = @eSuc) = 1
                   AND PORTAL.RADAR_FN_JERARQUIA_VIGENTE(@eSuc) = @mes
             THEN 'OK   ' ELSE 'FALLO' END; PRINT CONCAT(@ok, ' interruptor: se apaga y se vuelve a encender');

-- Las cargas manuales de esta prueba quedan en el historial (como cualquier cambio publicado)
GO
