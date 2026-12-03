/* ==========================================================================
   RADAR · P8 · Pantalla Publicación de contenido
   Pendientes con impacto (páginas y personas), conflictos, publicar todo o nada,
   descartar e historial. ES5 + jQuery.
   ========================================================================== */
(function (RE, $) {
    'use strict';

    var U = RE.util, P = RE.pub;

    RE.publicacion = {
        cambios: [],
        resumen: null,

        iniciar: function () {
            var $r = $('#raPublicacion');
            if (!$r.length) { return; }
            RE.api.iniciar($r.attr('data-url-base'));
            this.puedePublicar = $r.attr('data-puede-publicar') === 'true';
            this.usuario = $r.attr('data-usuario');
            var self = this;

            $('#raRecargar').on('click', function () { self.cargar(); self.historial(); });
            $('#raTodos').on('change', function () {
                $('#raLista .ra-sel-cambio').prop('checked', $(this).is(':checked'));
                self.seleccion();
            });
            $('#raLista').on('change', '.ra-sel-cambio', function () { self.seleccion(); });
            $('#raConfirmo').on('change', function () { self.habilitar(); });
            $('#raPublicar').on('click', function () { self.publicar(); });
            $('#raDescartar').on('click', function () { self.descartar(); });
            $('#raHistorial').on('click', '.ra-ver-pub', function () { self.detalle($(this).attr('data-id'), $(this).attr('data-texto')); });

            this.cargar();
            this.historial();
        },

        cargar: function () {
            var self = this;
            $('#raLista').html('<li class="ra-vacio"><span class="spinner-border spinner-border-sm me-2"></span>Cargando…</li>');
            RE.api.llamar('Resumen', 'GET', null, function (r) {
                self.resumen = r;
                self.cambios = r.Cambios;
                P.cambiosContenido($('#raLista'), r.Cambios, { seleccion: true, vacio: 'No hay cambios pendientes: lo que ves en Noticias es lo que está publicado.' });
                // El gestor y el staff solo descartan lo suyo
                if (!self.puedePublicar) {
                    $('#raLista li[data-id]').each(function () {
                        var c = self.buscar(parseInt($(this).attr('data-id'), 10));
                        if (c && (c.UsrCrea || '').toLowerCase() !== (self.usuario || '').toLowerCase()) {
                            $(this).find('.ra-sel-cambio').prop('checked', false).prop('disabled', true).attr('title', 'Cambio de otra persona');
                        }
                    });
                }
                P.conflictos($('#raConflictos'), r.Conflictos, { soloNuevos: true });
                $('#raTodos').prop('checked', true);
                self.seleccion();
            });
        },

        buscar: function (id) {
            for (var i = 0; i < this.cambios.length; i++) { if (this.cambios[i].IdCambio === id) { return this.cambios[i]; } }
            return null;
        },

        elegidos: function () {
            var ids = [];
            $('#raLista .ra-sel-cambio:checked:not(:disabled)').each(function () { ids.push(parseInt($(this).val(), 10)); });
            return ids;
        },

        seleccion: function () {
            var ids = this.elegidos(), personas = 0, paginas = {}, nPaginas = 0, i, j;
            for (i = 0; i < ids.length; i++) {
                var c = this.buscar(ids[i]);
                if (!c) { continue; }
                personas += c.Personas;
                var ps = (c.Paginas || '').split(' · ');
                for (j = 0; j < ps.length; j++) { if (ps[j] && !paginas[ps[j]]) { paginas[ps[j]] = true; nPaginas++; } }
            }
            var r = this.resumen || { Conflictos: [] };
            var errores = 0, avisos = 0;
            for (i = 0; i < r.Conflictos.length; i++) {
                if (!r.Conflictos[i].Nuevo) { continue; }
                if (r.Conflictos[i].Severidad === 'error') { errores++; } else { avisos++; }
            }
            P.kpis($('#raKpis'), [
                { valor: this.cambios.length, texto: 'Cambios pendientes', alerta: this.cambios.length > 0 },
                { valor: ids.length, texto: 'Elegidos' },
                { valor: nPaginas, texto: 'Páginas publicadas afectadas' },
                { valor: personas, texto: 'Personas (aprox.)' },
                { valor: errores, texto: 'Conflictos nuevos', alerta: errores > 0 },
                { valor: avisos, texto: 'Avisos nuevos' }
            ]);
            var nombres = [];
            for (var k in paginas) { if (paginas.hasOwnProperty(k)) { nombres.push('«' + k + '»'); } }
            $('#raPoblacion').html(ids.length
                ? '<div class="ra-poblacion-num"><span>' + personas + '</span>persona(s) verán cambios</div>' +
                  '<div class="ra-detalle">' + (nombres.length ? 'En ' + U.escapar(nombres.join(', ')) : 'Ninguno de los elegidos está en una página publicada todavía.') + '</div>'
                : '<span class="text-secondary">Elige los cambios a publicar.</span>');
            $('#raConfirmoTexto').text('Confirmo la población objetivo: ' + personas + ' persona(s)' + (nombres.length ? ' en ' + nombres.join(', ') : '') + '.');
            $('#raConfirmo').prop('checked', false);
            $('#raDescartar').prop('disabled', !ids.length);
            this.habilitar();
        },

        habilitar: function () {
            var r = this.resumen;
            var bloqueado = r && P.hayErrores(r.Conflictos, true);
            $('#raPublicar').prop('disabled', !this.elegidos().length || bloqueado || !$('#raConfirmo').is(':checked'));
        },

        publicar: function () {
            var self = this, ids = this.elegidos(), $c = $('#raComentario');
            var comentario = $.trim($c.val());
            if (!comentario) { $c.addClass('is-invalid').trigger('focus'); return; }
            $c.removeClass('is-invalid');
            var $btn = $('#raPublicar').prop('disabled', true);
            $('#raErrores').addClass('d-none').empty();
            RE.api.llamar('Publicar', 'POST', { ids: ids, comentario: comentario, confirmaPoblacion: true }, function (d, resp) {
                U.toast(resp.Mensaje, 'ok');
                $c.val('');
                self.cargar();
                self.historial();
                if (RE.shell) { RE.shell.refrescar(); }
            }, function (resp) {
                $btn.prop('disabled', false);
                var d = resp.Datos || {}, $e = $('#raErrores').removeClass('d-none').text(resp.Mensaje || '');
                var lista = d.Conflictos || [];
                if (lista.length || d.CambioFallido) {
                    var $ul = $('<ul class="mb-0 mt-1"></ul>').appendTo($e);
                    for (var i = 0; i < lista.length; i++) { $ul.append($('<li></li>').text(lista[i].Elemento + ' (' + lista[i].NombrePagina + '): ' + lista[i].Motivo)); }
                    if (d.CambioFallido) {
                        $('#raLista li[data-id="' + d.CambioFallido.IdCambio + '"]').addClass('ra-error-fila');
                    }
                }
            });
        },

        descartar: function () {
            var self = this, ids = this.elegidos();
            U.confirmar('Descartar cambios', 'Se descartarán ' + ids.length + ' cambio(s): no se publicarán y en Noticias se verá otra vez lo publicado. ' +
                'Las noticias nuevas descartadas se quedan inactivas.', 'Descartar', function () {
                RE.api.llamar('Descartar', 'POST', { ids: ids }, function (d, resp) {
                    U.toast(resp.Mensaje, 'ok');
                    self.cargar();
                    if (RE.shell) { RE.shell.refrescar(); }
                });
            });
        },

        historial: function () {
            var $tb = $('#raHistorial tbody').html('<tr><td colspan="7" class="text-center text-secondary py-3">Cargando…</td></tr>');
            RE.api.llamar('Historial', 'GET', { top: 50 }, function (lista) {
                $tb.empty();
                if (!lista.length) { $tb.append('<tr><td colspan="7" class="text-center text-secondary py-3">Todavía no hay publicaciones.</td></tr>'); return; }
                for (var i = 0; i < lista.length; i++) {
                    var h = lista[i], esPagina = h.Tipo === 'pagina';
                    var que = esPagina
                        ? '<span class="ra-op ra-op-nuevo"><i class="bi bi-window"></i>Página</span> ' + U.escapar(h.NombrePagina) + ' <strong>v' + h.NumVersion + '</strong>'
                        : '<span class="ra-op ra-op-crear"><i class="bi bi-collection"></i>Contenido</span>' + (h.NombrePagina ? ' con «' + U.escapar(h.NombrePagina) + '»' : '');
                    var $tr = $('<tr></tr>');
                    $tr.append($('<td class="text-nowrap"></td>').text(U.formatoFecha(h.FecCrea)));
                    $tr.append('<td>' + que + '</td>');
                    $tr.append($('<td></td>').text(h.Comentario));
                    $tr.append($('<td></td>').text(h.UsrCrea));
                    $tr.append($('<td class="text-end"></td>').text(h.Total + (esPagina ? ' bloques' : '')));
                    $tr.append($('<td class="text-end"></td>').text(h.Personas == null ? '–' : h.Personas));
                    $tr.append($('<td class="text-end"></td>').append(esPagina ? '' :
                        $('<button type="button" class="ra-ico ra-ico-azul ra-ver-pub" title="Ver los cambios de esta publicación" aria-label="Ver los cambios de esta publicación"><i class="bi bi-list-ul"></i></button>')
                            .attr('data-id', h.Id).attr('data-texto', U.formatoFecha(h.FecCrea) + ' · ' + h.Comentario)));
                    $tb.append($tr);
                }
            });
        },

        detalle: function (id, texto) {
            $('#raDetalle').removeClass('d-none');
            $('#raDetalleTitulo').text(texto);
            RE.api.llamar('Cambios', 'GET', { idPublicacion: id }, function (r) {
                P.cambiosContenido($('#raDetalleLista'), r.Cambios, { vacio: 'Sin cambios.' });
                $('#raDetalle')[0].scrollIntoView({ behavior: 'smooth', block: 'start' });
            });
        }
    };

    $(function () { RE.publicacion.iniciar(); });
})(RadarEditor, jQuery);
