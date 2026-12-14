-- ==========================================================================
-- Sitio de prueba · Sección CONSULTA (script 16): "Mi Avance" con prospectos de otra tabla
-- Requiere Codigo\SQL\16_RADAR_home_consulta.sql y semilla-home.sql. Solo RADAR_PRUEBA.
-- Re-ejecutable: deshace lo de una corrida anterior (usr_crea = 'semilla-consulta').
--
--   Accesos rápidos › Mi Avance  →  "Vista Mis Oportunidades" (vista 4):
--     tarjetas  Prospectos del mes | Prospectos última semana | Prospectos Clientes
--               (noticias 21, 22 y 23, acción GRID_DINAMICO, cada una con su consulta)
--     lista     sección CONSULTA: los prospectos de la tarjeta elegida, con pestañas por Tipo
--     encuesta  sección ENCUESTA a la derecha: "Seguimiento de visitas a clientes" con el
--               Número de cliente del renglón ya puesto (lápiz del renglón)
--   Los prospectos salen de PORTAL.RADAR_EJEMPLO_PROSPECTO (tabla solo de este sitio).
--   La encuesta la crea el sitio al iniciar: si todavía no existe, vuelve a ejecutar este script.
-- ==========================================================================
SET NOCOUNT ON;
SET XACT_ABORT ON;

IF OBJECT_ID(N'PORTAL.RADAR_EJEMPLO_PROSPECTO', N'U') IS NULL
    CREATE TABLE PORTAL.RADAR_EJEMPLO_PROSPECTO (
        id_prospecto INT IDENTITY(1,1) PRIMARY KEY,
        registro     INT           NOT NULL,
        no_cliente   VARCHAR(20)   NOT NULL,
        cliente      NVARCHAR(120) NOT NULL,
        tipo         NVARCHAR(40)  NOT NULL,
        producto     NVARCHAR(60)  NOT NULL,
        monto        DECIMAL(14,2) NOT NULL,
        fecha_alta   DATE          NOT NULL);
GO

BEGIN TRAN;
DECLARE @u VARCHAR(50) = 'semilla-consulta', @hoy DATETIME2 = SYSDATETIME(), @fin DATETIME2 = '2999-12-31';
DECLARE @d DATE = CAST(GETDATE() AS DATE);

-- ---------------- Deshacer una corrida anterior (valores de semilla.sql) ----------------
UPDATE PORTAL.RADAR_TC_NOTICIA SET id_objeto = 21, id_consulta = 2, val2 = '50', usr_act = @u WHERE id_noticia = 21;
UPDATE PORTAL.RADAR_TC_NOTICIA SET id_objeto = 22, id_consulta = 3, val2 = '15', usr_act = @u WHERE id_noticia = 22;
UPDATE PORTAL.RADAR_TC_NOTICIA SET id_objeto = 23, id_consulta = 4, val2 = '13', usr_act = @u WHERE id_noticia = 23;
UPDATE PORTAL.RADAR_TC_SECCION SET tipo_seccion = NULL, parametro_seccion = NULL, fila = NULL, columna = NULL, ancho_col = NULL, ancho_col_md = NULL WHERE id_seccion = 7;
UPDATE PORTAL.RADAR_TC_SECCION SET fila = NULL WHERE id_seccion = 8;
UPDATE PORTAL.RADAR_TC_SECCION SET activo = 1 WHERE id_seccion = 6;
DELETE FROM PORTAL.RADAR_TC_SECCION WHERE usr_crea = @u;
DELETE FROM PORTAL.RADAR_TC_CONSULTA WHERE usr_crea = @u;
DELETE FROM PORTAL.RADAR_EJEMPLO_PROSPECTO;

-- ---------------- Prospectos de ejemplo del Gerente de Plaza (99999999) ----------------
INSERT INTO PORTAL.RADAR_EJEMPLO_PROSPECTO (registro, no_cliente, cliente, tipo, producto, monto, fecha_alta) VALUES
 (99999999, 'CLI-1001', N'NN Money',                 N'Clientes',      N'Inversión',        250000, DATEADD(DAY, -1, @d)),
 (99999999, 'CLI-1002', N'Financieros del Norte',    N'Clientes',      N'Crédito PyME',     480000, DATEADD(DAY, -2, @d)),
 (99999999, 'CLI-1003', N'Comercial La Esperanza',   N'Captación',     N'Cuenta empresarial', 90000, DATEADD(DAY, -3, @d)),
 (99999999, 'CLI-1004', N'Grupo Textil Morelos',     N'Principalidad', N'Nómina',           130000, DATEADD(DAY, -5, @d)),
 (99999999, 'CLI-1005', N'Abarrotes Don Pepe',       N'UPG sin cita',  N'Terminal punto de venta', 15000, DATEADD(DAY, -6, @d)),
 (99999999, 'CLI-1006', N'Transportes Ruiz',         N'UPG con cita',  N'Seguro de flotilla', 72000, DATEADD(DAY, -9, @d)),
 (99999999, 'CLI-1007', N'Farmacias Salud Total',    N'Clientes',      N'Crédito simple',   310000, DATEADD(DAY, -12, @d)),
 (99999999, 'CLI-1008', N'Constructora Aurora',      N'Captación',     N'Inversión a plazo', 600000, DATEADD(DAY, -15, @d)),
 (99999999, 'CLI-1009', N'Panadería La Espiga',      N'UPG sin cita',  N'Cuenta empresarial', 25000, DATEADD(DAY, -20, @d)),
 (99999999, 'CLI-1010', N'Despacho Legal Fuentes',   N'Principalidad', N'Nómina',            85000, DATEADD(DAY, -40, @d)),
 (99999999, 'CLI-1011', N'Agrícola San Isidro',      N'Clientes',      N'Crédito agrícola', 900000, DATEADD(DAY, -45, @d));

-- ---------------- Consultas (RADAR_TC_CONSULTA) ----------------
--   La columna "Última visita" sale de las capturas de la encuesta: al guardar, la lista se actualiza.
DECLARE @sel NVARCHAR(700) = N'SELECT p.no_cliente AS NoCliente, p.cliente AS Cliente, p.tipo AS Tipo, p.producto AS Producto, p.monto AS Monto,
       CONVERT(VARCHAR(10), p.fecha_alta, 103) AS Alta,
       (SELECT CONVERT(VARCHAR(10), MAX(r.FechaRespuesta), 103)
          FROM portal.capturadinamica_tp_respuestaencuesta r
          JOIN portal.capturadinamica_tp_respuestapregunta rp ON rp.IdRespuesta = r.IdRespuesta AND rp.ClavePregunta = ''k1''
         WHERE rp.ValorTexto = p.no_cliente AND r.NumEmpleado = CAST(@registro AS VARCHAR(20))) AS [Última visita]
  FROM PORTAL.RADAR_EJEMPLO_PROSPECTO p
 WHERE p.registro = @registro';

DECLARE @c TABLE (clave VARCHAR(10) PRIMARY KEY, id BIGINT);
INSERT INTO PORTAL.RADAR_TC_CONSULTA (nombre_consulta, desc_consulta, detalle_consulta, fec_ini, fec_fin, activo, fec_act, usr_act, fec_crea, usr_crea)
OUTPUT CASE inserted.nombre_consulta WHEN N'Prospectos del mes' THEN 'mes' WHEN N'Prospectos última semana' THEN 'semana' ELSE 'clientes' END, inserted.id_consulta INTO @c
VALUES
 (N'Prospectos del mes', N'Ejemplo sección CONSULTA', @sel + N' AND p.fecha_alta >= DATEFROMPARTS(YEAR(GETDATE()), MONTH(GETDATE()), 1) ORDER BY p.fecha_alta DESC', '2000-01-01', NULL, 1, @hoy, @u, @hoy, @u),
 (N'Prospectos última semana', N'Ejemplo sección CONSULTA', @sel + N' AND p.fecha_alta >= DATEADD(DAY, -7, CAST(GETDATE() AS DATE)) ORDER BY p.fecha_alta DESC', '2000-01-01', NULL, 1, @hoy, @u, @hoy, @u),
 (N'Prospectos Clientes', N'Ejemplo sección CONSULTA', @sel + N' AND p.tipo = N''Clientes'' ORDER BY p.fecha_alta DESC', '2000-01-01', NULL, 1, @hoy, @u, @hoy, @u);

-- ---------------- Tarjetas de "Mi Avance": acción GRID_DINAMICO con su consulta ----------------
DECLARE @oGrid BIGINT = (SELECT MIN(o.id_objeto) FROM PORTAL.RADAR_TC_OBJETO o JOIN PORTAL.RADAR_TC_TIPO_OBJETO t ON t.id_tipo_objeto = o.id_tipo_objeto
                          WHERE t.nombre_tipo_objeto = 'GRID_DINAMICO' AND o.activo = 1);
UPDATE n SET id_objeto = @oGrid, id_consulta = c.id, usr_act = @u, fec_act = @hoy,
             val2 = CAST((SELECT COUNT(*) FROM PORTAL.RADAR_EJEMPLO_PROSPECTO p WHERE p.registro = 99999999 AND
                            CASE c.clave WHEN 'mes' THEN CASE WHEN p.fecha_alta >= DATEFROMPARTS(YEAR(@d), MONTH(@d), 1) THEN 1 ELSE 0 END
                                         WHEN 'semana' THEN CASE WHEN p.fecha_alta >= DATEADD(DAY, -7, @d) THEN 1 ELSE 0 END
                                         ELSE CASE WHEN p.tipo = N'Clientes' THEN 1 ELSE 0 END END = 1) AS VARCHAR(10))
  FROM PORTAL.RADAR_TC_NOTICIA n
  JOIN @c c ON c.clave = CASE n.id_noticia WHEN 21 THEN 'mes' WHEN 22 THEN 'semana' ELSE 'clientes' END
 WHERE n.id_noticia IN (21, 22, 23);

-- ---------------- Secciones de la vista 4 ----------------
--   fila 1: tarjetas (sección 5, ancho 12) · las pestañas de noticias (sección 6) se apagan: ahora
--           las pestañas salen de la columna Tipo de la consulta
--   fila 2: lista (sección 7, CONSULTA, ancho 8) | encuesta (nueva, ENCUESTA, ancho 4)
--   fila 3: periodo y botonera (sección 8)
DECLARE @visitas INT = (SELECT MIN(IdEncuesta) FROM portal.capturadinamica_tp_encuesta WHERE Nombre = N'Seguimiento de visitas a clientes');
UPDATE PORTAL.RADAR_TC_SECCION SET ancho_col = 12 WHERE id_seccion = 5;
UPDATE PORTAL.RADAR_TC_SECCION SET activo = 0 WHERE id_seccion = 6;
UPDATE PORTAL.RADAR_TC_SECCION
   SET tipo_seccion = 'CONSULTA', fila = 2, columna = 1, ancho_col = 8, ancho_col_md = 12,
       parametro_seccion = CONCAT(N'consulta=', (SELECT id FROM @c WHERE clave = 'mes'),
                                  CASE WHEN @visitas IS NOT NULL THEN CONCAT(N'; encuesta=', @visitas) ELSE N'' END,
                                  N'; llave=NoCliente; titulo=Cliente; pestanas=Tipo')
 WHERE id_seccion = 7;
UPDATE PORTAL.RADAR_TC_SECCION SET fila = 3 WHERE id_seccion = 8;
INSERT INTO PORTAL.RADAR_TC_SECCION (id_vista, nombre_seccion, desc_seccion, comentario, color_border, color_background, es_principal, posicion, fec_ini, fec_fin, activo, fec_act, usr_act, fec_crea, usr_crea,
                                     fila, columna, ancho_col, ancho_col_md, tipo_seccion, parametro_seccion, mostrar_titulo)
VALUES (4, N'Seguimiento del cliente', NULL, 'consulta', '#e3e5e8', '#ffffff', 0, 0, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 2, 2, 4, 12, 'ENCUESTA', NULL, 0);

COMMIT;

SELECT s.id_seccion, s.nombre_seccion, s.tipo_seccion, s.fila, s.columna, s.ancho_col, s.parametro_seccion, s.activo
  FROM PORTAL.RADAR_TC_SECCION s WHERE s.id_vista = 4 ORDER BY ISNULL(s.fila, 99), s.columna;
IF @visitas IS NULL PRINT N'AVISO: no existe la encuesta "Seguimiento de visitas a clientes": inicia el sitio y vuelve a ejecutar este script.';
