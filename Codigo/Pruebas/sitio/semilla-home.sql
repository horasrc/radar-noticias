-- ==========================================================================
-- Sitio de prueba · Requisitos_Radar: página /radar/home (solo RADAR_PRUEBA)
-- Requiere Codigo\SQL\12_RADAR_home_tablero.sql. Re-ejecutable: borra lo que creó antes
-- (usr_crea = 'semilla-home') y lo vuelve a crear.
--
--   Vistas de inicio:   Indicadores (carrusel), Menús generales (herramientas y accesos rápidos en
--                       carrusel) y "Ejemplos de acciones" (una noticia por cada tipo de acción).
--   Vistas bajo demanda (aparecen al dar clic en una noticia):
--       Ventas cantadas      TABLERO de la encuesta "Ventas cantadas"   ← Accesos rápidos › Mis Cantadas
--       Mi gestión de citas  TABLERO de "Gestión de citas"              ← Accesos rápidos › Gestión Citas
--       Mis oportunidades    TABLERO de "Seguimiento de visitas…"       ← Accesos rápidos › Oportunidades
--       Vista Mis Oportunidades (ya existía, de noticias)               ← Accesos rápidos › Mi Avance
--   Las encuestas las crea el sitio al iniciar (src\SemillaTableros.cs) y las liga por nombre;
--   si ya existen, el bloque final de este script también las liga.
--   El Gerente de Plaza (200100) pasa a alcance SUCURSAL para ver a su equipo en los tableros.
-- ==========================================================================
SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRAN;

DECLARE @u VARCHAR(50) = 'semilla-home', @hoy DATETIME2 = SYSDATETIME(), @fin DATETIME2 = '2999-12-31';

-- ---------------- Limpieza de una corrida anterior ----------------
DELETE j FROM PORTAL.RADAR_TC_JERARQUIA_NOTICIA j JOIN PORTAL.RADAR_TC_NOTICIA n ON n.id_noticia = j.id_noticia_hijo WHERE n.usr_crea = @u;
DELETE FROM PORTAL.RADAR_TC_NOTICIA WHERE usr_crea = @u;
DELETE g FROM PORTAL.RADAR_TC_GRUPO_NOTICIA g WHERE g.usr_crea = @u;
DELETE s FROM PORTAL.RADAR_TC_SECCION s WHERE s.usr_crea = @u;
DELETE FROM PORTAL.RADAR_TC_VISTA WHERE usr_crea = @u;
DELETE FROM PORTAL.RADAR_TC_OBJETO WHERE usr_crea = @u;
DELETE FROM PORTAL.RADAR_TC_PLANTILLA WHERE usr_crea = @u;

-- ---------------- Alcance del gerente (script 11): ve a los ejecutivos de su sucursal ----------------
UPDATE PORTAL.RADAR_TC_ESTRUCTURA_PUESTO SET alcance = 'SUCURSAL', fec_act = @hoy, usr_act = @u
 WHERE id_estructura = 1 AND clave_puesto = 200100 AND alcance <> 'SUCURSAL';

-- ---------------- Vistas de inicio: acomodo y carruseles ----------------
UPDATE PORTAL.RADAR_TC_VISTA SET en_inicio = 1, posicion = 1, tipo_vista = 'NOTICIAS' WHERE id_vista = 2;   -- Indicadores
UPDATE PORTAL.RADAR_TC_VISTA SET en_inicio = 1, posicion = 2, tipo_vista = 'NOTICIAS' WHERE id_vista = 3;   -- Menus Generales
UPDATE PORTAL.RADAR_TC_VISTA SET en_inicio = 0, tipo_vista = 'NOTICIAS' WHERE id_vista IN (1, 4, 5);

UPDATE PORTAL.RADAR_TC_SECCION SET fila = 1, columna = 1, ancho_col = 12, mostrar_titulo = 0 WHERE id_seccion = 2;   -- Indicadores
UPDATE PORTAL.RADAR_TC_SECCION SET fila = 1, columna = 1, ancho_col = 12, mostrar_titulo = 1 WHERE id_seccion = 3;   -- Centro de herramientas
UPDATE PORTAL.RADAR_TC_SECCION SET fila = 2, columna = 1, ancho_col = 12, mostrar_titulo = 1 WHERE id_seccion = 4;   -- Accesos rápidos
UPDATE PORTAL.RADAR_TC_GRUPO_NOTICIA SET carrusel = 1, elementos_visibles = 4 WHERE id_gpo_noticia = 2;   -- KPIs
UPDATE PORTAL.RADAR_TC_GRUPO_NOTICIA SET carrusel = 1, elementos_visibles = 4 WHERE id_gpo_noticia = 3;   -- Herramientas
UPDATE PORTAL.RADAR_TC_GRUPO_NOTICIA SET carrusel = 1, elementos_visibles = 6 WHERE id_gpo_noticia = 4;   -- Accesos rápidos
-- "Vista Mis Oportunidades" (de noticias, bajo demanda desde "Mi Avance"): KPIs y pestañas lado a lado
UPDATE PORTAL.RADAR_TC_SECCION SET fila = 1, columna = 1, ancho_col = 7, ancho_col_md = 12 WHERE id_seccion = 5;
UPDATE PORTAL.RADAR_TC_SECCION SET fila = 1, columna = 2, ancho_col = 5, ancho_col_md = 12 WHERE id_seccion = 6;

-- ---------------- Plantilla de botón (sección 2 del tablero) ----------------
INSERT INTO PORTAL.RADAR_TC_PLANTILLA (nombre_plantilla, desc_plantilla, detalle_plantilla, es_principal, posicion, fec_ini, fec_fin, activo, fec_act, usr_act, fec_crea, usr_crea)
VALUES ('rh_boton', N'Botón rojo de una línea (tableros de /radar/home)',
N'<style>.rh-btn-{fila}{display:inline-flex;align-items:center;gap:.35rem;background:{clr_bkg};color:{clr_txt1}!important;border:1px solid {clr_brd};border-radius:4px;padding:.25rem .8rem;font-size:.78rem;font-weight:600;white-space:nowrap}.rh-btn-{fila}:hover{filter:brightness(.92)}</style>
<a {href-target} {target_objeto} {onClic} {elementoModal} class="{clases} rh-btn-{fila}"><i class="{ico}"></i>{txt1}</a>',
0, 0, @hoy, @fin, 1, @hoy, @u, @hoy, @u);
DECLARE @plBoton BIGINT = SCOPE_IDENTITY();
DECLARE @plAcceso BIGINT = 10;   -- s4_general (botón de accesos rápidos)

-- ---------------- Objetos (acciones) de ejemplo ----------------
DECLARE @tHtml BIGINT = (SELECT id_tipo_objeto FROM PORTAL.RADAR_TC_TIPO_OBJETO WHERE nombre_tipo_objeto = 'POPUP_HTML');
DECLARE @tParcial BIGINT = (SELECT id_tipo_objeto FROM PORTAL.RADAR_TC_TIPO_OBJETO WHERE nombre_tipo_objeto = 'PARCIAL_POPUP');
DECLARE @tVista BIGINT = (SELECT id_tipo_objeto FROM PORTAL.RADAR_TC_TIPO_OBJETO WHERE nombre_tipo_objeto = 'VISTA_PARCIAL');
DECLARE @tLink BIGINT = (SELECT id_tipo_objeto FROM PORTAL.RADAR_TC_TIPO_OBJETO WHERE nombre_tipo_objeto = 'HIPERVINCULO');
DECLARE @tVacio BIGINT = (SELECT id_tipo_objeto FROM PORTAL.RADAR_TC_TIPO_OBJETO WHERE nombre_tipo_objeto = 'VACIO');
DECLARE @tEnc BIGINT = (SELECT id_tipo_objeto FROM PORTAL.RADAR_TC_TIPO_OBJETO WHERE nombre_tipo_objeto = 'ENCUESTA DINAMICA');
DECLARE @dt NVARCHAR(100) = N'data-bs-toggle="modal" data-bs-target=';

-- imagenobjeto admite 150 caracteres: la imagen es un archivo del sitio de prueba (web\imagenes)
DECLARE @img NVARCHAR(150) = N'<img src="/imagenes/ejemplo-campana.svg" alt="Avance de la campaña" style="width:100%" />';

DECLARE @o TABLE (clave VARCHAR(20) PRIMARY KEY, id BIGINT);
INSERT INTO PORTAL.RADAR_TC_OBJETO (id_tipo_objeto, nombre_objeto, desc_objeto, icono_objeto, color_icono_objeto, clase_objeto, data_target_objeto, target_objeto, vinculo_objeto, imagenobjeto, texto_objeto, activo, fec_ini, fec_fin, fec_act, usr_act, fec_crea, usr_crea)
OUTPUT CASE inserted.nombre_objeto
         WHEN N'Ejemplo · Modal HTML' THEN 'html' WHEN N'Ejemplo · Modal imagen' THEN 'imagen'
         WHEN N'Ejemplo · Vista parcial' THEN 'parcial' WHEN N'Ejemplo · Vista' THEN 'vista'
         WHEN N'Ejemplo · Vínculo' THEN 'link' WHEN N'Ejemplo · Sin acción' THEN 'vacio'
         WHEN N'Historial de ventas' THEN 'historial' WHEN N'Rachas' THEN 'rachas' END, inserted.id_objeto INTO @o
VALUES
 (@tHtml, N'Ejemplo · Modal HTML', N'divModal', N'bi bi-file-richtext', N'#1a56c4', N'card-link open-prompts-modal', @dt, NULL, N'href="#"', NULL,
  N'<h6>Campaña de fin de año</h6><p>Este texto es HTML guardado en el objeto (<code>texto_objeto</code>). Sirve para avisos, guiones de venta o instrucciones.</p><ul><li>Meta de la semana: <strong>12 ventas</strong></li><li>Producto foco: <strong>TDC</strong></li></ul>',
  1, @hoy, @fin, @hoy, @u, @hoy, @u),
 (@tHtml, N'Ejemplo · Modal imagen', N'divModal', N'bi bi-image', N'#1a56c4', N'card-link open-prompts-modal', @dt, NULL, N'href="#"', @img, NULL,
  1, @hoy, @fin, @hoy, @u, @hoy, @u),
 (@tParcial, N'Ejemplo · Vista parcial', N'divModulo', N'bi bi-window-stack', N'#1a56c4', N'card-link', @dt, NULL, N'href="#"', NULL, NULL,
  1, @hoy, @fin, @hoy, @u, @hoy, @u),
 (@tVista, N'Ejemplo · Vista', N'divVista', N'bi bi-layout-text-window', N'#1a56c4', N'card-link', NULL, NULL, N'href="#"', NULL, NULL,
  1, @hoy, @fin, @hoy, @u, @hoy, @u),
 (@tLink, N'Ejemplo · Vínculo', N'divLink', N'bi bi-box-arrow-up-right', N'#1a56c4', N'card-link', NULL, N'target="_blank"', N'href="https://getbootstrap.com/docs/5.2/"', NULL, NULL,
  1, @hoy, @fin, @hoy, @u, @hoy, @u),
 (@tVacio, N'Ejemplo · Sin acción', N'divVacio', N'bi bi-dash-circle', N'#787878', N'card-link', NULL, NULL, N'href="#"', NULL, NULL,
  1, @hoy, @fin, @hoy, @u, @hoy, @u),
 (@tHtml, N'Historial de ventas', N'divModal', N'bi bi-clock-history', N'#ffffff', N'card-link open-prompts-modal', @dt, NULL, N'href="#"', NULL,
  N'<p>El historial completo está en el grid del tablero: elige <strong>Total</strong> en la sección 1 y filtra por KPI en la sección 3.</p>',
  1, @hoy, @fin, @hoy, @u, @hoy, @u),
 (@tHtml, N'Rachas', N'divModal', N'bi bi-fire', N'#ffffff', N'card-link open-prompts-modal', @dt, NULL, N'href="#"', NULL,
  N'<p>La <strong>racha</strong> cuenta los días hábiles seguidos en los que capturaste (o en los que no). Un jefe la ve por persona en la pestaña <em>Mi equipo</em>.</p>',
  1, @hoy, @fin, @hoy, @u, @hoy, @u);

DECLARE @oEncuesta BIGINT = (SELECT TOP 1 id_objeto FROM PORTAL.RADAR_TC_OBJETO WHERE id_tipo_objeto = @tEnc AND activo = 1 ORDER BY id_objeto);

-- ---------------- Vistas nuevas ----------------
DECLARE @v TABLE (clave VARCHAR(20) PRIMARY KEY, id INT);
INSERT INTO PORTAL.RADAR_TC_VISTA (nombre_vista, desc_vista, comentario_vista, es_principal, posicion, fec_ini, fec_fin, activo, fec_act, usr_act, fec_crea, usr_crea, en_inicio, tipo_vista)
OUTPUT CASE inserted.nombre_vista WHEN N'Ejemplos de acciones' THEN 'ejemplos' WHEN N'Ventas cantadas' THEN 'ventas'
         WHEN N'Mi gestión de citas' THEN 'citas' WHEN N'Mis oportunidades' THEN 'oport' END, inserted.id_vista INTO @v
VALUES
 (N'Ejemplos de acciones', N'Una noticia por cada forma de configurar su acción en el administrador de noticias', N'Sitio de prueba', 0, 3, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 1, 'NOTICIAS'),
 (N'Ventas cantadas', N'Registra tu actividad diaria', N'Tablero de la encuesta Ventas cantadas', 0, 10, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 0, 'TABLERO'),
 (N'Mi gestión de citas', N'Captura y gestión de actividad comercial', N'Tablero de la encuesta Gestión de citas', 0, 11, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 0, 'TABLERO'),
 (N'Mis oportunidades', N'Top clientes para gestionar en la semana', N'Tablero de la encuesta Seguimiento de visitas a clientes', 0, 12, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 0, 'TABLERO');

DECLARE @vEj INT = (SELECT id FROM @v WHERE clave = 'ejemplos'), @vVen INT = (SELECT id FROM @v WHERE clave = 'ventas'),
        @vCit INT = (SELECT id FROM @v WHERE clave = 'citas'), @vOpo INT = (SELECT id FROM @v WHERE clave = 'oport');

-- ---------------- Secciones ----------------
--   Ventas cantadas (captura 6):  1 | 2,3,4 | 5   (anchos 2 | 6 | 4; en tableta cada columna completa)
--   Citas y oportunidades (capturas 8 y 9): 1 y 2 arriba (8 | 4); 3; 4 y 5 abajo (8 | 4)
DECLARE @s TABLE (clave VARCHAR(20) PRIMARY KEY, id INT);
INSERT INTO PORTAL.RADAR_TC_SECCION (id_vista, nombre_seccion, desc_seccion, comentario, color_border, color_background, es_principal, posicion, fec_ini, fec_fin, activo, fec_act, usr_act, fec_crea, usr_crea,
                                     fila, columna, ancho_col, ancho_col_md, tipo_seccion, parametro_seccion, mostrar_titulo)
OUTPUT inserted.comentario, inserted.id_seccion INTO @s
VALUES
 (@vEj, N'Acciones de una noticia', N'Da clic en cada una: así se comporta cada tipo de acción configurado en Noticias › Acciones', 'ej', '#e3e5e8', '#ffffff', 0, 1, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 1, 1, 12, NULL, 'NOTICIAS', NULL, 1),
 (@vVen, N'Indicadores', NULL, 'ven1', '#cfdcea', '#cfdcea', 0, 1, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 1, 1, 2, 12, 'CONTEOS', NULL, 0),
 (@vVen, N'Periodo', NULL, 'ven2', '#cfdcea', '#cfdcea', 0, 2, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 1, 2, 6, 12, 'PERIODO', NULL, 0),
 (@vVen, N'Filtros', NULL, 'ven3', '#e3e5e8', '#ffffff', 0, 3, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 1, 2, NULL, NULL, 'FILTROS', 'umbral=100000', 0),
 (@vVen, N'Capturas', NULL, 'ven4', '#e3e5e8', '#ffffff', 0, 4, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 1, 2, NULL, NULL, 'GRID', NULL, 0),
 (@vVen, N'Captura', NULL, 'ven5', '#e3e5e8', '#ffffff', 0, 5, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 1, 3, 4, 12, 'DETALLE', NULL, 0),
 (@vCit, N'Indicadores', NULL, 'cit1', '#f6df8f', '#f9e9b0', 0, 1, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 1, 1, 8, 12, 'CONTEOS', NULL, 0),
 (@vCit, N'Periodo', NULL, 'cit2', '#f6df8f', '#f9e9b0', 0, 2, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 1, 2, 4, 12, 'PERIODO', NULL, 0),
 (@vCit, N'Filtros', NULL, 'cit3', '#e3e5e8', '#ffffff', 0, 3, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 2, 1, 12, NULL, 'FILTROS', 'umbral=100000', 0),
 (@vCit, N'Citas', NULL, 'cit4', '#e3e5e8', '#ffffff', 0, 4, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 3, 1, 8, 12, 'GRID', NULL, 0),
 (@vCit, N'Captura', NULL, 'cit5', '#e3e5e8', '#ffffff', 0, 5, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 3, 2, 4, 12, 'DETALLE', NULL, 0),
 (@vOpo, N'Indicadores', NULL, 'opo1', '#bfe3c4', '#d7efda', 0, 1, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 1, 1, 8, 12, 'CONTEOS', NULL, 0),
 (@vOpo, N'Periodo', NULL, 'opo2', '#bfe3c4', '#d7efda', 0, 2, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 1, 2, 4, 12, 'PERIODO', NULL, 0),
 (@vOpo, N'Filtros', NULL, 'opo3', '#e3e5e8', '#ffffff', 0, 3, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 2, 1, 12, NULL, 'FILTROS', NULL, 0),
 (@vOpo, N'Clientes', NULL, 'opo4', '#e3e5e8', '#ffffff', 0, 4, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 3, 1, 8, 12, 'GRID', NULL, 0),
 (@vOpo, N'Gestión del cliente', NULL, 'opo5', '#e3e5e8', '#ffffff', 0, 5, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 3, 2, 4, 12, 'DETALLE', NULL, 0);

-- ---------------- Grupos ----------------
DECLARE @g TABLE (clave VARCHAR(20) PRIMARY KEY, id INT);
INSERT INTO PORTAL.RADAR_TC_GRUPO_NOTICIA (id_seccion, nombre_gpo_noticia, desc_gpo_noticia, es_principal, posicion, fec_ini, fec_fin, activo, fec_act, usr_act, fec_crea, usr_crea, carrusel, elementos_visibles)
OUTPUT CASE inserted.nombre_gpo_noticia WHEN N'Ejemplos de acciones' THEN 'ej' WHEN N'Botones de ventas' THEN 'ven2'
         WHEN N'Botones de citas' THEN 'cit2' WHEN N'Botones de oportunidades' THEN 'opo2' END, inserted.id_gpo_noticia INTO @g
VALUES
 ((SELECT id FROM @s WHERE clave = 'ej'),   N'Ejemplos de acciones', N'Una noticia por tipo de acción', 0, 1, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 1, 4),
 ((SELECT id FROM @s WHERE clave = 'ven2'), N'Botones de ventas', NULL, 0, 1, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 0, NULL),
 ((SELECT id FROM @s WHERE clave = 'cit2'), N'Botones de citas', NULL, 0, 1, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 0, NULL),
 ((SELECT id FROM @s WHERE clave = 'opo2'), N'Botones de oportunidades', NULL, 0, 1, @hoy, @fin, 1, @hoy, @u, @hoy, @u, 0, NULL);

-- ---------------- Noticias (copian persona, puesto, cencos y origen de "Oportunidades", id 15) ----------------
DECLARE @n TABLE (orden INT IDENTITY, grupo INT, plantilla BIGINT, objeto BIGINT, icono VARCHAR(60), txt1 NVARCHAR(200), txt2 NVARCHAR(200),
                  clr_brd VARCHAR(10), clr_bkg VARCHAR(10), clr_txt VARCHAR(10), clr_ico VARCHAR(10), accion NVARCHAR(400), vista INT);
DECLARE @gEj INT = (SELECT id FROM @g WHERE clave = 'ej');
INSERT INTO @n (grupo, plantilla, objeto, icono, txt1, txt2, clr_brd, clr_bkg, clr_txt, clr_ico, accion, vista) VALUES
 (@gEj, @plAcceso, (SELECT id FROM @o WHERE clave = 'html'),    'bi bi-file-richtext',      N'Modal HTML', NULL,       '#c6c6c6', '#ffffff', '#3f3f3f', '#1a56c4', NULL, NULL),
 (@gEj, @plAcceso, (SELECT id FROM @o WHERE clave = 'imagen'),  'bi bi-image',              N'Modal imagen', NULL,     '#c6c6c6', '#ffffff', '#3f3f3f', '#1a56c4', NULL, NULL),
 (@gEj, @plAcceso, (SELECT id FROM @o WHERE clave = 'parcial'), 'bi bi-window-stack',       N'Vista parcial', NULL,'#c6c6c6', '#ffffff', '#3f3f3f', '#1a56c4', N'../CapturasDinamicas/CapturaParcial/1', NULL),
 (@gEj, @plAcceso, @oEncuesta,                                  'bi bi-ui-checks',          N'Encuesta', NULL,     '#c6c6c6', '#ffffff', '#3f3f3f', '#1a56c4', NULL, NULL),
 (@gEj, @plAcceso, @oEncuesta,                                  'bi bi-ui-checks-grid',     N'Encuesta + vista', NULL,     '#c60000', '#ffecec', '#3f3f3f', '#e20000', NULL, @vVen),
 (@gEj, @plAcceso, (SELECT id FROM @o WHERE clave = 'vista'),   'bi bi-layout-text-window', N'Abrir vista', NULL,   '#c6c6c6', '#ffffff', '#3f3f3f', '#1a56c4', NULL, @vCit),
 (@gEj, @plAcceso, (SELECT id FROM @o WHERE clave = 'link'),    'bi bi-box-arrow-up-right', N'Vínculo', NULL,      '#c6c6c6', '#ffffff', '#3f3f3f', '#1a56c4', NULL, NULL),
 (@gEj, @plAcceso, (SELECT id FROM @o WHERE clave = 'vacio'),   'bi bi-dash-circle',        N'Sin acción', NULL,           '#c6c6c6', '#ffffff', '#3f3f3f', '#787878', NULL, NULL),
 ((SELECT id FROM @g WHERE clave = 'ven2'), @plBoton, (SELECT id FROM @o WHERE clave = 'historial'), 'bi bi-clock-history', N'Historial ventas', NULL, '#d6001c', '#d6001c', '#ffffff', '#ffffff', NULL, NULL),
 ((SELECT id FROM @g WHERE clave = 'ven2'), @plBoton, (SELECT id FROM @o WHERE clave = 'rachas'),    'bi bi-fire',          N'Rachas', NULL,           '#d6001c', '#d6001c', '#ffffff', '#ffffff', NULL, NULL),
 ((SELECT id FROM @g WHERE clave = 'ven2'), @plBoton, (SELECT id FROM @o WHERE clave = 'vista'),     'bi bi-calendar-check', N'Citas', NULL,           '#d6001c', '#d6001c', '#ffffff', '#ffffff', NULL, @vCit),
 ((SELECT id FROM @g WHERE clave = 'cit2'), @plBoton, (SELECT id FROM @o WHERE clave = 'vista'),     'bi bi-bag-check',     N'Mis ventas', NULL,       '#d6001c', '#ffffff', '#d6001c', '#d6001c', NULL, @vVen),
 ((SELECT id FROM @g WHERE clave = 'cit2'), @plBoton, (SELECT id FROM @o WHERE clave = 'rachas'),    'bi bi-fire',          N'Rachas', NULL,           '#d6001c', '#d6001c', '#ffffff', '#ffffff', NULL, NULL),
 ((SELECT id FROM @g WHERE clave = 'opo2'), @plBoton, (SELECT id FROM @o WHERE clave = 'vista'),     'bi bi-calendar-check', N'Citas', NULL,           '#d6001c', '#d6001c', '#ffffff', '#ffffff', NULL, @vCit),
 ((SELECT id FROM @g WHERE clave = 'opo2'), @plBoton, (SELECT id FROM @o WHERE clave = 'vista'),     'bi bi-bag-check',     N'Ventas', NULL,           '#d6001c', '#ffffff', '#d6001c', '#d6001c', NULL, @vVen);

DECLARE @max BIGINT = (SELECT ISNULL(MAX(id_noticia), 0) FROM PORTAL.RADAR_TC_NOTICIA);
INSERT INTO PORTAL.RADAR_TC_NOTICIA (id_noticia, id_usuario, id_grupo_noticia, id_plantilla, id_objeto, id_origen, id_consulta, icono, val1, val2,
       icono_mini1, color_icono, color_val1, color_val2, color_icono_mini1, color_border, color_background, accion_persona, es_principal, posicion,
       registro, cve_puesto, cencos, fecha_metrica, fec_ini, fec_fin, activo, fec_act, usr_act, fec_crea, usr_crea, id_estructura, IdVistaDestino)
SELECT @max + x.orden, b.id_usuario, x.grupo, x.plantilla, x.objeto, b.id_origen, b.id_consulta, x.icono, x.txt1, x.txt2,
       'bi bi-chevron-right', x.clr_ico, x.clr_txt, x.clr_txt, x.clr_ico, x.clr_brd, x.clr_bkg, x.accion, 0, x.orden,
       b.registro, b.cve_puesto, b.cencos, b.fecha_metrica, @hoy, @fin, 1, @hoy, @u, @hoy, @u, NULL, x.vista
  FROM @n x CROSS JOIN PORTAL.RADAR_TC_NOTICIA b
 WHERE b.id_noticia = 15;

INSERT INTO PORTAL.RADAR_TC_JERARQUIA_NOTICIA (id_noticia_padre, id_noticia_hijo, id_grupo_noticia, nivel, activo, fec_ini, fec_fin, fec_act, usr_act, fec_crea, usr_crea)
SELECT 0, n.id_noticia, n.id_grupo_noticia, 0, 1, @hoy, @fin, @hoy, @u, @hoy, @u FROM PORTAL.RADAR_TC_NOTICIA n WHERE n.usr_crea = @u;

-- ---------------- Accesos rápidos existentes → vistas bajo demanda ----------------
UPDATE PORTAL.RADAR_TC_NOTICIA SET id_objeto = (SELECT id FROM @o WHERE clave = 'vista'), IdVistaDestino = @vOpo, IdEncuesta = NULL, usr_act = @u, fec_act = @hoy WHERE id_noticia = 15;  -- Oportunidades
UPDATE PORTAL.RADAR_TC_NOTICIA SET id_objeto = (SELECT id FROM @o WHERE clave = 'vista'), IdVistaDestino = @vCit, IdEncuesta = NULL, usr_act = @u, fec_act = @hoy WHERE id_noticia = 16;  -- Gestión Citas
UPDATE PORTAL.RADAR_TC_NOTICIA SET id_objeto = @oEncuesta, IdVistaDestino = @vVen, usr_act = @u, fec_act = @hoy WHERE id_noticia = 18;                                                  -- Mis Cantadas: encuesta y luego su tablero
UPDATE PORTAL.RADAR_TC_NOTICIA SET id_objeto = (SELECT id FROM @o WHERE clave = 'vista'), IdVistaDestino = 4, usr_act = @u, fec_act = @hoy WHERE id_noticia = 19;                       -- Mi Avance: Vista Mis Oportunidades

-- ---------------- Ligar con las encuestas (si ya las creó el sitio) ----------------
DECLARE @ventas INT = (SELECT MIN(IdEncuesta) FROM portal.capturadinamica_tp_encuesta WHERE Nombre = N'Ventas cantadas');
DECLARE @citas INT = (SELECT MIN(IdEncuesta) FROM portal.capturadinamica_tp_encuesta WHERE Nombre = N'Gestión de citas');
DECLARE @visitas INT = (SELECT MIN(IdEncuesta) FROM portal.capturadinamica_tp_encuesta WHERE Nombre = N'Seguimiento de visitas a clientes');
UPDATE PORTAL.RADAR_TC_VISTA SET IdEncuesta = @ventas WHERE id_vista = @vVen;
UPDATE PORTAL.RADAR_TC_VISTA SET IdEncuesta = @citas WHERE id_vista = @vCit;
UPDATE PORTAL.RADAR_TC_VISTA SET IdEncuesta = @visitas WHERE id_vista = @vOpo;
UPDATE PORTAL.RADAR_TC_NOTICIA SET IdEncuesta = @ventas WHERE id_noticia = 18 OR (usr_crea = @u AND val1 = N'Encuesta + vista');
UPDATE PORTAL.RADAR_TC_NOTICIA SET IdEncuesta = @citas WHERE usr_crea = @u AND val1 = N'Encuesta';
IF @citas IS NOT NULL
    UPDATE PORTAL.RADAR_TC_NOTICIA SET accion_persona = CONCAT('../CapturasDinamicas/CapturaParcial/', @citas) WHERE usr_crea = @u AND val1 = N'Vista parcial';

COMMIT;

SELECT v.id_vista, v.nombre_vista, v.en_inicio, v.tipo_vista, v.IdEncuesta,
       (SELECT COUNT(*) FROM PORTAL.RADAR_TC_SECCION s WHERE s.id_vista = v.id_vista AND s.activo = 1) AS secciones
  FROM PORTAL.RADAR_TC_VISTA v WHERE v.activo = 1 ORDER BY v.en_inicio DESC, v.posicion, v.id_vista;
