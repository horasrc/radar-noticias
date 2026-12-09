--=============================================================================
-- RADAR · Página del usuario (/radar/home) · 13 - Configurar las vistas de TU portal
--
-- Requiere el 12 (12_RADAR_home_tablero.sql). Re-ejecutable.
-- Llena SOLO la sección "1. TU CONFIGURACIÓN" y ejecuta todo el script:
--   * Con @aplicar = 0 (por omisión) NO guarda nada: valida, muestra cómo quedaría y deshace.
--   * Revisado el resultado, cambia a @aplicar = 1 y vuelve a ejecutar.
--
-- Los números (#) de vistas, grupos y noticias son los que muestra el administrador de
-- noticias junto al nombre (por ejemplo "Ops - Tabs Kpi Btn1 #6"). Las encuestas van por
-- nombre, tal como aparecen en Encuestas (deben estar publicadas).
--
--   A. Vistas de inicio      cuáles se ven al entrar y en qué orden
--   B. Carruseles            qué grupos se desplazan de izquierda a derecha
--   C. Anchos de secciones   fila, columna y ancho (1 a 12) de secciones que ya existen
--   D. Tableros              vistas TABLERO de una encuesta: crea la vista y sus 5 secciones
--   E. Noticias              a qué vista lleva el clic (vista destino) y qué encuesta abre
--=============================================================================

-- USE [INT_COMER]
-- GO
SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @aplicar BIT = 0;                 -- 0 = solo revisar (deshace al final) · 1 = guardar
DECLARE @usuario VARCHAR(50) = 'config-home';
DECLARE @soloEstasEnInicio BIT = 1;       -- 1 = las vistas que no estén en A dejan de verse al entrar

-- ============================ 1. TU CONFIGURACIÓN ============================

-- A. Vistas de inicio: # de la vista y orden (1 = arriba)
DECLARE @inicio TABLE (id_vista INT NOT NULL PRIMARY KEY, orden INT NOT NULL);
INSERT INTO @inicio (id_vista, orden) VALUES
    (2, 1),            -- ej. Indicadores
    (3, 2);            -- ej. Menus Generales

-- B. Carruseles: # del grupo y cuántas noticias se ven a la vez en pantalla grande (1 a 12)
DECLARE @carrusel TABLE (id_grupo INT NOT NULL PRIMARY KEY, visibles TINYINT NOT NULL);
INSERT INTO @carrusel (id_grupo, visibles) VALUES
    (2, 4),            -- ej. KPIs
    (3, 4),            -- ej. Herramientas
    (4, 6);            -- ej. Accesos rápidos

-- C. Anchos de secciones que ya existen (opcional). Misma fila = lado a lado; misma columna = apiladas.
--    ancho = 1 a 12 en pantalla grande; ancho_md = en tableta (NULL = ancho completo).
DECLARE @anchos TABLE (id_seccion INT NOT NULL PRIMARY KEY, fila INT NULL, columna INT NULL,
                       ancho TINYINT NULL, ancho_md TINYINT NULL, mostrar_titulo BIT NULL);
-- INSERT INTO @anchos VALUES (5, 1, 1, 7, NULL, 1), (6, 1, 2, 5, NULL, 1);

-- D. Tableros de encuesta. Acomodo:
--      'TRES_COLUMNAS' = 1 a la izquierda | 2, 3 y 4 al centro | 5 a la derecha (Ventas cantadas)
--      'APILADO'       = 1 y 2 arriba | 3 | 4 y 5 abajo (Gestión de citas, Oportunidades)
--    color = fondo de las secciones 1 y 2 (#rrggbb). umbral = filtro "Monto ≥" de la sección 3.
DECLARE @tableros TABLE (nombre_vista NVARCHAR(200) NOT NULL PRIMARY KEY, descripcion NVARCHAR(400) NULL,
                         encuesta NVARCHAR(300) NOT NULL, acomodo VARCHAR(20) NOT NULL,
                         color VARCHAR(7) NULL, umbral DECIMAL(18,2) NULL);
INSERT INTO @tableros VALUES
    (N'Ventas cantadas',     N'Registra tu actividad diaria',               N'Ventas cantadas',                   'TRES_COLUMNAS', '#cfdcea', 100000),
    (N'Mi gestión de citas', N'Captura y gestión de actividad comercial',   N'Gestión de citas',                  'APILADO',       '#f9e9b0', 100000),
    (N'Mis oportunidades',   N'Top clientes para gestionar en la semana',   N'Seguimiento de visitas a clientes', 'APILADO',       '#d7efda', NULL);

-- E. Noticias: # de la noticia, vista destino (# de una vista existente o nombre de un tablero de D)
--    y encuesta (solo si su acción es ENCUESTA DINAMICA). NULL = no cambiar.
DECLARE @noticias TABLE (id_noticia BIGINT NOT NULL PRIMARY KEY, id_vista_destino INT NULL,
                         tablero_destino NVARCHAR(200) NULL, encuesta NVARCHAR(300) NULL);
INSERT INTO @noticias VALUES
    (18, NULL, N'Ventas cantadas',     N'Ventas cantadas'),   -- ej. Mis Cantadas: encuesta y luego su tablero
    (16, NULL, N'Mi gestión de citas', NULL),                 -- ej. Gestión Citas
    (15, NULL, N'Mis oportunidades',   NULL),                 -- ej. Oportunidades
    (19, 4,    NULL,                   NULL);                 -- ej. Mi Avance → Vista Mis Oportunidades

-- ========================= 2. NO CAMBIAR DE AQUÍ ABAJO =========================

DECLARE @hoy DATETIME2 = SYSDATETIME(), @fin DATETIME2 = '2999-12-31';
DECLARE @errores TABLE (n INT IDENTITY, mensaje NVARCHAR(500));

IF COL_LENGTH(N'PORTAL.RADAR_TC_VISTA', N'tipo_vista') IS NULL
BEGIN
    RAISERROR(N'Falta el script 12_RADAR_home_tablero.sql: ejecútalo primero.', 16, 1);
    RETURN;
END;

-- ---------- Validaciones ----------
INSERT INTO @errores (mensaje)
SELECT CONCAT(N'A. La vista #', i.id_vista, N' no existe o está inactiva.')
  FROM @inicio i LEFT JOIN PORTAL.RADAR_TC_VISTA v ON v.id_vista = i.id_vista AND v.activo = 1
 WHERE v.id_vista IS NULL;

INSERT INTO @errores (mensaje)
SELECT CONCAT(N'B. El grupo #', c.id_grupo, N' no existe o está inactivo.')
  FROM @carrusel c LEFT JOIN PORTAL.RADAR_TC_GRUPO_NOTICIA g ON g.id_gpo_noticia = c.id_grupo AND g.activo = 1
 WHERE g.id_gpo_noticia IS NULL;
INSERT INTO @errores (mensaje)
SELECT CONCAT(N'B. Grupo #', id_grupo, N': visibles debe ir de 1 a 12.') FROM @carrusel WHERE visibles NOT BETWEEN 1 AND 12;

INSERT INTO @errores (mensaje)
SELECT CONCAT(N'C. La sección #', a.id_seccion, N' no existe o está inactiva.')
  FROM @anchos a LEFT JOIN PORTAL.RADAR_TC_SECCION s ON s.id_seccion = a.id_seccion AND s.activo = 1
 WHERE s.id_seccion IS NULL;
INSERT INTO @errores (mensaje)
SELECT CONCAT(N'C. Sección #', id_seccion, N': los anchos van de 1 a 12.') FROM @anchos
 WHERE ancho NOT BETWEEN 1 AND 12 OR ancho_md NOT BETWEEN 1 AND 12;

INSERT INTO @errores (mensaje)
SELECT CONCAT(N'D. Tablero "', t.nombre_vista, N'": no hay una encuesta publicada y vigente llamada "', t.encuesta, N'".')
  FROM @tableros t
 WHERE NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_VW_ENCUESTA e WHERE e.nombre_encuesta = t.encuesta AND e.vigente = 1);
INSERT INTO @errores (mensaje)
SELECT CONCAT(N'D. Tablero "', nombre_vista, N'": acomodo debe ser TRES_COLUMNAS o APILADO.') FROM @tableros
 WHERE acomodo NOT IN ('TRES_COLUMNAS', 'APILADO');
INSERT INTO @errores (mensaje)
SELECT CONCAT(N'D. Tablero "', nombre_vista, N'": el color debe ser #rrggbb.') FROM @tableros
 WHERE color IS NOT NULL AND color NOT LIKE '#[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]';
INSERT INTO @errores (mensaje)
SELECT CONCAT(N'D. Ya hay más de una vista activa llamada "', t.nombre_vista, N'": cambia el nombre o desactiva una.')
  FROM @tableros t WHERE (SELECT COUNT(*) FROM PORTAL.RADAR_TC_VISTA v WHERE v.nombre_vista = t.nombre_vista AND v.activo = 1) > 1;

INSERT INTO @errores (mensaje)
SELECT CONCAT(N'E. La noticia #', x.id_noticia, N' no existe o está inactiva.')
  FROM @noticias x LEFT JOIN PORTAL.RADAR_TC_NOTICIA n ON n.id_noticia = x.id_noticia AND n.activo = 1
 WHERE n.id_noticia IS NULL;
INSERT INTO @errores (mensaje)
SELECT CONCAT(N'E. Noticia #', x.id_noticia, N': la vista destino #', x.id_vista_destino, N' no existe o está inactiva.')
  FROM @noticias x LEFT JOIN PORTAL.RADAR_TC_VISTA v ON v.id_vista = x.id_vista_destino AND v.activo = 1
 WHERE x.id_vista_destino IS NOT NULL AND v.id_vista IS NULL;
INSERT INTO @errores (mensaje)
SELECT CONCAT(N'E. Noticia #', x.id_noticia, N': el tablero "', x.tablero_destino, N'" no está en la lista D.')
  FROM @noticias x
 WHERE x.tablero_destino IS NOT NULL AND NOT EXISTS (SELECT 1 FROM @tableros t WHERE t.nombre_vista = x.tablero_destino);
INSERT INTO @errores (mensaje)
SELECT CONCAT(N'E. Noticia #', id_noticia, N': pon vista destino por número O por tablero, no ambos.')
  FROM @noticias WHERE id_vista_destino IS NOT NULL AND tablero_destino IS NOT NULL;
INSERT INTO @errores (mensaje)
SELECT CONCAT(N'E. Noticia #', x.id_noticia, N': no hay una encuesta publicada y vigente llamada "', x.encuesta, N'".')
  FROM @noticias x
 WHERE x.encuesta IS NOT NULL
   AND NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_VW_ENCUESTA e WHERE e.nombre_encuesta = x.encuesta AND e.vigente = 1);
INSERT INTO @errores (mensaje)
SELECT CONCAT(N'E. Noticia #', x.id_noticia, N': para abrir una encuesta su acción debe ser de tipo ENCUESTA DINAMICA (cámbiala en el paso 4. Acción).')
  FROM @noticias x
  JOIN PORTAL.RADAR_TC_NOTICIA n ON n.id_noticia = x.id_noticia
  JOIN PORTAL.RADAR_TC_OBJETO o ON o.id_objeto = n.id_objeto
  JOIN PORTAL.RADAR_TC_TIPO_OBJETO t ON t.id_tipo_objeto = o.id_tipo_objeto
 WHERE x.encuesta IS NOT NULL AND t.nombre_tipo_objeto <> 'ENCUESTA DINAMICA';

IF EXISTS (SELECT 1 FROM @errores)
BEGIN
    SELECT mensaje AS [No se aplicó nada. Corrige la configuración:] FROM @errores ORDER BY n;
    RETURN;
END;

BEGIN TRAN;

-- ---------- A. Vistas de inicio ----------
IF @soloEstasEnInicio = 1
    UPDATE v SET en_inicio = 0, fec_act = @hoy, usr_act = @usuario
      FROM PORTAL.RADAR_TC_VISTA v
     WHERE v.en_inicio = 1 AND NOT EXISTS (SELECT 1 FROM @inicio i WHERE i.id_vista = v.id_vista);

UPDATE v SET en_inicio = 1, posicion = i.orden, tipo_vista = ISNULL(v.tipo_vista, 'NOTICIAS'), fec_act = @hoy, usr_act = @usuario
  FROM PORTAL.RADAR_TC_VISTA v JOIN @inicio i ON i.id_vista = v.id_vista;

-- ---------- B. Carruseles ----------
UPDATE g SET carrusel = 1, elementos_visibles = c.visibles, fec_act = @hoy, usr_act = @usuario
  FROM PORTAL.RADAR_TC_GRUPO_NOTICIA g JOIN @carrusel c ON c.id_grupo = g.id_gpo_noticia;

-- ---------- C. Anchos ----------
UPDATE s SET fila = a.fila, columna = a.columna, ancho_col = a.ancho, ancho_col_md = a.ancho_md,
             mostrar_titulo = ISNULL(a.mostrar_titulo, s.mostrar_titulo), fec_act = @hoy, usr_act = @usuario
  FROM PORTAL.RADAR_TC_SECCION s JOIN @anchos a ON a.id_seccion = s.id_seccion;

-- ---------- D. Tableros: la vista ----------
DECLARE @posTablero INT = ISNULL((SELECT MAX(posicion) FROM PORTAL.RADAR_TC_VISTA), 0);

INSERT INTO PORTAL.RADAR_TC_VISTA (nombre_vista, desc_vista, comentario_vista, es_principal, posicion, fec_ini, fec_fin, activo,
                                   fec_act, usr_act, fec_crea, usr_crea, en_inicio, tipo_vista, IdEncuesta)
SELECT t.nombre_vista, ISNULL(t.descripcion, t.nombre_vista), CONCAT(N'Tablero de la encuesta ', t.encuesta), 0,
       @posTablero + ROW_NUMBER() OVER (ORDER BY t.nombre_vista), @hoy, @fin, 1, @hoy, @usuario, @hoy, @usuario,
       0, 'TABLERO',
       (SELECT MIN(e.id_encuesta) FROM PORTAL.RADAR_VW_ENCUESTA e WHERE e.nombre_encuesta = t.encuesta AND e.vigente = 1)
  FROM @tableros t
 WHERE NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_VISTA v WHERE v.nombre_vista = t.nombre_vista AND v.activo = 1);

UPDATE v SET tipo_vista = 'TABLERO', desc_vista = ISNULL(t.descripcion, v.desc_vista),
             IdEncuesta = (SELECT MIN(e.id_encuesta) FROM PORTAL.RADAR_VW_ENCUESTA e WHERE e.nombre_encuesta = t.encuesta AND e.vigente = 1),
             fec_act = @hoy, usr_act = @usuario
  FROM PORTAL.RADAR_TC_VISTA v JOIN @tableros t ON t.nombre_vista = v.nombre_vista
 WHERE v.activo = 1;

-- ---------- D. Tableros: sus 5 secciones (solo las que falten; las que ya están se reacomodan) ----------
DECLARE @secc TABLE (acomodo VARCHAR(20), tipo VARCHAR(20), nombre NVARCHAR(100), orden INT,
                     fila INT, columna INT, ancho TINYINT, ancho_md TINYINT, de_color BIT);
INSERT INTO @secc VALUES
 ('TRES_COLUMNAS', 'CONTEOS', N'Indicadores', 1, 1, 1, 2,    12,   1),
 ('TRES_COLUMNAS', 'PERIODO', N'Periodo',     2, 1, 2, 6,    12,   1),
 ('TRES_COLUMNAS', 'FILTROS', N'Filtros',     3, 1, 2, NULL, NULL, 0),
 ('TRES_COLUMNAS', 'GRID',    N'Capturas',    4, 1, 2, NULL, NULL, 0),
 ('TRES_COLUMNAS', 'DETALLE', N'Captura',     5, 1, 3, 4,    12,   0),
 ('APILADO',       'CONTEOS', N'Indicadores', 1, 1, 1, 8,    12,   1),
 ('APILADO',       'PERIODO', N'Periodo',     2, 1, 2, 4,    12,   1),
 ('APILADO',       'FILTROS', N'Filtros',     3, 2, 1, 12,   NULL, 0),
 ('APILADO',       'GRID',    N'Capturas',    4, 3, 1, 8,    12,   0),
 ('APILADO',       'DETALLE', N'Captura',     5, 3, 2, 4,    12,   0);

INSERT INTO PORTAL.RADAR_TC_SECCION (id_vista, nombre_seccion, desc_seccion, comentario, color_border, color_background, es_principal, posicion,
                                     fec_ini, fec_fin, activo, fec_act, usr_act, fec_crea, usr_crea,
                                     fila, columna, ancho_col, ancho_col_md, tipo_seccion, parametro_seccion, mostrar_titulo)
SELECT v.id_vista, s.nombre, NULL, CONCAT(N'Tablero · ', s.tipo),
       CASE WHEN s.de_color = 1 THEN ISNULL(t.color, '#e3e5e8') ELSE '#e3e5e8' END,
       CASE WHEN s.de_color = 1 THEN ISNULL(t.color, '#ffffff') ELSE '#ffffff' END,
       0, s.orden, @hoy, @fin, 1, @hoy, @usuario, @hoy, @usuario,
       s.fila, s.columna, s.ancho, s.ancho_md, s.tipo,
       CASE WHEN s.tipo = 'FILTROS' AND t.umbral IS NOT NULL THEN CONCAT('umbral=', CONVERT(VARCHAR(30), CONVERT(DECIMAL(18,0), t.umbral))) END,
       0
  FROM @tableros t
  JOIN PORTAL.RADAR_TC_VISTA v ON v.nombre_vista = t.nombre_vista AND v.activo = 1
  JOIN @secc s ON s.acomodo = t.acomodo
 WHERE NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_SECCION x WHERE x.id_vista = v.id_vista AND x.activo = 1 AND x.tipo_seccion = s.tipo);

UPDATE x SET fila = s.fila, columna = s.columna, ancho_col = s.ancho, ancho_col_md = s.ancho_md, posicion = s.orden,
             parametro_seccion = CASE WHEN s.tipo = 'FILTROS' THEN
                                     CASE WHEN t.umbral IS NOT NULL THEN CONCAT('umbral=', CONVERT(VARCHAR(30), CONVERT(DECIMAL(18,0), t.umbral))) END
                                 ELSE x.parametro_seccion END,
             color_border = CASE WHEN s.de_color = 1 AND t.color IS NOT NULL THEN t.color ELSE x.color_border END,
             color_background = CASE WHEN s.de_color = 1 AND t.color IS NOT NULL THEN t.color ELSE x.color_background END,
             fec_act = @hoy, usr_act = @usuario
  FROM PORTAL.RADAR_TC_SECCION x
  JOIN PORTAL.RADAR_TC_VISTA v ON v.id_vista = x.id_vista AND v.activo = 1
  JOIN @tableros t ON t.nombre_vista = v.nombre_vista
  JOIN @secc s ON s.acomodo = t.acomodo AND s.tipo = x.tipo_seccion
 WHERE x.activo = 1;

-- ---------- E. Noticias ----------
UPDATE n SET IdVistaDestino = COALESCE(x.id_vista_destino,
                                       (SELECT v.id_vista FROM PORTAL.RADAR_TC_VISTA v WHERE v.nombre_vista = x.tablero_destino AND v.activo = 1),
                                       n.IdVistaDestino),
             IdEncuesta = CASE WHEN x.encuesta IS NOT NULL
                               THEN (SELECT MIN(e.id_encuesta) FROM PORTAL.RADAR_VW_ENCUESTA e WHERE e.nombre_encuesta = x.encuesta AND e.vigente = 1)
                               ELSE n.IdEncuesta END,
             fec_act = @hoy, usr_act = @usuario
  FROM PORTAL.RADAR_TC_NOTICIA n JOIN @noticias x ON x.id_noticia = n.id_noticia;

-- ---------- Resultado ----------
SELECT v.id_vista AS [#], v.nombre_vista AS Vista, v.en_inicio AS [Al entrar], v.posicion AS Orden,
       ISNULL(v.tipo_vista, 'NOTICIAS') AS Tipo, e.nombre_encuesta AS Encuesta,
       (SELECT COUNT(*) FROM PORTAL.RADAR_TC_SECCION s WHERE s.id_vista = v.id_vista AND s.activo = 1) AS Secciones
  FROM PORTAL.RADAR_TC_VISTA v
  LEFT JOIN PORTAL.RADAR_VW_ENCUESTA e ON e.id_encuesta = v.IdEncuesta
 WHERE v.activo = 1 AND (v.en_inicio = 1 OR v.tipo_vista = 'TABLERO'
       OR v.id_vista IN (SELECT id_vista_destino FROM @noticias))
 ORDER BY v.en_inicio DESC, v.posicion;

SELECT s.id_vista AS [# vista], s.id_seccion AS [# sección], s.nombre_seccion AS Sección, s.tipo_seccion AS Zona,
       s.fila AS Fila, s.columna AS Columna, s.ancho_col AS Ancho, s.ancho_col_md AS [Ancho tableta], s.parametro_seccion AS Parámetro
  FROM PORTAL.RADAR_TC_SECCION s
  JOIN PORTAL.RADAR_TC_VISTA v ON v.id_vista = s.id_vista AND v.activo = 1 AND v.tipo_vista = 'TABLERO'
 WHERE s.activo = 1
 ORDER BY s.id_vista, s.fila, s.columna, s.posicion;

SELECT g.id_gpo_noticia AS [# grupo], g.nombre_gpo_noticia AS Grupo, g.elementos_visibles AS Visibles
  FROM PORTAL.RADAR_TC_GRUPO_NOTICIA g WHERE g.carrusel = 1 AND g.activo = 1 ORDER BY g.id_gpo_noticia;

SELECT n.id_noticia AS [# noticia], n.val1 AS Noticia, n.IdVistaDestino AS [# vista destino], vd.nombre_vista AS [Vista destino],
       e.nombre_encuesta AS Encuesta
  FROM PORTAL.RADAR_TC_NOTICIA n
  JOIN @noticias x ON x.id_noticia = n.id_noticia
  LEFT JOIN PORTAL.RADAR_TC_VISTA vd ON vd.id_vista = n.IdVistaDestino
  LEFT JOIN PORTAL.RADAR_VW_ENCUESTA e ON e.id_encuesta = n.IdEncuesta
 ORDER BY n.id_noticia;

IF @aplicar = 1
BEGIN
    COMMIT;
    PRINT N'Configuración guardada.';
END
ELSE
BEGIN
    ROLLBACK;
    PRINT N'Solo revisión (@aplicar = 0): no se guardó nada. Si el resultado es correcto, cambia @aplicar = 1 y vuelve a ejecutar.';
END;
