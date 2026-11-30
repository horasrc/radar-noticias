/* ==========================================================================
   RADAR · Editor visual de secciones (P2) + Administrador de noticias (P7)
   13-noticias-editor: integra el administrador de noticias con el editor.

   - Paleta: liga al administrador y botón para recargarla sin salir del editor
     (lo que se da de alta en P7 aparece aquí).
   - Propiedades de un bloque de Grupo o Sección: sus noticias, con su acción,
     y "Asignar acción" a una o a todas (las acciones no se arrastran al lienzo).
   ========================================================================== */

(function (RN, RE, $) {
    'use strict';

    var U = RE.util;

    var NE = RN.enEditor = {
        url: '',
        cat: null,

        iniciar: function () {
            var $e = $('#reEditor');
            NE.url = $e.attr('data-url-noticias') || '';
            if (!$e.length || !NE.url || !RE.propiedades) { return; }
            RN.ui.iniciar();

            // Paleta
            $('#rePaleta').closest('.re-paleta').append(
                '<div class="px-3 pb-2 small d-flex flex-wrap gap-2 justify-content-between">' +
                '<a href="' + U.escapar(NE.url) + '" target="_blank" rel="noopener"><i class="bi bi-box-arrow-up-right me-1"></i>Administrar contenido</a>' +
                '<button type="button" class="btn btn-link btn-sm p-0 re-recargar-paleta" title="Trae las vistas, secciones y grupos nuevos"><i class="bi bi-arrow-clockwise me-1"></i>Recargar</button>' +
                '</div>');
            $(document).on('click', '.re-recargar-paleta', function () {
                RE.editor.cargarPaleta(function () { U.toast('Paleta actualizada.', 'ok'); });
            });

            // Propiedades
            var original = RE.propiedades.renderBloque;
            RE.propiedades.renderBloque = function (b) {
                original.call(this, b);
                NE.panel(this.$raiz, b);
            };

            $(document).on('click', '.re-prop-asignar', function () {
                var idGrupo = U.entero($(this).attr('data-grupo'), 0), ids = [];
                var una = U.entero($(this).attr('data-noticia'), 0);
                if (una) { ids.push(una); }
                NE.catalogos(function (cat) {
                    RN.asignarAccion.abrir({
                        urlBase: NE.url, cat: cat, ids: ids, idGrupo: idGrupo || null,
                        titulo: una ? 'Se asignará la acción a la noticia #' + una + '.'
                            : 'Se asignará la acción a TODAS las noticias activas de este grupo (de todas las personas).',
                        alTerminar: function () { RE.propiedades.render(); }
                    });
                });
            });
        },

        /** Catálogos de acciones (una vez por página; se recargan al asignar). */
        catalogos: function (listo) {
            RE.api.llamarUrl(NE.url + 'Catalogos', 'GET', null, function (cat) {
                NE.cat = cat;
                RN.ui.catalogos(cat.Iconos, cat.Colores);
                listo(cat);
            });
        },

        panel: function ($raiz, b) {
            var tipo = RE.estado.tipo(b.IdTipoBloque) || {};
            if (tipo.Nivel !== 'grupo' && tipo.Nivel !== 'seccion') { return; }
            var esGrupo = tipo.Nivel === 'grupo', id = esGrupo ? b.IdGpoNoticia : b.IdSeccion;
            if (!id) { return; }

            var $p = $(
                '<div class="re-prop-noticias">' +
                '  <div class="d-flex align-items-center mb-1"><strong class="small me-auto"><i class="bi bi-card-text me-1"></i>Noticias</strong>' +
                '  <span class="badge rounded-pill text-bg-light border re-prop-not-total">…</span></div>' +
                '  <ul class="list-unstyled small mb-2"><li class="text-secondary">Cargando…</li></ul>' +
                '  <div class="d-grid gap-1">' +
                (esGrupo ? '<button type="button" class="btn btn-sm btn-outline-secondary re-prop-asignar" data-grupo="' + id + '"><i class="bi bi-lightning-charge me-1"></i>Asignar acción a todas</button>' : '') +
                '    <a class="btn btn-sm btn-outline-secondary" target="_blank" rel="noopener" href="' + U.escapar(NE.url + '#' + (esGrupo ? 'grupo' : 'seccion') + '=' + id) + '">' +
                '      <i class="bi bi-box-arrow-up-right me-1"></i>' + (esGrupo ? 'Ver y crear noticias del grupo' : 'Ver la sección en el administrador') + '</a>' +
                '  </div>' +
                '</div>');
            $raiz.append($p);

            var datos = { soloActivas: true, top: 20 };
            if (esGrupo) { datos.idGrupo = id; } else { datos.idSeccion = id; }
            RE.api.llamarUrl(NE.url + 'Lista', 'GET', datos, function (d) {
                if (!$.contains(document, $p[0])) { return; }   // el usuario ya eligió otro bloque
                $p.find('.re-prop-not-total').text(d.Total);
                var html = '';
                for (var i = 0; i < d.Filas.length; i++) {
                    var n = d.Filas[i];
                    html += '<li class="d-flex align-items-start gap-1 py-1 border-bottom">' +
                        '<i class="' + U.escapar(n.Icono || 'bi bi-card-text') + ' mt-1"></i>' +
                        '<span class="flex-grow-1" style="min-width:0">' + (n.IdNoticiaPadre ? '<i class="bi bi-arrow-return-right text-secondary"></i> ' : '') +
                        U.escapar(n.Val1 || n.Val2 || '(sin texto)') + ' <span class="text-secondary">#' + n.IdNoticia + '</span>' +
                        '<span class="d-block text-secondary text-truncate" title="Acción">' +
                        '<i class="bi bi-lightning-charge"></i> ' + U.escapar(n.NombreObjeto + ' · ' + (n.TipoObjeto || '')) +
                        (esGrupo ? '' : ' · ' + U.escapar(n.NombreGrupo)) + '</span></span>' +
                        '<button type="button" class="btn btn-sm btn-link p-0 re-prop-asignar" data-noticia="' + n.IdNoticia + '" title="Cambiar la acción de esta noticia" aria-label="Cambiar la acción de la noticia ' + n.IdNoticia + '">' +
                        '<i class="bi bi-pencil-square"></i></button></li>';
                }
                if (!html) { html = '<li class="text-secondary">Sin noticias activas. Créalas en el administrador.</li>'; }
                else if (d.Total > d.Filas.length) { html += '<li class="text-secondary pt-1">… y ' + (d.Total - d.Filas.length) + ' más (de todas las personas).</li>'; }
                $p.find('ul').html(html);
            }, function () {
                if ($.contains(document, $p[0])) { $p.find('ul').html('<li class="text-secondary">No se pudieron leer las noticias.</li>'); }
            });
        }
    };

    $(function () { NE.iniciar(); });
})(RadarNoticias, RadarEditor, jQuery);
