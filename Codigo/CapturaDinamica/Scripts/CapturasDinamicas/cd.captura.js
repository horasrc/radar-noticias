/* =====================================================================
   MÓDULO CAPTURA DINÁMICA - Pantalla de captura (cd.captura.js)
   Controla Captura.cshtml (parcial _CapturaFormulario): el usuario
   final responde la versión PUBLICADA de la encuesta.
   ===================================================================== */

(function (CD) {
    'use strict';

    var util = CD.util;
    var $ = jQuery;

    function init(cfg) {
        var $c = $('#cdCapturaContenido');
        CD.ui.cargando($c, 'Cargando encuesta...');

        CD.api.obtenerCaptura(cfg.idEncuesta)
            .done(function (info) {
                if (!info.PuedeResponder) {
                    mensaje($c, 'bi-info-circle', info.Mensaje);
                    return;
                }
                var encuesta = info.Encuesta;
                document.title = encuesta.Nombre;

                var renderer = new CD.Renderer($c, encuesta, {
                    modo: 'captura',
                    dispositivo: $(window).width() < 576 ? 'movil' : 'desktop',
                    prefijo: 'cap',
                    alEnviar: function (respuestas, r) {
                        r.setEnviando(true);
                        CD.api.guardarRespuesta({
                            IdEncuesta: encuesta.IdEncuesta,
                            IdVersion: encuesta.IdVersion,
                            Respuestas: respuestas
                        }).done(function (idRespuesta, mensajeFinal) {
                            r.mostrarFinal(mensajeFinal || (encuesta.Publicacion || {}).MensajeFinal);
                            // Función configurada en el constructor (Configuración → Función al guardar), si existe
                            ejecutarFuncionAlGuardar((encuesta.Publicacion || {}).FuncionAlGuardar, {
                                IdEncuesta: encuesta.IdEncuesta,
                                IdVersion: encuesta.IdVersion,
                                IdRespuesta: idRespuesta,
                                NombreEncuesta: encuesta.Nombre,
                                Respuestas: respuestas,
                                Usuario: CD.usuario()
                            });
                            // Aviso para la pantalla que contiene la captura (ej. el tablero de RADAR la refresca)
                            $(document).trigger('cd:respuesta-guardada', [{ IdEncuesta: encuesta.IdEncuesta, IdRespuesta: idRespuesta }]);
                        }).fail(function (msg) {
                            r.setEnviando(false);
                            CD.ui.toast(msg, 'error');
                        });
                    }
                });
                renderer.render();

                // Abrir con un valor del campo llave (CapturaParcial?llave=…): carga su última captura para editarla
                if (cfg.llave) {
                    var $llave = $c.find('[data-cd-llave]').first();
                    if ($llave.length) { $llave.val(cfg.llave).trigger('input').trigger('change'); }
                }
            })
            .fail(function (msg) {
                mensaje($c, 'bi-exclamation-triangle', msg);
            });
    }

    /**
     * Busca la función por su nombre (ej. "MiModulo.alGuardar" -> window.MiModulo.alGuardar) y, si existe,
     * la ejecuta con los datos de la respuesta guardada. No usa eval: solo recorre propiedades de window.
     * Si no existe o falla, la respuesta ya quedó guardada: solo se avisa en la consola.
     */
    function ejecutarFuncionAlGuardar(nombre, datos) {
        nombre = $.trim(nombre || '').replace(/^window\./, '');
        if (!nombre) { return; }
        var partes = nombre.split('.');
        var dueno = window;
        var fn = window;
        for (var i = 0; i < partes.length; i++) {
            if (fn === null || fn === undefined) { break; }
            dueno = fn;
            fn = fn[partes[i]];
        }
        if (typeof fn !== 'function') {
            if (window.console) { console.warn('Captura dinámica: la función al guardar "' + nombre + '" no existe en esta página.'); }
            return;
        }
        try {
            fn.call(dueno, datos);
        } catch (err) {
            if (window.console) { console.error('Captura dinámica: error en la función al guardar "' + nombre + '".', err); }
        }
    }

    function mensaje($c, icono, texto) {
        $c.html('<div class="cd-form-final"><i class="bi ' + icono + '" style="color:#6b6f76"></i><h5 class="mt-3">' + util.esc(texto) + '</h5></div>');
    }

    CD.Captura = { init: init };

})(window.CD);
