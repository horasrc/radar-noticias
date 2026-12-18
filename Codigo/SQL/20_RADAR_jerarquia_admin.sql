--=============================================================================
-- RADAR · Jerarquía de las estructuras, fase 4: pantalla de administración (/Jerarquia)
-- 20 - SP que usa la pantalla. La lógica de cargas, cierre y población es la de 17, 18 y 19.
--
--   RADAR_SP_JERARQUIA_ADM_RESUMEN     estado de cada estructura: mes, cierre, si se usa, última carga
--   RADAR_SP_JERARQUIA_ADM_ARBOL       nodos publicados de un mes (con puesto y personas debajo)
--   RADAR_SP_JERARQUIA_ADM_MOVER       mueve un nodo a otro padre: carga manual validada, lista para publicar
--   RADAR_SP_JERARQUIA_ADM_USA         prende o apaga usa_jerarquia de una estructura
--   RADAR_SP_JERARQUIA_ADM_CARGAS      historial de cargas
--   RADAR_SP_EJECUCION_ADM_LISTA       ejecuciones (poblaciones congeladas)
--   RADAR_SP_EJECUCION_ADM_ENCUESTAS   versiones de encuesta de Captura Dinámica para elegir
--
-- Situación de una estructura (columna situacion de RESUMEN):
--   VIGENTE        el portal usa su jerarquía
--   SIN_JERARQUIA  no hay mes publicado
--   SUCIA          el cierre está pendiente de regenerar
--   DESACTUALIZADA se genera desde la plantilla y la plantilla cambió después de la última carga
--   APAGADA        usa_jerarquia = 0
--   INACTIVA       la estructura está inactiva
--
-- Errores de negocio: THROW 50210..50215. Requiere 17, 18 y 19. Re-ejecutable.
--=============================================================================

-- USE [INT_COMER]
-- GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

--=============================================================================
-- Estado de cada estructura
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_JERARQUIA_ADM_RESUMEN]
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @mesActual INT = YEAR(GETDATE()) * 100 + MONTH(GETDATE());

    ;WITH b AS (
        SELECT e.id_estructura, e.clave_estructura, e.nombre_estructura, e.posicion, e.activo, e.usa_jerarquia,
               NULLIF(LTRIM(RTRIM(e.fuente_jerarquia)), '') AS fuente_jerarquia,
               PORTAL.RADAR_FN_JERARQUIA_MES(e.id_estructura, @mesActual) AS cve_mes,
               PORTAL.RADAR_FN_JERARQUIA_VIGENTE(e.id_estructura) AS mes_vigente
          FROM PORTAL.RADAR_TC_ESTRUCTURA e)
    SELECT b.id_estructura, b.clave_estructura, b.nombre_estructura, b.activo, b.usa_jerarquia, b.fuente_jerarquia,
           b.cve_mes, b.mes_vigente, c.estado AS estado_cierre, c.relaciones, c.fec_generacion,
           (SELECT COUNT(*) FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA h
             WHERE h.cve_mes = b.cve_mes AND h.id_estructura = b.id_estructura AND h.activo = 1 AND h.tipo_nodo = 'P') AS personas,
           (SELECT COUNT(*) FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA h
             WHERE h.cve_mes = b.cve_mes AND h.id_estructura = b.id_estructura AND h.activo = 1 AND h.tipo_nodo = 'U') AS unidades,
           u.id_carga AS ultima_carga, u.estado AS estado_carga, u.origen AS origen_carga,
           ISNULL(u.fec_fin, u.fec_inicio) AS fec_carga, u.usr_act AS usr_carga, u.mensaje AS mensaje_carga,
           CASE WHEN b.activo = 0 THEN 'INACTIVA'
                WHEN b.cve_mes IS NULL THEN 'SIN_JERARQUIA'
                WHEN ISNULL(c.estado, 'SUCIA') <> 'LISTA' THEN 'SUCIA'
                WHEN b.usa_jerarquia = 0 THEN 'APAGADA'
                WHEN b.mes_vigente IS NULL THEN 'DESACTUALIZADA'
                ELSE 'VIGENTE' END AS situacion
      FROM b
      LEFT JOIN PORTAL.RADAR_TB_CIERRE_CONTROL c ON c.cve_mes = b.cve_mes AND c.id_estructura = b.id_estructura
      OUTER APPLY (SELECT TOP (1) x.id_carga, x.estado, x.origen, x.fec_inicio, x.fec_fin, x.usr_act, x.mensaje
                     FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA x
                    WHERE x.id_estructura = b.id_estructura
                    ORDER BY x.id_carga DESC) u
     ORDER BY b.activo DESC, b.posicion, b.id_estructura;
END;
GO

--=============================================================================
-- Árbol publicado de un mes (@cveMes NULL = el último publicado hasta el mes actual)
--   1) mes, estado del cierre y fuente  2) nodos activos
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_JERARQUIA_ADM_ARBOL]
    @idEstructura BIGINT,
    @cveMes       INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @hoy DATETIME2 = SYSDATETIME(),
            @mes INT = PORTAL.RADAR_FN_JERARQUIA_MES(@idEstructura, ISNULL(@cveMes, YEAR(GETDATE()) * 100 + MONTH(GETDATE())));

    SELECT @mes AS cve_mes, c.estado AS estado_cierre, NULLIF(LTRIM(RTRIM(e.fuente_jerarquia)), '') AS fuente_jerarquia,
           e.nombre_estructura
      FROM PORTAL.RADAR_TC_ESTRUCTURA e
      LEFT JOIN PORTAL.RADAR_TB_CIERRE_CONTROL c ON c.cve_mes = @mes AND c.id_estructura = e.id_estructura
     WHERE e.id_estructura = @idEstructura;

    SELECT h.id_nodo, h.id_nodo_padre, h.clave_nodo, h.clave_nodo_padre, h.nom_nodo, h.tipo_nodo, h.es_titular,
           h.num_empleado, h.nivel, COALESCE(ep.nombre_puesto, pu.nombre_puesto) AS nombre_puesto, e.clave_puesto,
           CAST(CASE WHEN e.registro IS NOT NULL AND ep.id_estructura_puesto IS NULL THEN 0 ELSE 1 END AS BIT) AS puesto_activo,
           (SELECT COUNT(*) FROM PORTAL.RADAR_TC_JERARQUIA_CIERRE c
              JOIN PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA d ON d.id_nodo = c.id_descendiente AND d.tipo_nodo = 'P'
             WHERE c.cve_mes = h.cve_mes AND c.id_estructura = h.id_estructura AND c.id_antecesor = h.id_nodo
               AND c.distancia > 0) AS personas_debajo
      FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA h
      LEFT JOIN PORTAL.RADAR_TC_EMPLEADO_PLANTILLA e ON e.id_estructura = h.id_estructura AND e.registro = h.num_empleado
           AND e.activo = 1 AND @hoy BETWEEN e.fec_ini AND e.fec_fin
      LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA_PUESTO ep ON ep.id_estructura = e.id_estructura
           AND ep.clave_puesto = e.clave_puesto AND ep.activo = 1
      LEFT JOIN PORTAL.RADAR_TC_PUESTO pu ON pu.clave_puesto = e.clave_puesto
     WHERE h.cve_mes = @mes AND h.id_estructura = @idEstructura AND h.activo = 1
     ORDER BY CASE h.tipo_nodo WHEN 'R' THEN 0 WHEN 'U' THEN 2 ELSE 1 END, h.es_titular DESC, h.nom_nodo;
END;
GO

--=============================================================================
-- Mover un nodo (persona o unidad) a otro padre en el mes actual.
--   Crea una carga MANUAL con el árbol publicado y el cambio, y la valida. No publica: la pantalla
--   muestra las diferencias y publica con RADAR_SP_CARGA_ESTRUCTURA_PUBLICAR.
--   Resultados: 1) la carga (estado VALIDADA, INVALIDA o SIN_CAMBIOS)
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_JERARQUIA_ADM_MOVER]
    @idEstructura     BIGINT,
    @claveNodo        VARCHAR(20),
    @claveNuevoPadre  VARCHAR(20),
    @usuario          VARCHAR(50),
    @idCarga          BIGINT = NULL OUTPUT,
    @devolver         BIT    = 1
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @mes INT = PORTAL.RADAR_FN_JERARQUIA_MES(@idEstructura, YEAR(GETDATE()) * 100 + MONTH(GETDATE())),
            @nodo BIGINT, @tipo CHAR(1), @padreActual VARCHAR(20), @nuevo BIGINT, @tipoNuevo CHAR(1);
    SET @idCarga = NULL;
    SET @claveNodo = LTRIM(RTRIM(@claveNodo));
    SET @claveNuevoPadre = LTRIM(RTRIM(@claveNuevoPadre));

    IF @mes IS NULL THROW 50210, N'La estructura no tiene jerarquía publicada. Genérala primero.', 1;
    SELECT @nodo = id_nodo, @tipo = tipo_nodo, @padreActual = clave_nodo_padre
      FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA
     WHERE cve_mes = @mes AND id_estructura = @idEstructura AND clave_nodo = @claveNodo AND activo = 1;
    IF @nodo IS NULL THROW 50211, N'El nodo a mover no está en la jerarquía publicada.', 1;
    IF @tipo = 'R' THROW 50211, N'La raíz no se puede mover.', 1;
    SELECT @nuevo = id_nodo, @tipoNuevo = tipo_nodo
      FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA
     WHERE cve_mes = @mes AND id_estructura = @idEstructura AND clave_nodo = @claveNuevoPadre AND activo = 1;
    IF @nuevo IS NULL THROW 50212, N'El nuevo lugar no está en la jerarquía publicada.', 1;
    IF @tipoNuevo = 'P' THROW 50212, N'El nuevo lugar debe ser una unidad o la raíz, no una persona.', 1;
    IF @claveNuevoPadre = @padreActual THROW 50213, N'Ya cuelga de ahí: no hay nada que mover.', 1;
    IF EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_JERARQUIA_CIERRE
                WHERE cve_mes = @mes AND id_estructura = @idEstructura AND id_antecesor = @nodo AND id_descendiente = @nuevo)
        THROW 50213, N'Una unidad no puede quedar debajo de sí misma.', 1;

    EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_CREAR @idEstructura = @idEstructura, @usuario = @usuario, @manual = 1,
         @idCarga = @idCarga OUTPUT, @devolver = 0;
    INSERT INTO PORTAL.RADAR_STG_JERARQUIA_ESTRUCTURA
        (id_carga, clave_nodo, clave_nodo_padre, nom_nodo, tipo_nodo, nivel, num_empleado, es_titular)
    SELECT @idCarga, clave_nodo, CASE WHEN clave_nodo = @claveNodo THEN @claveNuevoPadre ELSE clave_nodo_padre END,
           nom_nodo, tipo_nodo, nivel, num_empleado, es_titular
      FROM PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA
     WHERE cve_mes = @mes AND id_estructura = @idEstructura AND activo = 1;
    EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_VALIDAR @idCarga = @idCarga, @usuario = @usuario, @devolver = 0;

    IF @devolver = 1 SELECT * FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA WHERE id_carga = @idCarga;
END;
GO

--=============================================================================
-- Prende o apaga el uso de la jerarquía en el portal (Mi equipo, "solo su línea")
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_JERARQUIA_ADM_USA]
    @idEstructura BIGINT,
    @usa          BIT,
    @usuario      VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    IF @usa IS NULL THROW 50214, N'Indica si se usa (1) o no (0).', 1;
    UPDATE PORTAL.RADAR_TC_ESTRUCTURA SET usa_jerarquia = @usa, fec_act = SYSDATETIME(), usr_act = @usuario
     WHERE id_estructura = @idEstructura;
    IF @@ROWCOUNT = 0 THROW 50214, N'La estructura no existe.', 1;
END;
GO

--=============================================================================
-- Historial de cargas (@idEstructura NULL = todas)
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_JERARQUIA_ADM_CARGAS]
    @idEstructura BIGINT = NULL,
    @top          INT    = 100
AS
BEGIN
    SET NOCOUNT ON;
    SELECT TOP (ISNULL(@top, 100)) c.id_carga, c.cve_mes, c.id_estructura, e.nombre_estructura, c.origen, c.estado,
           c.total_recibidos, c.total_altas, c.total_cambios, c.total_transferencias, c.total_bajas, c.total_errores,
           c.mensaje, c.fec_inicio, c.fec_fin, ISNULL(c.usr_act, c.usr_crea) AS usuario
      FROM PORTAL.RADAR_TB_CARGA_ESTRUCTURA c
      LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA e ON e.id_estructura = c.id_estructura
     WHERE @idEstructura IS NULL OR c.id_estructura = @idEstructura
     ORDER BY c.id_carga DESC;
END;
GO

--=============================================================================
-- Ejecuciones (poblaciones congeladas), las más recientes primero
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_EJECUCION_ADM_LISTA]
    @estado VARCHAR(10) = NULL,
    @top    INT         = 200
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @x TABLE (id_ejecucion BIGINT PRIMARY KEY, tipo_ejecucion VARCHAR(10), id_version BIGINT, nombre NVARCHAR(150),
                      cve_mes INT, id_estructura BIGINT, nombre_estructura NVARCHAR(150), clave_nodo_raiz VARCHAR(20),
                      registro_raiz INT, nom_raiz NVARCHAR(200), profundidad_max INT, solo_operativos BIT, clave_puesto INT,
                      estado VARCHAR(10), total_usuarios INT, motivo_cancela NVARCHAR(300), fec_congelado DATETIME2,
                      fec_cancela DATETIME2, usr_crea VARCHAR(50), nombre_encuesta NVARCHAR(200));
    INSERT INTO @x
    SELECT TOP (ISNULL(@top, 200)) x.id_ejecucion, x.tipo_ejecucion, x.id_version, x.nombre, x.cve_mes, x.id_estructura,
           e.nombre_estructura, x.clave_nodo_raiz, x.registro_raiz, r.nom_nodo, x.profundidad_max, x.solo_operativos,
           x.clave_puesto, x.estado, x.total_usuarios, x.motivo_cancela, x.fec_congelado, x.fec_cancela, x.usr_crea, NULL
      FROM PORTAL.RADAR_TB_EJECUCION_NOTICIA x
      LEFT JOIN PORTAL.RADAR_TC_ESTRUCTURA e ON e.id_estructura = x.id_estructura
      LEFT JOIN PORTAL.RADAR_TC_JERARQUIA_ESTRUCTURA r ON r.id_nodo = x.id_nodo_raiz
     WHERE @estado IS NULL OR x.estado = @estado
     ORDER BY x.id_ejecucion DESC;

    IF OBJECT_ID(N'portal.capturadinamica_tp_encuestaversion', N'U') IS NOT NULL
        UPDATE x SET nombre_encuesta = CONCAT(en.Nombre, N' · v', v.NumeroVersion)
          FROM @x x
          JOIN portal.capturadinamica_tp_encuestaversion v ON v.IdVersion = x.id_version
          JOIN portal.capturadinamica_tp_encuesta en ON en.IdEncuesta = v.IdEncuesta
         WHERE x.tipo_ejecucion = 'ENCUESTA';

    SELECT * FROM @x ORDER BY id_ejecucion DESC;
END;
GO

--=============================================================================
-- Versiones de encuesta para congelar su población (vacío si no está Captura Dinámica)
--=============================================================================
CREATE OR ALTER PROCEDURE [PORTAL].[RADAR_SP_EJECUCION_ADM_ENCUESTAS]
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @v TABLE (id_version BIGINT, id_encuesta INT, nombre NVARCHAR(150), numero_version INT, estatus NVARCHAR(20),
                      poblacion_objetivo INT, respuestas INT);
    IF OBJECT_ID(N'portal.capturadinamica_tp_encuestaversion', N'U') IS NOT NULL
        INSERT INTO @v
        SELECT v.IdVersion, v.IdEncuesta, en.Nombre, v.NumeroVersion, ISNULL(s.Clave, CAST(v.IdEstatus AS VARCHAR(5))),
               v.PoblacionObjetivo,
               (SELECT COUNT(*) FROM portal.capturadinamica_tp_respuestaencuesta r WHERE r.IdVersion = v.IdVersion)
          FROM portal.capturadinamica_tp_encuestaversion v
          JOIN portal.capturadinamica_tp_encuesta en ON en.IdEncuesta = v.IdEncuesta
          LEFT JOIN portal.capturadinamica_tc_estatus s ON s.IdEstatus = v.IdEstatus
         WHERE en.Activo = 1;
    SELECT * FROM @v ORDER BY nombre, numero_version DESC;
END;
GO
