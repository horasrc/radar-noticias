/* ==========================================================================
   RADAR · Barra lateral de administración: indicadores y cambios pendientes.
   RE.shell.refrescar() se llama después de guardar algo que deja un pendiente.
   ========================================================================== */
(function (RE, $) {
    'use strict';

    RE.shell = {
        refrescar: function () {
            var $l = $('.ra-lateral[data-url-indicadores]');
            if (!$l.length) { return; }
            $.ajax({ url: $l.attr('data-url-indicadores'), type: 'GET', dataType: 'json', cache: false })
                .done(function (resp) {
                    if (!resp || !resp.Ok) { return; }
                    var i = resp.Datos.Indicadores;
                    $l.find('[data-k]').each(function () {
                        var k = $(this).attr('data-k');
                        $(this).text(i[k] == null ? '–' : i[k]);
                        $(this).closest('.ra-mosaico').toggleClass('ra-mosaico-alerta', k === 'CambiosPendientes' && i[k] > 0);
                    });
                    var $b = $('[data-ra-pendientes]');
                    $b.text(i.CambiosPendientes).toggleClass('d-none', !i.CambiosPendientes)
                      .attr('title', i.CambiosPendientes + ' cambio(s) sin publicar');
                    $l.find('[data-ra-ultima]').text(i.UltimaPublicacion
                        ? 'Última publicación de contenido: ' + RE.util.formatoFecha(i.UltimaPublicacion) : '');
                });
        }
    };

    $(function () { RE.shell.refrescar(); });
})(RadarEditor, jQuery);
