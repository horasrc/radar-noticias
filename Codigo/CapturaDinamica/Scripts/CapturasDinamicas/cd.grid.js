/* =====================================================================
   MÓDULO CAPTURA DINÁMICA - Grid y datos sensibles (cd.grid.js)

   Pantalla SEPARADA del constructor: se usa después de crear y probar
   la encuesta (vista ConfiguracionGrid / ConfiguracionGridParcial).

   Por cada pregunta:
     - "Mostrar en grid": será columna en el grid de otro módulo
       (por ejemplo Oportunidades), con su encabezado y orden.
     - "Sensible": se enmascara (total o parcial) para los perfiles que
       NO están en "Perfiles con acceso completo".

   El enmascarado lo hace el servidor; aquí solo se configura y se
   muestra una vista previa simulando un perfil.

   Navegación opcional: CD.config.volverListado() para regresar por AJAX.
   ===================================================================== */

(function (CD) {
    'use strict';

    var util = CD.util;
    var ui = CD.ui;
    var $ = jQuery;

    var S = {
        id: 0,
        cfg: null,          // ConfiguracionGrid
        cambios: false,
        perfilPrueba: ''
    };

    function init(idEncuesta) {
        S.id = idEncuesta;
        enlazarEventos();
        cargar();
    }

    function contenedor() { return $('#cdGridContenido'); }

    function cargar() {
        ui.cargando(contenedor(), 'Cargando configuración...');
        CD.api.obtenerConfiguracionGrid(S.id)
            .done(function (cfg) {
                S.cfg = cfg;
                ordenarPorOrden();
                S.cambios = false;
                S.perfilPrueba = '';
                render();
                vistaPrevia();
            })
            .fail(function (msg) {
                contenedor().html('<div class="cd-card"><div class="cd-card-body text-cd-red">' + util.esc(msg) + '</div></div>');
            });
    }

    function ordenarPorOrden() {
        S.cfg.Preguntas.sort(function (a, b) { return (a.Orden - b.Orden) || 0; });
        renumerar();
    }

    function renumerar() {
        for (var i = 0; i < S.cfg.Preguntas.length; i++) { S.cfg.Preguntas[i].Orden = i + 1; }
    }

    function marcarCambios() {
        S.cambios = true;
        $('#cdGridSinGuardar').removeClass('d-none');
    }

    // ==================================================================
    //  RENDER
    // ==================================================================
    function render() {
        var c = S.cfg;
        var enGrid = 0, sensibles = 0, i;
        for (i = 0; i < c.Preguntas.length; i++) {
            if (c.Preguntas[i].MostrarEnGrid) { enGrid++; }
            if (c.Preguntas[i].Sensible) { sensibles++; }
        }

        var html =
            '<div class="cd-encabezado pb-3"><div class="d-flex flex-wrap justify-content-between align-items-center gap-2">' +
            '<div><a href="' + util.esc(CD.config.urls.administrador || '#') + '" class="small text-cd-muted text-decoration-none" id="cdGridVolver"><i class="bi bi-arrow-left me-1"></i>Encuestas</a>' +
            '<h1 class="cd-titulo mb-0">Grid y datos sensibles</h1>' +
            '<div class="small text-cd-muted">' + util.esc(c.NombreEncuesta) + ' · Id ' + c.IdEncuesta +
            (c.FechaModificacion ? ' · Última modificación ' + util.esc(c.FechaModificacion) + (c.ModificadoPor ? ' por ' + util.esc(c.ModificadoPor) : '') : ' · Sin configurar') +
            '</div></div>' +
            '<div class="d-flex align-items-center gap-2">' +
            '<span class="small text-cd-red d-none" id="cdGridSinGuardar"><i class="bi bi-dot"></i>Cambios sin guardar</span>' +
            '<button type="button" class="btn btn-cd-rojo" id="cdGridGuardar"><i class="bi bi-check2 me-1"></i>Guardar</button>' +
            '</div></div></div>' +

            '<div class="cd-grid-aviso mb-3"><i class="bi bi-info-circle me-2"></i><div>' +
            'Elige qué preguntas se muestran como columnas en el grid de otro módulo (por ejemplo Oportunidades) y cuáles son <b>sensibles</b>. ' +
            'Las sensibles se muestran <b>enmascaradas</b> a todos los perfiles, excepto a los que agregues en «Perfiles con acceso completo». ' +
            'La configuración aplica a todas las versiones de la encuesta.' +
            (c.TextoCampoLlave ? '<div class="mt-1">Campo llave: <b>' + util.esc(c.TextoCampoLlave) + '</b> · el grid muestra la última captura de cada valor.</div>' : '') +
            (c.Anonima ? '<div class="mt-1">Encuesta anónima: el grid no incluye quién respondió.</div>' : '') +
            '</div></div>' +

            '<div class="row g-3"><div class="col-xl-8">' +
            '<div class="cd-card"><div class="cd-card-header"><span><i class="bi bi-list-check me-2"></i>Preguntas</span>' +
            '<span class="small text-cd-muted fw-normal" id="cdGridConteo">' + enGrid + ' en el grid · ' + sensibles + ' sensibles</span></div>' +
            '<div class="table-responsive"><table class="table table-sm cd-tabla-grid mb-0"><thead><tr>' +
            '<th style="width:64px">Orden</th><th>Pregunta</th>' +
            '<th class="text-center" style="width:90px">Mostrar en grid</th>' +
            '<th style="width:190px">Encabezado de columna</th>' +
            '<th class="text-center" style="width:80px">Sensible</th>' +
            '<th style="width:120px">Enmascarado</th>' +
            '</tr></thead><tbody>';

        if (c.Preguntas.length === 0) {
            html += '<tr><td colspan="6"><div class="cd-vacio"><i class="bi bi-inbox"></i>La encuesta no tiene preguntas.</div></td></tr>';
        }
        for (i = 0; i < c.Preguntas.length; i++) {
            html += filaPregunta(c.Preguntas[i], i, c.Preguntas.length);
        }
        html += '</tbody></table></div></div>' +
            '</div><div class="col-xl-4">' +
            htmlPerfiles() +
            '</div></div>' +
            '<div class="cd-card" id="cdGridPrevia"></div>' +
            htmlUso();

        contenedor().html(html);
        if (S.cambios) { $('#cdGridSinGuardar').removeClass('d-none'); }
    }

    function filaPregunta(p, i, total) {
        var tipo = CD.tipo(p.Tipo);
        return '<tr data-cd-fila="' + i + '"' + (p.MostrarEnGrid ? ' class="en-grid"' : '') + '>' +
            '<td class="text-nowrap">' +
            '<button type="button" class="btn btn-sm btn-link p-0 me-1" data-cd-mover="-1" title="Subir"' + (i === 0 ? ' disabled' : '') + '><i class="bi bi-arrow-up"></i></button>' +
            '<button type="button" class="btn btn-sm btn-link p-0" data-cd-mover="1" title="Bajar"' + (i === total - 1 ? ' disabled' : '') + '><i class="bi bi-arrow-down"></i></button>' +
            '</td>' +
            '<td><span class="cd-grid-num">P' + util.esc(p.Numero) + '</span> ' + util.esc(p.Texto) +
            '<div class="small text-cd-muted"><i class="bi ' + tipo.icono + ' me-1"></i>' + util.esc(tipo.nombre) +
            (p.EsLlave ? ' · <span class="cd-grid-llave"><i class="bi bi-key me-1"></i>Campo llave</span>' : '') + '</div></td>' +
            '<td class="text-center"><div class="form-check form-switch d-inline-block m-0">' +
            '<input class="form-check-input" type="checkbox" data-cd-campo="MostrarEnGrid" aria-label="Mostrar en grid"' + (p.MostrarEnGrid ? ' checked' : '') + '></div></td>' +
            '<td><input type="text" class="form-control form-control-sm" maxlength="100" data-cd-campo="Encabezado" placeholder="' + util.esc(p.Texto) + '" value="' + util.esc(p.Encabezado || '') + '"' + (p.MostrarEnGrid ? '' : ' disabled') + '></td>' +
            '<td class="text-center"><div class="form-check form-switch d-inline-block m-0">' +
            '<input class="form-check-input cd-switch-sensible" type="checkbox" data-cd-campo="Sensible" aria-label="Sensible"' + (p.Sensible ? ' checked' : '') + '></div></td>' +
            '<td><select class="form-select form-select-sm" data-cd-campo="Enmascarado" title="Total: ••••••  ·  Parcial: J••• P•••• o ••••5678"' + (p.Sensible ? '' : ' disabled') + '>' +
            '<option value="total"' + (p.Enmascarado !== 'parcial' ? ' selected' : '') + '>Total</option>' +
            '<option value="parcial"' + (p.Enmascarado === 'parcial' ? ' selected' : '') + '>Parcial</option>' +
            '</select></td>' +
            '</tr>';
    }

    function htmlPerfiles() {
        var perfiles = S.cfg.PerfilesAccesoCompleto, chips = '', i;
        for (i = 0; i < perfiles.length; i++) {
            chips += '<span class="cd-grid-perfil">' + util.esc(perfiles[i]) +
                '<button type="button" class="btn-close btn-close-sm ms-1" data-cd-quitar-perfil="' + i + '" aria-label="Quitar"></button></span>';
        }
        return '<div class="cd-card"><div class="cd-card-header"><span><i class="bi bi-shield-lock me-2"></i>Perfiles con acceso completo</span></div>' +
            '<div class="cd-card-body">' +
            '<div class="small text-cd-muted mb-2">Estos perfiles (puesto del usuario) ven completas las preguntas sensibles. ' +
            'Cualquier otro perfil las ve enmascaradas.</div>' +
            '<div class="d-flex flex-wrap gap-1 mb-2" id="cdGridPerfiles">' +
            (chips || '<span class="small text-cd-muted fst-italic">Ninguno: todos ven los datos sensibles enmascarados.</span>') + '</div>' +
            '<div class="input-group input-group-sm">' +
            '<input type="text" class="form-control" id="cdGridNuevoPerfil" maxlength="100" placeholder="Ej. Ejecutivo">' +
            '<button type="button" class="btn btn-cd-borde" id="cdGridAgregarPerfil"><i class="bi bi-plus-lg"></i> Agregar</button>' +
            '</div></div></div>';
    }

    function htmlUso() {
        return '<details class="cd-grid-uso mb-3"><summary class="small text-cd-muted">Cómo usar estos datos en el grid de otro módulo</summary>' +
            '<pre class="small mt-2 mb-0">// Devuelve solo las columnas marcadas; las sensibles ya vienen enmascaradas según el perfil del usuario.\n' +
            'CD.api.obtenerDatosGrid(' + S.id + (S.cfg.TextoCampoLlave ? ', [\'valor1\', \'valor2\']   // opcional: valores del campo llave' : '') + ')\n' +
            '    .done(function (datos) {\n' +
            '        // datos.Columnas: [{ Clave, Encabezado, Sensible, Enmascarada }]\n' +
            '        // datos.Filas:    [{ IdRespuesta, FechaRespuesta, Llave, Valores: { clave: texto } }]\n' +
            '    });</pre></details>';
    }

    // ==================================================================
    //  VISTA PREVIA (servidor, con la configuración sin guardar)
    // ==================================================================
    function vistaPrevia() {
        var $p = $('#cdGridPrevia');
        var perfiles = S.cfg.PerfilesAccesoCompleto, opciones = '', i;
        for (i = 0; i < perfiles.length; i++) { opciones += '<option value="' + util.esc(perfiles[i]) + '">'; }

        var cab = '<div class="cd-card-header flex-wrap gap-2"><span><i class="bi bi-eye me-2"></i>Vista previa del grid</span>' +
            '<div class="input-group input-group-sm" style="max-width:340px">' +
            '<span class="input-group-text bg-white">Ver como perfil</span>' +
            '<input type="text" class="form-control" id="cdGridPerfilPrueba" list="cdGridListaPerfiles" placeholder="Ej. Gerente" value="' + util.esc(S.perfilPrueba) + '">' +
            '<datalist id="cdGridListaPerfiles">' + opciones + '</datalist>' +
            '<button type="button" class="btn btn-cd-borde" id="cdGridActualizarPrevia" title="Actualizar"><i class="bi bi-arrow-clockwise"></i></button>' +
            '</div></div>';
        $p.html(cab + '<div class="cd-card-body" id="cdGridPreviaCuerpo"></div>');
        ui.cargando($('#cdGridPreviaCuerpo'), 'Armando vista previa...');

        CD.api.vistaPreviaGrid(S.id, paraGuardar(), S.perfilPrueba)
            .done(function (d) { $('#cdGridPreviaCuerpo').html(htmlPrevia(d)); })
            .fail(function (msg) { $('#cdGridPreviaCuerpo').html('<div class="text-cd-red">' + util.esc(msg) + '</div>'); });
    }

    function htmlPrevia(d) {
        var i, j;
        var estado = d.AccesoCompleto
            ? '<span class="cd-badge cd-grid-acceso"><i class="bi bi-unlock me-1"></i>Acceso completo</span>'
            : '<span class="cd-badge cd-grid-mascara"><i class="bi bi-lock me-1"></i>Datos sensibles enmascarados</span>';
        var html = '<div class="small mb-2">' + estado + ' <span class="text-cd-muted ms-1">' +
            (d.Perfil ? 'Perfil «' + util.esc(d.Perfil) + '»' : 'Sin perfil') +
            ' · ' + d.Filas.length + ' fila(s)' + (d.Filas.length >= 50 ? ' (máximo 50 en la vista previa)' : '') + '</span></div>';

        if (d.Columnas.length === 0) {
            return html + '<div class="cd-vacio"><i class="bi bi-table"></i>Marca «Mostrar en grid» en al menos una pregunta.</div>';
        }
        html += '<div class="table-responsive cd-grid-previa"><table class="table table-sm table-hover mb-0"><thead><tr><th>Fecha</th>';
        for (i = 0; i < d.Columnas.length; i++) {
            html += '<th>' + util.esc(d.Columnas[i].Encabezado) +
                (d.Columnas[i].Enmascarada ? ' <i class="bi bi-lock-fill text-cd-red" title="Enmascarada para este perfil"></i>'
                    : (d.Columnas[i].Sensible ? ' <i class="bi bi-unlock text-cd-muted" title="Sensible: este perfil la ve completa"></i>' : '')) + '</th>';
        }
        html += '</tr></thead><tbody>';
        if (d.Filas.length === 0) {
            html += '<tr><td colspan="' + (d.Columnas.length + 1) + '" class="text-cd-muted text-center py-3">Aún no hay respuestas.</td></tr>';
        }
        for (i = 0; i < d.Filas.length; i++) {
            var f = d.Filas[i];
            html += '<tr><td class="text-nowrap small">' + util.esc(util.fecha(f.FechaRespuesta)) + '</td>';
            for (j = 0; j < d.Columnas.length; j++) {
                var v = f.Valores[d.Columnas[j].Clave];
                html += '<td' + (d.Columnas[j].Enmascarada ? ' class="cd-enmascarado"' : '') + '>' +
                    (v === null || v === undefined || v === '' ? '<span class="text-cd-muted">—</span>' : util.esc(v)) + '</td>';
            }
            html += '</tr>';
        }
        return html + '</tbody></table></div>';
    }

    // ==================================================================
    //  GUARDAR
    // ==================================================================
    function paraGuardar() {
        var c = S.cfg, lista = [], i, p;
        for (i = 0; i < c.Preguntas.length; i++) {
            p = c.Preguntas[i];
            lista.push({
                ClavePregunta: p.ClavePregunta, MostrarEnGrid: !!p.MostrarEnGrid, Orden: i + 1,
                Encabezado: p.Encabezado || null, Sensible: !!p.Sensible, Enmascarado: p.Enmascarado || 'total'
            });
        }
        return { IdEncuesta: c.IdEncuesta, Preguntas: lista, PerfilesAccesoCompleto: c.PerfilesAccesoCompleto.slice(0) };
    }

    function guardar() {
        var $b = $('#cdGridGuardar').prop('disabled', true);
        CD.api.guardarConfiguracionGrid(paraGuardar())
            .done(function (d, msg) {
                ui.toast(msg || 'Configuración guardada.', 'exito');
                cargar();
            })
            .fail(function (msg) { ui.toast(msg, 'error'); })
            .always(function () { $b.prop('disabled', false); });
    }

    function agregarPerfil() {
        var $i = $('#cdGridNuevoPerfil');
        var texto = $.trim($i.val() || '');
        if (!texto) { $i.trigger('focus'); return; }
        var lista = S.cfg.PerfilesAccesoCompleto, i;
        for (i = 0; i < lista.length; i++) {
            if (normalizar(lista[i]) === normalizar(texto)) { ui.toast('Ese perfil ya está en la lista.', 'info'); return; }
        }
        lista.push(texto);
        marcarCambios();
        render();
        vistaPrevia();
        $('#cdGridNuevoPerfil').trigger('focus');
    }

    /** Igual que en el servidor: sin acentos, mayúsculas y espacios simples. */
    function normalizar(t) {
        var s = $.trim(t || '').toUpperCase().replace(/\s+/g, ' ');
        var de = 'ÁÉÍÓÚÜÑÀÈÌÒÙ', a = 'AEIOUUNAEIOU', r = '', i, k;
        for (i = 0; i < s.length; i++) {
            k = de.indexOf(s.charAt(i));
            r += k >= 0 ? a.charAt(k) : s.charAt(i);
        }
        return r;
    }

    // ==================================================================
    //  EVENTOS
    // ==================================================================
    function enlazarEventos() {
        var $d = $(document);
        $d.off('.cdGrid');

        $d.on('change.cdGrid', '#cdGridContenido [data-cd-campo]', function () {
            var $t = $(this);
            var i = parseInt($t.closest('tr').attr('data-cd-fila'), 10);
            var p = S.cfg.Preguntas[i];
            var campo = $t.attr('data-cd-campo');
            if ($t.is(':checkbox')) { p[campo] = $t.is(':checked'); } else { p[campo] = $t.val(); }
            marcarCambios();
            if (campo === 'MostrarEnGrid' || campo === 'Sensible') {
                var $tr = $t.closest('tr');
                $tr.toggleClass('en-grid', !!p.MostrarEnGrid);
                $tr.find('[data-cd-campo="Encabezado"]').prop('disabled', !p.MostrarEnGrid);
                $tr.find('[data-cd-campo="Enmascarado"]').prop('disabled', !p.Sensible);
                actualizarConteo();
            }
            if (campo !== 'Encabezado') { vistaPrevia(); }
        });
        // El encabezado se refleja en la vista previa al salir del campo
        $d.on('blur.cdGrid', '#cdGridContenido [data-cd-campo="Encabezado"]', function () { vistaPrevia(); });

        $d.on('click.cdGrid', '#cdGridContenido [data-cd-mover]', function () {
            var i = parseInt($(this).closest('tr').attr('data-cd-fila'), 10);
            var j = i + parseInt($(this).attr('data-cd-mover'), 10);
            var lista = S.cfg.Preguntas;
            if (j < 0 || j >= lista.length) { return; }
            var t = lista[i]; lista[i] = lista[j]; lista[j] = t;
            renumerar();
            marcarCambios();
            render();
            vistaPrevia();
        });

        $d.on('click.cdGrid', '#cdGridAgregarPerfil', agregarPerfil);
        $d.on('keydown.cdGrid', '#cdGridNuevoPerfil', function (e) { if (e.which === 13) { e.preventDefault(); agregarPerfil(); } });
        $d.on('click.cdGrid', '[data-cd-quitar-perfil]', function () {
            S.cfg.PerfilesAccesoCompleto.splice(parseInt($(this).attr('data-cd-quitar-perfil'), 10), 1);
            marcarCambios();
            render();
            vistaPrevia();
        });

        $d.on('click.cdGrid', '#cdGridActualizarPrevia', function () {
            S.perfilPrueba = $.trim($('#cdGridPerfilPrueba').val() || '');
            vistaPrevia();
        });
        $d.on('keydown.cdGrid', '#cdGridPerfilPrueba', function (e) {
            if (e.which === 13) { e.preventDefault(); $('#cdGridActualizarPrevia').trigger('click'); }
        });
        $d.on('change.cdGrid', '#cdGridPerfilPrueba', function () { $('#cdGridActualizarPrevia').trigger('click'); });

        $d.on('click.cdGrid', '#cdGridGuardar', guardar);

        $d.on('click.cdGrid', '#cdGridVolver', function (e) {
            if (S.cambios && !window.confirm('Hay cambios sin guardar. ¿Salir de todos modos?')) { e.preventDefault(); return; }
            if (typeof CD.config.volverListado === 'function') { e.preventDefault(); CD.config.volverListado(); }
        });
    }

    function actualizarConteo() {
        var g = 0, s = 0, i, l = S.cfg.Preguntas;
        for (i = 0; i < l.length; i++) { if (l[i].MostrarEnGrid) { g++; } if (l[i].Sensible) { s++; } }
        $('#cdGridConteo').text(g + ' en el grid · ' + s + ' sensibles');
    }

    CD.ConfiguracionGrid = { init: init, recargar: cargar };

})(window.CD);
