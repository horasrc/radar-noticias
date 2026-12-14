/* ==========================================================================
   RADAR · Encuestas en la página final (módulo Captura Dinámica)
   Una noticia cuya acción es de tipo ENCUESTA DINAMICA trae en {onClic}:
       onclick="return window.RadarEncuesta ? RadarEncuesta.abrir(this, 5, event) : false;"
   (lo arma RADAR_SP_GET_NOTICIAS_SECCION, script 06). Aquí se abre un modal y se
   carga la captura del módulo: /CapturasDinamicas/CapturaParcial/{id}.
   La parcial trae su CSS y sus scripts (cd.*.js) y toma al usuario del Token del portal.

   La URL sale del encabezado (data-radar-encuesta-url en .radar-usuario); si la
   página no tiene encabezado se usa window.RadarEncuestaUrl o la ruta por defecto.
   Requiere jQuery 3.7.1 y Bootstrap 5.2.3. JavaScript ES5.
   ========================================================================== */

(function ($) {
    'use strict';

    var ID_MODAL = 'radarEncuestaModal';
    var MENSAJE_EMULANDO = 'Estás viendo como otra persona: no se pueden contestar encuestas.';

    var RadarEncuesta = {
        url: function () {
            var u = $('[data-radar-encuesta-url]').first().attr('data-radar-encuesta-url') ||
                    window.RadarEncuestaUrl || '/CapturasDinamicas/CapturaParcial';
            return u.replace(/\/+$/, '');
        },

        emulando: function () {
            return $('.radar-usuario').first().attr('data-radar-emulando') === 'true';
        },

        modal: function () {
            var $m = $('#' + ID_MODAL);
            if ($m.length) { return $m; }
            $m = $(
                '<div class="modal fade" id="' + ID_MODAL + '" tabindex="-1" aria-labelledby="' + ID_MODAL + 'Titulo" aria-hidden="true">' +
                '  <div class="modal-dialog modal-lg modal-dialog-scrollable">' +
                '    <div class="modal-content">' +
                '      <div class="modal-header">' +
                '        <h5 class="modal-title" id="' + ID_MODAL + 'Titulo"><i class="bi bi-ui-checks me-2"></i>Encuesta</h5>' +
                '        <button type="button" class="btn-close" data-bs-dismiss="modal" aria-label="Cerrar"></button>' +
                '      </div>' +
                '      <div class="modal-body"></div>' +
                '    </div>' +
                '  </div>' +
                '</div>');
            // Al cerrar se vacía: la captura usa ids fijos (#cdCapturaContenido) y se vuelve a cargar al abrir
            $m.on('hidden.bs.modal', function () { $m.find('.modal-body').empty(); });
            $('body').append($m);
            return $m;
        },

        /** Abre la encuesta idEncuesta en el modal (llave opcional: valor del campo llave). Regresa false para que el enlace no navegue. */
        abrir: function (elemento, idEncuesta, evento, llave) {
            if (evento) {
                if (evento.preventDefault) { evento.preventDefault(); }
                // que no se abra además el modal del portal (data-bs-toggle en {elementoModal})
                if (evento.stopPropagation) { evento.stopPropagation(); }
            }
            var id = parseInt(idEncuesta, 10);
            if (!id) { return false; }

            if (this.emulando()) {
                if (window.RadarPortal && window.RadarPortal.avisar) { window.RadarPortal.avisar(MENSAJE_EMULANDO); }
                else { window.alert(MENSAJE_EMULANDO); }
                return false;
            }

            // El nombre y la descripción de la encuesta los pinta la propia captura dentro del modal
            var $m = this.modal(), $cuerpo = $m.find('.modal-body');
            $cuerpo.html('<div class="text-center text-muted py-5"><div class="spinner-border spinner-border-sm me-2" role="status"></div>Cargando encuesta…</div>');

            var tituloPagina = document.title;
            if (window.bootstrap) { bootstrap.Modal.getOrCreateInstance($m[0]).show(); }
            $m.one('hidden.bs.modal', function () { document.title = tituloPagina; });   // la captura cambia el título

            // Sin selector, jQuery ejecuta los <script> de la parcial (cd.core.js, cd.captura.js…)
            $cuerpo.load(this.url() + '/' + id + (llave ? '?llave=' + encodeURIComponent(llave) : ''), function (respuesta, estado, xhr) {
                if (estado === 'error') {
                    $cuerpo.html('<div class="alert alert-warning mb-0"><i class="bi bi-exclamation-triangle me-2"></i>' +
                        'No se pudo abrir la encuesta (' + (xhr && xhr.status ? xhr.status : 'sin respuesta') + '). Intenta de nuevo.</div>');
                }
            });
            return false;
        }
    };

    window.RadarEncuesta = RadarEncuesta;
})(jQuery);
