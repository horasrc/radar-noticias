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
