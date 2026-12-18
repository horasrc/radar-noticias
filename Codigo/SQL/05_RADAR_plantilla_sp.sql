--=============================================================================
-- RADAR · Sección 10 · Plantilla, estructuras, staff y emulación
-- 05 - Funciones y procedimientos almacenados
--
--   Perfil y catálogos
--     RADAR_SP_PLANTILLA_CATALOGOS      estructuras, niveles y puestos por estructura
--     RADAR_SP_PLANTILLA_PERFIL         estructuras de una persona (10.3) y si puede emular
--   Emulación (10.4, 10.8)
--     RADAR_FN_EMULACION_REGLAS         reglas vigentes que incluyen a una persona como "quién"
--     RADAR_FN_EMULACION_PERMITIDOS     a quién puede emular una persona (y con qué regla)
--     RADAR_SP_EMULACION_BUSCAR         selector "Ver como" (RN-21): solo personas permitidas
--     RADAR_SP_EMULACION_VALIDAR        revalida en cada petición (RN-14, RN-19, RN-23)
--     RADAR_SP_EMULACION_INICIAR        valida y abre la bitácora (RN-18, RN-22)
--     RADAR_SP_EMULACION_TERMINAR       cierra la bitácora
--     RADAR_SP_BITACORA_CONSULTA        P5 · consulta de la bitácora
--   Permisos (P5)
--     RADAR_SP_PERMISO_LISTA / _GUARDAR / _DESACTIVAR / _PROBAR
--   Cargas de plantilla y cartera (P6, 10.9)
--     RADAR_FN_STG_PLANTILLA / RADAR_FN_STG_CARTERA   filas de paso ya convertidas
--     RADAR_SP_CARGA_CREAR / _VALIDAR / _DETALLE / _ERRORES / _APLICAR / _CANCELAR / _HISTORIAL
--
-- El ETL semanal y la carga manual usan los mismos SP:
--   CARGA_CREAR -> llenar la tabla de paso con id_carga -> CARGA_VALIDAR -> CARGA_APLICAR.
--
-- Errores de negocio: THROW 50020..50059 con el mensaje para el usuario.
-- Requiere 03_RADAR_plantilla_tablas.sql.
--=============================================================================

-- USE [INT_COMER]
-- GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

--=============================================================================
-- Catálogos (P1, P5, P6)
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_PLANTILLA_CATALOGOS]
AS
BEGIN
    SET NOCOUNT ON;

    SELECT id_estructura, clave_estructura, nombre_estructura, posicion, es_staff
      FROM PORTAL.RADAR_TC_ESTRUCTURA WITH (NOLOCK) WHERE activo = 1 ORDER BY posicion, nombre_estructura;

    SELECT id_nivel, clave_nivel, nombre_nivel, orden
      FROM PORTAL.RADAR_TC_NIVEL WITH (NOLOCK) WHERE activo = 1 ORDER BY orden;

    SELECT ep.id_estructura, ep.clave_puesto, ep.nombre_puesto, ep.id_nivel, ep.posicion
      FROM PORTAL.RADAR_TC_ESTRUCTURA_PUESTO ep WITH (NOLOCK)
     WHERE ep.activo = 1
     ORDER BY ep.id_estructura, ep.posicion;
END;
GO

--=============================================================================
-- Reglas de emulación vigentes que incluyen a @registroReal como "quién".
--   Las de tipo registro aplican aunque la persona no esté en la plantilla.
--   q_* = datos de la fila de plantilla que habilita la regla (para "solo su línea").
--=============================================================================
CREATE OR ALTER FUNCTION [PORTAL].[RADAR_FN_EMULACION_REGLAS] (@registroReal INT)
RETURNS TABLE
AS
RETURN
    WITH quien AS (
        SELECT p.registro, p.clave_puesto, e.clave_estructura,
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
           q.clave_sucursal AS q_sucursal, q.orden_nivel AS q_orden_nivel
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
--   Una fila por persona-estructura-regla que lo permite.
--   "Solo su línea": misma divisional / subdirección / sucursal según el nivel
--   del puesto con el que la regla lo incluye (Nacional = cualquiera).
--   El 18 vuelve a crear esta función y RADAR_FN_EMULACION_REGLAS para que "solo su línea" use la
--   jerarquía (script 17): si vuelves a ejecutar este, ejecuta después el 11 y el 18.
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
       AND (r.solo_su_linea = 0
            OR r.q_orden_nivel = 1
            OR (r.q_orden_nivel = 2 AND o.clave_divisional   = r.q_divisional)
            OR (r.q_orden_nivel = 3 AND o.clave_subdireccion = r.q_subdireccion)
            OR (r.q_orden_nivel = 4 AND o.clave_sucursal     = r.q_sucursal))
     WHERE o.activo = 1
       AND o.registro <> @registroReal
       AND (@registroObjetivo IS NULL OR o.registro = @registroObjetivo);
GO

--=============================================================================
-- Perfil de una persona (10.3)
--   RS1: una fila por estructura vigente, ordenadas por posición (la primera es la de entrada).
--   RS2: puede_emular (tiene al menos una regla vigente como "quién").
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_PLANTILLA_PERFIL]
    @registro INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT p.registro, p.nombre, p.id_estructura, e.clave_estructura, e.nombre_estructura, e.posicion,
           CAST(CASE WHEN p.es_staff = 1 OR e.es_staff = 1 THEN 1 ELSE 0 END AS BIT) AS es_staff,
           p.clave_puesto, COALESCE(ep.nombre_puesto, pu.nombre_puesto) AS nombre_puesto,
           ep.id_nivel, n.nombre_nivel,
           p.clave_divisional, p.divisional, p.clave_subdireccion, p.subdireccion,
           p.clave_sucursal, p.sucursal, p.cencos, p.clave_promotor
      FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA p WITH (NOLOCK)
      JOIN PORTAL.RADAR_TC_ESTRUCTURA e WITH (NOLOCK) ON e.id_estructura = p.id_estructura
      LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA_PUESTO ep WITH (NOLOCK)
             ON ep.id_estructura = p.id_estructura AND ep.clave_puesto = p.clave_puesto AND ep.activo = 1
      LEFT JOIN PORTAL.RADAR_TC_NIVEL n WITH (NOLOCK) ON n.id_nivel = ep.id_nivel
      OUTER APPLY (SELECT TOP (1) cp.nombre_puesto FROM PORTAL.RADAR_TC_ESTRUCTURA_PUESTO cp WITH (NOLOCK)
                    WHERE cp.clave_puesto = p.clave_puesto ORDER BY cp.activo DESC, cp.id_estructura_puesto) pu
     WHERE p.activo = 1 AND p.registro = @registro
     ORDER BY e.posicion, e.nombre_estructura;

    SELECT CAST(CASE WHEN EXISTS (SELECT 1 FROM PORTAL.RADAR_FN_EMULACION_REGLAS(@registro)) THEN 1 ELSE 0 END AS BIT) AS puede_emular;
END;
GO

--=============================================================================
-- Selector "Ver como" (10.4, RN-21)
--   Desde 3 caracteres; por registro, nombre, clave de promotor o sucursal;
--   máximo 20; filtros opcionales por estructura y nivel.
--   El administrador (D12) ve a cualquiera; los demás, solo a los permitidos.
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_EMULACION_BUSCAR]
    @registroReal INT,
    @esAdmin      BIT,
    @texto        NVARCHAR(100),
    @idEstructura BIGINT = NULL,
    @idNivel      BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @texto = LTRIM(RTRIM(ISNULL(@texto, N'')));

    DECLARE @patron NVARCHAR(120) = REPLACE(REPLACE(REPLACE(@texto, N'[', N'[[]'), N'%', N'[%]'), N'_', N'[_]');

    SELECT TOP (20)
           p.registro, p.nombre, p.id_estructura, e.nombre_estructura,
           p.clave_puesto, COALESCE(ep.nombre_puesto, pu.nombre_puesto) AS nombre_puesto,
           ep.id_nivel, n.nombre_nivel, p.clave_sucursal, p.sucursal, p.cencos, p.clave_promotor
      FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA p WITH (NOLOCK)
      JOIN PORTAL.RADAR_TC_ESTRUCTURA e WITH (NOLOCK) ON e.id_estructura = p.id_estructura
      LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA_PUESTO ep WITH (NOLOCK)
             ON ep.id_estructura = p.id_estructura AND ep.clave_puesto = p.clave_puesto AND ep.activo = 1
      LEFT JOIN PORTAL.RADAR_TC_NIVEL n WITH (NOLOCK) ON n.id_nivel = ep.id_nivel
      OUTER APPLY (SELECT TOP (1) cp.nombre_puesto FROM PORTAL.RADAR_TC_ESTRUCTURA_PUESTO cp WITH (NOLOCK)
                    WHERE cp.clave_puesto = p.clave_puesto ORDER BY cp.activo DESC, cp.id_estructura_puesto) pu
     WHERE p.activo = 1
       AND LEN(@texto) >= 3
       AND p.registro <> ISNULL(@registroReal, -1)
       AND (@idEstructura IS NULL OR p.id_estructura = @idEstructura)
       AND (@idNivel IS NULL OR ep.id_nivel = @idNivel)
       AND (   CONVERT(NVARCHAR(20), p.registro) LIKE @patron + N'%'
            OR p.nombre COLLATE Latin1_General_CI_AI LIKE N'%' + @patron + N'%'
            OR p.clave_promotor LIKE @patron + N'%'
            OR p.clave_sucursal = @texto
            OR p.sucursal COLLATE Latin1_General_CI_AI LIKE N'%' + @patron + N'%')
       AND (@esAdmin = 1 OR EXISTS (
               SELECT 1 FROM PORTAL.RADAR_FN_EMULACION_PERMITIDOS(@registroReal, p.registro) x
                WHERE x.id_estructura = p.id_estructura))
     ORDER BY p.nombre, e.posicion;
END;
GO

--=============================================================================
-- Valida una emulación (RN-14, RN-19, RN-23) · función en línea
--   La comparten EMULACION_VALIDAR, EMULACION_INICIAR y PERMISO_PROBAR, así
--   "Probar permiso" responde exactamente lo mismo que el comportamiento real.
--   La emulación siempre parte del usuario real (@registroReal), nunca en cadena.
--   Una fila: permitido, id_permiso, id_estructura (la pedida o la de menor posición), mensaje.
--=============================================================================
CREATE OR ALTER FUNCTION [PORTAL].[RADAR_FN_EMULACION_VALIDAR]
    (@registroReal INT, @esAdmin BIT, @registroEmulado INT, @idEstructura BIGINT)
RETURNS TABLE
AS
RETURN
    WITH obj AS (
        SELECT p.id_estructura, e.posicion
          FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA p
          JOIN PORTAL.RADAR_TC_ESTRUCTURA e ON e.id_estructura = p.id_estructura
         WHERE p.activo = 1 AND p.registro = @registroEmulado
           AND (@idEstructura IS NULL OR p.id_estructura = @idEstructura)
    ),
    perm AS (
        SELECT x.id_estructura, MIN(x.id_permiso) AS id_permiso
          FROM PORTAL.RADAR_FN_EMULACION_PERMITIDOS(@registroReal, @registroEmulado) x
         GROUP BY x.id_estructura
    ),
    cand AS (
        SELECT o.id_estructura, o.posicion, pm.id_permiso,
               CASE WHEN @esAdmin = 1 OR pm.id_estructura IS NOT NULL THEN 1 ELSE 0 END AS ok
          FROM obj o LEFT JOIN perm pm ON pm.id_estructura = o.id_estructura
    )
    SELECT CAST(CASE WHEN NOT EXISTS (SELECT 1 FROM obj) THEN 0
                     WHEN @registroEmulado = @registroReal THEN 0
                     WHEN EXISTS (SELECT 1 FROM cand WHERE ok = 1) THEN 1
                     ELSE 0 END AS BIT) AS permitido,
           CASE WHEN @esAdmin = 1 OR @registroEmulado = @registroReal THEN NULL
                ELSE (SELECT TOP (1) id_permiso FROM cand WHERE ok = 1 ORDER BY posicion) END AS id_permiso,
           CASE WHEN @registroEmulado = @registroReal THEN NULL
                ELSE (SELECT TOP (1) id_estructura FROM cand WHERE ok = 1 ORDER BY posicion) END AS id_estructura,
           CAST(CASE WHEN NOT EXISTS (SELECT 1 FROM obj) THEN N'La persona ya no está en la plantilla vigente.'
                     WHEN @registroEmulado = @registroReal THEN N'No puedes ver como tú mismo.'
                     WHEN EXISTS (SELECT 1 FROM cand WHERE ok = 1) THEN NULL
                     ELSE N'No tienes un permiso vigente para ver como esta persona.' END AS NVARCHAR(300)) AS mensaje;
GO

CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_EMULACION_VALIDAR]
    @registroReal     INT,
    @esAdmin          BIT,
    @registroEmulado  INT,
    @idEstructura     BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SELECT permitido, id_permiso, id_estructura, mensaje
      FROM PORTAL.RADAR_FN_EMULACION_VALIDAR(@registroReal, @esAdmin, @registroEmulado, @idEstructura);
END;
GO

--=============================================================================
-- Inicia una emulación (RN-14, RN-18, RN-19, RN-22)
--   Cierra la emulación abierta anterior del mismo usuario real.
--   La vista previa del editor (origen 'vista_previa', RN-20) queda en bitácora ya cerrada.
--   Una fila: id_bitacora, id_permiso y el perfil del emulado en la estructura elegida.
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_EMULACION_INICIAR]
    @registroReal     INT,
    @usuarioReal      VARCHAR(50),
    @esAdmin          BIT,
    @registroEmulado  INT,
    @idEstructura     BIGINT = NULL,
    @origen           VARCHAR(15) = 'portal',
    @ip               VARCHAR(45) = NULL,
    @pagina           NVARCHAR(300) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @permitido BIT, @idPermiso BIGINT, @idEst BIGINT, @mensaje NVARCHAR(300), @idBitacora BIGINT;
    SELECT @permitido = permitido, @idPermiso = id_permiso, @idEst = id_estructura, @mensaje = mensaje
      FROM PORTAL.RADAR_FN_EMULACION_VALIDAR(@registroReal, @esAdmin, @registroEmulado, @idEstructura);

    IF ISNULL(@permitido, 0) = 0
        THROW 50030, @mensaje, 1;

    BEGIN TRANSACTION;

    IF @origen = 'portal'
        UPDATE PORTAL.RADAR_TC_BITACORA_EMULACION
           SET fec_fin = GETDATE(), motivo_fin = 'nueva'
         WHERE usuario_real = @usuarioReal AND origen = 'portal' AND fec_fin IS NULL;

    INSERT INTO PORTAL.RADAR_TC_BITACORA_EMULACION
        (registro_real, usuario_real, registro_emulado, id_estructura, id_permiso, es_administrador,
         origen, fec_inicio, fec_fin, motivo_fin, ip, pagina, fec_crea, usr_crea)
    VALUES
        (@registroReal, @usuarioReal, @registroEmulado, @idEst, @idPermiso, @esAdmin,
         @origen, GETDATE(),
         CASE WHEN @origen = 'vista_previa' THEN GETDATE() END,      -- la vista previa es un solo vistazo
         CASE WHEN @origen = 'vista_previa' THEN 'usuario' END,
         @ip, @pagina, GETDATE(), @usuarioReal);

    SET @idBitacora = SCOPE_IDENTITY();
    COMMIT TRANSACTION;

    SELECT @idBitacora AS id_bitacora, @idPermiso AS id_permiso,
           p.registro, p.nombre, p.id_estructura, e.nombre_estructura,
           p.clave_puesto, COALESCE(ep.nombre_puesto, pu.nombre_puesto) AS nombre_puesto, ep.id_nivel,
           p.clave_sucursal, p.sucursal, p.cencos
      FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA p
      JOIN PORTAL.RADAR_TC_ESTRUCTURA e ON e.id_estructura = p.id_estructura
      LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA_PUESTO ep
             ON ep.id_estructura = p.id_estructura AND ep.clave_puesto = p.clave_puesto AND ep.activo = 1
      OUTER APPLY (SELECT TOP (1) cp.nombre_puesto FROM PORTAL.RADAR_TC_ESTRUCTURA_PUESTO cp WITH (NOLOCK)
                    WHERE cp.clave_puesto = p.clave_puesto ORDER BY cp.activo DESC, cp.id_estructura_puesto) pu
     WHERE p.activo = 1 AND p.registro = @registroEmulado AND p.id_estructura = @idEst;
END;
GO

CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_EMULACION_TERMINAR]
    @idBitacora BIGINT,
    @motivo     VARCHAR(15) = 'usuario'
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE PORTAL.RADAR_TC_BITACORA_EMULACION
       SET fec_fin = GETDATE(), motivo_fin = @motivo
     WHERE id_bitacora = @idBitacora AND fec_fin IS NULL;
    SELECT CAST(@@ROWCOUNT AS INT) AS cerradas;
END;
GO

--=============================================================================
-- P5 · Bitácora de emulación (fecha, persona real o emulada; máximo 5,000 filas)
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_BITACORA_CONSULTA]
    @desde            DATE = NULL,
    @hasta            DATE = NULL,
    @real             NVARCHAR(50) = NULL,     -- registro o usuario de quien emuló
    @registroEmulado  INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @desde = ISNULL(@desde, DATEADD(DAY, -30, CAST(GETDATE() AS DATE)));
    SET @hasta = ISNULL(@hasta, CAST(GETDATE() AS DATE));
    SET @real = NULLIF(LTRIM(RTRIM(@real)), N'');

    SELECT TOP (5000)
           b.id_bitacora, b.fec_inicio, b.fec_fin, b.motivo_fin,
           DATEDIFF(SECOND, b.fec_inicio, ISNULL(b.fec_fin, GETDATE())) AS segundos,
           b.registro_real, b.usuario_real, pr.nombre AS nombre_real,
           b.registro_emulado, pe.nombre AS nombre_emulado,
           e.nombre_estructura, b.id_permiso, b.es_administrador, b.origen, b.ip, b.pagina
      FROM PORTAL.RADAR_TC_BITACORA_EMULACION b WITH (NOLOCK)
      LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA e WITH (NOLOCK) ON e.id_estructura = b.id_estructura
      OUTER APPLY (SELECT TOP (1) x.nombre FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA x WITH (NOLOCK)
                    WHERE x.registro = b.registro_real ORDER BY x.activo DESC, x.fec_act DESC) pr
      OUTER APPLY (SELECT TOP (1) x.nombre FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA x WITH (NOLOCK)
                    WHERE x.registro = b.registro_emulado ORDER BY x.activo DESC, x.fec_act DESC) pe
     WHERE b.fec_inicio >= @desde AND b.fec_inicio < DATEADD(DAY, 1, @hasta)
       AND (@real IS NULL OR b.usuario_real = @real OR CONVERT(NVARCHAR(20), b.registro_real) = @real)
       AND (@registroEmulado IS NULL OR b.registro_emulado = @registroEmulado)
     ORDER BY b.fec_inicio DESC;
END;
GO

--=============================================================================
-- P5 · Permisos
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_PERMISO_LISTA]
    @estado     VARCHAR(10) = NULL,    -- NULL/todas | vigentes | vencidas
    @quienTipo  VARCHAR(15) = NULL,
    @idEstructura BIGINT = NULL        -- estructura del "a quién"
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @hoy DATETIME2 = GETDATE();

    ;WITH r AS (
        SELECT p.*,
               CASE WHEN p.activo = 0 THEN 'Inactiva'
                    WHEN p.fec_ini > @hoy THEN 'Programada'
                    WHEN ISNULL(p.fec_fin, '2999-12-31') < @hoy THEN 'Vencida'
                    ELSE 'Vigente' END AS estado
          FROM PORTAL.RADAR_TC_PERMISO_EMULACION p WITH (NOLOCK)
    )
    SELECT r.id_permiso, r.quien_tipo, r.quien_valor,
           CASE r.quien_tipo
                WHEN 'staff'      THEN N'Todo el staff'
                WHEN 'registro'   THEN CONCAT(N'Registro ', r.quien_valor, ISNULL(N' · ' + qp.nombre, N''))
                WHEN 'puesto'     THEN CONCAT(N'Puesto ', r.quien_valor, ISNULL(N' · ' + qpu.nombre_puesto, N''))
                WHEN 'estructura' THEN CONCAT(N'Estructura ', ISNULL(qe.nombre_estructura, r.quien_valor))
           END AS quien_descripcion,
           r.obj_id_estructura, oe.nombre_estructura AS obj_estructura,
           r.obj_id_nivel, onv.nombre_nivel AS obj_nivel,
           r.obj_clave_puesto, r.obj_clave_divisional, r.obj_clave_subdireccion, r.obj_clave_sucursal,
           r.obj_registro, op.nombre AS obj_nombre, r.solo_su_linea,
           NULLIF(CONCAT_WS(N' · ',
                oe.nombre_estructura,
                N'nivel ' + onv.nombre_nivel,
                N'puesto ' + CONVERT(NVARCHAR(20), r.obj_clave_puesto),
                N'divisional ' + r.obj_clave_divisional,
                N'subdirección ' + r.obj_clave_subdireccion,
                N'sucursal ' + r.obj_clave_sucursal,
                N'registro ' + CONVERT(NVARCHAR(20), r.obj_registro) + ISNULL(N' (' + op.nombre + N')', N''),
                CASE WHEN r.solo_su_linea = 1 THEN N'solo su línea' END), N'') AS obj_descripcion,
           r.motivo, r.autorizado_por, r.fec_ini, r.fec_fin, r.activo, r.estado, r.fec_crea
      FROM r
      LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA qe WITH (NOLOCK) ON r.quien_tipo = 'estructura' AND qe.clave_estructura = r.quien_valor
      OUTER APPLY (SELECT TOP (1) cp.nombre_puesto FROM PORTAL.RADAR_TC_ESTRUCTURA_PUESTO cp WITH (NOLOCK)
                    WHERE r.quien_tipo = 'puesto' AND CONVERT(VARCHAR(30), cp.clave_puesto) = r.quien_valor ORDER BY cp.activo DESC, cp.id_estructura_puesto) qpu
      OUTER APPLY (SELECT TOP (1) x.nombre FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA x WITH (NOLOCK)
                    WHERE r.quien_tipo = 'registro' AND CONVERT(VARCHAR(30), x.registro) = r.quien_valor AND x.activo = 1) qp
      LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA oe WITH (NOLOCK) ON oe.id_estructura = r.obj_id_estructura
      LEFT JOIN PORTAL.RADAR_TC_NIVEL onv WITH (NOLOCK) ON onv.id_nivel = r.obj_id_nivel
      OUTER APPLY (SELECT TOP (1) x.nombre FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA x WITH (NOLOCK)
                    WHERE x.registro = r.obj_registro AND x.activo = 1) op
     WHERE (@estado IS NULL OR @estado = 'todas'
            OR (@estado = 'vigentes' AND r.estado IN ('Vigente', 'Programada'))
            OR (@estado = 'vencidas' AND r.estado IN ('Vencida', 'Inactiva')))
       AND (@quienTipo IS NULL OR r.quien_tipo = @quienTipo)
       AND (@idEstructura IS NULL OR r.obj_id_estructura = @idEstructura)
     ORDER BY CASE r.estado WHEN 'Vigente' THEN 1 WHEN 'Programada' THEN 2 ELSE 3 END, r.fec_crea DESC;
END;
GO

CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_PERMISO_GUARDAR]
    @quienTipo             VARCHAR(15),
    @quienValor            VARCHAR(30) = NULL,
    @objIdEstructura       BIGINT = NULL,
    @objIdNivel            BIGINT = NULL,
    @objClavePuesto        INT = NULL,
    @objClaveDivisional    VARCHAR(20) = NULL,
    @objClaveSubdireccion  VARCHAR(20) = NULL,
    @objClaveSucursal      VARCHAR(20) = NULL,
    @objRegistro           INT = NULL,
    @soloSuLinea           BIT = 0,
    @fecIni                DATETIME2 = NULL,
    @fecFin                DATETIME2 = NULL,
    @motivo                NVARCHAR(500),
    @usuario               VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @msg NVARCHAR(400);

    SET @quienTipo = LOWER(LTRIM(RTRIM(ISNULL(@quienTipo, ''))));
    SET @quienValor = NULLIF(LTRIM(RTRIM(@quienValor)), '');
    SET @motivo = LTRIM(RTRIM(ISNULL(@motivo, N'')));
    SET @objClaveDivisional = NULLIF(LTRIM(RTRIM(@objClaveDivisional)), '');
    SET @objClaveSubdireccion = NULLIF(LTRIM(RTRIM(@objClaveSubdireccion)), '');
    SET @objClaveSucursal = NULLIF(LTRIM(RTRIM(@objClaveSucursal)), '');
    SET @fecIni = ISNULL(@fecIni, CAST(CAST(GETDATE() AS DATE) AS DATETIME2));
    SET @fecFin = ISNULL(@fecFin, '2999-12-31');

    IF @quienTipo NOT IN ('registro', 'puesto', 'estructura', 'staff')
        THROW 50050, N'Elige a quién se le da el permiso.', 1;
    IF @quienTipo = 'staff' SET @quienValor = NULL;
    IF @quienTipo <> 'staff' AND @quienValor IS NULL
        THROW 50050, N'Indica el registro, puesto o estructura que recibe el permiso.', 1;
    IF @quienTipo IN ('registro', 'puesto') AND TRY_CONVERT(INT, @quienValor) IS NULL
        THROW 50050, N'El registro o puesto debe ser numérico.', 1;
    IF @quienTipo = 'puesto' AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_ESTRUCTURA_PUESTO WHERE clave_puesto = TRY_CONVERT(INT, @quienValor) AND activo = 1)
        THROW 50050, N'El puesto no existe en ninguna estructura.', 1;
    IF @quienTipo = 'estructura' AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_ESTRUCTURA WHERE clave_estructura = @quienValor AND activo = 1)
        THROW 50050, N'La estructura que recibe el permiso no existe.', 1;
    IF @objIdEstructura IS NOT NULL AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_ESTRUCTURA WHERE id_estructura = @objIdEstructura AND activo = 1)
        THROW 50050, N'La estructura de "a quién" no existe.', 1;
    IF @objIdNivel IS NOT NULL AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_NIVEL WHERE id_nivel = @objIdNivel AND activo = 1)
        THROW 50050, N'El nivel de "a quién" no existe.', 1;
    IF @objRegistro IS NOT NULL AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA WHERE registro = @objRegistro AND activo = 1)
        THROW 50050, N'La persona de "a quién" no está en la plantilla vigente.', 1;
    IF @fecFin < @fecIni
        THROW 50050, N'La vigencia termina antes de empezar.', 1;
    IF @motivo = N''
        THROW 50050, N'El motivo es obligatorio.', 1;

    INSERT INTO PORTAL.RADAR_TC_PERMISO_EMULACION
        (quien_tipo, quien_valor, obj_id_estructura, obj_id_nivel, obj_clave_puesto, obj_clave_divisional,
         obj_clave_subdireccion, obj_clave_sucursal, obj_registro, solo_su_linea, motivo, autorizado_por,
         activo, fec_ini, fec_fin, fec_act, usr_act, fec_crea, usr_crea)
    VALUES
        (@quienTipo, @quienValor, @objIdEstructura, @objIdNivel, @objClavePuesto, @objClaveDivisional,
         @objClaveSubdireccion, @objClaveSucursal, @objRegistro, ISNULL(@soloSuLinea, 0), @motivo, @usuario,
         1, @fecIni, @fecFin, GETDATE(), @usuario, GETDATE(), @usuario);

    SELECT CAST(SCOPE_IDENTITY() AS BIGINT) AS id_permiso;
END;
GO

-- Borrado lógico: nunca se borra físicamente. Quien esté emulando con esta regla
-- regresa a su vista en la siguiente petición (RN-23).
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_PERMISO_DESACTIVAR]
    @idPermiso BIGINT,
    @usuario   VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE PORTAL.RADAR_TC_PERMISO_EMULACION
       SET activo = 0, fec_act = GETDATE(), usr_act = @usuario
     WHERE id_permiso = @idPermiso AND activo = 1;
    IF @@ROWCOUNT = 0
        THROW 50051, N'La regla no existe o ya estaba desactivada.', 1;
    SELECT CAST(1 AS BIT) AS ok;
END;
GO

--=============================================================================
-- P5 · Probar permiso: responde lo mismo que el comportamiento real (10.10)
--   RS1: permitido, mensaje.  RS2: reglas que lo permiten.
--   No considera el rol Administrador RADAR (ese emula a cualquiera, D12).
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_PERMISO_PROBAR]
    @registroReal     INT,
    @registroEmulado  INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT permitido,
           CASE WHEN permitido = 1 THEN N'Sí puede ver como esta persona.' ELSE mensaje END AS mensaje
      FROM PORTAL.RADAR_FN_EMULACION_VALIDAR(@registroReal, 0, @registroEmulado, NULL);

    SELECT DISTINCT x.id_permiso, e.nombre_estructura, p.motivo, p.fec_fin
      FROM PORTAL.RADAR_FN_EMULACION_PERMITIDOS(@registroReal, @registroEmulado) x
      JOIN PORTAL.RADAR_TC_PERMISO_EMULACION p ON p.id_permiso = x.id_permiso
      JOIN PORTAL.RADAR_TC_ESTRUCTURA e ON e.id_estructura = x.id_estructura
     ORDER BY x.id_permiso;
END;
GO

--=============================================================================
-- Filas de paso ya convertidas (las usan VALIDAR, DETALLE y APLICAR)
--=============================================================================
CREATE OR ALTER FUNCTION [PORTAL].[RADAR_FN_STG_PLANTILLA] (@idCarga BIGINT)
RETURNS TABLE
AS
RETURN
    SELECT s.num_fila,
           NULLIF(LTRIM(RTRIM(s.registro)), N'')      AS registro_txt,
           TRY_CONVERT(INT, LTRIM(RTRIM(s.registro))) AS registro,
           NULLIF(LTRIM(RTRIM(s.nombre)), N'')        AS nombre,
           NULLIF(LTRIM(RTRIM(s.clave_puesto)), N'')  AS clave_puesto_txt,
           TRY_CONVERT(INT, LTRIM(RTRIM(s.clave_puesto))) AS clave_puesto,
           NULLIF(LTRIM(RTRIM(s.estructura)), N'')    AS estructura_txt,
           e.id_estructura, e.nombre_estructura, e.es_staff AS estructura_staff,
           CONVERT(VARCHAR(20), NULLIF(LTRIM(RTRIM(s.clave_divisional)), N''))   AS clave_divisional,
           NULLIF(LTRIM(RTRIM(s.divisional)), N'')    AS divisional,
           CONVERT(VARCHAR(20), NULLIF(LTRIM(RTRIM(s.clave_subdireccion)), N'')) AS clave_subdireccion,
           NULLIF(LTRIM(RTRIM(s.subdireccion)), N'')  AS subdireccion,
           CONVERT(VARCHAR(20), NULLIF(LTRIM(RTRIM(s.clave_sucursal)), N''))     AS clave_sucursal,
           NULLIF(LTRIM(RTRIM(s.sucursal)), N'')      AS sucursal,
           NULLIF(LTRIM(RTRIM(s.cencos)), N'')        AS cencos_txt,
           TRY_CONVERT(INT, LTRIM(RTRIM(s.cencos)))   AS cencos,
           CONVERT(VARCHAR(20), UPPER(NULLIF(LTRIM(RTRIM(s.clave_promotor)), N''))) AS clave_promotor,
           NULLIF(LTRIM(RTRIM(s.es_staff)), N'')      AS es_staff_txt,
           CAST(CASE WHEN e.es_staff = 1 THEN 1
                     WHEN UPPER(LTRIM(RTRIM(s.es_staff))) IN (N'1', N'SI', N'SÍ', N'S', N'TRUE', N'VERDADERO', N'X') THEN 1
                     ELSE 0 END AS BIT)               AS es_staff
      FROM PORTAL.RADAR_STG_EMPLEADO_PLANTILLA s
      LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA e
             ON e.activo = 1
            AND (   e.clave_estructura = UPPER(REPLACE(LTRIM(RTRIM(s.estructura)), N' ', N'_'))
                 OR e.nombre_estructura = LTRIM(RTRIM(s.estructura)) COLLATE Latin1_General_CI_AI)
     WHERE s.id_carga = @idCarga;
GO

CREATE OR ALTER FUNCTION [PORTAL].[RADAR_FN_STG_CARTERA] (@idCarga BIGINT)
RETURNS TABLE
AS
RETURN
    SELECT s.num_fila,
           NULLIF(LTRIM(RTRIM(s.registro_responsable)), N'') AS registro_txt,
           TRY_CONVERT(INT, LTRIM(RTRIM(s.registro_responsable))) AS registro_responsable,
           NULLIF(LTRIM(RTRIM(s.estructura)), N'')   AS estructura_txt,
           e.id_estructura, e.nombre_estructura,
           CONVERT(VARCHAR(20), UPPER(NULLIF(LTRIM(RTRIM(s.clave_promotor)), N''))) AS clave_promotor
      FROM PORTAL.RADAR_STG_CARTERA_PROMOTOR s
      LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA e
             ON e.activo = 1
            AND (   e.clave_estructura = UPPER(REPLACE(LTRIM(RTRIM(s.estructura)), N' ', N'_'))
                 OR e.nombre_estructura = LTRIM(RTRIM(s.estructura)) COLLATE Latin1_General_CI_AI)
     WHERE s.id_carga = @idCarga;
GO

--=============================================================================
-- P6 · Crear una carga (RN-24: solo una en proceso a la vez)
--   Una carga "EnProceso" de más de 30 min se considera abandonada.
--   Una carga "Validada" sin aplicar del mismo tipo se cancela (su comparación ya no sirve).
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_CARGA_CREAR]
    @tipoCarga      VARCHAR(10),
    @origen         VARCHAR(5),
    @nombreArchivo  NVARCHAR(260) = NULL,
    @usuario        VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @msg NVARCHAR(400), @id BIGINT;

    IF @tipoCarga NOT IN ('PLANTILLA', 'CARTERA') THROW 50040, N'Tipo de carga no válido.', 1;
    IF @origen NOT IN ('ETL', 'CSV', 'XLSX') THROW 50040, N'Origen de carga no válido.', 1;

    -- El rechazo por RN-24 se lanza después de cerrar la transacción, para que el ETL
    -- pueda llamar este SP también con INSERT ... EXEC.
    BEGIN TRANSACTION;

    SELECT TOP (1) @msg = CONCAT(N'Hay una carga en proceso (', origen, N', ', usr_crea, N') desde las ',
                                 FORMAT(fec_crea, 'HH:mm'), N'. Espera a que termine e intenta de nuevo.')
      FROM PORTAL.RADAR_TC_CARGA_PLANTILLA WITH (UPDLOCK, HOLDLOCK)
     WHERE estado = 'EnProceso' AND fec_act > DATEADD(MINUTE, -30, GETDATE());

    IF @msg IS NULL
    BEGIN
        UPDATE PORTAL.RADAR_TC_CARGA_PLANTILLA
           SET estado = 'Cancelada', fec_act = GETDATE(), usr_act = @usuario
         WHERE tipo_carga = @tipoCarga AND estado IN ('Validada', 'EnProceso');

        INSERT INTO PORTAL.RADAR_TC_CARGA_PLANTILLA (tipo_carga, origen, nombre_archivo, estado, fec_act, usr_act, fec_crea, usr_crea)
        VALUES (@tipoCarga, @origen, @nombreArchivo, 'EnProceso', GETDATE(), @usuario, GETDATE(), @usuario);
        SET @id = SCOPE_IDENTITY();
    END;

    COMMIT TRANSACTION;

    IF @msg IS NOT NULL THROW 50041, @msg, 1;

    SELECT @id AS id_carga;
END;
GO

--=============================================================================
-- P6 · Detalle de una carga
--   RS1: resumen (con % de bajas y si requiere confirmación reforzada, RN-25)
--   RS2: errores (máx. 1,000)   RS3: diferencias contra la plantilla vigente (máx. 2,000)
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_CARGA_DETALLE]
    @idCarga BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @tipo VARCHAR(10), @estado VARCHAR(15);
    SELECT @tipo = tipo_carga, @estado = estado FROM PORTAL.RADAR_TC_CARGA_PLANTILLA WHERE id_carga = @idCarga;
    IF @tipo IS NULL THROW 50042, N'La carga no existe.', 1;

    SELECT c.id_carga, c.tipo_carga, c.origen, c.nombre_archivo, c.estado,
           c.total_filas, c.altas, c.bajas, c.cambios, c.errores, c.vigentes_antes,
           CAST(CASE WHEN c.vigentes_antes = 0 THEN 0 ELSE c.bajas * 100.0 / c.vigentes_antes END AS DECIMAL(6,2)) AS pct_bajas,
           CAST(CASE WHEN c.vigentes_antes > 0 AND c.bajas * 100.0 / c.vigentes_antes > 10 THEN 1 ELSE 0 END AS BIT) AS requiere_confirmacion,
           c.usr_crea, c.fec_crea, c.fec_aplicacion, c.usr_aplicacion
      FROM PORTAL.RADAR_TC_CARGA_PLANTILLA c WHERE c.id_carga = @idCarga;

    SELECT TOP (1000) num_fila, columna, valor, mensaje
      FROM PORTAL.RADAR_TC_CARGA_ERROR WHERE id_carga = @idCarga ORDER BY num_fila, id_error;

    IF @estado NOT IN ('Validada', 'EnProceso')
    BEGIN
        SELECT TOP (0) CAST('' AS VARCHAR(10)) AS tipo, CAST(0 AS INT) AS registro, CAST(N'' AS NVARCHAR(200)) AS nombre,
               CAST(N'' AS NVARCHAR(100)) AS estructura, CAST(N'' AS NVARCHAR(1000)) AS detalle;
        RETURN;
    END;

    IF @tipo = 'PLANTILLA'
    BEGIN
        ;WITH n AS (SELECT * FROM PORTAL.RADAR_FN_STG_PLANTILLA(@idCarga) WHERE registro IS NOT NULL AND id_estructura IS NOT NULL),
              v AS (SELECT p.*, e.nombre_estructura FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA p
                     JOIN PORTAL.RADAR_TC_ESTRUCTURA e ON e.id_estructura = p.id_estructura WHERE p.activo = 1)
        SELECT TOP (2000) d.tipo, d.registro, d.nombre, d.estructura, d.detalle
          FROM (
            SELECT 'alta' AS tipo, n.registro, n.nombre, n.nombre_estructura AS estructura,
                   CONCAT(N'Puesto ', n.clave_puesto, ISNULL(N' · ' + n.sucursal, N'')) AS detalle, 1 AS o
              FROM n WHERE NOT EXISTS (SELECT 1 FROM v WHERE v.registro = n.registro AND v.id_estructura = n.id_estructura)
            UNION ALL
            SELECT 'baja', v.registro, v.nombre, v.nombre_estructura,
                   CONCAT(N'Puesto ', v.clave_puesto, ISNULL(N' · ' + v.sucursal, N'')), 2
              FROM v WHERE NOT EXISTS (SELECT 1 FROM n WHERE n.registro = v.registro AND n.id_estructura = v.id_estructura)
            UNION ALL
            SELECT 'cambio', n.registro, n.nombre, n.nombre_estructura,
                   NULLIF(CONCAT_WS(N'; ',
                       CASE WHEN n.clave_puesto <> v.clave_puesto THEN CONCAT(N'Puesto ', v.clave_puesto, N' → ', n.clave_puesto) END,
                       CASE WHEN ISNULL(n.clave_sucursal, '') <> ISNULL(v.clave_sucursal, '') THEN CONCAT(N'Sucursal ', ISNULL(v.sucursal, v.clave_sucursal), N' → ', ISNULL(n.sucursal, n.clave_sucursal)) END,
                       CASE WHEN ISNULL(n.clave_subdireccion, '') <> ISNULL(v.clave_subdireccion, '') THEN CONCAT(N'Subdirección ', v.clave_subdireccion, N' → ', n.clave_subdireccion) END,
                       CASE WHEN ISNULL(n.clave_divisional, '') <> ISNULL(v.clave_divisional, '') THEN CONCAT(N'Divisional ', v.clave_divisional, N' → ', n.clave_divisional) END,
                       CASE WHEN n.nombre <> v.nombre THEN CONCAT(N'Nombre ', v.nombre, N' → ', n.nombre) END,
                       CASE WHEN ISNULL(n.cencos, -1) <> ISNULL(v.cencos, -1) THEN CONCAT(N'Cencos ', v.cencos, N' → ', n.cencos) END,
                       CASE WHEN ISNULL(n.clave_promotor, '') <> ISNULL(v.clave_promotor, '') THEN CONCAT(N'Promotor ', v.clave_promotor, N' → ', n.clave_promotor) END,
                       CASE WHEN n.es_staff <> v.es_staff THEN N'Staff' END,
                       CASE WHEN ISNULL(n.divisional, N'') <> ISNULL(v.divisional, N'')
                              OR ISNULL(n.subdireccion, N'') <> ISNULL(v.subdireccion, N'')
                              OR (ISNULL(n.sucursal, N'') <> ISNULL(v.sucursal, N'') AND ISNULL(n.clave_sucursal, '') = ISNULL(v.clave_sucursal, ''))
                            THEN N'Nombres de divisional/subdirección/sucursal' END), N''), 3
              FROM n JOIN v ON v.registro = n.registro AND v.id_estructura = n.id_estructura
             WHERE EXISTS (SELECT n.nombre, n.clave_puesto, n.clave_divisional, n.divisional, n.clave_subdireccion, n.subdireccion,
                                  n.clave_sucursal, n.sucursal, n.cencos, n.clave_promotor, n.es_staff
                           EXCEPT
                           SELECT v.nombre, v.clave_puesto, v.clave_divisional, v.divisional, v.clave_subdireccion, v.subdireccion,
                                  v.clave_sucursal, v.sucursal, v.cencos, v.clave_promotor, v.es_staff)
          ) d
         ORDER BY d.o, d.nombre;
    END
    ELSE
    BEGIN
        ;WITH n AS (SELECT * FROM PORTAL.RADAR_FN_STG_CARTERA(@idCarga) WHERE registro_responsable IS NOT NULL AND id_estructura IS NOT NULL AND clave_promotor IS NOT NULL),
              v AS (SELECT c.*, e.nombre_estructura FROM PORTAL.RADAR_TC_CARTERA_PROMOTOR c
                     JOIN PORTAL.RADAR_TC_ESTRUCTURA e ON e.id_estructura = c.id_estructura WHERE c.activo = 1)
        SELECT TOP (2000) d.tipo, d.registro, d.nombre, d.estructura, d.detalle
          FROM (
            SELECT 'alta' AS tipo, n.registro_responsable AS registro, pr.nombre, n.nombre_estructura AS estructura,
                   CONCAT(N'Promotor ', n.clave_promotor) AS detalle, 1 AS o
              FROM n OUTER APPLY (SELECT TOP (1) nombre FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA x WHERE x.registro = n.registro_responsable AND x.activo = 1) pr
             WHERE NOT EXISTS (SELECT 1 FROM v WHERE v.registro_responsable = n.registro_responsable AND v.id_estructura = n.id_estructura AND v.clave_promotor = n.clave_promotor)
            UNION ALL
            SELECT 'baja', v.registro_responsable, pr.nombre, v.nombre_estructura, CONCAT(N'Promotor ', v.clave_promotor), 2
              FROM v OUTER APPLY (SELECT TOP (1) nombre FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA x WHERE x.registro = v.registro_responsable AND x.activo = 1) pr
             WHERE NOT EXISTS (SELECT 1 FROM n WHERE n.registro_responsable = v.registro_responsable AND n.id_estructura = v.id_estructura AND n.clave_promotor = v.clave_promotor)
          ) d
         ORDER BY d.o, d.nombre;
    END;
END;
GO

--=============================================================================
-- P6 · Validar (mismo SP para ETL y carga manual)
--   Llena RADAR_TC_CARGA_ERROR, cuenta altas/bajas/cambios y deja la carga "Validada".
--   Regresa lo mismo que CARGA_DETALLE.
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_CARGA_VALIDAR]
    @idCarga BIGINT,
    @usuario VARCHAR(50) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @tipo VARCHAR(10), @estado VARCHAR(15), @total INT, @altas INT = 0, @bajas INT = 0, @cambios INT = 0, @vigentes INT = 0;

    SELECT @tipo = tipo_carga, @estado = estado FROM PORTAL.RADAR_TC_CARGA_PLANTILLA WHERE id_carga = @idCarga;
    IF @tipo IS NULL THROW 50042, N'La carga no existe.', 1;
    IF @estado NOT IN ('EnProceso', 'Validada') THROW 50043, N'La carga ya no se puede validar (fue aplicada o cancelada).', 1;

    DELETE FROM PORTAL.RADAR_TC_CARGA_ERROR WHERE id_carga = @idCarga;

    IF @tipo = 'PLANTILLA'
    BEGIN
        SELECT * INTO #p FROM PORTAL.RADAR_FN_STG_PLANTILLA(@idCarga);
        SET @total = (SELECT COUNT(*) FROM #p);

        INSERT INTO PORTAL.RADAR_TC_CARGA_ERROR (id_carga, num_fila, columna, valor, mensaje)
        SELECT @idCarga, num_fila, 'registro', registro_txt, N'El registro es obligatorio.' FROM #p WHERE registro_txt IS NULL
        UNION ALL
        SELECT @idCarga, num_fila, 'registro', registro_txt, N'El registro debe ser numérico.' FROM #p WHERE registro_txt IS NOT NULL AND (registro IS NULL OR registro <= 0)
        UNION ALL
        SELECT @idCarga, num_fila, 'nombre', NULL, N'El nombre es obligatorio.' FROM #p WHERE nombre IS NULL
        UNION ALL
        SELECT @idCarga, num_fila, 'estructura', estructura_txt,
               CASE WHEN estructura_txt IS NULL THEN N'La estructura es obligatoria.' ELSE N'La estructura no existe.' END
          FROM #p WHERE id_estructura IS NULL
        UNION ALL
        SELECT @idCarga, num_fila, 'clave_puesto', clave_puesto_txt,
               CASE WHEN clave_puesto_txt IS NULL THEN N'La clave de puesto es obligatoria.' ELSE N'La clave de puesto debe ser numérica.' END
          FROM #p WHERE clave_puesto IS NULL
        UNION ALL
        SELECT @idCarga, p.num_fila, 'clave_puesto', p.clave_puesto_txt,
               CONCAT(N'El puesto ', p.clave_puesto, N' no existe en la estructura ', p.nombre_estructura, N'.')
          FROM #p p
         WHERE p.clave_puesto IS NOT NULL AND p.id_estructura IS NOT NULL AND p.estructura_staff = 0
           AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_ESTRUCTURA_PUESTO ep
                            WHERE ep.id_estructura = p.id_estructura AND ep.clave_puesto = p.clave_puesto AND ep.activo = 1)
        UNION ALL
        SELECT @idCarga, num_fila, 'cencos', cencos_txt, N'El centro de costos debe ser numérico.' FROM #p WHERE cencos_txt IS NOT NULL AND cencos IS NULL
        UNION ALL
        SELECT @idCarga, num_fila, 'es_staff', es_staff_txt, N'Usa 1/0 o Sí/No.'
          FROM #p WHERE es_staff_txt IS NOT NULL
           AND UPPER(es_staff_txt) NOT IN (N'1', N'0', N'SI', N'SÍ', N'NO', N'S', N'N', N'TRUE', N'FALSE', N'VERDADERO', N'FALSO', N'X')
        UNION ALL
        SELECT @idCarga, p.num_fila, 'registro', p.registro_txt,
               CONCAT(N'Registro repetido en la estructura ', p.nombre_estructura, N' (filas ', d.filas, N').')
          FROM #p p
          JOIN (SELECT registro, id_estructura, STRING_AGG(CONVERT(NVARCHAR(10), num_fila), N', ') WITHIN GROUP (ORDER BY num_fila) AS filas
                  FROM #p WHERE registro IS NOT NULL AND id_estructura IS NOT NULL
                 GROUP BY registro, id_estructura HAVING COUNT(*) > 1) d
            ON d.registro = p.registro AND d.id_estructura = p.id_estructura;

        IF @total = 0
            INSERT INTO PORTAL.RADAR_TC_CARGA_ERROR (id_carga, num_fila, columna, valor, mensaje)
            VALUES (@idCarga, 0, 'archivo', NULL, N'El archivo no trae filas.');

        SELECT @vigentes = COUNT(*) FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA WHERE activo = 1;

        ;WITH n AS (SELECT * FROM #p WHERE registro IS NOT NULL AND id_estructura IS NOT NULL),
              v AS (SELECT * FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA WHERE activo = 1)
        SELECT @altas = (SELECT COUNT(*) FROM n WHERE NOT EXISTS (SELECT 1 FROM v WHERE v.registro = n.registro AND v.id_estructura = n.id_estructura)),
               @bajas = (SELECT COUNT(*) FROM v WHERE NOT EXISTS (SELECT 1 FROM n WHERE n.registro = v.registro AND n.id_estructura = v.id_estructura)),
               @cambios = (SELECT COUNT(*) FROM n JOIN v ON v.registro = n.registro AND v.id_estructura = n.id_estructura
                            WHERE EXISTS (SELECT n.nombre, n.clave_puesto, n.clave_divisional, n.divisional, n.clave_subdireccion, n.subdireccion,
                                                 n.clave_sucursal, n.sucursal, n.cencos, n.clave_promotor, n.es_staff
                                          EXCEPT
                                          SELECT v.nombre, v.clave_puesto, v.clave_divisional, v.divisional, v.clave_subdireccion, v.subdireccion,
                                                 v.clave_sucursal, v.sucursal, v.cencos, v.clave_promotor, v.es_staff));
    END
    ELSE
    BEGIN
        SELECT * INTO #c FROM PORTAL.RADAR_FN_STG_CARTERA(@idCarga);
        SET @total = (SELECT COUNT(*) FROM #c);

        INSERT INTO PORTAL.RADAR_TC_CARGA_ERROR (id_carga, num_fila, columna, valor, mensaje)
        SELECT @idCarga, num_fila, 'registro_responsable', registro_txt,
               CASE WHEN registro_txt IS NULL THEN N'El registro del responsable es obligatorio.' ELSE N'El registro del responsable debe ser numérico.' END
          FROM #c WHERE registro_responsable IS NULL
        UNION ALL
        SELECT @idCarga, c.num_fila, 'registro_responsable', c.registro_txt, N'El responsable no está en la plantilla vigente.'
          FROM #c c WHERE c.registro_responsable IS NOT NULL
           AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA p WHERE p.registro = c.registro_responsable AND p.activo = 1)
        UNION ALL
        SELECT @idCarga, num_fila, 'estructura', estructura_txt,
               CASE WHEN estructura_txt IS NULL THEN N'La estructura es obligatoria.' ELSE N'La estructura no existe.' END
          FROM #c WHERE id_estructura IS NULL
        UNION ALL
        SELECT @idCarga, num_fila, 'clave_promotor', NULL, N'La clave de promotor es obligatoria.' FROM #c WHERE clave_promotor IS NULL
        UNION ALL
        SELECT @idCarga, c.num_fila, 'clave_promotor', c.clave_promotor, CONCAT(N'El promotor ', c.clave_promotor, N' no existe en la plantilla vigente.')
          FROM #c c WHERE c.clave_promotor IS NOT NULL
           AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA p WHERE p.clave_promotor = c.clave_promotor AND p.activo = 1)
        UNION ALL
        SELECT @idCarga, c.num_fila, 'clave_promotor', c.clave_promotor, CONCAT(N'Fila repetida (filas ', d.filas, N').')
          FROM #c c
          JOIN (SELECT registro_responsable, id_estructura, clave_promotor,
                       STRING_AGG(CONVERT(NVARCHAR(10), num_fila), N', ') WITHIN GROUP (ORDER BY num_fila) AS filas
                  FROM #c WHERE registro_responsable IS NOT NULL AND id_estructura IS NOT NULL AND clave_promotor IS NOT NULL
                 GROUP BY registro_responsable, id_estructura, clave_promotor HAVING COUNT(*) > 1) d
            ON d.registro_responsable = c.registro_responsable AND d.id_estructura = c.id_estructura AND d.clave_promotor = c.clave_promotor;

        IF @total = 0
            INSERT INTO PORTAL.RADAR_TC_CARGA_ERROR (id_carga, num_fila, columna, valor, mensaje)
            VALUES (@idCarga, 0, 'archivo', NULL, N'El archivo no trae filas.');

        SELECT @vigentes = COUNT(*) FROM PORTAL.RADAR_TC_CARTERA_PROMOTOR WHERE activo = 1;

        ;WITH n AS (SELECT DISTINCT registro_responsable, id_estructura, clave_promotor FROM #c
                     WHERE registro_responsable IS NOT NULL AND id_estructura IS NOT NULL AND clave_promotor IS NOT NULL),
              v AS (SELECT * FROM PORTAL.RADAR_TC_CARTERA_PROMOTOR WHERE activo = 1)
        SELECT @altas = (SELECT COUNT(*) FROM n WHERE NOT EXISTS (SELECT 1 FROM v WHERE v.registro_responsable = n.registro_responsable AND v.id_estructura = n.id_estructura AND v.clave_promotor = n.clave_promotor)),
               @bajas = (SELECT COUNT(*) FROM v WHERE NOT EXISTS (SELECT 1 FROM n WHERE n.registro_responsable = v.registro_responsable AND n.id_estructura = v.id_estructura AND n.clave_promotor = v.clave_promotor));
    END;

    UPDATE PORTAL.RADAR_TC_CARGA_PLANTILLA
       SET total_filas = @total, altas = @altas, bajas = @bajas, cambios = @cambios, vigentes_antes = @vigentes,
           errores = (SELECT COUNT(*) FROM PORTAL.RADAR_TC_CARGA_ERROR WHERE id_carga = @idCarga),
           estado = 'Validada', fec_act = GETDATE(), usr_act = ISNULL(@usuario, usr_act)
     WHERE id_carga = @idCarga;

    EXEC PORTAL.RADAR_SP_CARGA_DETALLE @idCarga;
END;
GO

--=============================================================================
-- P6 · Todos los errores (para descargarlos)
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_CARGA_ERRORES]
    @idCarga BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT num_fila, columna, valor, mensaje
      FROM PORTAL.RADAR_TC_CARGA_ERROR WHERE id_carga = @idCarga ORDER BY num_fila, id_error;
END;
GO

--=============================================================================
-- P6 · Aplicar (una transacción)
--   - No se aplica si hay errores.
--   - RN-25: si las bajas pasan del 10 % de lo vigente, @confirmacion debe ser 'CONFIRMAR'.
--   - Cierra con fec_fin las filas que cambian o se van e inserta las nuevas.
--   - RN-26: cierra las emulaciones abiertas de personas dadas de baja.
--     (La caché de páginas la refresca la aplicación al terminar.)
--   - RN-24: un candado de aplicación evita dos aplicaciones al mismo tiempo.
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_CARGA_APLICAR]
    @idCarga      BIGINT,
    @usuario      VARCHAR(50),
    @confirmacion NVARCHAR(20) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @tipo VARCHAR(10), @estado VARCHAR(15), @errores INT, @ahora DATETIME2 = GETDATE(),
            @altas INT = 0, @bajas INT = 0, @cambios INT = 0, @vigentes INT = 0, @r INT, @cerradas INT = 0;

    BEGIN TRY
    BEGIN TRANSACTION;

    EXEC @r = sp_getapplock @Resource = 'RADAR_CARGA_PLANTILLA', @LockMode = 'Exclusive', @LockOwner = 'Transaction', @LockTimeout = 0;
    IF @r < 0 THROW 50041, N'Otra carga se está aplicando en este momento. Intenta en unos minutos.', 1;

    SELECT @tipo = tipo_carga, @estado = estado, @errores = errores
      FROM PORTAL.RADAR_TC_CARGA_PLANTILLA WITH (UPDLOCK) WHERE id_carga = @idCarga;

    IF @tipo IS NULL THROW 50042, N'La carga no existe.', 1;
    IF @estado <> 'Validada' THROW 50043, N'Solo se puede aplicar una carga validada.', 1;
    IF @errores > 0 THROW 50044, N'La carga tiene errores; corrige el archivo y vuelve a cargarlo.', 1;

    IF @tipo = 'PLANTILLA'
    BEGIN
        SELECT * INTO #n FROM PORTAL.RADAR_FN_STG_PLANTILLA(@idCarga);
        SELECT @vigentes = COUNT(*) FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA WHERE activo = 1;

        -- Filas vigentes que se van o cambian
        SELECT v.id_empleado_plantilla,
               CASE WHEN n.num_fila IS NULL THEN 'baja' ELSE 'cambio' END AS tipo
          INTO #cerrar
          FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA v
          LEFT JOIN #n n ON n.registro = v.registro AND n.id_estructura = v.id_estructura
         WHERE v.activo = 1
           AND (n.num_fila IS NULL
                OR EXISTS (SELECT n.nombre, n.clave_puesto, n.clave_divisional, n.divisional, n.clave_subdireccion, n.subdireccion,
                                  n.clave_sucursal, n.sucursal, n.cencos, n.clave_promotor, n.es_staff
                           EXCEPT
                           SELECT v.nombre, v.clave_puesto, v.clave_divisional, v.divisional, v.clave_subdireccion, v.subdireccion,
                                  v.clave_sucursal, v.sucursal, v.cencos, v.clave_promotor, v.es_staff));

        SELECT @bajas = COUNT(*) FROM #cerrar WHERE tipo = 'baja';
        SELECT @cambios = COUNT(*) FROM #cerrar WHERE tipo = 'cambio';
        SELECT @altas = COUNT(*) FROM #n n
         WHERE NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA v WHERE v.activo = 1 AND v.registro = n.registro AND v.id_estructura = n.id_estructura);

        IF @vigentes > 0 AND @bajas * 100.0 / @vigentes > 10 AND ISNULL(UPPER(LTRIM(RTRIM(@confirmacion))), N'') <> N'CONFIRMAR'
        BEGIN
            DECLARE @msgBajas NVARCHAR(300) = CONCAT(N'Las bajas (', @bajas, N' de ', @vigentes, N', ',
                CAST(CAST(@bajas * 100.0 / @vigentes AS DECIMAL(6,1)) AS NVARCHAR(10)), N' %%) pasan del 10 %%. Escribe CONFIRMAR para aplicar.');  -- %% porque THROW interpreta el %
            THROW 50045, @msgBajas, 1;
        END;

        UPDATE v SET activo = 0, fec_fin = @ahora, fec_act = @ahora, usr_act = @usuario
          FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA v JOIN #cerrar c ON c.id_empleado_plantilla = v.id_empleado_plantilla;

        INSERT INTO PORTAL.RADAR_TC_EMPLEADO_PLANTILLA
            (registro, nombre, clave_puesto, id_estructura, clave_divisional, divisional, clave_subdireccion, subdireccion,
             clave_sucursal, sucursal, cencos, clave_promotor, es_staff, id_carga,
             activo, fec_ini, fec_fin, fec_act, usr_act, fec_crea, usr_crea)
        SELECT n.registro, n.nombre, n.clave_puesto, n.id_estructura, n.clave_divisional, n.divisional, n.clave_subdireccion, n.subdireccion,
               n.clave_sucursal, n.sucursal, n.cencos, n.clave_promotor, n.es_staff, @idCarga,
               1, @ahora, '2999-12-31', @ahora, @usuario, @ahora, @usuario
          FROM #n n
         WHERE NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA v
                            WHERE v.activo = 1 AND v.registro = n.registro AND v.id_estructura = n.id_estructura);

        -- RN-26: emulaciones abiertas de personas que ya no están en ninguna estructura
        UPDATE b SET fec_fin = @ahora, motivo_fin = 'baja'
          FROM PORTAL.RADAR_TC_BITACORA_EMULACION b
         WHERE b.fec_fin IS NULL
           AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_EMPLEADO_PLANTILLA p WHERE p.activo = 1 AND p.registro = b.registro_emulado);
        SET @cerradas = @@ROWCOUNT;

        DELETE FROM PORTAL.RADAR_STG_EMPLEADO_PLANTILLA WHERE id_carga = @idCarga;
    END
    ELSE
    BEGIN
        SELECT DISTINCT registro_responsable, id_estructura, clave_promotor INTO #nc FROM PORTAL.RADAR_FN_STG_CARTERA(@idCarga);
        SELECT @vigentes = COUNT(*) FROM PORTAL.RADAR_TC_CARTERA_PROMOTOR WHERE activo = 1;

        SELECT v.id_cartera INTO #cerrarc
          FROM PORTAL.RADAR_TC_CARTERA_PROMOTOR v
         WHERE v.activo = 1
           AND NOT EXISTS (SELECT 1 FROM #nc n WHERE n.registro_responsable = v.registro_responsable
                              AND n.id_estructura = v.id_estructura AND n.clave_promotor = v.clave_promotor);
        SELECT @bajas = COUNT(*) FROM #cerrarc;
        SELECT @altas = COUNT(*) FROM #nc n
         WHERE NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_CARTERA_PROMOTOR v WHERE v.activo = 1
                              AND v.registro_responsable = n.registro_responsable AND v.id_estructura = n.id_estructura AND v.clave_promotor = n.clave_promotor);

        IF @vigentes > 0 AND @bajas * 100.0 / @vigentes > 10 AND ISNULL(UPPER(LTRIM(RTRIM(@confirmacion))), N'') <> N'CONFIRMAR'
        BEGIN
            DECLARE @msgBajasC NVARCHAR(300) = CONCAT(N'Las bajas (', @bajas, N' de ', @vigentes, N', ',
                CAST(CAST(@bajas * 100.0 / @vigentes AS DECIMAL(6,1)) AS NVARCHAR(10)), N' %%) pasan del 10 %%. Escribe CONFIRMAR para aplicar.');  -- %% porque THROW interpreta el %
            THROW 50045, @msgBajasC, 1;
        END;

        UPDATE v SET activo = 0, fec_fin = @ahora, fec_act = @ahora, usr_act = @usuario
          FROM PORTAL.RADAR_TC_CARTERA_PROMOTOR v JOIN #cerrarc c ON c.id_cartera = v.id_cartera;

        INSERT INTO PORTAL.RADAR_TC_CARTERA_PROMOTOR
            (registro_responsable, id_estructura, clave_promotor, id_carga, activo, fec_ini, fec_fin, fec_act, usr_act, fec_crea, usr_crea)
        SELECT n.registro_responsable, n.id_estructura, n.clave_promotor, @idCarga, 1, @ahora, '2999-12-31', @ahora, @usuario, @ahora, @usuario
          FROM #nc n
         WHERE NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_CARTERA_PROMOTOR v WHERE v.activo = 1
                              AND v.registro_responsable = n.registro_responsable AND v.id_estructura = n.id_estructura AND v.clave_promotor = n.clave_promotor);

        DELETE FROM PORTAL.RADAR_STG_CARTERA_PROMOTOR WHERE id_carga = @idCarga;
    END;

    UPDATE PORTAL.RADAR_TC_CARGA_PLANTILLA
       SET estado = 'Aplicada', altas = @altas, bajas = @bajas, cambios = @cambios, vigentes_antes = @vigentes,
           fec_aplicacion = @ahora, usr_aplicacion = @usuario, fec_act = @ahora, usr_act = @usuario
     WHERE id_carga = @idCarga;

    COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;

    SELECT CAST(1 AS BIT) AS ok, @altas AS altas, @bajas AS bajas, @cambios AS cambios, @cerradas AS emulaciones_cerradas,
           CONCAT(N'Carga aplicada: ', @altas, N' altas, ', @bajas, N' bajas, ', @cambios, N' cambios.') AS mensaje;
END;
GO

CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_CARGA_CANCELAR]
    @idCarga BIGINT,
    @usuario VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE PORTAL.RADAR_TC_CARGA_PLANTILLA
       SET estado = 'Rechazada', fec_act = GETDATE(), usr_act = @usuario
     WHERE id_carga = @idCarga AND estado IN ('EnProceso', 'Validada');
    DELETE FROM PORTAL.RADAR_STG_EMPLEADO_PLANTILLA WHERE id_carga = @idCarga;
    DELETE FROM PORTAL.RADAR_STG_CARTERA_PROMOTOR WHERE id_carga = @idCarga;
    SELECT CAST(1 AS BIT) AS ok;
END;
GO

CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_CARGA_HISTORIAL]
    @tipoCarga VARCHAR(10) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SELECT TOP (100) id_carga, tipo_carga, origen, nombre_archivo, estado, total_filas, altas, bajas, cambios, errores,
           usr_crea, fec_crea, usr_aplicacion, fec_aplicacion
      FROM PORTAL.RADAR_TC_CARGA_PLANTILLA WITH (NOLOCK)
     WHERE @tipoCarga IS NULL OR tipo_carga = @tipoCarga
     ORDER BY id_carga DESC;
END;
GO
