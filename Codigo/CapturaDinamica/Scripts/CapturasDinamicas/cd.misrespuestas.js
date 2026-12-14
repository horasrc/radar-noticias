/* =====================================================================
   MÓDULO CAPTURA DINÁMICA - Mis respuestas (cd.misrespuestas.js)

   Controla la vista parcial _MisRespuestas (página MisRespuestas o
   MisRespuestasParcial por AJAX). El usuario ve las encuestas que
   contestó (según su NumEmpleado del objeto Token) y puede abrir cada
   respuesta en modo solo lectura.

   Modo "Última respuesta" (parcial _UltimaRespuesta):
     CD.MisRespuestas.ultima({ idEncuesta: 4 }) abre directo la última
     respuesta del usuario a la encuesta 4 (idEncuesta 0 = la última de
     cualquier encuesta). "< Mis respuestas" muestra la lista completa.

   Navegación opcional (portal que carga todo por AJAX):
     CD.config.abrirCaptura(idEncuesta)  -> "Responder de nuevo" / "Responder"
   Si no está definida, se navega a /CapturasDinamicas/Captura/{id}.
   ===================================================================== */

(function (CD) {
    'use strict';

    var util = CD.util;
    var ui = CD.ui;
    var $ = jQuery;
    var lista = [];
    var filtro = '';

    function init() {
        enlazarEventos();
        cargar();
    }

    // Abre directo la última respuesta del usuario (la lista llega de la más reciente a la más antigua)
    function ultima(cfg) {
        var idEncuesta = (cfg && cfg.idEncuesta) || 0;
        enlazarEventos();
        ui.cargando(contenedor(), 'Cargando tu última respuesta...');
        CD.api.listarMisRespuestas()
            .done(function (datos) {
                lista = datos || [];
                for (var i = 0; i < lista.length; i++) {
                    if (!idEncuesta || lista[i].IdEncuesta === idEncuesta) {
                        verDetalle(lista[i].IdRespuesta);
                        return;
                    }
                }
                sinRespuesta(idEncuesta);
            })
            .fail(function (msg) {
                contenedor().html('<div class="cd-card"><div class="cd-card-body text-cd-red">' + util.esc(msg) + '</div></div>');
            });
    }

    function sinRespuesta(idEncuesta) {
        contenedor().html('<div class="cd-card"><div class="cd-vacio"><i class="bi bi-journal-x"></i>' +
            (idEncuesta ? 'Aún no has contestado esta encuesta.' : 'Aún no has contestado ninguna encuesta.') +
            (idEncuesta
                ? '<div class="mt-3"><button type="button" class="btn btn-sm btn-cd-rojo" data-cd-responder="' + idEncuesta + '">' +
                  '<i class="bi bi-pencil-square me-1"></i>Responder</button></div>'
                : '') +
            '</div></div>');
    }

    function contenedor() { return $('#cdMisContenido'); }

    function cargar() {
        ui.cargando(contenedor(), 'Cargando tus respuestas...');
        CD.api.listarMisRespuestas()
            .done(function (datos) {
                lista = datos || [];
                renderLista();
            })
            .fail(function (msg) {
                contenedor().html('<div class="cd-card"><div class="cd-card-body text-cd-red">' + util.esc(msg) + '</div></div>');
            });
    }

    // ==================================================================
    //  LISTA
    // ==================================================================
    function renderLista() {
        var $c = contenedor();
        var usuario = CD.usuario();

        var html = '<div class="cd-encabezado pb-3"><div class="d-flex flex-wrap justify-content-between align-items-center gap-2">' +
            '<div><h1 class="cd-titulo">Mis respuestas</h1>' +
            '<div class="small text-cd-muted">Encuestas que has contestado' + (usuario.NombreEmpleado ? ' · ' + util.esc(usuario.NombreEmpleado) : '') + '</div></div>' +
            '<div class="input-group input-group-sm" style="max-width:300px">' +
            '<span class="input-group-text bg-white"><i class="bi bi-search"></i></span>' +
            '<input type="text" class="form-control" id="cdMisBuscar" placeholder="Buscar por encuesta o registro" value="' + util.esc(filtro) + '"></div>' +
            '</div></div>';

        if (lista.length === 0) {
            html += '<div class="cd-card"><div class="cd-vacio"><i class="bi bi-journal-x"></i>Aún no has contestado ninguna encuesta.</div></div>';
            $c.html(html);
            return;
        }

        html += '<div class="cd-card"><div id="cdMisTabla">' + htmlTabla() + '</div></div>';
        $c.html(html);
    }

    function htmlTabla() {
        var texto = filtro.toLowerCase();
        var filas = '';
        var visibles = 0;
        for (var i = 0; i < lista.length; i++) {
            var m = lista[i];
            var busqueda = (m.NombreEncuesta + ' ' + (m.ValorLlave || '')).toLowerCase();
            if (texto && busqueda.indexOf(texto) < 0) { continue; }
            visibles++;
            filas += '<tr>' +
                '<td><a href="#" class="cd-nombre" data-cd-ver-respuesta="' + m.IdRespuesta + '">' + util.esc(m.NombreEncuesta) + '</a>' +
                '<div class="small text-cd-muted">Versión ' + m.NumeroVersion + '</div></td>' +
                '<td class="small">' + (m.ValorLlave
                    ? '<span class="text-cd-muted">' + util.esc(m.TextoLlave) + ':</span> <strong>' + util.esc(m.ValorLlave) + '</strong>'
                    : '<span class="text-cd-muted">—</span>') + '</td>' +
                '<td class="small text-nowrap">' + util.fecha(m.FechaRespuesta) + '</td>' +
                '<td class="text-center">' + m.PreguntasRespondidas + '</td>' +
                '<td class="text-end text-nowrap">' +
                '<button type="button" class="btn btn-sm btn-cd-borde me-1" data-cd-ver-respuesta="' + m.IdRespuesta + '" title="Ver mis respuestas"><i class="bi bi-eye me-1"></i>Ver</button>' +
                (m.PuedeResponderDeNuevo
                    ? '<button type="button" class="btn btn-sm btn-cd-borde" data-cd-responder="' + m.IdEncuesta + '" title="Responder de nuevo"><i class="bi bi-arrow-repeat"></i></button>'
                    : '') +
                '</td></tr>';
        }
        if (!visibles) {
            return '<div class="cd-vacio"><i class="bi bi-search"></i>No hay respuestas que coincidan con la búsqueda.</div>';
        }
        return '<div class="table-responsive"><table class="table cd-tabla-encuestas align-middle mb-0">' +
            '<thead><tr><th>Encuesta</th><th>Registro</th><th>Fecha de respuesta</th><th class="text-center">Preguntas respondidas</th><th></th></tr></thead>' +
            '<tbody>' + filas + '</tbody></table></div>';
    }

    // ==================================================================
    //  DETALLE (solo lectura)
    // ==================================================================
    function verDetalle(idRespuesta) {
        var $c = contenedor();
        ui.cargando($c, 'Cargando respuesta...');
        CD.api.obtenerMiRespuesta(idRespuesta)
            .done(function (det) {
                var m = det.Resumen;
                var pub = det.Encuesta.Publicacion || {};
                var html = '<div class="mb-2"><a href="#" class="cd-volver" data-cd-mis-volver="1"><i class="bi bi-chevron-left"></i> Mis respuestas</a></div>' +
                    '<div class="cd-mis-encabezado">' +
                    '<div class="small text-cd-muted"><i class="bi bi-journal-check me-1"></i>Tu respuesta</div>' +
                    '<h2>' + util.esc(m.NombreEncuesta) + '</h2>' +
                    '<div>' +
                    '<span class="cd-mis-dato">Contestada: <strong>' + util.fecha(m.FechaRespuesta) + '</strong></span>' +
                    '<span class="cd-mis-dato">Versión: <strong>' + m.NumeroVersion + '</strong></span>' +
                    (m.ValorLlave ? '<span class="cd-mis-dato">' + util.esc(m.TextoLlave) + ': <strong>' + util.esc(m.ValorLlave) + '</strong></span>' : '') +
                    (pub.Anonima ? '<span class="cd-mis-dato"><i class="bi bi-incognito me-1"></i>Encuesta anónima: solo tú ves esta respuesta</span>' : '') +
                    '</div>' +
                    (m.PuedeResponderDeNuevo
                        ? '<div class="mt-3"><button type="button" class="btn btn-sm btn-cd-rojo" data-cd-responder="' + m.IdEncuesta + '">' +
                          '<i class="bi bi-arrow-repeat me-1"></i>Responder de nuevo</button></div>'
                        : '') +
                    '</div>' +
                    '<div id="cdMisFormulario"></div>';
                $c.html(html);

                var r = new CD.Renderer($('#cdMisFormulario'), det.Encuesta, {
                    soloLectura: true,
                    prefijo: 'mis',
                    dispositivo: $(window).width() < 576 ? 'movil' : 'desktop'
                });
                r.cargarRespuestas(det.Respuestas);
                r.render();
                $('html, body').animate({ scrollTop: Math.max(0, $c.offset().top - 90) }, 150);
            })
            .fail(function (msg) {
                ui.toast(msg, 'error');
                renderLista();
            });
    }

    function responderDeNuevo(idEncuesta) {
        if (typeof CD.config.abrirCaptura === 'function') {
            CD.config.abrirCaptura(idEncuesta);
        } else {
            window.location.href = CD.config.urls.captura + '/' + idEncuesta;
        }
    }

    // ==================================================================
    //  EVENTOS (namespace .cdMis: no se duplican si la parcial se recarga)
    // ==================================================================
    function enlazarEventos() {
        var $d = $(document);
        $d.off('.cdMis');
        $d.on('input.cdMis', '#cdMisBuscar', function () {
            filtro = this.value;
            $('#cdMisTabla').html(htmlTabla());
        });
        $d.on('click.cdMis', '[data-cd-ver-respuesta]', function (e) {
            e.preventDefault();
            verDetalle(parseInt($(this).attr('data-cd-ver-respuesta'), 10));
        });
        $d.on('click.cdMis', '[data-cd-mis-volver]', function (e) {
            e.preventDefault();
            renderLista();
        });
        $d.on('click.cdMis', '[data-cd-responder]', function (e) {
            e.preventDefault();
            responderDeNuevo(parseInt($(this).attr('data-cd-responder'), 10));
        });
    }

    CD.MisRespuestas = { init: init, ultima: ultima, recargar: cargar };

})(window.CD);
