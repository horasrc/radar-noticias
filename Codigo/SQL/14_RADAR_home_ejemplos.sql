--=============================================================================
-- RADAR · Página del usuario (/radar/home) · 14 - Cargar los EJEMPLOS en tu portal de prueba
--
-- Crea lo mismo que se ve en el sitio de prueba, sin depender de sus números:
--   * Encuestas "Ventas cantadas" (llave: folio) y "Gestión de citas" (llave: número de cliente),
--     publicadas, con su grid y capturas de muestra de las últimas 5 semanas.
--   * Vista de inicio "Ejemplos de acciones" con una noticia por cada tipo de acción
--     (modal HTML, modal imagen, vista parcial, encuesta, encuesta + vista, abrir vista, vínculo, sin acción).
--   * Vistas TABLERO "Ventas cantadas" y "Mi gestión de citas" (5 secciones, bajo demanda).
--
-- Requiere 06, 07, 11, 12 y las tablas del módulo Captura Dinámica (Script_CapturaDinamica.sql).
-- Solo para un ambiente de PRUEBA. Re-ejecutable: borra y vuelve a crear lo de RADAR que creó antes
-- (usr_crea = 'ejemplos-home'); las encuestas se crean solo si no existen (con ese nombre).
--
-- Llena la sección "1. TU CONFIGURACIÓN" y ejecuta todo:
--   @aplicar = 0 (por omisión): valida, crea todo dentro de una transacción, muestra el resultado y DESHACE.
--   @aplicar = 1: guarda.
--=============================================================================

-- USE [INT_COMER]
-- GO
SET NOCOUNT ON;
SET XACT_ABORT ON;

-- ============================ 1. TU CONFIGURACIÓN ============================
DECLARE @aplicar BIT = 0;

-- # de una noticia que la persona YA ve en /radar/home (en el administrador de noticias).
-- Las noticias de ejemplo copian su persona, puesto, cencos, estructura, origen y consulta.
DECLARE @idNoticiaModelo BIGINT = 15;

-- Nombre y puesto con los que se guardan las capturas de muestra de esa persona
DECLARE @nombrePersona NVARCHAR(150) = N'Gerente Plaza';
DECLARE @puestoPersona NVARCHAR(150) = N'Gerente de Plaza';

-- Su equipo (opcional): personas que el tablero mostrará en "Mi equipo". Para que aparezcan, el
-- puesto de la persona debe tener alcance (pantalla Estructuras y puestos) y ellos ser de su sucursal.
DECLARE @equipo TABLE (registro VARCHAR(20) PRIMARY KEY, nombre NVARCHAR(150), puesto NVARCHAR(150));
-- INSERT INTO @equipo VALUES ('55555556', N'Pedro Ramírez', N'Ej Premier'), ('55555557', N'Pablo Gómez', N'Ej One');

-- Imagen del ejemplo "Modal imagen": copia Codigo\MVC\Content\radar-home-ejemplo.svg al portal
-- (con el resto de Content) y pon aquí su ruta como se ve desde el navegador.
DECLARE @urlImagen NVARCHAR(100) = N'/Content/radar-home-ejemplo.svg';

DECLARE @conCapturas BIT = 1;   -- 1 = capturas de muestra en las encuestas nuevas

-- ========================= 2. NO CAMBIAR DE AQUÍ ABAJO =========================
DECLARE @u VARCHAR(50) = 'ejemplos-home', @hoy DATETIME2 = SYSDATETIME(), @fin DATETIME2 = '2999-12-31';
DECLARE @errores TABLE (n INT IDENTITY, mensaje NVARCHAR(500));

IF COL_LENGTH(N'PORTAL.RADAR_TC_VISTA', N'tipo_vista') IS NULL
    INSERT INTO @errores VALUES (N'Falta el script 12_RADAR_home_tablero.sql.');
IF OBJECT_ID(N'portal.capturadinamica_tp_encuesta', N'U') IS NULL
    INSERT INTO @errores VALUES (N'Faltan las tablas del módulo Captura Dinámica (Script_CapturaDinamica.sql).');
IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_NOTICIA WHERE id_noticia = @idNoticiaModelo AND activo = 1)
    INSERT INTO @errores VALUES (CONCAT(N'La noticia modelo #', @idNoticiaModelo, N' no existe o está inactiva.'));
IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_TIPO_OBJETO WHERE nombre_tipo_objeto = 'ENCUESTA DINAMICA')
    INSERT INTO @errores VALUES (N'No existe el tipo de acción ENCUESTA DINAMICA (RADAR_TC_TIPO_OBJETO).');
IF LEN(N'<img src="' + @urlImagen + N'" alt="Avance de la campaña" style="width:100%" />') > 150
    INSERT INTO @errores VALUES (N'@urlImagen es muy larga (la etiqueta <img> debe caber en 150 caracteres).');
IF EXISTS (SELECT 1 FROM @errores)
BEGIN
    SELECT mensaje AS [No se aplicó nada. Corrige:] FROM @errores ORDER BY n;
    RETURN;
END;

DECLARE @registro VARCHAR(20) = (SELECT CAST(registro AS VARCHAR(20)) FROM PORTAL.RADAR_TC_NOTICIA WHERE id_noticia = @idNoticiaModelo);
DECLARE @cencosPersona VARCHAR(20) = (SELECT CAST(cencos AS VARCHAR(20)) FROM PORTAL.RADAR_TC_NOTICIA WHERE id_noticia = @idNoticiaModelo);

BEGIN TRAN;

-- =============================== ENCUESTAS ===============================
DECLARE @tTexto TINYINT = (SELECT IdTipoPregunta FROM portal.capturadinamica_tc_tipopregunta WHERE Clave = 'texto'),
        @tUnica TINYINT = (SELECT IdTipoPregunta FROM portal.capturadinamica_tc_tipopregunta WHERE Clave = 'unica'),
        @tSiNo TINYINT = (SELECT IdTipoPregunta FROM portal.capturadinamica_tc_tipopregunta WHERE Clave = 'sino'),
        @tDespl TINYINT = (SELECT IdTipoPregunta FROM portal.capturadinamica_tc_tipopregunta WHERE Clave = 'desplegable'),
        @tNum TINYINT = (SELECT IdTipoPregunta FROM portal.capturadinamica_tc_tipopregunta WHERE Clave = 'numero'),
        @tFecha TINYINT = (SELECT IdTipoPregunta FROM portal.capturadinamica_tc_tipopregunta WHERE Clave = 'fecha'),
        @publicada TINYINT = (SELECT IdEstatus FROM portal.capturadinamica_tc_estatus WHERE Clave = 'Publicada');

-- Definición de las dos encuestas (igual que el sitio de prueba)
DECLARE @preg TABLE (enc CHAR(1), clave VARCHAR(10), orden INT, tipo TINYINT, texto NVARCHAR(300), obligatoria BIT,
                     maxCar INT NULL, textoLargo BIT, valorMin DECIMAL(18,4) NULL, decimales BIT, calendario BIT, llave BIT);
INSERT INTO @preg VALUES
 ('V', 'v1', 1, @tDespl, N'KPI', 1, NULL, 0, NULL, 0, 0, 0),
 ('V', 'v2', 2, @tTexto, N'Núm. de folio', 1, 20, 0, NULL, 0, 0, 1),
 ('V', 'v3', 3, @tTexto, N'# Cuenta', 0, 20, 0, NULL, 0, 0, 0),
 ('V', 'v4', 4, @tTexto, N'# Póliza', 0, 20, 0, NULL, 0, 0, 0),
 ('V', 'v5', 5, @tNum,   N'Monto', 0, NULL, 0, 0, 1, 0, 0),
 ('V', 'v6', 6, @tTexto, N'Comentario opcional (#Folio, # Cuentas, # Póliza)', 0, 500, 1, NULL, 0, 0, 0),
 ('C', 'c1', 1, @tTexto, N'Número de cliente', 1, 12, 0, NULL, 0, 0, 1),
 ('C', 'c2', 2, @tTexto, N'Nombre del cliente', 1, 120, 0, NULL, 0, 0, 0),
 ('C', 'c3', 3, @tUnica, N'Tipo de cita', 1, NULL, 0, NULL, 0, 0, 0),
 ('C', 'c4', 4, @tSiNo,  N'¿Es referencia?', 0, NULL, 0, NULL, 0, 0, 0),
 ('C', 'c5', 5, @tSiNo,  N'¿Con acompañamiento?', 0, NULL, 0, NULL, 0, 0, 0),
 ('C', 'c6', 6, @tDespl, N'Producto', 1, NULL, 0, NULL, 0, 0, 0),
 ('C', 'c7', 7, @tNum,   N'Monto', 0, NULL, 0, 0, 0, 0, 0),
 ('C', 'c8', 8, @tUnica, N'Estatus', 1, NULL, 0, NULL, 0, 0, 0),
 ('C', 'c9', 9, @tFecha, N'Fecha de la cita', 0, NULL, 0, NULL, 0, 1, 0);

DECLARE @opc TABLE (clavePregunta VARCHAR(10), orden INT, texto NVARCHAR(200));
INSERT INTO @opc VALUES
 ('v1', 1, N'Adq. de Clientes (#)'), ('v1', 2, N'CSG ($)'), ('v1', 3, N'TDC (#)'), ('v1', 4, N'Seguros ($)'),
 ('v1', 5, N'Cotizaciones'), ('v1', 6, N'Portabilidad (#)'), ('v1', 7, N'Ahorro Flexible'),
 ('c3', 1, N'Domicilio'), ('c3', 2, N'Sucursal'), ('c3', 3, N'Cita integral'), ('c3', 4, N'Llamada'),
 ('c4', 1, N'Sí'), ('c4', 2, N'No'), ('c5', 1, N'Sí'), ('c5', 2, N'No'),
 ('c6', 1, N'Revolvente TDC WE'), ('c6', 2, N'Ahorros Plazo'), ('c6', 3, N'Adq. Clientes UPG One'), ('c6', 4, N'Seguro de vida'),
 ('c8', 1, N'Cita'), ('c8', 2, N'Venta'), ('c8', 3, N'Sin venta');

DECLARE @grid TABLE (enc CHAR(1), clavePregunta VARCHAR(10), orden INT, encabezado NVARCHAR(100));
INSERT INTO @grid VALUES
 ('V', 'v1', 1, N'KPI'), ('V', 'v2', 2, N'Folio'), ('V', 'v5', 3, N'Monto'), ('V', 'v3', 4, N'Cuenta'), ('V', 'v4', 5, N'Póliza'),
 ('C', 'c1', 1, N'Num Cte'), ('C', 'c2', 2, N'Nombre del cliente'), ('C', 'c3', 3, N'Tipo de cita'), ('C', 'c4', 4, N'Referencia'),
 ('C', 'c5', 5, N'Acompañamiento'), ('C', 'c6', 6, N'Producto'), ('C', 'c7', 7, N'Monto'), ('C', 'c8', 8, N'Estatus');

DECLARE @enc TABLE (enc CHAR(1) PRIMARY KEY, nombre NVARCHAR(200), descripcion NVARCHAR(400), mensajeFinal NVARCHAR(200),
                    idEncuesta INT NULL, idVersion INT NULL, nueva BIT DEFAULT 0);
INSERT INTO @enc (enc, nombre, descripcion, mensajeFinal) VALUES
 ('V', N'Ventas cantadas', N'Registra tus ventas del día: KPI, folio, cuenta o póliza y monto.', N'¡Venta registrada! Ya cuenta en tu tablero.'),
 ('C', N'Gestión de citas', N'Captura y gestión de actividad comercial: citas con clientes y su resultado.', N'Cita registrada.');

UPDATE e SET idEncuesta = x.IdEncuesta FROM @enc e
 CROSS APPLY (SELECT MIN(IdEncuesta) AS IdEncuesta FROM portal.capturadinamica_tp_encuesta WHERE Nombre = e.nombre AND Activo = 1) x;

DECLARE @k CHAR(1), @idE INT, @idV INT;
DECLARE cEnc CURSOR LOCAL FAST_FORWARD FOR SELECT enc FROM @enc WHERE idEncuesta IS NULL;
OPEN cEnc; FETCH NEXT FROM cEnc INTO @k;
WHILE @@FETCH_STATUS = 0
BEGIN
    INSERT INTO portal.capturadinamica_tp_encuesta (Nombre, Descripcion, Activo, FechaAlta, NumEmpleadoAlta, FechaModificacion, NumEmpleadoModifica, NombreEmpleadoModifica)
    SELECT nombre, descripcion, 1, GETDATE(), 'EJEMPLOS', GETDATE(), 'EJEMPLOS', N'Ejemplos /radar/home' FROM @enc WHERE enc = @k;
    SET @idE = SCOPE_IDENTITY();

    INSERT INTO portal.capturadinamica_tp_encuestaversion (IdEncuesta, NumeroVersion, IdEstatus, FechaInicio, FechaCierre, RespuestaUnica, Anonima,
           RequiereAutenticacion, MensajeInicial, MensajeFinal, PoblacionObjetivo, FechaAlta, NumEmpleadoAlta, NombreEmpleadoAlta, FechaPublicacion, NumEmpleadoPublica)
    SELECT @idE, 1, @publicada, CAST(DATEADD(DAY, -60, GETDATE()) AS DATE), NULL, 0, 0, 1, NULL, mensajeFinal, 0,
           GETDATE(), 'EJEMPLOS', N'Ejemplos /radar/home', GETDATE(), 'EJEMPLOS'
      FROM @enc WHERE enc = @k;
    SET @idV = SCOPE_IDENTITY();

    INSERT INTO portal.capturadinamica_tp_pregunta (IdVersion, Clave, Orden, IdTipoPregunta, Texto, Descripcion, Obligatoria, OrdenAleatorio, PermitirOtro,
           TextoLargo, MaxCaracteres, ValorMinimo, PermitirDecimales, PermitirCalendario, CalendarioPedirHora, EsLlave, PermitirComentario)
    SELECT @idV, clave, orden, tipo, texto, NULL, obligatoria, 0, 0, textoLargo, maxCar, valorMin, decimales, calendario, 0, llave, 0
      FROM @preg WHERE enc = @k;

    INSERT INTO portal.capturadinamica_tp_preguntaopcion (IdPregunta, Clave, TipoOpcion, Texto, Orden, DetalleObligatorio)
    SELECT p.IdPregunta, CONCAT(o.clavePregunta, 'o', o.orden), 'O', o.texto, o.orden, 0
      FROM @opc o JOIN portal.capturadinamica_tp_pregunta p ON p.IdVersion = @idV AND p.Clave = o.clavePregunta;

    INSERT INTO portal.capturadinamica_tp_configuraciongrid (IdEncuesta, FechaModificacion, NumEmpleadoModifica, NombreEmpleadoModifica)
    VALUES (@idE, GETDATE(), 'EJEMPLOS', N'Ejemplos /radar/home');
    INSERT INTO portal.capturadinamica_tp_configuraciongridpregunta (IdEncuesta, ClavePregunta, MostrarEnGrid, Orden, Encabezado, Sensible, Enmascarado)
    SELECT @idE, clavePregunta, 1, orden, encabezado, 0, 'total' FROM @grid WHERE enc = @k;

    UPDATE @enc SET idEncuesta = @idE, idVersion = @idV, nueva = 1 WHERE enc = @k;
    FETCH NEXT FROM cEnc INTO @k;
END;
CLOSE cEnc; DEALLOCATE cEnc;

-- ---------- Capturas de muestra (solo en encuestas recién creadas) ----------
IF @conCapturas = 1 AND EXISTS (SELECT 1 FROM @enc WHERE nueva = 1)
BEGIN
    DECLARE @personas TABLE (n INT IDENTITY, registro VARCHAR(20), nombre NVARCHAR(150), puesto NVARCHAR(150), propio BIT);
    INSERT INTO @personas (registro, nombre, puesto, propio) VALUES (@registro, @nombrePersona, @puestoPersona, 1);
    INSERT INTO @personas (registro, nombre, puesto, propio) SELECT registro, nombre, puesto, 0 FROM @equipo WHERE registro <> @registro;

    -- Días hábiles de las últimas 5 semanas (1900-01-01 fue lunes: residuo 5 y 6 = sábado y domingo)
    DECLARE @dias TABLE (atras INT PRIMARY KEY, dia DATE);
    ;WITH n AS (SELECT TOP 40 ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS i FROM sys.all_objects)
    INSERT INTO @dias (atras, dia)
    SELECT i, CAST(DATEADD(DAY, -i, GETDATE()) AS DATE) FROM n
     WHERE DATEDIFF(DAY, '19000101', DATEADD(DAY, -i, GETDATE())) % 7 < 5;

    -- Una fila por captura: persona, encuesta, día y un "dado" fijo para elegir respuestas
    DECLARE @cap TABLE (n INT IDENTITY, enc CHAR(1), registro VARCHAR(20), nombre NVARCHAR(150), puesto NVARCHAR(150), fecha DATETIME, dado INT);
    INSERT INTO @cap (enc, registro, nombre, puesto, fecha, dado)
    SELECT e.enc, p.registro, p.nombre, p.puesto,
           DATEADD(MINUTE, 9 * 60 + ABS(CHECKSUM(CONCAT(p.registro, d.dia, e.enc, k.k))) % 540, CAST(d.dia AS DATETIME)),
           ABS(CHECKSUM(CONCAT(e.enc, p.registro, d.dia, k.k, 'dado')))
      FROM @enc e CROSS JOIN @personas p CROSS JOIN @dias d
      CROSS JOIN (VALUES (1), (2)) k(k)
     WHERE e.nueva = 1
       AND ABS(CHECKSUM(CONCAT(p.registro, d.dia, e.enc))) % 100 < CASE WHEN e.enc = 'V' THEN (CASE p.propio WHEN 1 THEN 70 ELSE 45 END) ELSE 30 END
       AND (k.k = 1 OR ABS(CHECKSUM(CONCAT(d.dia, p.registro, 'otra'))) % 100 < 35)
       AND DATEADD(MINUTE, 9 * 60 + ABS(CHECKSUM(CONCAT(p.registro, d.dia, e.enc, k.k))) % 540, CAST(d.dia AS DATETIME)) < GETDATE();

    DECLARE @i INT = 1, @max INT = (SELECT MAX(n) FROM @cap), @idR BIGINT, @dado INT, @kpi INT, @monto DECIMAL(18,2);
    DECLARE @nombres TABLE (n INT, nombre NVARCHAR(100));
    INSERT INTO @nombres VALUES (0, N'Roberto Fernández'), (1, N'Verónica Saldívar'), (2, N'María González'), (3, N'Raúl Domínguez'),
                                (4, N'Ana Torres'), (5, N'Luis Ortega'), (6, N'Carmen Ruiz'), (7, N'Jorge Salas');
    WHILE @i <= ISNULL(@max, 0)
    BEGIN
        SELECT @k = enc, @dado = dado FROM @cap WHERE n = @i;
        INSERT INTO portal.capturadinamica_tp_respuestaencuesta (IdVersion, NumEmpleado, NombreEmpleado, Puesto, Cencos, FechaRespuesta)
        SELECT e.idVersion, c.registro, c.nombre, c.puesto, CASE WHEN c.registro = @registro THEN @cencosPersona END, c.fecha
          FROM @cap c JOIN @enc e ON e.enc = c.enc WHERE c.n = @i;
        SET @idR = SCOPE_IDENTITY();

        IF @k = 'V'
        BEGIN
            SET @kpi = (CASE WHEN @dado % 7 < (@dado / 7) % 7 THEN @dado % 7 ELSE (@dado / 7) % 7 END) + 1;   -- favorece los primeros KPI
            SET @monto = CASE WHEN @kpi IN (1, 5) THEN NULL ELSE 5000 + ((@dado / 49) % 60) * 5000 END;
            INSERT INTO portal.capturadinamica_tp_respuestapregunta (IdRespuesta, ClavePregunta, ClaveOpcion, ValorTexto, ValorNumero) VALUES
             (@idR, 'v1', CONCAT('v1o', @kpi), NULL, NULL),
             (@idR, 'v2', NULL, CONCAT('F-', 10000 + @i), NULL),
             (@idR, CASE WHEN @kpi = 4 THEN 'v4' ELSE 'v3' END, NULL,
                    CASE WHEN @kpi = 4 THEN CONCAT('POL-', 100000 + @dado % 900000) ELSE CAST(10000000 + @dado % 89999999 AS VARCHAR(20)) END, NULL);
            IF @monto IS NOT NULL
                INSERT INTO portal.capturadinamica_tp_respuestapregunta (IdRespuesta, ClavePregunta, ValorNumero) VALUES (@idR, 'v5', @monto);
        END
        ELSE
        BEGIN
            INSERT INTO portal.capturadinamica_tp_respuestapregunta (IdRespuesta, ClavePregunta, ClaveOpcion, ValorTexto, ValorFecha) VALUES
             (@idR, 'c1', NULL, CAST(123400 + @i AS VARCHAR(20)), NULL),
             (@idR, 'c2', NULL, (SELECT nombre FROM @nombres WHERE n = @dado % 8), NULL),
             (@idR, 'c3', CONCAT('c3o', 1 + @dado % 4), NULL, NULL),
             (@idR, 'c4', CONCAT('c4o', 1 + (@dado / 4) % 2), NULL, NULL),
             (@idR, 'c5', CONCAT('c5o', 1 + (@dado / 8) % 2), NULL, NULL),
             (@idR, 'c6', CONCAT('c6o', 1 + (@dado / 16) % 4), NULL, NULL),
             (@idR, 'c8', CONCAT('c8o', 1 + (@dado / 64) % 3), NULL, NULL),
             (@idR, 'c9', NULL, NULL, CAST(DATEADD(DAY, 1 + @dado % 9, (SELECT fecha FROM @cap WHERE n = @i)) AS DATE));
            IF (@dado / 64) % 3 = 1
                INSERT INTO portal.capturadinamica_tp_respuestapregunta (IdRespuesta, ClavePregunta, ValorNumero) VALUES (@idR, 'c7', 25000 * (1 + @dado % 12));
        END;
        SET @i += 1;
    END;
END;

DECLARE @ventas INT = (SELECT idEncuesta FROM @enc WHERE enc = 'V'), @citas INT = (SELECT idEncuesta FROM @enc WHERE enc = 'C');

-- ================================ RADAR ================================
-- Limpieza de una corrida anterior
DELETE j FROM PORTAL.RADAR_TC_JERARQUIA_NOTICIA j JOIN PORTAL.RADAR_TC_NOTICIA n ON n.id_noticia = j.id_noticia_hijo WHERE n.usr_crea = @u;
DELETE FROM PORTAL.RADAR_TC_NOTICIA WHERE usr_crea = @u;
DELETE FROM PORTAL.RADAR_TC_GRUPO_NOTICIA WHERE usr_crea = @u;
DELETE FROM PORTAL.RADAR_TC_SECCION WHERE usr_crea = @u;
DELETE FROM PORTAL.RADAR_TC_VISTA WHERE usr_crea = @u;
DELETE FROM PORTAL.RADAR_TC_OBJETO WHERE usr_crea = @u;
DELETE FROM PORTAL.RADAR_TC_PLANTILLA WHERE usr_crea = @u;

-- La acción ENCUESTA DINAMICA viene inactiva en EJEMPLO v16
UPDATE PORTAL.RADAR_TC_TIPO_OBJETO SET activo = 1 WHERE nombre_tipo_objeto = 'ENCUESTA DINAMICA' AND activo = 0;

-- Plantillas: acceso (ícono + texto + flecha) y botón rojo
INSERT INTO PORTAL.RADAR_TC_PLANTILLA (nombre_plantilla, desc_plantilla, detalle_plantilla, es_principal, posicion, fec_ini, fec_fin, activo, fec_act, usr_act, fec_crea, usr_crea)
VALUES
('rh_acceso', N'Acceso de una línea con ícono y flecha (ejemplos de /radar/home)',
N'<style>.rh-acc-{noticia_nom}_{fila}{display:grid;grid-template-columns:28px minmax(0,1fr) 18px;align-items:center;gap:10px;height:40px;padding:0 8px;margin:6px;border:1px solid {clr_brd};border-radius:6px;background:{clr_bkg};color:{clr_txt1};text-decoration:none;transition:transform .2s,box-shadow .2s}.rh-acc-{noticia_nom}_{fila}:hover{transform:translateY(-2px);box-shadow:0 2px 4px rgb(68 68 68 / 25%)}.rh-acc-{noticia_nom}_{fila} .i{color:{clr_ico};font-size:19px}.rh-acc-{noticia_nom}_{fila} .t{overflow:hidden;white-space:nowrap;text-overflow:ellipsis;font-size:14px}.rh-acc-{noticia_nom}_{fila} .f{color:{clr_ico_mini1};font-size:12px}</style>
<a {href-target} {target_objeto} {onClic} {elementoModal} class="{clases} rh-acc-{noticia_nom}_{fila}"><i class="i {ico}"></i><span class="t">{txt1}</span><i class="f {ico_mini1}"></i></a>',
 0, 0, @hoy, @fin, 1, @hoy, @u, @hoy, @u),
('rh_boton', N'Botón de una línea (tableros de /radar/home)',
N'<style>.rh-btn-{noticia_nom}_{fila}{display:inline-flex;align-items:center;gap:.35rem;background:{clr_bkg};color:{clr_txt1}!important;border:1px solid {clr_brd};border-radius:4px;padding:.25rem .8rem;font-size:.78rem;font-weight:600;white-space:nowrap;text-decoration:none}.rh-btn-{noticia_nom}_{fila}:hover{filter:brightness(.92)}</style>
<a {href-target} {target_objeto} {onClic} {elementoModal} class="{clases} rh-btn-{noticia_nom}_{fila}"><i class="{ico}"></i>{txt1}</a>',
 0, 0, @hoy, @fin, 1, @hoy, @u, @hoy, @u);
DECLARE @plAcceso BIGINT = (SELECT id_plantilla FROM PORTAL.RADAR_TC_PLANTILLA WHERE usr_crea = @u AND nombre_plantilla = 'rh_acceso');
DECLARE @plBoton BIGINT = (SELECT id_plantilla FROM PORTAL.RADAR_TC_PLANTILLA WHERE usr_crea = @u AND nombre_plantilla = 'rh_boton');

-- Objetos (acciones)
DECLARE @dt NVARCHAR(100) = N'data-bs-toggle="modal" data-bs-target=';
DECLARE @objetos TABLE (clave VARCHAR(20), tipo VARCHAR(60), nombre NVARCHAR(200), descr NVARCHAR(50), icono NVARCHAR(60), clase NVARCHAR(60),
                        dataTarget NVARCHAR(100), target NVARCHAR(50), vinculo NVARCHAR(150), imagen NVARCHAR(150), texto NVARCHAR(MAX));
INSERT INTO @objetos VALUES
 ('html', 'POPUP_HTML', N'Ejemplo · Modal HTML', N'divModal', N'bi bi-file-richtext', N'card-link open-prompts-modal', @dt, NULL, N'href="#"', NULL,
  N'<h6>Campaña de fin de año</h6><p>Este texto es HTML guardado en la acción (<code>texto_objeto</code>). Sirve para avisos, guiones de venta o instrucciones.</p><ul><li>Meta de la semana: <strong>12 ventas</strong></li><li>Producto foco: <strong>TDC</strong></li></ul>'),
 ('imagen', 'POPUP_HTML', N'Ejemplo · Modal imagen', N'divModal', N'bi bi-image', N'card-link open-prompts-modal', @dt, NULL, N'href="#"',
  N'<img src="' + @urlImagen + N'" alt="Avance de la campaña" style="width:100%" />', NULL),
 ('parcial', 'PARCIAL_POPUP', N'Ejemplo · Vista parcial', N'divModulo', N'bi bi-window-stack', N'card-link', @dt, NULL, N'href="#"', NULL, NULL),
 ('encuesta', 'ENCUESTA DINAMICA', N'Ejemplo · Encuesta', N'divEncuestas', N'bi bi-ui-checks', N'card-link', @dt, NULL, N'href="#"', NULL, NULL),
 ('vista', 'VISTA_PARCIAL', N'Ejemplo · Vista', N'divVista', N'bi bi-layout-text-window', N'card-link', NULL, NULL, N'href="#"', NULL, NULL),
 ('link', 'HIPERVINCULO', N'Ejemplo · Vínculo', N'divLink', N'bi bi-box-arrow-up-right', N'card-link', NULL, N'target="_blank"', N'href="https://getbootstrap.com/docs/5.2/"', NULL, NULL),
 ('vacio', 'VACIO', N'Ejemplo · Sin acción', N'divVacio', N'bi bi-dash-circle', N'card-link', NULL, NULL, N'href="#"', NULL, NULL),
 ('historial', 'POPUP_HTML', N'Ejemplo · Historial de ventas', N'divModal', N'bi bi-clock-history', N'card-link open-prompts-modal', @dt, NULL, N'href="#"', NULL,
  N'<p>El historial completo está en el grid del tablero: elige <strong>Total</strong> en la sección 1 y filtra por KPI en la sección 3.</p>'),
 ('rachas', 'POPUP_HTML', N'Ejemplo · Rachas', N'divModal', N'bi bi-fire', N'card-link open-prompts-modal', @dt, NULL, N'href="#"', NULL,
  N'<p>La <strong>racha</strong> cuenta los días hábiles seguidos en los que capturaste (o en los que no). Un jefe la ve por persona en la pestaña <em>Mi equipo</em>.</p>');

INSERT INTO PORTAL.RADAR_TC_OBJETO (id_tipo_objeto, nombre_objeto, desc_objeto, icono_objeto, color_icono_objeto, clase_objeto, data_target_objeto, target_objeto,
       vinculo_objeto, imagenobjeto, texto_objeto, activo, fec_ini, fec_fin, fec_act, usr_act, fec_crea, usr_crea)
SELECT t.id_tipo_objeto, o.nombre, o.descr, o.icono, N'#1a56c4', o.clase, o.dataTarget, o.target, o.vinculo, o.imagen, o.texto, 1, @hoy, @fin, @hoy, @u, @hoy, @u
  FROM @objetos o JOIN PORTAL.RADAR_TC_TIPO_OBJETO t ON t.nombre_tipo_objeto = o.tipo;

DECLARE @obj TABLE (clave VARCHAR(20) PRIMARY KEY, id BIGINT);
INSERT INTO @obj SELECT o.clave, x.id_objeto FROM @objetos o JOIN PORTAL.RADAR_TC_OBJETO x ON x.nombre_objeto = o.nombre AND x.usr_crea = @u;

-- Vistas
DECLARE @posMax INT = ISNULL((SELECT MAX(posicion) FROM PORTAL.RADAR_TC_VISTA WHERE en_inicio = 1), 0);
INSERT INTO PORTAL.RADAR_TC_VISTA (nombre_vista, desc_vista, comentario_vista, es_principal, posicion, fec_ini, fec_fin, activo, fec_act, usr_act, fec_crea, usr_crea, en_inicio, tipo_vista, IdEncuesta)
VALUES
 (N'Ejemplos de acciones', N'Una noticia por cada forma de configurar su acción en el administrador de noticias', N'Ejemplos /radar/home', 0, @posMax + 1, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 1, 'NOTICIAS', NULL),
 (N'Ventas cantadas', N'Registra tu actividad diaria', N'Tablero de la encuesta Ventas cantadas', 0, 90, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 0, 'TABLERO', @ventas),
 (N'Mi gestión de citas', N'Captura y gestión de actividad comercial', N'Tablero de la encuesta Gestión de citas', 0, 91, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 0, 'TABLERO', @citas);
DECLARE @vEj INT = (SELECT id_vista FROM PORTAL.RADAR_TC_VISTA WHERE usr_crea = @u AND nombre_vista = N'Ejemplos de acciones'),
        @vVen INT = (SELECT id_vista FROM PORTAL.RADAR_TC_VISTA WHERE usr_crea = @u AND nombre_vista = N'Ventas cantadas'),
        @vCit INT = (SELECT id_vista FROM PORTAL.RADAR_TC_VISTA WHERE usr_crea = @u AND nombre_vista = N'Mi gestión de citas');

-- Secciones (Ventas: 1 | 2,3,4 | 5 · Citas: 1 y 2 arriba | 3 | 4 y 5 abajo)
INSERT INTO PORTAL.RADAR_TC_SECCION (id_vista, nombre_seccion, desc_seccion, comentario, color_border, color_background, es_principal, posicion, fec_ini, fec_fin, activo,
       fec_act, usr_act, fec_crea, usr_crea, fila, columna, ancho_col, ancho_col_md, tipo_seccion, parametro_seccion, mostrar_titulo)
VALUES
 (@vEj,  N'Acciones de una noticia', N'Da clic en cada una: así se comporta cada tipo de acción configurado en Noticias › Acciones', 'ej', '#e3e5e8', '#ffffff', 0, 1, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 1, 1, 12, NULL, 'NOTICIAS', NULL, 1),
 (@vVen, N'Indicadores', NULL, 'ven1', '#cfdcea', '#cfdcea', 0, 1, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 1, 1, 2, 12, 'CONTEOS', NULL, 0),
 (@vVen, N'Periodo',     NULL, 'ven2', '#cfdcea', '#cfdcea', 0, 2, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 1, 2, 6, 12, 'PERIODO', NULL, 0),
 (@vVen, N'Filtros',     NULL, 'ven3', '#e3e5e8', '#ffffff', 0, 3, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 1, 2, NULL, NULL, 'FILTROS', 'umbral=100000', 0),
 (@vVen, N'Capturas',    NULL, 'ven4', '#e3e5e8', '#ffffff', 0, 4, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 1, 2, NULL, NULL, 'GRID', NULL, 0),
 (@vVen, N'Captura',     NULL, 'ven5', '#e3e5e8', '#ffffff', 0, 5, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 1, 3, 4, 12, 'DETALLE', NULL, 0),
 (@vCit, N'Indicadores', NULL, 'cit1', '#f6df8f', '#f9e9b0', 0, 1, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 1, 1, 8, 12, 'CONTEOS', NULL, 0),
 (@vCit, N'Periodo',     NULL, 'cit2', '#f6df8f', '#f9e9b0', 0, 2, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 1, 2, 4, 12, 'PERIODO', NULL, 0),
 (@vCit, N'Filtros',     NULL, 'cit3', '#e3e5e8', '#ffffff', 0, 3, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 2, 1, 12, NULL, 'FILTROS', 'umbral=100000', 0),
 (@vCit, N'Citas',       NULL, 'cit4', '#e3e5e8', '#ffffff', 0, 4, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 3, 1, 8, 12, 'GRID', NULL, 0),
 (@vCit, N'Captura',     NULL, 'cit5', '#e3e5e8', '#ffffff', 0, 5, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 3, 2, 4, 12, 'DETALLE', NULL, 0);

-- Grupos
INSERT INTO PORTAL.RADAR_TC_GRUPO_NOTICIA (id_seccion, nombre_gpo_noticia, desc_gpo_noticia, es_principal, posicion, fec_ini, fec_fin, activo, fec_act, usr_act, fec_crea, usr_crea, carrusel, elementos_visibles)
SELECT s.id_seccion, g.nombre, NULL, 0, 1, @hoy, @fin, 1, @hoy, @u, @hoy, @u, g.carrusel, g.visibles
  FROM (VALUES ('ej', N'Ejemplos de acciones', 1, 4), ('ven2', N'Botones de ventas', 0, NULL), ('cit2', N'Botones de citas', 0, NULL)) g(sec, nombre, carrusel, visibles)
  JOIN PORTAL.RADAR_TC_SECCION s ON s.usr_crea = @u AND s.comentario = g.sec;
DECLARE @gEj BIGINT = (SELECT id_gpo_noticia FROM PORTAL.RADAR_TC_GRUPO_NOTICIA WHERE usr_crea = @u AND nombre_gpo_noticia = N'Ejemplos de acciones'),
        @gVen BIGINT = (SELECT id_gpo_noticia FROM PORTAL.RADAR_TC_GRUPO_NOTICIA WHERE usr_crea = @u AND nombre_gpo_noticia = N'Botones de ventas'),
        @gCit BIGINT = (SELECT id_gpo_noticia FROM PORTAL.RADAR_TC_GRUPO_NOTICIA WHERE usr_crea = @u AND nombre_gpo_noticia = N'Botones de citas');

-- Noticias (copian persona, puesto, cencos, estructura, origen y consulta de la noticia modelo)
DECLARE @n TABLE (orden INT IDENTITY, grupo BIGINT, plantilla BIGINT, objeto BIGINT, icono VARCHAR(50), txt1 NVARCHAR(250),
                  brd VARCHAR(10), bkg VARCHAR(10), txt VARCHAR(10), ico VARCHAR(10), accion NVARCHAR(100), vista INT, encuesta INT);
INSERT INTO @n (grupo, plantilla, objeto, icono, txt1, brd, bkg, txt, ico, accion, vista, encuesta) VALUES
 (@gEj, @plAcceso, (SELECT id FROM @obj WHERE clave = 'html'),     'bi bi-file-richtext',      N'Modal HTML',       '#c6c6c6', '#ffffff', '#3f3f3f', '#1a56c4', NULL, NULL, NULL),
 (@gEj, @plAcceso, (SELECT id FROM @obj WHERE clave = 'imagen'),   'bi bi-image',              N'Modal imagen',     '#c6c6c6', '#ffffff', '#3f3f3f', '#1a56c4', NULL, NULL, NULL),
 (@gEj, @plAcceso, (SELECT id FROM @obj WHERE clave = 'parcial'),  'bi bi-window-stack',       N'Vista parcial',    '#c6c6c6', '#ffffff', '#3f3f3f', '#1a56c4', CONCAT('../CapturasDinamicas/CapturaParcial/', @citas), NULL, NULL),
 (@gEj, @plAcceso, (SELECT id FROM @obj WHERE clave = 'encuesta'), 'bi bi-ui-checks',          N'Encuesta',         '#c6c6c6', '#ffffff', '#3f3f3f', '#1a56c4', NULL, NULL, @citas),
 (@gEj, @plAcceso, (SELECT id FROM @obj WHERE clave = 'encuesta'), 'bi bi-ui-checks-grid',     N'Encuesta + vista', '#c60000', '#ffecec', '#3f3f3f', '#e20000', NULL, @vVen, @ventas),
 (@gEj, @plAcceso, (SELECT id FROM @obj WHERE clave = 'vista'),    'bi bi-layout-text-window', N'Abrir vista',      '#c6c6c6', '#ffffff', '#3f3f3f', '#1a56c4', NULL, @vCit, NULL),
 (@gEj, @plAcceso, (SELECT id FROM @obj WHERE clave = 'link'),     'bi bi-box-arrow-up-right', N'Vínculo',          '#c6c6c6', '#ffffff', '#3f3f3f', '#1a56c4', NULL, NULL, NULL),
 (@gEj, @plAcceso, (SELECT id FROM @obj WHERE clave = 'vacio'),    'bi bi-dash-circle',        N'Sin acción',       '#c6c6c6', '#ffffff', '#3f3f3f', '#787878', NULL, NULL, NULL),
 (@gVen, @plBoton, (SELECT id FROM @obj WHERE clave = 'historial'), 'bi bi-clock-history',     N'Historial ventas', '#d6001c', '#d6001c', '#ffffff', '#ffffff', NULL, NULL, NULL),
 (@gVen, @plBoton, (SELECT id FROM @obj WHERE clave = 'rachas'),    'bi bi-fire',              N'Rachas',           '#d6001c', '#d6001c', '#ffffff', '#ffffff', NULL, NULL, NULL),
 (@gVen, @plBoton, (SELECT id FROM @obj WHERE clave = 'vista'),     'bi bi-calendar-check',    N'Citas',            '#d6001c', '#d6001c', '#ffffff', '#ffffff', NULL, @vCit, NULL),
 (@gCit, @plBoton, (SELECT id FROM @obj WHERE clave = 'vista'),     'bi bi-bag-check',         N'Mis ventas',       '#d6001c', '#ffffff', '#d6001c', '#d6001c', NULL, @vVen, NULL),
 (@gCit, @plBoton, (SELECT id FROM @obj WHERE clave = 'rachas'),    'bi bi-fire',              N'Rachas',           '#d6001c', '#d6001c', '#ffffff', '#ffffff', NULL, NULL, NULL);

DECLARE @maxNoticia BIGINT = (SELECT ISNULL(MAX(id_noticia), 0) FROM PORTAL.RADAR_TC_NOTICIA);
INSERT INTO PORTAL.RADAR_TC_NOTICIA (id_noticia, id_usuario, id_grupo_noticia, id_plantilla, id_objeto, id_origen, id_consulta, icono, val1, val2,
       icono_mini1, color_icono, color_val1, color_val2, color_icono_mini1, color_border, color_background, accion_persona, es_principal, posicion,
       registro, cve_puesto, cencos, fecha_metrica, fec_ini, fec_fin, activo, fec_act, usr_act, fec_crea, usr_crea, id_estructura, IdVistaDestino, IdEncuesta)
SELECT @maxNoticia + x.orden, b.id_usuario, x.grupo, x.plantilla, x.objeto, b.id_origen, b.id_consulta, x.icono, x.txt1, NULL,
       'bi bi-chevron-right', x.ico, x.txt, x.txt, x.ico, x.brd, x.bkg, x.accion, 0, x.orden,
       b.registro, b.cve_puesto, b.cencos, b.fecha_metrica, @hoy, @fin, 1, @hoy, @u, @hoy, @u, b.id_estructura, x.vista, x.encuesta
  FROM @n x CROSS JOIN PORTAL.RADAR_TC_NOTICIA b
 WHERE b.id_noticia = @idNoticiaModelo;

INSERT INTO PORTAL.RADAR_TC_JERARQUIA_NOTICIA (id_noticia_padre, id_noticia_hijo, id_grupo_noticia, nivel, activo, fec_ini, fec_fin, fec_act, usr_act, fec_crea, usr_crea)
SELECT 0, n.id_noticia, n.id_grupo_noticia, 0, 1, @hoy, @fin, @hoy, @u, @hoy, @u FROM PORTAL.RADAR_TC_NOTICIA n WHERE n.usr_crea = @u;

-- ============================== RESULTADO ==============================
SELECT e.nombre AS Encuesta, e.idEncuesta AS [# encuesta], CASE e.nueva WHEN 1 THEN N'creada' ELSE N'ya existía' END AS Estado,
       (SELECT COUNT(*) FROM portal.capturadinamica_tp_respuestaencuesta r JOIN portal.capturadinamica_tp_encuestaversion v ON v.IdVersion = r.IdVersion
         WHERE v.IdEncuesta = e.idEncuesta) AS Capturas
  FROM @enc e;

SELECT v.id_vista AS [# vista], v.nombre_vista AS Vista, v.en_inicio AS [Al entrar], v.tipo_vista AS Tipo,
       (SELECT COUNT(*) FROM PORTAL.RADAR_TC_SECCION s WHERE s.id_vista = v.id_vista) AS Secciones,
       (SELECT COUNT(*) FROM PORTAL.RADAR_TC_NOTICIA n JOIN PORTAL.RADAR_TC_GRUPO_NOTICIA g ON g.id_gpo_noticia = n.id_grupo_noticia
          JOIN PORTAL.RADAR_TC_SECCION s ON s.id_seccion = g.id_seccion WHERE s.id_vista = v.id_vista) AS Noticias
  FROM PORTAL.RADAR_TC_VISTA v WHERE v.usr_crea = @u ORDER BY v.id_vista;

SELECT CONCAT(N'Entra a /radar/home como el registro ', @registro, N' (la persona de la noticia #', @idNoticiaModelo, N').') AS [Para verlo];

IF @aplicar = 1
BEGIN
    COMMIT;
    PRINT N'Ejemplos guardados.';
END
ELSE
BEGIN
    ROLLBACK;
    PRINT N'Solo revisión (@aplicar = 0): no se guardó nada. Si el resultado es correcto, cambia @aplicar = 1 y vuelve a ejecutar.';
END;
