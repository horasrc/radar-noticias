/* ==========================================================================
   RADAR · Administrador de noticias (P7)
   16-noticias-catalogos: pestañas Plantillas, Acciones e Iconos y colores.
   ========================================================================== */

(function (RN, RE, $) {
    'use strict';

    var U = RE.util;

    // Esqueletos para empezar una plantilla nueva
    var ESQUELETOS = [
        {
            nombre: 'Tarjeta: icono + título + 3 renglones',
            html:
                '<style>\n' +
                '  .{noticia_nom}_{fila}-card {\n' +
                '    display: flex; align-items: center; gap: 14px;\n' +
                '    padding: 12px 16px; border-radius: 8px;\n' +
                '    border: 1px solid {clr_brd}; background: {clr_bkg};\n' +
                '  }\n' +
                '  .{noticia_nom}_{fila}-card .ico { font-size: 28px; color: {clr_ico}; }\n' +
                '</style>\n' +
                '<a {href-target} {target_objeto} class="{clases} text-decoration-none" {elementoModal} {onClic}>\n' +
                '  <div class="{noticia_nom}_{fila}-card">\n' +
                '    <i class="{ico} ico"></i>\n' +
                '    <div>\n' +
                '      <div class="fw-semibold" style="color:{clr_txt1}">{txt1}</div>\n' +
                '      <div class="small" style="color:{clr_txt2}">{txt2}</div>\n' +
                '      <div class="small" style="color:{clr_txt3}">{txt3}</div>\n' +
                '    </div>\n' +
                '  </div>\n' +
                '</a>\n'
        },
        {
            nombre: 'Indicador (KPI): valor grande + 2 variaciones con flecha',
            html:
                '<style>\n' +
                '  .{noticia_nom}_{fila}-kpi {\n' +
                '    padding: 12px 16px; border-radius: 8px; min-width: 180px;\n' +
                '    border: 1px solid {clr_brd}; background: {clr_bkg};\n' +
                '  }\n' +
                '  .{noticia_nom}_{fila}-kpi .valor { font-size: 26px; font-weight: 700; color: {clr_txt2}; }\n' +
                '</style>\n' +
                '<div class="{noticia_nom}_{fila}-kpi">\n' +
                '  <div class="d-flex align-items-center gap-2">\n' +
                '    <i class="{ico}" style="color:{clr_ico}"></i>\n' +
                '    <span style="color:{clr_txt1}">{txt1}</span>\n' +
                '    <a {href-target} {target_objeto} class="{clases} ms-auto" {elementoModal} {onClic}><i class="bi bi-info-circle"></i></a>\n' +
                '  </div>\n' +
                '  <div class="valor">{txt2}</div>\n' +
                '  <div class="small"><i class="{ico_mini1}" style="color:{clr_ico_mini1}"></i> <span style="color:{clr_txt3}">{txt3}</span></div>\n' +
                '  <div class="small"><i class="{ico_mini2}" style="color:{clr_ico_mini2}"></i> <span style="color:{clr_txt4}">{txt4}</span></div>\n' +
                '</div>\n'
        },
        {
            nombre: 'Acceso directo: icono + texto + flecha',
            html:
                '<a {href-target} {target_objeto} class="{clases} d-flex align-items-center gap-3 p-3 mb-2 rounded text-decoration-none"\n' +
                '   style="border:1px solid {clr_brd}; background:{clr_bkg}" {elementoModal} {onClic}>\n' +
                '  <i class="{ico} fs-4" style="color:{clr_ico}"></i>\n' +
                '  <span class="flex-grow-1" style="color:{clr_txt1}">{txt1}</span>\n' +
                '  <i class="{ico_mini1}" style="color:{clr_ico_mini1}"></i>\n' +
                '</a>\n'
        }
    ];

    var C = RN.catalogos = {
        selPlantilla: null,     // id o 'nueva'
        selTipo: null,
        selObjeto: null,
        filtroTipo: null,
        modoPlantilla: 'datos',

        iniciar: function () {
            if (!$('#rnAdmin').length) { return; }
            C.construirFormularios();
            C.iniciarPlantillas();
            C.iniciarAcciones();
            C.iniciarIconosColores();
        },

        /** Se llama cada vez que el administrador recarga los catálogos. */
        refrescar: function () {
            C.pintarListaPlantillas();
            C.pintarTipos();
            C.pintarObjetos();
            C.pintarIconos();
            C.pintarColores();
        },

        cat: function () { return RN.adm.cat; },

        /** Campos de los formularios de catálogo (mismos límites que las columnas). */
        construirFormularios: function () {
            var ui = RN.ui, vig = function (c1, c2) {
                return ui.campoTexto('FecIni', 'Vigente desde', { tipo: 'date', col: c1 }) +
                    ui.campoTexto('FecFin', 'Vigente hasta', { tipo: 'date', col: c2, ayuda: 'Vacío = sin fin' });
            };

            $('#rnTabPlantillas .rn-pl-campos').html('<div class="row g-2">' +
                ui.campoTexto('Nombre', 'Nombre', { requerido: true, max: 150, col: 'col-md-5', patron: '^[A-Za-z0-9_-]+$',
                    ayuda: 'Sin espacios: se usa en las clases CSS con {noticia_nom}.' }) +
                ui.campoTexto('Descripcion', 'Descripción', { max: 255, col: 'col-md-7' }) +
                ui.campoTexto('Posicion', 'Posición', { tipo: 'number', min: 0, col: 'col-md-2 col-4' }) +
                vig('col-md-3 col-8', 'col-md-3 col-6') +
                '<div class="col-md-4 col-6 d-flex align-items-center">' + ui.campoCheck('EsPrincipal', 'Es principal', { col: 'mb-0' }) + '</div></div>');

            $('#rnTabAcciones .rn-tipo-campos').html(
                ui.campoTexto('Nombre', 'Nombre', { requerido: true, max: 250, placeholder: 'POPUP_HTML' }) +
                ui.campoTexto('Descripcion', 'Descripción', { requerido: true, max: 250 }) +
                ui.campoSelect('Clase', 'Qué hace (clase)', [], { requerido: true, vacio: 'Elige…', ayuda: '<span class="rn-tipo-ayuda"></span>' }) +
                ui.campoTexto('Popup', 'Modal destino', { max: 100, placeholder: '#promptsModalHTML', ayuda: 'Id del modal del portal que se abre (con #).' }) +
                '<div class="row g-2">' + vig('col-6', 'col-6') + '</div>');

            $('#rnTabAcciones .rn-obj-campos').html(
                '<div class="row g-2">' +
                ui.campoSelect('IdTipoObjeto', 'Tipo de acción', [], { requerido: true, vacio: 'Elige el tipo…', col: 'col-md-6', ayuda: '<span class="rn-obj-ayuda-clase"></span>' }) +
                ui.campoTexto('Nombre', 'Nombre', { requerido: true, max: 1024, col: 'col-md-6' }) +
                '<div class="col-12"><label class="form-label small mb-1 rn-obj-etq-desc" for="rnObjDesc">Descripción</label>' +
                '<input id="rnObjDesc" class="form-control form-control-sm" data-campo="Descripcion" maxlength="1024" data-etiqueta="Descripción"><div class="invalid-feedback"></div></div>' +
                ui.campoIcono('Icono', 'Icono', { max: 100, col: 'col-md-7' }) +
                ui.campoColor('ColorIcono', 'Color del icono', { col: 'col-md-5' }) +
                '</div>' +
                '<div class="row g-2 mt-1" data-clases="Link">' +
                '<div class="col-md-8"><label class="form-label small mb-1" for="rnObjUrl">Liga (URL o archivo)</label>' +
                '<input id="rnObjUrl" class="form-control form-control-sm rn-obj-url" placeholder="https://… o ../Files/Palancas.pdf"></div>' +
                '<div class="col-md-4 d-flex align-items-end"><div class="form-check mb-1"><input class="form-check-input rn-obj-nueva-pestana" type="checkbox" id="rnObjBlank">' +
                '<label class="form-check-label small" for="rnObjBlank">Abrir en pestaña nueva</label></div></div></div>' +
                '<div class="row g-2 mt-1" data-clases="Modal Modal_Popup">' +
                ui.campoTexto('Imagen', 'Imagen del modal', { max: 150, col: 'col-12', placeholder: '<img src="…" style="width:100%" />' }) +
                ui.campoTexto('Texto', 'Texto del modal (HTML)', { multilinea: true, filas: 3, col: 'col-12' }) +
                '</div>' +
                '<details class="mt-2"><summary class="small">Campos avanzados (atributos que se insertan tal cual)</summary><div class="row g-2 mt-1">' +
                ui.campoTexto('Clase', 'Clases CSS {clases}', { max: 150, col: 'col-md-6' }) +
                ui.campoTexto('DataTarget', 'Atributo de modal', { max: 150, col: 'col-md-6', placeholder: 'data-bs-toggle="modal" data-bs-target=' }) +
                ui.campoTexto('Vinculo', 'Liga {href-target}', { max: 150, col: 'col-md-6', placeholder: 'href="#"' }) +
                ui.campoTexto('Target', 'Destino {target_objeto}', { max: 150, col: 'col-md-6', placeholder: 'target="_blank"' }) +
                ui.campoTexto('Parametro1', 'Parámetro 1', { max: 350, col: 'col-md-4' }) +
                ui.campoTexto('Parametro2', 'Parámetro 2', { max: 350, col: 'col-md-4' }) +
                ui.campoTexto('Parametro3', 'Parámetro 3', { max: 350, col: 'col-md-4' }) +
                ui.campoTexto('Comentario', 'Comentario', { max: 150, col: 'col-12' }) +
                '</div></details>' +
                '<div class="row g-2 mt-1">' + vig('col-6', 'col-6') + '</div>');

            $('#rnTabIconos .rn-ico-campos').html(
                '<div class="d-flex gap-3 align-items-start"><div class="rn-ico-muestra"><i class="bi bi-question-square text-secondary"></i></div><div class="flex-grow-1">' +
                ui.campoTexto('Clave', 'Clase de Bootstrap Icons', { requerido: true, max: 50, placeholder: 'bi bi-star-fill', patron: '^bi bi-[a-z0-9-]+$',
                    ayuda: 'Búscala en <a href="https://icons.getbootstrap.com/" target="_blank" rel="noopener">icons.getbootstrap.com</a> y antepón "bi ".' }) +
                '</div></div>' +
                ui.campoTexto('Nombre', 'Nombre', { requerido: true, max: 100 }) +
                ui.campoTexto('Descripcion', 'Descripción', { max: 255 }) +
                ui.campoTexto('Version', 'Versión del framework', { max: 20 }));

            $('#rnTabIconos .rn-clr-campos').html(
                ui.campoColor('Clave', 'Color') +
                ui.campoTexto('Nombre', 'Nombre', { requerido: true, max: 50 }) +
                ui.campoTexto('Descripcion', 'Para qué se usa', { requerido: true, max: 255 }));
            $('#rnTabIconos .rn-clr-campos [data-campo="Clave"]').prop('required', true);
        },

        guardar: function (accion, $f, datos, alGuardar) {
            var $b = $f.find('[type="submit"]').prop('disabled', true);
            RE.api.llamar(accion, 'POST', { datos: datos }, function (r, resp) {
                $b.prop('disabled', false);
                U.toast(resp.Mensaje || 'Guardado.', 'ok');
                RN.adm.recargar(function () { if (alGuardar) { alGuardar(r.Id); } });
            }, function (resp) {
                $b.prop('disabled', false);
                U.toast(resp.Mensaje || RE.textos.errorInesperado, 'error');
            });
        },

        activar: function (tipo, id, activo, despues) {
            RN.adm.activar(tipo, id, activo, despues);
        },

        // ==================================================================
        // Plantillas
        // ==================================================================
        iniciarPlantillas: function () {
            var $t = $('#rnTabPlantillas');
            $t.on('input', '.rn-pl-buscar', function () { C.pintarListaPlantillas(); });
            $t.on('change', '.rn-pl-inactivas', function () { C.pintarListaPlantillas(); });
            $t.on('click', '.rn-pl-item', function () { C.abrirPlantilla(U.entero($(this).attr('data-id'), 0)); });
            $t.on('click', '.rn-pl-nueva', function () { C.abrirPlantilla('nueva'); });
            $t.on('submit', '.rn-pl-form', function (e) { e.preventDefault(); C.guardarPlantilla(); });
            $t.on('input', '[data-campo="Detalle"]', function () { C.previaPlantilla(); });
            $t.on('click', '.rn-pl-insertar', function () { C.insertar('{' + $(this).attr('data-c') + '}'); });
            $t.on('click', '.rn-pl-esqueleto', function () {
                var e = ESQUELETOS[U.entero($(this).attr('data-i'), 0)], $d = $t.find('[data-campo="Detalle"]');
                var poner = function () { $d.val(e.html).trigger('input'); };
                if ($.trim($d.val())) { U.confirmar('Usar esqueleto', 'Se reemplazará el HTML actual por el esqueleto "' + e.nombre + '". ¿Continuar?', 'Reemplazar', poner); }
                else { poner(); }
            });
            $t.on('click', '.rn-pl-modo', function () {
                C.modoPlantilla = $(this).attr('data-modo');
                $t.find('.rn-pl-modo').removeClass('active');
                $(this).addClass('active');
                C.previaPlantilla();
            });
            $t.on('change', '.rn-pl-simular, .rn-pl-accion', function () { C.previaPlantilla(); });
            $t.on('click', '.rn-pl-activar', function () {
                C.activar('plantilla', C.selPlantilla, $(this).attr('data-activo') === '1', function () { C.abrirPlantilla(C.selPlantilla); });
            });
            $t.on('keydown', '[data-campo="Detalle"]', function (e) {
                if (e.which === 9 && !e.shiftKey) { e.preventDefault(); C.insertar('  '); }   // Tab = 2 espacios
            });

            // Menús fijos: comodines y esqueletos
            var grupos = {}, orden = [], i, html = '';
            for (i = 0; i < RN.comodines.length; i++) {
                var d = RN.comodines[i];
                if (!grupos[d.grupo]) { grupos[d.grupo] = []; orden.push(d.grupo); }
                grupos[d.grupo].push(d);
            }
            for (i = 0; i < orden.length; i++) {
                html += '<li><h6 class="dropdown-header">' + U.escapar(orden[i]) + '</h6></li>';
                for (var j = 0; j < grupos[orden[i]].length; j++) {
                    var c = grupos[orden[i]][j];
                    html += '<li><button type="button" class="dropdown-item small rn-pl-insertar" data-c="' + c.c + '"><code>{' + c.c + '}</code> ' + U.escapar(c.etiqueta) + '</button></li>';
                }
            }
            $t.find('.rn-pl-menu-comodines').html(html);
            html = '';
            for (i = 0; i < ESQUELETOS.length; i++) {
                html += '<li><button type="button" class="dropdown-item small rn-pl-esqueleto" data-i="' + i + '">' + U.escapar(ESQUELETOS[i].nombre) + '</button></li>';
            }
            $t.find('.rn-pl-menu-esqueletos').html(html);
        },

        pintarListaPlantillas: function () {
            var $t = $('#rnTabPlantillas'), cat = C.cat();
            if (!cat) { return; }
            var f = $.trim($t.find('.rn-pl-buscar').val() || '').toLowerCase(), inact = $t.find('.rn-pl-inactivas').is(':checked'), html = '';
            for (var i = 0; i < cat.Plantillas.length; i++) {
                var p = cat.Plantillas[i];
                if (!inact && !p.Activo) { continue; }
                if (f && (p.Nombre + ' ' + (p.Descripcion || '')).toLowerCase().indexOf(f) < 0) { continue; }
                html += '<button type="button" class="list-group-item list-group-item-action rn-pl-item' + (C.selPlantilla === p.IdPlantilla ? ' active' : '') + (p.Activo ? '' : ' text-secondary') + '" data-id="' + p.IdPlantilla + '">' +
                    '<div class="d-flex"><strong class="me-auto">' + U.escapar(p.Nombre) + RN.marcaPendiente(p.Pendiente) + '</strong><span class="badge text-bg-light border">' + p.Usos + '</span></div>' +
                    '<div class="small text-truncate">' + U.escapar(p.Descripcion || '') + '</div></button>';
            }
            $t.find('.rn-pl-lista').html(html || '<div class="small text-secondary p-2">Sin plantillas.</div>');

            // Acciones para probar la plantilla
            var opts = '<option value="">Acción de ejemplo: ninguna</option>';
            for (i = 0; i < cat.Objetos.length; i++) {
                var o = cat.Objetos[i];
                if (o.Activo) { opts += '<option value="' + o.IdObjeto + '">#' + o.IdObjeto + ' ' + U.escapar(o.Nombre) + '</option>'; }
            }
            var $acc = $t.find('.rn-pl-accion'), val = $acc.val();
            $acc.html(opts).val(val || '');
        },

        plantilla: function (id) {
            return U.buscar(C.cat().Plantillas, function (p) { return p.IdPlantilla === id; });
        },

        abrirPlantilla: function (id) {
            var $t = $('#rnTabPlantillas'), p = id === 'nueva' ? { Activo: true, Posicion: 0, Detalle: '' } : C.plantilla(id);
            if (!p) { return; }
            C.selPlantilla = id;
            C.pintarListaPlantillas();
            $t.find('.rn-pl-vacio').addClass('d-none');
            $t.find('.rn-pl-editor').removeClass('d-none');
            $t.find('.rn-pl-titulo').text(id === 'nueva' ? 'Nueva plantilla' : p.Nombre + ' #' + id);
            RN.ui.llenar($t.find('.rn-pl-form'), p);
            $t.find('.rn-pl-usos').text(id === 'nueva' ? '' : (p.Usos ? 'La usan ' + p.Usos + ' noticias activas: los cambios se ven en todas.' : 'Ninguna noticia activa la usa.'));
            $t.find('.rn-pl-activar').toggleClass('d-none', id === 'nueva')
                .attr('data-activo', p.Activo ? '0' : '1')
                .html('<i class="bi ' + (p.Activo ? 'bi-eye-slash' : 'bi-eye') + ' me-1"></i>' + (p.Activo ? 'Desactivar' : 'Activar'));
            C.previaPlantilla();
        },

        insertar: function (texto) {
            var $d = $('#rnTabPlantillas [data-campo="Detalle"]'), el = $d[0];
            if (!el) { return; }
            var ini = el.selectionStart || 0, fin = el.selectionEnd || 0, v = el.value;
            el.value = v.substring(0, ini) + texto + v.substring(fin);
            el.selectionStart = el.selectionEnd = ini + texto.length;
            el.focus();
            $d.trigger('input');
        },

        previaPlantilla: function () {
            var $t = $('#rnTabPlantillas'), html = $t.find('[data-campo="Detalle"]').val() || '';
            var c = RN.comodinesDe(html), chips = '', i;
            for (i = 0; i < c.usados.length; i++) {
                var d = RN.comodin(c.usados[i]);
                chips += '<span class="badge text-bg-light border me-1 mb-1" title="' + U.escapar(d.etiqueta) + '">{' + U.escapar(d.c) + '}</span>';
            }
            for (i = 0; i < c.desconocidos.length; i++) {
                chips += '<span class="badge text-bg-danger me-1 mb-1" title="RADAR no conoce este comodín: se vería tal cual en el portal">{' + U.escapar(c.desconocidos[i]) + '} ?</span>';
            }
            var avisos = [];
            if (/<\s*script/i.test(html)) { avisos.push('No se permite &lt;script&gt;.'); }
            if (/\son[a-z]+\s*=/i.test(html)) { avisos.push('No se permiten eventos como onclick="…": usa {onClic}.'); }
            if (html && c.usados.indexOf('onClic') < 0 && c.usados.indexOf('href-target') < 0) { avisos.push('La plantilla no usa {onClic} ni {href-target}: la acción de la noticia no hará nada.'); }
            if (html && c.usados.indexOf('noticia_nom') < 0 && /<style/i.test(html)) { avisos.push('Usa .{noticia_nom}_{fila} en tus clases CSS para que no choquen con las de otras noticias.'); }
            $t.find('.rn-pl-comodines').html(chips || '<span class="small text-secondary">Sin comodines todavía.</span>');
            $t.find('.rn-pl-avisos').html(avisos.length ? '<div class="alert alert-warning small py-2 mb-2">' + avisos.join('<br>') + '</div>' : '');

            var cat = C.cat(), o = RN.acciones.objeto(cat, U.entero($t.find('.rn-pl-accion').val(), 0));
            var tipo = o ? RN.acciones.tipo(cat, o.IdTipoObjeto) : null;
            var pl = { Nombre: $.trim($t.find('[data-campo="Nombre"]').val()) || 'plantilla' };
            var simular = $t.find('.rn-pl-simular').is(':checked');
            var $f = $t.find('.rn-pl-iframe'), $c = $t.find('.rn-pl-codigo');
            if (C.modoPlantilla === 'codigo') {
                $f.addClass('d-none');
                $c.removeClass('d-none').text(html ? RN.vista.html(html, { IdNoticia: 1 }, pl, o, tipo, { simular: simular }) : '');
            } else {
                $c.addClass('d-none');
                $f.removeClass('d-none');
                RN.vista.pintar($f, html ? RN.vista.html(html, { IdNoticia: 1 }, pl, o, tipo, { simular: simular, modo: C.modoPlantilla })
                    : '<p class="text-secondary small m-0">Escribe el HTML o elige un esqueleto para empezar.</p>', { modo: C.modoPlantilla, altoMax: 700 });
            }
        },

        guardarPlantilla: function () {
            var $f = $('#rnTabPlantillas .rn-pl-form'), err = RN.ui.validar($f);
            if (err) { U.toast(err, 'aviso'); return; }
            var d = RN.ui.leer($f, {});
            if (C.selPlantilla !== 'nueva') { d.IdPlantilla = C.selPlantilla; }
            if (!d.Posicion) { d.Posicion = 0; }
            var desconocidos = RN.comodinesDe(d.Detalle).desconocidos;
            var hacer = function () { C.guardar('GuardarPlantilla', $f, d, function (id) { C.abrirPlantilla(id); }); };
            if (desconocidos.length) {
                U.confirmar('Comodines desconocidos', 'La plantilla usa {' + desconocidos.join('}, {') + '}, que RADAR no reemplaza: se verían tal cual en el portal. ¿Guardar de todos modos?', 'Guardar', hacer);
            } else { hacer(); }
        },

        // ==================================================================
        // Acciones: tipos de objeto y objetos
        // ==================================================================
        iniciarAcciones: function () {
            var $t = $('#rnTabAcciones');
            // Clases del tipo de acción
            var opts = '';
            for (var k in RN.acciones.CLASES) {
                if (RN.acciones.CLASES.hasOwnProperty(k)) { opts += '<option value="' + k + '">' + k + ' · ' + U.escapar(RN.acciones.CLASES[k]) + '</option>'; }
            }
            $t.find('.rn-tipo-form [data-campo="Clase"]').append(opts);

            $t.on('click', '.rn-tipo-item', function () { C.abrirTipo(U.entero($(this).attr('data-id'), 0)); });
            $t.on('click', '.rn-tipo-nuevo', function () { C.abrirTipo('nuevo'); });
            $t.on('click', '.rn-tipo-filtrar', function (e) {
                e.stopPropagation();
                var id = U.entero($(this).closest('.rn-tipo-item').attr('data-id'), 0);
                C.filtroTipo = C.filtroTipo === id ? null : id;
                C.pintarTipos();
                C.pintarObjetos();
            });
            $t.on('change', '.rn-tipo-form [data-campo="Clase"]', function () { C.ayudaClase(); });
            $t.on('submit', '.rn-tipo-form', function (e) {
                e.preventDefault();
                var $f = $(this), err = RN.ui.validar($f);
                if (err) { U.toast(err, 'aviso'); return; }
                var d = RN.ui.leer($f, {});
                if (C.selTipo !== 'nuevo') { d.IdTipoObjeto = C.selTipo; }
                C.guardar('GuardarTipoObjeto', $f, d, function (id) { C.abrirTipo(id); });
            });
            $t.on('click', '.rn-tipo-activar', function () {
                C.activar('tipo_objeto', C.selTipo, $(this).attr('data-activo') === '1', function () { C.abrirTipo(C.selTipo); });
            });

            $t.on('input', '.rn-obj-buscar', function () { C.pintarObjetos(); });
            $t.on('change', '.rn-obj-inactivos', function () { C.pintarObjetos(); });
            $t.on('click', '.rn-obj-item', function () { C.abrirObjeto(U.entero($(this).attr('data-id'), 0)); });
            $t.on('click', '.rn-obj-nuevo', function () { C.abrirObjeto('nuevo'); });
            $t.on('change', '.rn-obj-form [data-campo="IdTipoObjeto"]', function () { C.ajustarObjetoPorClase(true); C.previaObjeto(); });
            $t.on('input change', '.rn-obj-url, .rn-obj-nueva-pestana', function () { C.urlAVinculo(); C.previaObjeto(); });
            $t.on('input change', '.rn-obj-form [data-campo]', function () { C.previaObjeto(); });
            $t.on('submit', '.rn-obj-form', function (e) {
                e.preventDefault();
                var $f = $(this), err = RN.ui.validar($f);
                if (err) { U.toast(err, 'aviso'); return; }
                var d = RN.ui.leer($f, {});
                if (C.selObjeto !== 'nuevo') { d.IdObjeto = C.selObjeto; }
                C.guardar('GuardarObjeto', $f, d, function (id) { C.abrirObjeto(id); });
            });
            $t.on('click', '.rn-obj-activar', function () {
                C.activar('objeto', C.selObjeto, $(this).attr('data-activo') === '1', function () { C.abrirObjeto(C.selObjeto); });
            });
        },

        tipo: function (id) { return RN.acciones.tipo(C.cat(), id); },
        objeto: function (id) { return RN.acciones.objeto(C.cat(), id); },

        pintarTipos: function () {
            var cat = C.cat();
            if (!cat) { return; }
            var html = '';
            for (var i = 0; i < cat.TiposObjeto.length; i++) {
                var t = cat.TiposObjeto[i];
                html += '<div class="list-group-item list-group-item-action rn-tipo-item' + (C.selTipo === t.IdTipoObjeto ? ' active' : '') + (t.Activo ? '' : ' text-secondary') +
                    '" role="button" tabindex="0" data-id="' + t.IdTipoObjeto + '">' +
                    '<div class="d-flex align-items-center gap-2"><strong class="me-auto">' + U.escapar(t.Nombre) + RN.marcaPendiente(t.Pendiente) + '</strong>' +
                    '<span class="badge text-bg-secondary">' + U.escapar(t.Clase) + '</span>' +
                    '<button type="button" class="btn btn-sm ' + (C.filtroTipo === t.IdTipoObjeto ? 'btn-dark' : 'btn-outline-secondary') + ' py-0 rn-tipo-filtrar" title="Ver solo sus acciones">' + t.Usos + '</button></div>' +
                    '<div class="small text-truncate">' + U.escapar(t.Descripcion || '') + (t.Activo ? '' : ' · inactivo') + '</div></div>';
            }
            $('#rnTabAcciones .rn-tipo-lista').html(html);
            // Select de tipos en el formulario de acción
            var opts = '<option value="">Elige el tipo…</option>';
            for (i = 0; i < cat.TiposObjeto.length; i++) {
                var x = cat.TiposObjeto[i];
                if (x.Activo || x.IdTipoObjeto === (C.objeto(C.selObjeto) || {}).IdTipoObjeto) {
                    opts += '<option value="' + x.IdTipoObjeto + '">' + U.escapar(x.Nombre + ' (' + x.Clase + ')') + '</option>';
                }
            }
            var $s = $('#rnTabAcciones .rn-obj-form [data-campo="IdTipoObjeto"]'), v = $s.val();
            $s.html(opts).val(v || '');
        },

        abrirTipo: function (id) {
            var $f = $('#rnTabAcciones .rn-tipo-form'), t = id === 'nuevo' ? { Activo: true, Clase: 'Modal' } : C.tipo(id);
            if (!t) { return; }
            C.selTipo = id;
            C.pintarTipos();
            $f.removeClass('d-none');
            $f.find('.rn-tipo-titulo').text(id === 'nuevo' ? 'Nuevo tipo de acción' : t.Nombre);
            RN.ui.llenar($f, t);
            $f.find('.rn-tipo-activar').toggleClass('d-none', id === 'nuevo').attr('data-activo', t.Activo ? '0' : '1')
                .text(t.Activo ? 'Desactivar' : 'Activar');
            C.ayudaClase();
        },

        ayudaClase: function () {
            var $f = $('#rnTabAcciones .rn-tipo-form'), clase = $f.find('[data-campo="Clase"]').val();
            var modal = clase === 'Modal' || clase === 'Modal_Popup';
            $f.find('[data-campo="Popup"]').closest('.mb-2').toggleClass('d-none', !modal);
            $f.find('.rn-tipo-ayuda').text(RN.acciones.CLASES[clase] || '');
        },

        pintarObjetos: function () {
            var cat = C.cat();
            if (!cat) { return; }
            var $t = $('#rnTabAcciones'), f = $.trim($t.find('.rn-obj-buscar').val() || '').toLowerCase(), inact = $t.find('.rn-obj-inactivos').is(':checked'), html = '';
            for (var i = 0; i < cat.Objetos.length; i++) {
                var o = cat.Objetos[i], t = C.tipo(o.IdTipoObjeto);
                if (!inact && !o.Activo) { continue; }
                if (C.filtroTipo && o.IdTipoObjeto !== C.filtroTipo) { continue; }
                var resumen = RN.acciones.resumen(o, t);
                if (f && (o.Nombre + ' ' + resumen + ' #' + o.IdObjeto).toLowerCase().indexOf(f) < 0) { continue; }
                html += '<button type="button" class="list-group-item list-group-item-action d-flex gap-2 align-items-center rn-obj-item' + (C.selObjeto === o.IdObjeto ? ' active' : '') + (o.Activo ? '' : ' text-secondary') + '" data-id="' + o.IdObjeto + '">' +
                    '<i class="' + U.escapar(o.Icono || 'bi bi-lightning') + ' fs-5" style="color:' + U.escapar(o.ColorIcono || '#6c757d') + '"></i>' +
                    '<span class="flex-grow-1 text-start" style="min-width:0"><strong>' + U.escapar(o.Nombre) + '</strong> <span class="small">#' + o.IdObjeto + '</span>' + RN.marcaPendiente(o.Pendiente) +
                    '<span class="d-block small text-truncate">' + U.escapar((t ? t.Nombre + ' · ' : '') + resumen) + '</span></span>' +
                    '<span class="badge text-bg-light border" title="Noticias activas que la usan">' + o.Usos + '</span></button>';
            }
            $t.find('.rn-obj-lista').html(html || '<div class="small text-secondary p-2">Sin acciones.</div>');
        },

        abrirObjeto: function (id) {
            var $t = $('#rnTabAcciones'), $f = $t.find('.rn-obj-form');
            var o = id === 'nuevo' ? { Activo: true, IdTipoObjeto: C.filtroTipo || null } : C.objeto(id);
            if (!o) { return; }
            C.selObjeto = id;
            C.pintarTipos();
            C.pintarObjetos();
            $f.removeClass('d-none');
            $t.find('.rn-obj-vacio').addClass('d-none');
            $f.find('.rn-obj-titulo').text(id === 'nuevo' ? 'Nueva acción' : o.Nombre + ' #' + id);
            RN.ui.llenar($f, o);
            var m = /href\s*=\s*"([^"]*)"/i.exec(o.Vinculo || '');
            $f.find('.rn-obj-url').val(m && m[1] !== '#' ? m[1] : '');
            $f.find('.rn-obj-nueva-pestana').prop('checked', /_blank/.test(o.Target || ''));
            $f.find('.rn-obj-activar').toggleClass('d-none', id === 'nuevo').attr('data-activo', o.Activo ? '0' : '1')
                .text(o.Activo ? 'Desactivar' : 'Activar');
            $f.find('.rn-obj-usos').text(id === 'nuevo' ? '' : (o.Usos ? 'La usan ' + o.Usos + ' noticias activas.' : 'Ninguna noticia activa la usa todavía.'));
            C.ajustarObjetoPorClase(id === 'nuevo');
            C.previaObjeto();
        },

        /** Muestra los campos que importan para la clase del tipo y pone valores por defecto. */
        ajustarObjetoPorClase: function (ponerDefectos) {
            var $f = $('#rnTabAcciones .rn-obj-form'), t = C.tipo(U.entero($f.find('[data-campo="IdTipoObjeto"]').val(), 0));
            var clase = t ? t.Clase : '';
            $f.find('[data-clases]').each(function () {
                var cl = $(this).attr('data-clases').split(' ');
                $(this).toggleClass('d-none', cl.indexOf(clase) < 0);
            });
            $f.find('.rn-obj-ayuda-clase').text(t ? (RN.acciones.CLASES[clase] || '') + (t.Popup ? ' (' + t.Popup + ')' : '') : 'Elige primero el tipo de acción.');
            $f.find('.rn-obj-etq-desc').text(clase === 'Vista' ? 'Contenedor destino (id del div, por ejemplo divModulo4)' : 'Descripción');
            if (!ponerDefectos || !t) { return; }
            var poner = function (campo, valor) {
                var $c = $f.find('[data-campo="' + campo + '"]');
                if (!$.trim($c.val())) { $c.val(valor); }
            };
            if (clase === 'Modal' || clase === 'Modal_Popup') {
                poner('Clase', 'card-link open-prompts-modal');
                poner('DataTarget', 'data-bs-toggle="modal" data-bs-target=');
                poner('Vinculo', 'href="#"');
            } else if (clase === 'Link') {
                poner('Clase', 'card-link');
            } else if (clase === 'Vista') {
                poner('Clase', 'card-link');
                poner('Vinculo', 'href="#"');
            }
        },

        urlAVinculo: function () {
            var $f = $('#rnTabAcciones .rn-obj-form'), url = $.trim($f.find('.rn-obj-url').val());
            $f.find('[data-campo="Vinculo"]').val(url ? 'href="' + url.replace(/"/g, '%22') + '"' : '');
            $f.find('[data-campo="Target"]').val($f.find('.rn-obj-nueva-pestana').is(':checked') ? 'target="_blank"' : '');
        },

        previaObjeto: function () {
            var $f = $('#rnTabAcciones .rn-obj-form'), o = RN.ui.leer($f, {}), t = C.tipo(U.entero(o.IdTipoObjeto, 0));
            o.IdTipoObjeto = U.entero(o.IdTipoObjeto, 0);
            var a = '<a ' + (o.Vinculo || '') + ' ' + (o.Target || '') + ' class="' + (o.Clase || '') + '" ' +
                RN.vista.elementoModal(o, t) + ' ' + RN.vista.onClic({ IdNoticia: 123, AccionPersona: '(parámetro de la noticia)' }, o, t) + '>…</a>';
            $f.find('.rn-obj-previa').text(a.replace(/\s+/g, ' '));
            $f.find('.rn-obj-icono-previa').html(o.Icono ? '<i class="' + U.escapar(o.Icono) + '" style="color:' + U.escapar(o.ColorIcono || '#6c757d') + '"></i>' : '');
        },

        // ==================================================================
        // Iconos y colores
        // ==================================================================
        iniciarIconosColores: function () {
            var $t = $('#rnTabIconos');
            $t.on('input', '.rn-ico-buscar', function () { C.pintarIconos(); });
            $t.on('click', '.rn-ico-item', function () { C.abrirIcono(U.entero($(this).attr('data-id'), 0)); });
            $t.on('click', '.rn-ico-nuevo', function () { C.abrirIcono('nuevo'); });
            $t.on('input', '.rn-ico-form [data-campo="Clave"]', function () {
                var v = $.trim($(this).val());
                $t.find('.rn-ico-muestra').html(RN.ui.reIcono.test(v) ? '<i class="' + U.escapar(v) + '"></i>' : '<i class="bi bi-question-square text-secondary"></i>');
            });
            $t.on('submit', '.rn-ico-form', function (e) {
                e.preventDefault();
                var $f = $(this), err = RN.ui.validar($f);
                if (err) { U.toast(err, 'aviso'); return; }
                var d = RN.ui.leer($f, {});
                if (C.selIcono !== 'nuevo') { d.IdIcono = C.selIcono; }
                C.guardar('GuardarIcono', $f, d, function (id) { C.abrirIcono(id); });
            });
            $t.on('click', '.rn-ico-activar', function () {
                C.activar('icono', C.selIcono, $(this).attr('data-activo') === '1', function () { C.abrirIcono(C.selIcono); });
            });

            $t.on('click', '.rn-clr-item', function () { C.abrirColor(U.entero($(this).attr('data-id'), 0)); });
            $t.on('click', '.rn-clr-nuevo', function () { C.abrirColor('nuevo'); });
            $t.on('submit', '.rn-clr-form', function (e) {
                e.preventDefault();
                var $f = $(this), err = RN.ui.validar($f);
                if (err) { U.toast(err, 'aviso'); return; }
                var d = RN.ui.leer($f, {});
                if (C.selColor !== 'nuevo') { d.IdColor = C.selColor; }
                C.guardar('GuardarColor', $f, d, function (id) { C.abrirColor(id); });
            });
            $t.on('click', '.rn-clr-activar', function () {
                C.activar('color', C.selColor, $(this).attr('data-activo') === '1', function () { C.abrirColor(C.selColor); });
            });
        },

        pintarIconos: function () {
            var cat = C.cat();
            if (!cat) { return; }
            var $t = $('#rnTabIconos'), f = $.trim($t.find('.rn-ico-buscar').val() || '').toLowerCase(), html = '';
            for (var i = 0; i < cat.Iconos.length; i++) {
                var ic = cat.Iconos[i];
                if (f && (ic.Nombre + ' ' + ic.Clave).toLowerCase().indexOf(f) < 0) { continue; }
                html += '<button type="button" class="rn-ico-item' + (C.selIcono === ic.IdIcono ? ' rn-sel' : '') + (ic.Activo ? '' : ' rn-inactivo') + '" data-id="' + ic.IdIcono + '" title="' + U.escapar(ic.Clave) + '">' +
                    '<i class="' + U.escapar(ic.Clave) + '"></i><span>' + U.escapar(ic.Nombre) + '</span></button>';
            }
            $t.find('.rn-ico-grid-cat').html(html || '<div class="small text-secondary">Sin iconos.</div>');
        },

        abrirIcono: function (id) {
            var $f = $('#rnTabIconos .rn-ico-form'), ic = id === 'nuevo' ? { Activo: true, Version: 'Bootstrap Icons 1.10' } : U.buscar(C.cat().Iconos, function (x) { return x.IdIcono === id; });
            if (!ic) { return; }
            C.selIcono = id;
            C.pintarIconos();
            $f.removeClass('d-none');
            RN.ui.llenar($f, ic);
            $f.find('[data-campo="Clave"]').trigger('input');
            $f.find('.rn-ico-activar').toggleClass('d-none', id === 'nuevo').attr('data-activo', ic.Activo ? '0' : '1').text(ic.Activo ? 'Desactivar' : 'Activar');
        },

        pintarColores: function () {
            var cat = C.cat();
            if (!cat) { return; }
            var html = '';
            for (var i = 0; i < cat.Colores.length; i++) {
                var c = cat.Colores[i];
                html += '<button type="button" class="rn-clr-item' + (C.selColor === c.IdColor ? ' rn-sel' : '') + (c.Activo ? '' : ' rn-inactivo') + '" data-id="' + c.IdColor + '">' +
                    '<span class="rn-clr-muestra" style="background:' + U.escapar(c.Clave) + '"></span>' +
                    '<span class="text-start"><strong class="d-block">' + U.escapar(c.Nombre) + '</strong><code>' + U.escapar(c.Clave) + '</code>' +
                    '<span class="d-block small text-secondary">' + U.escapar(c.Descripcion || '') + '</span></span></button>';
            }
            $('#rnTabIconos .rn-clr-grid-cat').html(html || '<div class="small text-secondary">Sin colores.</div>');
        },

        abrirColor: function (id) {
            var $f = $('#rnTabIconos .rn-clr-form'), c = id === 'nuevo' ? { Activo: true, Clave: '#' } : U.buscar(C.cat().Colores, function (x) { return x.IdColor === id; });
            if (!c) { return; }
            C.selColor = id;
            C.pintarColores();
            $f.removeClass('d-none');
            RN.ui.llenar($f, c);
            $f.find('.rn-clr-activar').toggleClass('d-none', id === 'nuevo').attr('data-activo', c.Activo ? '0' : '1').text(c.Activo ? 'Desactivar' : 'Activar');
        }
    };

    $(function () { C.iniciar(); });
})(RadarNoticias, RadarEditor, jQuery);
