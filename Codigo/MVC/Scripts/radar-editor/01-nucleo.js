/* ==========================================================================
   RADAR · Editor visual de secciones
   01 - Núcleo: objeto global, textos de pantalla y utilidades.

   Reglas de código (sección 8): JavaScript ES5 + jQuery 3.7.1.
   Solo var y function () {}; nada de let/const, flechas, template strings,
   clases, Promise, fetch, async/await, Array.from, Object.assign, includes
   ni forEach sobre NodeList.
   ========================================================================== */

var RadarEditor = window.RadarEditor || {};

(function (RE, $) {
    'use strict';

    // ----------------------------------------------------------------------
    // Textos de pantalla (cambiarlos aquí sin tocar la lógica)
    // ----------------------------------------------------------------------
    RE.textos = {
        zonas: { arriba: 'Arriba', izquierda: 'Izquierda', centro: 'Centro', derecha: 'Derecha', abajo: 'Abajo' },
        niveles: { vista: 'Vista', seccion: 'Sección', grupo: 'Grupo', contenedor: 'Contenedor' },
        zonaVacia: 'Arrastra aquí un bloque',
        inicio: 'Inicio',
        sinCambios: 'Sin cambios',
        cambiosPendientes: 'Cambios sin guardar',
        guardando: 'Guardando…',
        guardadoA: 'Guardado {0}',
        guardado: 'Cambios guardados.',
        lienzoLleno: 'Este lienzo ya tiene 20 bloques.',
        fueraCuadricula: 'El bloque se sale de la cuadrícula.',
        noVaAqui: 'Este bloque no puede ir aquí.',
        enUso: 'Ya está colocado en esta página.',
        noVigente: 'Fuera de vigencia: no se podrá publicar.',
        recorrido: 'El lugar estaba ocupado; el bloque se movió a la fila {0}.',
        quitarTitulo: 'Quitar bloque',
        quitarConHijos: 'Se quitarán {0} bloques internos. ¿Continuar?',
        quitarSimple: '¿Quitar "{0}" del lienzo?',
        quitar: 'Quitar',
        cancelar: 'Cancelar',
        restaurarTitulo: 'Restaurar versión',
        restaurarPregunta: 'La versión {0} reemplazará el borrador actual. No se publica sola. ¿Continuar?',
        restaurarConCambios: 'Tienes cambios sin guardar que se perderán. La versión {0} reemplazará el borrador actual. ¿Continuar?',
        restaurar: 'Restaurar',
        comentarioObligatorio: 'Escribe un comentario para la publicación.',
        noPublicable: 'No se puede publicar: corrige estos bloques.',
        salirSinGuardar: 'Hay cambios sin guardar.',
        errorInesperado: 'Ocurrió un error inesperado. Intenta de nuevo.',
        sinPermiso: 'No tienes permiso para esta acción.',
        soloLectura: 'Solo lectura',
        abrirLienzo: 'Abrir como lienzo',
        duplicar: 'Duplicar',
        lienzoPropio: 'Lienzo propio · doble clic',
        internos: '{0} internos',
        apuntaA: 'Apunta a',
        seleccionaAlgo: 'Selecciona un bloque o una conexión para ver sus propiedades. También puedes hacer clic en un elemento de la paleta para agregarlo.',
        conexion: 'Conexión',
        quitarConexion: 'Quitar conexión',
        sinVersiones: 'Aún no hay versiones publicadas.',
        publicada: 'Publicada',
        borrador: 'Borrador',
        sinResultados: 'Sin resultados',
        colorInvalido: 'Usa un color como #c6c6c6 o déjalo vacío.'
    };

    // ----------------------------------------------------------------------
    // Utilidades
    // ----------------------------------------------------------------------
    RE.util = {

        /** "Hola {0}" + ["mundo"] -> "Hola mundo" */
        formato: function (plantilla) {
            var args = arguments;
            return String(plantilla).replace(/\{(\d+)\}/g, function (m, i) {
                var v = args[parseInt(i, 10) + 1];
                return v === undefined || v === null ? '' : String(v);
            });
        },

        escapar: function (s) {
            if (s === null || s === undefined) { return ''; }
            return String(s)
                .replace(/&/g, '&amp;')
                .replace(/</g, '&lt;')
                .replace(/>/g, '&gt;')
                .replace(/"/g, '&quot;')
                .replace(/'/g, '&#39;');
        },

        /** Convierte "\/Date(1795631753593)\/" (MVC 5) o una cadena ISO en Date. */
        fecha: function (v) {
            if (!v) { return null; }
            if (v instanceof Date) { return v; }
            var m = /\/Date\((-?\d+)\)\//.exec(v);
            if (m) { return new Date(parseInt(m[1], 10)); }
            var d = new Date(v);
            return isNaN(d.getTime()) ? null : d;
        },

        dosDigitos: function (n) { return n < 10 ? '0' + n : String(n); },

        /** dd/mm/aaaa hh:mm */
        formatoFecha: function (v) {
            var d = RE.util.fecha(v), u = RE.util;
            if (!d) { return ''; }
            return u.dosDigitos(d.getDate()) + '/' + u.dosDigitos(d.getMonth() + 1) + '/' + d.getFullYear() +
                ' ' + u.dosDigitos(d.getHours()) + ':' + u.dosDigitos(d.getMinutes());
        },

        hora: function (v) {
            var d = RE.util.fecha(v), u = RE.util;
            if (!d) { return ''; }
            return u.dosDigitos(d.getHours()) + ':' + u.dosDigitos(d.getMinutes());
        },

        entero: function (v, porDefecto) {
            var n = parseInt(v, 10);
            return isNaN(n) ? porDefecto : n;
        },

        limitar: function (n, min, max) {
            if (n < min) { return min; }
            if (n > max) { return max; }
            return n;
        },

        clonar: function (o) { return $.extend(true, {}, o); },

        indiceDe: function (lista, prueba) {
            for (var i = 0; i < lista.length; i++) {
                if (prueba(lista[i])) { return i; }
            }
            return -1;
        },

        buscar: function (lista, prueba) {
            var i = RE.util.indiceDe(lista, prueba);
            return i >= 0 ? lista[i] : null;
        },

        /** Color válido para color_border / color_background (o vacío). */
        colorValido: function (c) {
            return !c || /^#([0-9a-fA-F]{3}|[0-9a-fA-F]{6})$/.test(c);
        },

        /** true si el color (#rgb o #rrggbb) es oscuro: el texto encima debe ir en blanco. */
        esOscuro: function (c) {
            if (!c || !RE.util.colorValido(c)) { return false; }
            var h = c.substring(1);
            if (h.length === 3) { h = h.charAt(0) + h.charAt(0) + h.charAt(1) + h.charAt(1) + h.charAt(2) + h.charAt(2); }
            var r = parseInt(h.substring(0, 2), 16), g = parseInt(h.substring(2, 4), 16), b = parseInt(h.substring(4, 6), 16);
            return (0.299 * r + 0.587 * g + 0.114 * b) < 140;
        },

        /** Toast de Bootstrap. tipo: 'ok' | 'error' | 'aviso' */
        toast: function (mensaje, tipo) {
            var $cont = $('#reToasts');
            if (!$cont.length) { return; }
            var icono = tipo === 'error' ? 'bi-x-circle-fill text-radar'
                : (tipo === 'aviso' ? 'bi-exclamation-triangle-fill text-warning' : 'bi-check-circle-fill text-success');
            var $t = $(
                '<div class="toast align-items-center border-0 shadow-sm" role="status" aria-live="polite" aria-atomic="true">' +
                '  <div class="d-flex">' +
                '    <div class="toast-body"><i class="bi ' + icono + ' me-2"></i>' + RE.util.escapar(mensaje) + '</div>' +
                '    <button type="button" class="btn-close me-2 m-auto" data-bs-dismiss="toast" aria-label="Cerrar"></button>' +
                '  </div>' +
                '</div>');
            $cont.append($t);
            var t = new bootstrap.Toast($t[0], { delay: tipo === 'error' ? 7000 : 3500 });
            $t.on('hidden.bs.toast', function () { $t.remove(); });
            t.show();
        },

        /** Modal de confirmación (#reModalConfirmar). */
        confirmar: function (titulo, mensaje, textoBoton, alAceptar) {
            var $m = $('#reModalConfirmar');
            $m.find('.modal-title').text(titulo);
            $m.find('.modal-body p').text(mensaje);
            var $btn = $m.find('.re-confirmar-ok');
            $btn.text(textoBoton || RE.textos.quitar);
            $btn.off('click').on('click', function () {
                $btn.off('click');
                bootstrap.Modal.getOrCreateInstance($m[0]).hide();
                if (alAceptar) { alAceptar(); }
            });
            bootstrap.Modal.getOrCreateInstance($m[0]).show();
        },

        hayModalAbierto: function () {
            return $('.modal.show').length > 0;
        }
    };

    window.RadarEditor = RE;
})(RadarEditor, jQuery);
