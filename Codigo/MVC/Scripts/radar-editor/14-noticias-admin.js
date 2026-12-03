/* ==========================================================================
   RADAR · Administrador de noticias (P7)
   14-noticias-admin: pestaña "Estructura y noticias".

   Árbol Vista -> Sección -> Grupo, formulario de cada nivel (con la relación
   con su nivel superior e inferior) y la lista de noticias del grupo.
   El asistente de noticias está en 15-noticias-asistente.js y las pestañas
   de catálogos en 16-noticias-catalogos.js.
   ========================================================================== */

(function (RN, RE, $) {
    'use strict';

    var U = RE.util;

    var ICONOS = { vista: 'bi-window-stack', seccion: 'bi-layout-text-window', grupo: 'bi-collection', noticia: 'bi-card-text' };
    var NOMBRES = { vista: 'Vista', seccion: 'Sección', grupo: 'Grupo de noticias', noticia: 'Noticia' };

    var A = RN.adm = {
        arbol: null,
        cat: null,
        sel: null,               // { tipo, id } o { tipo, nuevo: true, padre }
        filtro: '',
        inactivos: false,
        urlBase: '',

        // ------------------------------------------------------------------
        iniciar: function () {
            var $r = $('#rnAdmin');
            if (!$r.length) { return; }
            A.urlBase = $r.attr('data-url-base');
            A.urlPublicacion = $r.attr('data-url-publicacion') || '#';
            // P8 · 3b: el gestor de grupos solo cambia noticias de sus grupos
            A.soloGrupos = $r.attr('data-solo-grupos') === 'true';
            if (A.soloGrupos) {
                $('#rnNuevaVista').remove();
                $('a[href="#rnTabPlantillas"], a[href="#rnTabAcciones"], a[href="#rnTabIconos"]').closest('li').remove();
            }
            RE.api.iniciar(A.urlBase);
            RN.ui.iniciar();
            RN.vista.cssExtra = ($r.attr('data-css-pagina') || '') ? [$r.attr('data-css-pagina')] : [];

            var $arbol = $('#rnArbol'), $det = $('#rnDetalle');
            $('#rnArbolBuscar').on('input', function () { A.filtro = $.trim($(this).val()).toLowerCase(); A.pintarArbol(); });
            $('#rnArbolInactivos').on('change', function () { A.inactivos = $(this).is(':checked'); A.pintarArbol(); });
            $('#rnArbolUso').on('change', function () { A.uso = $(this).val(); A.pintarArbol(); });
            $('#rnNuevaVista').on('click', function () { A.seleccionar({ tipo: 'vista', nuevo: true }); });

            $arbol.on('click', '.rn-nodo', function (e) {
                if ($(e.target).closest('.rn-nodo-mas').length) { return; }
                A.seleccionar({ tipo: $(this).attr('data-tipo'), id: U.entero($(this).attr('data-id'), 0) });
            });
            $arbol.on('keydown', '.rn-nodo', function (e) {
                if (e.which === 13 || e.which === 32) { e.preventDefault(); $(this).trigger('click'); }
            });
            $arbol.on('click', '.rn-nodo-mas', function () {
                var $n = $(this).closest('.rn-nodo'), tipo = $n.attr('data-tipo'), id = U.entero($n.attr('data-id'), 0);
                if (tipo === 'vista') { A.seleccionar({ tipo: 'seccion', nuevo: true, padre: id }); }
                else if (tipo === 'seccion') { A.seleccionar({ tipo: 'grupo', nuevo: true, padre: id }); }
                else if (tipo === 'grupo') { RN.asistente.abrir({ idGrupo: id }); }
            });

            $det.on('click', '.rn-guardar', function () { A.guardar($(this).closest('form')); });
            $det.on('submit', 'form', function (e) { e.preventDefault(); A.guardar($(this)); });
            $det.on('click', '.rn-activar', function () {
                A.activar($(this).attr('data-tipo'), U.entero($(this).attr('data-id'), 0), $(this).attr('data-activo') === '1');
            });
            $det.on('click', '.rn-nuevo-hijo', function () {
                var t = $(this).attr('data-tipo'), p = U.entero($(this).attr('data-padre'), 0);
                if (t === 'noticia') { RN.asistente.abrir({ idGrupo: p }); } else { A.seleccionar({ tipo: t, nuevo: true, padre: p }); }
            });
            $det.on('click', '.rn-ir', function (e) {
                e.preventDefault();
                A.seleccionar({ tipo: $(this).attr('data-tipo'), id: U.entero($(this).attr('data-id'), 0) });
            });
            $det.on('change', '[data-campo="IdVista"], [data-campo="IdSeccion"]', function () { A.pintarRelacionForm($(this).closest('form')); });

            // Noticias del grupo
            $det.on('submit', '.rn-filtro-noticias', function (e) { e.preventDefault(); A.cargarNoticias(); });
            $det.on('change', '.rn-filtro-noticias input[type="checkbox"]', function () { A.cargarNoticias(); });
            $det.on('click', '.rn-not-editar', function () { RN.asistente.abrir({ idNoticia: U.entero($(this).attr('data-id'), 0) }); });
            $det.on('click', '.rn-not-duplicar', function () { RN.asistente.abrir({ idNoticia: U.entero($(this).attr('data-id'), 0), duplicar: true }); });
            $det.on('click', '.rn-not-activar', function () {
                A.activar('noticia', U.entero($(this).attr('data-id'), 0), $(this).attr('data-activo') === '1', function () { A.cargarNoticias(); });
            });
            $det.on('change', '.rn-not-todas', function () {
                $det.find('.rn-not-check').prop('checked', $(this).is(':checked'));
                A.contarSeleccion();
            });
            $det.on('change', '.rn-not-check', function () { A.contarSeleccion(); });
            $det.on('click', '.rn-not-accion', function () {
                var ids = A.seleccionNoticias(), g = A.sel && A.sel.tipo === 'grupo' ? A.grupo(A.sel.id) : null;
                RN.asignarAccion.abrir({
                    urlBase: A.urlBase, cat: A.cat, ids: ids, idGrupo: g ? g.IdGrupo : null,
                    titulo: ids.length
                        ? U.formato('Se asignará la acción a {0} noticia(s) seleccionada(s).', ids.length)
                        : U.formato('Se asignará la acción a TODAS las noticias activas del grupo "{0}".', g ? g.Nombre : ''),
                    alTerminar: function () { A.recargar(function () { A.cargarNoticias(); }); }
                });
            });

            $('a[data-bs-toggle="tab"]').on('shown.bs.tab', function () {
                try { window.localStorage.setItem('rnTab', $(this).attr('href')); } catch (e) { /* sin almacenamiento */ }
            });

            A.recargar(function () {
                A.desdeHash();
                if (!A.sel) { A.pintarDetalle(); }
            });
            $(window).on('hashchange', function () { A.desdeHash(); });
        },

        /** #grupo=5 / #seccion=3 / #vista=1 / #noticia=12 (lo usa el editor de páginas). */
        desdeHash: function () {
            var m = /^#(vista|seccion|grupo|noticia)=(\d+)/.exec(window.location.hash || '');
            if (!m) { return; }
            bootstrap.Tab.getOrCreateInstance($('a[href="#rnTabEstructura"]')[0]).show();
            if (m[1] === 'noticia') {
                RN.asistente.abrir({ idNoticia: U.entero(m[2], 0) });
            } else {
                A.seleccionar({ tipo: m[1], id: U.entero(m[2], 0) });
            }
        },

        recargar: function (despues) {
            var pendientes = 2, fin = function () {
                pendientes--;
                if (pendientes === 0) {
                    RN.ui.catalogos(A.cat.Iconos, A.cat.Colores);
                    A.pintarFiltroUso();
                    A.pintarArbol();
                    if (RN.catalogos) { RN.catalogos.refrescar(); }
                    if (RE.shell) { RE.shell.refrescar(); }
                    if (despues) { despues(); }
                }
            };
            RE.api.llamar('Arbol', 'GET', null, function (d) { A.arbol = d; fin(); });
            RE.api.llamar('Catalogos', 'GET', null, function (d) { A.cat = d; fin(); });
        },

        // ------------------------------------------------------------------
        // Búsquedas en el árbol
        // ------------------------------------------------------------------
        vista: function (id) { return U.buscar(A.arbol.Vistas, function (x) { return x.IdVista === id; }); },
        seccion: function (id) { return U.buscar(A.arbol.Secciones, function (x) { return x.IdSeccion === id; }); },
        grupo: function (id) { return U.buscar(A.arbol.Grupos, function (x) { return x.IdGrupo === id; }); },

        /** { vista, seccion, grupo } de un grupo. */
        ruta: function (idGrupo) {
            var g = A.grupo(idGrupo), s = g ? A.seccion(g.IdSeccion) : null, v = s ? A.vista(s.IdVista) : null;
            return { vista: v, seccion: s, grupo: g };
        },

        textoRuta: function (idGrupo) {
            var r = A.ruta(idGrupo);
            return (r.vista ? r.vista.Nombre : '?') + ' › ' + (r.seccion ? r.seccion.Nombre : '?') + ' › ' + (r.grupo ? r.grupo.Nombre : '?');
        },

        // ------------------------------------------------------------------
        // Árbol
        // ------------------------------------------------------------------
        /** Opciones del filtro por uso: todas, sin usar, en alguna página o en una página en particular. */
        pintarFiltroUso: function () {
            var $s = $('#rnArbolUso'), actual = A.uso || '', pags = A.arbol.Paginas || [];
            var h = '<option value="">Todas (usadas y sin usar)</option>' +
                '<option value="sin">Sin usar en ninguna página</option>' +
                '<option value="con">Usadas en alguna página</option>';
            if (pags.length) {
                h += '<optgroup label="Usadas en la página…">';
                for (var i = 0; i < pags.length; i++) {
                    h += '<option value="p' + pags[i].Id + '">' + U.escapar(pags[i].Nombre) + (pags[i].Activo ? '' : ' (borrador)') + '</option>';
                }
                h += '</optgroup>';
            }
            $s.html(h).val(actual);
            if ($s.val() !== actual) { A.uso = ''; $s.val(''); }
        },

        /** ¿El elemento cumple el filtro de uso en páginas? */
        cumpleUso: function (x) {
            var u = A.uso || '', ps = x.Paginas ? String(x.Paginas).split(',') : [];
            if (!u) { return true; }
            if (u === 'sin') { return ps.length === 0; }
            if (u === 'con') { return ps.length > 0; }
            return ps.indexOf(u.substring(1)) >= 0;
        },

        /** Nombres de las páginas donde se ve un elemento (para el título del nodo). */
        nombresPaginas: function (x) {
            var ps = x.Paginas ? String(x.Paginas).split(',') : [], r = [];
            for (var i = 0; i < ps.length; i++) {
                var p = U.buscar(A.arbol.Paginas || [], function (y) { return String(y.Id) === ps[i]; });
                r.push(p ? p.Nombre : '#' + ps[i]);
            }
            return r;
        },

        pintarArbol: function () {
            if (!A.arbol) { return; }
            var f = A.filtro, html = '', i, j, k, total = 0, conUso = !!A.uso;
            var ve = function (x) { return A.inactivos || x.Activo; };
            var coincide = function (x) { return !f || (x.Nombre + ' ' + (x.Descripcion || '')).toLowerCase().indexOf(f) >= 0; };
            // Un elemento se muestra si cumple el texto Y el uso; sus padres aparecen atenuados como contexto.
            for (i = 0; i < A.arbol.Vistas.length; i++) {
                var v = A.arbol.Vistas[i], hs = '', vT = coincide(v), vOk = vT && A.cumpleUso(v);
                if (!ve(v)) { continue; }
                for (j = 0; j < A.arbol.Secciones.length; j++) {
                    var s = A.arbol.Secciones[j], hg = '', sT = vT || coincide(s), sOk = sT && A.cumpleUso(s);
                    if (s.IdVista !== v.IdVista || !ve(s)) { continue; }
                    for (k = 0; k < A.arbol.Grupos.length; k++) {
                        var g = A.arbol.Grupos[k];
                        if (g.IdSeccion !== s.IdSeccion || !ve(g)) { continue; }
                        if (!(sT || coincide(g)) || !A.cumpleUso(g)) { continue; }
                        hg += '<li>' + A.nodo('grupo', g.IdGrupo, g, g.HijosActivos + ' noticias') + '</li>';
                    }
                    if (!sOk && !hg) { continue; }
                    hs += '<li>' + A.nodo('seccion', s.IdSeccion, s, s.HijosActivos + ' grupos', conUso && !sOk) +
                        (hg ? '<ul>' + hg + '</ul>' : '') + '</li>';
                }
                if (!vOk && !hs) { continue; }
                total++;
                html += '<li>' + A.nodo('vista', v.IdVista, v, v.HijosActivos + ' secciones', conUso && !vOk) + (hs ? '<ul>' + hs + '</ul>' : '') + '</li>';
            }
            // Secciones cuya vista no existe (datos viejos)
            var huerfanas = '';
            for (j = 0; j < A.arbol.Secciones.length; j++) {
                var sh = A.arbol.Secciones[j];
                if (!A.vista(sh.IdVista) && ve(sh) && coincide(sh)) { huerfanas += '<li>' + A.nodo('seccion', sh.IdSeccion, sh, 'sin vista') + '</li>'; }
            }
            if (huerfanas) { html += '<li class="small text-secondary mt-2">Secciones sin vista</li>' + huerfanas; }

            $('#rnArbol').html(total || huerfanas ? '<ul class="rn-arbol" role="tree">' + html + '</ul>'
                : '<div class="small text-secondary p-2">Sin resultados</div>');
        },

        nodo: function (tipo, id, x, cuenta, soloContexto) {
            var sel = A.sel && !A.sel.nuevo && A.sel.tipo === tipo && A.sel.id === id;
            var color = tipo === 'seccion' && (x.ColorBorder || x.ColorBackground)
                ? '<span class="rn-muestra" style="border-color:' + U.escapar(x.ColorBorder || '#c6c6c6') + ';background:' + U.escapar(x.ColorBackground || '#fff') + '"></span>' : '';
            var mas = { vista: 'Agregar sección', seccion: 'Agregar grupo', grupo: 'Agregar noticia' }[tipo];
            var pags = A.nombresPaginas(x);
            return '<div class="rn-nodo' + (sel ? ' rn-sel' : '') + (x.Activo ? '' : ' rn-inactivo') + (soloContexto ? ' rn-contexto' : '') + '" role="treeitem" tabindex="0"' +
                ' title="' + U.escapar(pags.length ? 'Se ve en: ' + pags.join(', ') : 'No se usa en ninguna página') + '"' +
                ' data-tipo="' + tipo + '" data-id="' + id + '" aria-selected="' + sel + '">' +
                '<i class="bi ' + ICONOS[tipo] + ' rn-nodo-ico"></i>' + color +
                '<span class="rn-nodo-nombre">' + U.escapar(x.Nombre) + '</span>' +
                (x.Pendiente ? '<i class="bi bi-hourglass-split rn-nodo-pend" title="Tiene cambios sin publicar"></i>' : '') +
                (x.Activo ? '' : '<span class="badge text-bg-secondary">inactivo</span>') +
                (x.Usos ? '<span class="badge text-bg-light border" title="Colocado en ' + x.Usos + ' bloque(s) de páginas"><i class="bi bi-grid-1x2"></i> ' + x.Usos + '</span>' : '') +
                '<span class="rn-nodo-cuenta">' + U.escapar(cuenta) + '</span>' +
                (x.Activo && (!A.soloGrupos || tipo === 'grupo') ? '<button type="button" class="btn btn-sm btn-link rn-nodo-mas" title="' + mas + '" aria-label="' + mas + '"><i class="bi bi-plus-circle"></i></button>' : '') +
                '</div>';
        },

        seleccionar: function (sel) {
            A.sel = sel;
            A.pintarArbol();
            A.pintarDetalle();
            var $n = $('#rnArbol .rn-sel');
            if ($n.length && $n[0].scrollIntoView) { $n[0].scrollIntoView({ block: 'nearest' }); }
        },

        // ------------------------------------------------------------------
        // Detalle
        // ------------------------------------------------------------------
        pintarDetalle: function () {
            var $d = $('#rnDetalle'), s = A.sel;
            if (!s || !A.arbol) {
                $d.html($('#rnBienvenida').html());
                return;
            }
            var x = null;
            if (!s.nuevo) {
                x = s.tipo === 'vista' ? A.vista(s.id) : (s.tipo === 'seccion' ? A.seccion(s.id) : A.grupo(s.id));
                if (!x) { A.sel = null; A.pintarDetalle(); return; }
            } else {
                x = { Activo: true, Posicion: 0 };
                if (s.tipo === 'seccion') { x.IdVista = s.padre || null; }
                if (s.tipo === 'grupo') { x.IdSeccion = s.padre || null; }
            }

            var html = '<form class="rn-form" data-tipo="' + s.tipo + '" novalidate>' +
                '<div class="d-flex align-items-center gap-2 mb-2">' +
                '<i class="bi ' + ICONOS[s.tipo] + ' fs-5"></i>' +
                '<h2 class="h5 mb-0 me-auto">' + (s.nuevo ? 'Nueva ' + NOMBRES[s.tipo].toLowerCase() : U.escapar(x.Nombre)) +
                (s.nuevo ? '' : ' <span class="text-secondary small">#' + s.id + '</span>') + '</h2>' +
                (s.nuevo || x.Activo ? '' : '<span class="badge text-bg-secondary">Inactivo</span>') +
                (s.nuevo ? '' : RN.marcaPendiente(x.Pendiente)) +
                '</div>' +
                (!s.nuevo && x.Pendiente && x.Pendiente !== 'nuevo'
                    ? '<div class="alert alert-warning small py-2 mb-2"><i class="bi bi-hourglass-split me-1"></i>Ves la versión con cambios sin publicar; el portal sigue mostrando la anterior. ' +
                      '<a href="' + U.escapar(A.urlPublicacion) + '">Revisar y publicar</a></div>' : '') +
                '<div class="rn-relacion mb-3"></div>' +
                '<div class="row g-2">' + A.campos(s.tipo) + '</div>' +
                '<div class="d-flex flex-wrap gap-2 mt-3">' +
                '<button type="submit" class="btn btn-radar btn-sm"><i class="bi bi-save me-1"></i>Guardar</button>' +
                (s.nuevo ? '<button type="button" class="btn btn-outline-secondary btn-sm rn-cancelar-nuevo">Cancelar</button>'
                    : '<button type="button" class="btn btn-outline-secondary btn-sm rn-activar" data-tipo="' + s.tipo + '" data-id="' + s.id + '" data-activo="' + (x.Activo ? '0' : '1') + '">' +
                      '<i class="bi ' + (x.Activo ? 'bi-eye-slash' : 'bi-eye') + ' me-1"></i>' + (x.Activo ? 'Desactivar' : 'Activar') + '</button>') +
                (!s.nuevo && x.Activo && s.tipo !== 'grupo'
                    ? '<button type="button" class="btn btn-outline-secondary btn-sm rn-nuevo-hijo ms-auto" data-tipo="' + (s.tipo === 'vista' ? 'seccion' : 'grupo') + '" data-padre="' + s.id + '">' +
                      '<i class="bi bi-plus-lg me-1"></i>' + (s.tipo === 'vista' ? 'Nueva sección en esta vista' : 'Nuevo grupo en esta sección') + '</button>' : '') +
                '</div>' +
                (s.nuevo ? '' : '<p class="small text-secondary mt-2 mb-0">Última modificación: ' + U.escapar(U.formatoFecha(x.FecAct)) + ' · ' + U.escapar(x.UsrAct || '') + '</p>') +
                '</form>';

            if (s.tipo === 'grupo' && !s.nuevo) { html += A.htmlNoticias(x); }
            $d.html(html);
            $d.find('.rn-cancelar-nuevo').on('click', function () { A.sel = null; A.pintarDetalle(); });

            var $f = $d.find('form.rn-form');
            RN.ui.llenar($f, x);
            A.pintarRelacionForm($f);
            if (A.soloGrupos) {
                // Estructura de solo lectura para el gestor
                $f.find('input, select, textarea').prop('disabled', true);
                $f.find('[type="submit"], .rn-activar, .rn-nuevo-hijo, .rn-cancelar-nuevo').remove();
                $f.find('.row').first().before('<div class="small text-secondary mb-2"><i class="bi bi-lock me-1"></i>Tu rol solo cambia las noticias de este grupo.</div>');
            }
            if (s.tipo === 'grupo' && !s.nuevo) { A.cargarNoticias(); }
            if (s.nuevo) { $f.find('[data-campo="Nombre"]').trigger('focus'); }
        },

        campos: function (tipo) {
            var ui = RN.ui, h = '';
            if (tipo === 'seccion') {
                h += ui.campoSelect('IdVista', 'Pertenece a la vista', A.opcionesVistas(), { requerido: true, vacio: 'Elige una vista…', col: 'col-md-6' });
            }
            if (tipo === 'grupo') {
                h += ui.campoSelect('IdSeccion', 'Pertenece a la sección', A.opcionesSecciones(), { requerido: true, vacio: 'Elige una sección…', col: 'col-md-6' });
            }
            var max = { vista: 250, seccion: 150, grupo: 250 }[tipo];
            h += ui.campoTexto('Nombre', 'Nombre', { requerido: true, max: max, col: 'col-md-6' });
            h += ui.campoTexto('Descripcion', 'Descripción', { requerido: tipo === 'vista', max: tipo === 'vista' ? 500 : 150, col: 'col-md-6' });
            if (tipo !== 'grupo') {
                h += ui.campoTexto('Comentario', 'Comentario interno', { max: tipo === 'vista' ? 500 : 1024, col: 'col-md-6' });
            }
            if (tipo === 'seccion') {
                h += ui.campoColor('ColorBorder', 'Color de borde de la sección', { col: 'col-md-6' });
                h += ui.campoColor('ColorBackground', 'Color de fondo de la sección', { col: 'col-md-6' });
            }
            h += ui.campoTexto('Posicion', 'Posición (orden)', { tipo: 'number', min: 0, col: 'col-md-3 col-6' });
            h += ui.campoTexto('FecIni', 'Vigente desde', { tipo: 'date', col: 'col-md-3 col-6' });
            h += ui.campoTexto('FecFin', 'Vigente hasta', { tipo: 'date', col: 'col-md-3 col-6', ayuda: 'Vacío = sin fin' });
            h += '<div class="col-md-3 col-6 d-flex align-items-end">' + ui.campoCheck('EsPrincipal', 'Es principal') + '</div>';
            return h;
        },

        opcionesVistas: function () {
            var r = [];
            for (var i = 0; i < A.arbol.Vistas.length; i++) {
                var v = A.arbol.Vistas[i];
                if (v.Activo) { r.push({ v: v.IdVista, t: v.Nombre }); }
            }
            return r;
        },

        opcionesSecciones: function () {
            var r = [];
            for (var i = 0; i < A.arbol.Secciones.length; i++) {
                var s = A.arbol.Secciones[i], v = A.vista(s.IdVista);
                if (s.Activo) { r.push({ v: s.IdSeccion, t: (v ? v.Nombre + ' › ' : '') + s.Nombre }); }
            }
            return r;
        },

        /** "Pertenece a ... · contiene ..." con ligas a cada nivel. */
        pintarRelacionForm: function ($f) {
            var tipo = $f.attr('data-tipo'), s = A.sel, x = s && !s.nuevo
                ? (tipo === 'vista' ? A.vista(s.id) : (tipo === 'seccion' ? A.seccion(s.id) : A.grupo(s.id))) : null;
            var liga = function (t, o) {
                return o ? '<a href="#" class="rn-ir" data-tipo="' + t + '" data-id="' + (o.IdVista || o.IdSeccion || o.IdGrupo) + '"><i class="bi ' + ICONOS[t] + ' me-1"></i>' + U.escapar(o.Nombre) + '</a>' : '<em>sin elegir</em>';
            };
            var partes = [];
            if (tipo === 'seccion') {
                var v = A.vista(U.entero($f.find('[data-campo="IdVista"]').val(), 0));
                partes.push('Pertenece a la vista ' + liga('vista', v));
            }
            if (tipo === 'grupo') {
                var sec = A.seccion(U.entero($f.find('[data-campo="IdSeccion"]').val(), 0));
                var vi = sec ? A.vista(sec.IdVista) : null;
                partes.push('Pertenece a la sección ' + liga('seccion', sec) + (vi ? ' de la vista ' + liga('vista', vi) : ''));
            }
            if (x) {
                var hijos = { vista: 'secciones activas', seccion: 'grupos activos', grupo: 'noticias activas' }[tipo];
                partes.push('Contiene <strong>' + x.HijosActivos + '</strong> ' + hijos);
                partes.push(x.Usos ? 'Colocado en <strong>' + x.Usos + '</strong> bloque(s) de páginas del editor' : 'Aún no se usa en ninguna página del editor');
            }
            if (tipo === 'vista' && !x) { partes.push('Una vista agrupa secciones; se coloca en el lienzo raíz de una página.'); }
            $f.find('.rn-relacion').html(partes.length
                ? '<i class="bi bi-diagram-3 me-1"></i>' + partes.join(' <span class="text-secondary">·</span> ') : '');
        },

        guardar: function ($f) {
            var tipo = $f.attr('data-tipo');
            var error = RN.ui.validar($f);
            if (error) { U.toast(error, 'aviso'); return; }
            var d = RN.ui.leer($f, {});
            if (!d.Posicion) { d.Posicion = 0; }
            if (A.sel && !A.sel.nuevo) {
                d[{ vista: 'IdVista', seccion: 'IdSeccion', grupo: 'IdGrupo' }[tipo]] = A.sel.id;
            }
            var accion = { vista: 'GuardarVista', seccion: 'GuardarSeccion', grupo: 'GuardarGrupo' }[tipo];
            var $b = $f.find('[type="submit"]').prop('disabled', true);
            RE.api.llamar(accion, 'POST', { datos: d }, function (r, resp) {
                U.toast(resp.Mensaje || 'Guardado.', r.Estado === 'sin_cambios' ? 'aviso' : 'ok');
                A.recargar(function () { A.seleccionar({ tipo: tipo, id: r.Id }); });
            }, function (resp) {
                $b.prop('disabled', false);
                U.toast(resp.Mensaje || RE.textos.errorInesperado, 'error');
            });
        },

        activar: function (tipo, id, activo, despues) {
            var hacer = function () {
                RE.api.llamar('Activar', 'POST', { tipo: tipo, id: id, activo: activo }, function (r, resp) {
                    U.toast(resp.Mensaje, 'ok');
                    A.recargar(function () {
                        if (despues) { despues(); } else { A.pintarDetalle(); }
                    });
                });
            };
            if (activo) { hacer(); return; }
            U.confirmar('Desactivar', 'Queda como cambio pendiente: al publicarlo, el elemento deja de mostrarse en el portal y en la paleta del editor. Se puede volver a activar. ¿Continuar?', 'Desactivar', hacer);
        },

        // ------------------------------------------------------------------
        // Noticias del grupo
        // ------------------------------------------------------------------
        htmlNoticias: function (g) {
            return '<div class="re-panel p-3 mt-3">' +
                '<div class="d-flex flex-wrap align-items-center gap-2 mb-2">' +
                '<h3 class="h6 mb-0 me-auto"><i class="bi bi-card-text me-1"></i>Noticias del grupo</h3>' +
                '<button type="button" class="btn btn-sm btn-outline-secondary rn-not-accion"><i class="bi bi-lightning-charge me-1"></i><span>Asignar acción a todas</span></button>' +
                (g.Activo ? '<button type="button" class="btn btn-sm btn-radar rn-nuevo-hijo" data-tipo="noticia" data-padre="' + g.IdGrupo + '"><i class="bi bi-plus-lg me-1"></i>Nueva noticia</button>' : '') +
                '</div>' +
                '<form class="rn-filtro-noticias row g-2 align-items-end mb-2">' +
                '<div class="col-sm-4"><input class="form-control form-control-sm" name="registro" inputmode="numeric" placeholder="Registro de la persona"></div>' +
                '<div class="col-sm-5"><input class="form-control form-control-sm" name="texto" placeholder="Texto o número de noticia"></div>' +
                '<div class="col-sm-3 d-flex gap-2 align-items-center"><button class="btn btn-sm btn-outline-secondary" type="submit"><i class="bi bi-search"></i></button>' +
                '<div class="form-check mb-0"><input class="form-check-input" type="checkbox" id="rnNotInactivas"><label class="form-check-label small" for="rnNotInactivas">Inactivas</label></div></div>' +
                '</form>' +
                '<div class="table-responsive"><table class="table table-sm align-middle mb-0 rn-tabla-noticias">' +
                '<thead class="table-light"><tr><th style="width:28px"><input type="checkbox" class="form-check-input rn-not-todas" aria-label="Seleccionar todas"></th>' +
                '<th>Noticia</th><th>Para</th><th>Plantilla</th><th>Acción</th><th>Relación</th><th></th></tr></thead>' +
                '<tbody><tr><td colspan="7" class="text-secondary small">Cargando…</td></tr></tbody></table></div>' +
                '<p class="small text-secondary mt-2 mb-0 rn-not-total"></p>' +
                '</div>';
        },

        cargarNoticias: function () {
            if (!A.sel || A.sel.tipo !== 'grupo' || A.sel.nuevo) { return; }
            var $f = $('#rnDetalle .rn-filtro-noticias');
            var reg = $.trim($f.find('[name="registro"]').val());
            RE.api.llamar('Lista', 'GET', {
                idGrupo: A.sel.id, registro: reg && /^\d+$/.test(reg) ? reg : null,
                texto: $.trim($f.find('[name="texto"]').val()) || null,
                soloActivas: !$('#rnNotInactivas').is(':checked'), top: 300
            }, function (d) { A.pintarNoticias(d); });
        },

        pintarNoticias: function (d) {
            var html = '', i, porId = {};
            for (i = 0; i < d.Filas.length; i++) { porId[d.Filas[i].IdNoticia] = d.Filas[i]; }
            for (i = 0; i < d.Filas.length; i++) {
                var n = d.Filas[i];
                var rel = n.IdNoticiaPadre
                    ? '<span class="badge text-bg-light border" title="Es hija de la noticia ' + n.IdNoticiaPadre + '"><i class="bi bi-arrow-return-right"></i> hija de #' + n.IdNoticiaPadre + '</span>'
                    : '<span class="badge text-bg-light border">principal</span>';
                if (n.Hijas) { rel += ' <span class="badge text-bg-light border" title="Noticias hijas"><i class="bi bi-diagram-2"></i> ' + n.Hijas + ' hija(s)</span>'; }
                if (!n.TieneJerarquia) { rel += ' <span class="badge text-bg-warning" title="Sin renglón en RADAR_TC_JERARQUIA_NOTICIA: el portal no la muestra. Ábrela y guárdala para corregirlo.">sin jerarquía</span>'; }
                var dest = RN.textoDestino(n);
                if (dest) { rel += '<div class="rn-destino-linea" title="Se conecta con"><i class="bi bi-bezier2"></i> ' + U.escapar(dest) + '</div>'; }
                html += '<tr class="' + (n.Activo ? '' : 'text-secondary') + '">' +
                    '<td><input type="checkbox" class="form-check-input rn-not-check" value="' + n.IdNoticia + '" aria-label="Seleccionar noticia ' + n.IdNoticia + '"></td>' +
                    '<td>' + (n.IdNoticiaPadre ? '<span class="rn-sangria"></span>' : '') +
                    '<i class="' + U.escapar(n.Icono || 'bi bi-card-text') + ' me-1" style="color:' + U.escapar(n.ColorIcono && n.ColorIcono.toLowerCase() !== '#ffffff' ? n.ColorIcono : '#6c757d') + '"></i>' +
                    '<strong>' + U.escapar(n.Val1 || n.Val2 || '(sin texto)') + '</strong> <span class="text-secondary small">#' + n.IdNoticia + '</span>' +
                    (n.Val2 && n.Val1 ? '<div class="small text-secondary text-truncate" style="max-width:260px">' + U.escapar(n.Val2) + '</div>' : '') +
                    (n.Activo ? '' : ' <span class="badge text-bg-secondary">inactiva</span>') + RN.marcaPendiente(n.Pendiente) + '</td>' +
                    '<td class="small">' + U.escapar(n.Registro) + '<div class="text-secondary">puesto ' + U.escapar(n.CvePuesto) + ' · cc ' + U.escapar(n.Cencos) + '</div></td>' +
                    '<td class="small">' + U.escapar(n.NombrePlantilla) + '</td>' +
                    '<td class="small">' + U.escapar(n.NombreObjeto) + '<div class="text-secondary">' + U.escapar(n.TipoObjeto) + '</div>' +
                    (n.IdEncuesta ? '<div class="rn-destino-linea"><i class="bi bi-ui-checks"></i> ' + U.escapar(n.NombreEncuesta || 'Encuesta #' + n.IdEncuesta) + '</div>' : '') + '</td>' +
                    '<td class="small">' + rel + '</td>' +
                    '<td class="text-end"><div class="ra-iconos">' +
                    '<button type="button" class="ra-ico rn-not-editar" data-id="' + n.IdNoticia + '" title="Editar" aria-label="Editar la noticia ' + n.IdNoticia + '"><i class="bi bi-pencil"></i></button>' +
                    '<button type="button" class="ra-ico ra-ico-azul rn-not-duplicar" data-id="' + n.IdNoticia + '" title="Duplicar (por ejemplo, para otra persona)" aria-label="Duplicar la noticia ' + n.IdNoticia + '"><i class="bi bi-files"></i></button>' +
                    '<button type="button" class="ra-ico ' + (n.Activo ? 'ra-ico-rojo' : 'ra-ico-verde') + ' rn-not-activar" data-id="' + n.IdNoticia + '" data-activo="' + (n.Activo ? '0' : '1') + '" title="' + (n.Activo ? 'Desactivar' : 'Activar') + '" aria-label="' + (n.Activo ? 'Desactivar' : 'Activar') + ' la noticia ' + n.IdNoticia + '">' +
                    '<i class="bi ' + (n.Activo ? 'bi-eye-slash' : 'bi-eye') + '"></i></button></div></td></tr>';
            }
            var $t = $('#rnDetalle .rn-tabla-noticias tbody');
            $t.html(html || '<tr><td colspan="7" class="text-secondary small">Este grupo aún no tiene noticias. Usa "Nueva noticia".</td></tr>');
            $('#rnDetalle .rn-not-total').text(d.Total > d.Filas.length
                ? U.formato('Se muestran {0} de {1} noticias. Filtra por registro o texto para ver otras.', d.Filas.length, d.Total)
                : U.formato('{0} noticia(s).', d.Total));
            $('#rnDetalle .rn-not-todas').prop('checked', false);
            A.contarSeleccion();
        },

        seleccionNoticias: function () {
            var ids = [];
            $('#rnDetalle .rn-not-check:checked').each(function () { ids.push(U.entero($(this).val(), 0)); });
            return ids;
        },

        contarSeleccion: function () {
            var n = A.seleccionNoticias().length;
            $('#rnDetalle .rn-not-accion span').text(n ? U.formato('Asignar acción a {0} seleccionada(s)', n) : 'Asignar acción a todas');
        }
    };

    $(function () { A.iniciar(); });
})(RadarNoticias, RadarEditor, jQuery);
