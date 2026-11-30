/* ==========================================================================
   RADAR · P8 · Piezas comunes de publicación (editor P2 y pantalla Publicación)
   Pintan: indicadores, cambios (diseño y contenido), población objetivo y
   conflictos. ES5 + jQuery (WebGrease).
   ========================================================================== */
(function (RE, $) {
    'use strict';

    var esc = function (s) { return RE.util.escapar(s == null ? '' : String(s)); };

    var OPERACION = {
        nuevo: { txt: 'Nuevo', ico: 'bi-stars', cls: 'ra-op-nuevo' },
        crear: { txt: 'Nueva noticia', ico: 'bi-plus-circle', cls: 'ra-op-crear' },
        modificar: { txt: 'Reemplaza', ico: 'bi-pencil', cls: 'ra-op-modificar' },
        activar: { txt: 'Reactiva', ico: 'bi-toggle-on', cls: 'ra-op-activar' },
        desactivar: { txt: 'Inactiva', ico: 'bi-toggle-off', cls: 'ra-op-desactivar' },
        accion: { txt: 'Cambia acción', ico: 'bi-lightning-charge', cls: 'ra-op-modificar' },
        agregado: { txt: 'Agregado', ico: 'bi-plus-square', cls: 'ra-op-crear' },
        quitado: { txt: 'Quitado', ico: 'bi-dash-square', cls: 'ra-op-desactivar' },
        movido: { txt: 'Movido', ico: 'bi-arrows-move', cls: 'ra-op-modificar' },
        modificado: { txt: 'Modificado', ico: 'bi-pencil', cls: 'ra-op-modificar' }
    };

    var TIPO = {
        vista: 'Vista', seccion: 'Sección', grupo: 'Grupo', plantilla: 'Plantilla',
        tipo_objeto: 'Tipo de acción', objeto: 'Acción', noticia: 'Noticia'
    };

    RE.pub = {
        OPERACION: OPERACION,
        TIPO: TIPO,

        /** Etiqueta de color para una operación (Nuevo, Reemplaza, Inactiva…). */
        etiqueta: function (op) {
            var o = OPERACION[op] || { txt: op, ico: 'bi-dot', cls: '' };
            return '<span class="ra-op ' + o.cls + '"><i class="bi ' + o.ico + '"></i>' + esc(o.txt) + '</span>';
        },

        /** Fila de indicadores oscuros: [{ valor, texto, alerta }] */
        kpis: function ($c, lista) {
            var h = '';
            for (var i = 0; i < lista.length; i++) {
                var k = lista[i];
                h += '<div class="ra-kpi' + (k.alerta ? ' ra-kpi-alerta' : '') + '"><div class="ra-kpi-valor">' + esc(k.valor) +
                     '</div><div class="ra-kpi-texto">' + esc(k.texto) + '</div></div>';
            }
            $c.html(h);
        },

        /** Lista de cambios de diseño (ServicioPublicacion.DiferenciasDiseno). */
        cambiosDiseno: function ($ul, lista, sinCambios) {
            $ul.empty();
            if (!lista || !lista.length) {
                $ul.append('<li class="ra-vacio"><i class="bi bi-check2-circle me-1"></i>' + esc(sinCambios || 'Sin cambios en el diseño.') + '</li>');
                return;
            }
            for (var i = 0; i < lista.length; i++) {
                var c = lista[i];
                $ul.append('<li>' + this.etiqueta(c.Tipo) + '<div><div class="fw-semibold">' + esc(c.Nombre) +
                    '</div><div class="ra-detalle">' + esc(c.Detalle) + '</div></div></li>');
            }
        },

        /** Lista de cambios de contenido pendientes; con seleccion = casillas. */
        cambiosContenido: function ($ul, lista, opciones) {
            var op = $.extend({ seleccion: false, vacio: 'No hay cambios de contenido pendientes.' }, opciones);
            $ul.empty();
            if (!lista || !lista.length) {
                $ul.append('<li class="ra-vacio"><i class="bi bi-check2-circle me-1"></i>' + esc(op.vacio) + '</li>');
                return;
            }
            for (var i = 0; i < lista.length; i++) {
                var c = lista[i];
                var impacto = [];
                if (c.TotalPaginas) { impacto.push('<i class="bi bi-window me-1"></i>' + esc(c.Paginas)); }
                if (c.Personas) { impacto.push('<i class="bi bi-people me-1"></i>' + c.Personas + ' persona(s)'); }
                if (!c.TotalPaginas && c.Operacion !== 'nuevo') { impacto.push('<i class="bi bi-eye-slash me-1"></i>No está en páginas publicadas'); }
                var casilla = op.seleccion
                    ? '<input class="form-check-input ra-sel-cambio mt-1" type="checkbox" value="' + c.IdCambio + '" checked aria-label="Elegir cambio">'
                    : '';
                $ul.append('<li data-id="' + c.IdCambio + '">' + casilla + this.etiqueta(c.Operacion) +
                    '<div class="flex-grow-1"><div><span class="ra-tipo">' + esc(TIPO[c.Tipo] || c.Tipo) + '</span> <span class="fw-semibold">' + esc(c.Nombre || ('#' + c.IdElemento)) + '</span></div>' +
                    (c.Detalle ? '<div class="ra-detalle">' + esc(c.Detalle) + '</div>' : '') +
                    '<div class="ra-impacto">' + impacto.join(' <span class="mx-1">·</span> ') + '</div>' +
                    '<div class="ra-autor">' + esc(c.UsrCrea) + ' · ' + esc(RE.util.formatoFecha(c.FecCrea)) + '</div></div></li>');
            }
        },

        /** Conflictos: errores primero (bloquean) y avisos. */
        conflictos: function ($ul, lista, opciones) {
            var op = $.extend({ soloNuevos: false }, opciones);
            $ul.empty();
            var n = 0;
            for (var i = 0; i < (lista || []).length; i++) {
                var c = lista[i];
                var error = c.Severidad === 'error';
                var previo = op.soloNuevos && !c.Nuevo;
                n++;
                $ul.append('<li class="' + (error && !previo ? 'ra-error' : 'ra-aviso') + '">' +
                    '<i class="bi ' + (error && !previo ? 'bi-x-octagon-fill' : 'bi-exclamation-triangle-fill') + '"></i>' +
                    '<div><div><span class="fw-semibold">' + esc(c.Elemento) + '</span> <span class="ra-tipo">' + esc(TIPO[c.Tipo] || c.Tipo) + '</span>' +
                    (c.NombrePagina ? ' <span class="ra-detalle">en «' + esc(c.NombrePagina) + '»</span>' : '') + '</div>' +
                    '<div class="ra-detalle">' + esc(c.Motivo) + (previo ? ' <em>(ya pasaba antes de estos cambios)</em>' : '') + '</div></div></li>');
            }
            if (!n) { $ul.append('<li class="ra-vacio ra-ok"><i class="bi bi-shield-check me-1"></i>Sin conflictos: todo lo que se verá está activo y vigente.</li>'); }
        },

        /** ¿Hay errores que bloquean? */
        hayErrores: function (lista, soloNuevos) {
            for (var i = 0; i < (lista || []).length; i++) {
                if (lista[i].Severidad === 'error' && (!soloNuevos || lista[i].Nuevo)) { return true; }
            }
            return false;
        },

        /** Población objetivo de una página (RADAR_SP_PUB_POBLACION_PAGINA). */
        poblacion: function ($c, p) {
            if (!p) { $c.html('<div class="text-secondary small">Sin datos de población.</div>'); return; }
            var variante = [p.Estructura, p.Nivel ? 'nivel ' + p.Nivel : null, p.Puesto, p.Origen ? 'origen ' + p.Origen : null];
            var partes = [];
            for (var i = 0; i < variante.length; i++) { if (variante[i]) { partes.push(esc(variante[i])); } }
            var h = '<div class="ra-poblacion-num"><span>' + p.Personas + '</span> persona(s) verán esta página</div>' +
                '<div class="ra-detalle mb-2">' + partes.join(' · ') + '</div>';
            var nuevos = p.Personas - p.YaLaVen;
            h += '<ul class="ra-poblacion-datos">' +
                '<li><i class="bi bi-arrow-repeat"></i>' + p.YaLaVen + ' ya la ven hoy (verán la versión nueva)</li>' +
                (nuevos > 0 ? '<li><i class="bi bi-arrow-left-right"></i>' + nuevos + ' dejarán de ver otra página o no veían ninguna</li>' : '') +
                '</ul>';
            if (p.VienenDe && p.VienenDe.length) {
                h += '<div class="ra-subtitulo">Hoy ven</div><ul class="ra-poblacion-datos">';
                for (var j = 0; j < p.VienenDe.length; j++) {
                    h += '<li><i class="bi bi-window"></i>«' + esc(p.VienenDe[j].Nombre) + '»: ' + p.VienenDe[j].Personas + '</li>';
                }
                h += '</ul>';
            }
            if (p.PorPuesto && p.PorPuesto.length) {
                h += '<div class="ra-subtitulo">Por estructura y puesto</div><table class="table table-sm ra-tabla-mini mb-2"><tbody>';
                for (var k = 0; k < p.PorPuesto.length; k++) {
                    h += '<tr><td>' + esc(p.PorPuesto[k].Detalle) + '</td><td>' + esc(p.PorPuesto[k].Nombre) + '</td><td class="text-end">' + p.PorPuesto[k].Personas + '</td></tr>';
                }
                h += '</tbody></table>';
            }
            if (p.Muestra && p.Muestra.length) {
                var nombres = [];
                for (var m = 0; m < p.Muestra.length; m++) { nombres.push(esc(p.Muestra[m].Nombre) + ' <span class="ra-detalle">(' + p.Muestra[m].Registro + ')</span>'); }
                h += '<div class="ra-subtitulo">Por ejemplo</div><div class="small">' + nombres.join(', ') + (p.Personas > p.Muestra.length ? '…' : '') + '</div>';
            }
            $c.html(h);
        }
    };
})(RadarEditor, jQuery);
