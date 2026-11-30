/* ==========================================================================
   RADAR · P6 · Carga de plantilla y cartera (sección 10.9)
   Requiere 01-nucleo.js y 02-api.js. JavaScript ES5 + jQuery 3.7.1.
   ========================================================================== */

(function (RE, $) {
    'use strict';

    var U = RE.util;
    var MAX_BYTES = 10 * 1024 * 1024;
    var LAYOUTS = {
        PLANTILLA: 'registro, nombre, clave_puesto, estructura, clave_divisional, divisional, clave_subdireccion, subdireccion, clave_sucursal, sucursal, cencos, clave_promotor, es_staff',
        CARTERA: 'registro_responsable, estructura, clave_promotor'
    };
    var ESTADOS = { EnProceso: 'text-bg-info', Validada: 'text-bg-warning', Aplicada: 'text-bg-success', Rechazada: 'text-bg-secondary', Cancelada: 'text-bg-light border' };

    RE.cargas = {
        actual: null,

        iniciar: function () {
            var self = this, $c = $('#reCargas');
            if (!$c.length) { return; }
            RE.api.iniciar($c.attr('data-url-base'));

            $('input[name="tipo"]').on('change', function () { self.pintarLayout(); });
            this.pintarLayout();
            $('#reFormCarga').on('submit', function (e) { e.preventDefault(); self.subir(); });
            $('#reBtnAplicar').on('click', function () { self.aplicar(); });
            $('#reBtnDescartar').on('click', function () { self.descartar(); });
            $('#reBloqueDiferencias').on('click', '[data-filtro]', function () {
                $(this).addClass('active').siblings().removeClass('active');
                self.filtrarDiferencias($(this).attr('data-filtro'));
            });
            $('#reTablaHistorial').on('click', 'tr[data-id]', function () {
                self.verDetalle(U.entero($(this).attr('data-id'), 0));
            });
            this.cargarHistorial();
        },

        tipo: function () { return $('input[name="tipo"]:checked').val(); },

        pintarLayout: function () {
            var t = this.tipo();
            $('#reLayoutTexto').text('Columnas: ' + LAYOUTS[t] + '.');
            $('#reLayoutLink').attr('href', RE.api.base + 'Layout?tipo=' + t);
        },

        subir: function () {
            var self = this, input = document.getElementById('reArchivo');
            var archivo = input.files && input.files.length ? input.files[0] : null;
            if (!archivo) { U.toast('Elige un archivo.', 'aviso'); return; }
            if (archivo.size > MAX_BYTES) { U.toast('El archivo pasa de 10 MB.', 'aviso'); return; }
            if (!/\.(csv|txt|xlsx)$/i.test(archivo.name)) { U.toast('Usa un archivo CSV o Excel (.xlsx).', 'aviso'); return; }

            var datos = new FormData();
            datos.append('tipo', this.tipo());
            datos.append('archivo', archivo);

            var $btn = $('#reBtnSubir').prop('disabled', true);
            $btn.find('.spinner-border').removeClass('d-none');
            $.ajax({
                url: RE.api.base + 'Subir',
                type: 'POST',
                data: datos,
                processData: false,
                contentType: false,
                dataType: 'json',
                headers: { 'RequestVerificationToken': RE.api.token },
                success: function (resp) {
                    if (resp && resp.Ok) {
                        self.pintarDetalle(resp.Datos);
                        input.value = '';
                    } else {
                        U.toast(resp && resp.Mensaje ? resp.Mensaje : RE.textos.errorInesperado, 'error');
                    }
                },
                error: function (xhr) {
                    var r = xhr.responseJSON;
                    U.toast(r && r.Mensaje ? r.Mensaje : RE.textos.errorInesperado, 'error');
                },
                complete: function () {
                    $btn.prop('disabled', false).find('.spinner-border').addClass('d-none');
                    self.cargarHistorial();
                }
            });
        },

        verDetalle: function (idCarga) {
            var self = this;
            RE.api.llamar('Detalle', 'GET', { idCarga: idCarga }, function (d) { self.pintarDetalle(d); });
        },

        pintarDetalle: function (d) {
            var r = d.Resumen;
            this.actual = d;
            $('#reSinResultado').addClass('d-none');
            $('#reResultado').removeClass('d-none');
            $('#reResultadoTitulo').text('Carga #' + r.IdCarga + ' · ' + (r.TipoCarga === 'CARTERA' ? 'Cartera' : 'Plantilla') + ' · ' + (r.NombreArchivo || r.Origen));
            $('#reResultadoEstado').attr('class', 'badge ' + (ESTADOS[r.Estado] || 'text-bg-light')).text(r.Estado);

            var $c = $('#reContadores').empty();
            function contador(titulo, valor, clase, extra) {
                $c.append($('<div class="col-6 col-md"></div>').append(
                    $('<div class="card h-100"></div>').append($('<div class="card-body py-2"></div>')
                        .append($('<div class="small text-secondary"></div>').text(titulo))
                        .append($('<div class="fs-4 fw-semibold"></div>').addClass(clase || '').text(valor))
                        .append(extra ? $('<div class="small text-secondary"></div>').text(extra) : ''))));
            }
            contador('Filas', r.TotalFilas);
            contador('Altas', r.Altas, 'text-success');
            contador('Bajas', r.Bajas, r.RequiereConfirmacion ? 'text-radar' : '', r.VigentesAntes ? r.PctBajas + ' % de ' + r.VigentesAntes : '');
            if (r.TipoCarga !== 'CARTERA') { contador('Cambios', r.Cambios); }
            contador('Errores', r.Errores, r.Errores ? 'text-radar' : '');

            // Errores
            var $be = $('#reBloqueErrores').toggleClass('d-none', !d.Errores.length), $te = $('#reTablaErrores tbody').empty(), i;
            $('#reDescargarErrores').attr('href', RE.api.base + 'Errores?idCarga=' + r.IdCarga);
            for (i = 0; i < d.Errores.length; i++) {
                var e = d.Errores[i];
                $te.append($('<tr></tr>')
                    .append($('<td></td>').text(e.NumFila || '—'))
                    .append($('<td><code></code></td>').find('code').text(e.Columna).end())
                    .append($('<td></td>').text(e.Valor || ''))
                    .append($('<td></td>').text(e.Mensaje)));
            }
            if (r.Errores > d.Errores.length) {
                $te.append($('<tr><td colspan="4" class="small text-secondary"></td></tr>').find('td')
                    .text('Se muestran ' + d.Errores.length + ' de ' + r.Errores + '. Descarga el archivo para verlos todos.').end());
            }
            $be.toggleClass('d-none', !d.Errores.length);

            // Diferencias
            var $td = $('#reTablaDiferencias tbody').empty();
            var etiquetas = { alta: ['Alta', 'text-bg-success'], baja: ['Baja', 'text-bg-danger'], cambio: ['Cambio', 'text-bg-warning'] };
            for (i = 0; i < d.Diferencias.length; i++) {
                var f = d.Diferencias[i], et = etiquetas[f.Tipo] || [f.Tipo, 'text-bg-light'];
                $td.append($('<tr></tr>').attr('data-tipo', f.Tipo)
                    .append($('<td></td>').append($('<span class="badge"></span>').addClass(et[1]).text(et[0])))
                    .append($('<td></td>').text(f.Registro))
                    .append($('<td></td>').text(f.Nombre || ''))
                    .append($('<td></td>').text(f.Estructura || ''))
                    .append($('<td class="small"></td>').text(f.Detalle || '')));
            }
            $('#reBloqueDiferencias').toggleClass('d-none', !d.Diferencias.length);
            $('#reBloqueDiferencias [data-filtro]').removeClass('active').first().addClass('active');

            // Aplicar (solo validada y sin errores)
            var puede = r.Estado === 'Validada' && r.Errores === 0;
            $('#reBloqueAplicar').toggleClass('d-none', !puede);
            $('#reAvisoBajas').toggleClass('d-none', !r.RequiereConfirmacion)
                .find('span').first().text('Las bajas (' + r.Bajas + ' de ' + r.VigentesAntes + ', ' + r.PctBajas +
                    ' %) pasan del 10 %. Revisa que el archivo esté completo.');
            $('#reConfirmacion').val('');
            if (r.Estado === 'Validada' && r.Errores > 0) {
                $('#reBloqueAplicar').removeClass('d-none').find('#reBtnAplicar').addClass('d-none');
            } else {
                $('#reBtnAplicar').removeClass('d-none');
            }
        },

        filtrarDiferencias: function (tipo) {
            $('#reTablaDiferencias tbody tr').each(function () {
                $(this).toggleClass('d-none', !!tipo && $(this).attr('data-tipo') !== tipo);
            });
        },

        aplicar: function () {
            var self = this, r = this.actual ? this.actual.Resumen : null;
            if (!r) { return; }
            var conf = $.trim($('#reConfirmacion').val());
            if (r.RequiereConfirmacion && conf.toUpperCase() !== 'CONFIRMAR') {
                $('#reConfirmacion').addClass('is-invalid').trigger('focus');
                return;
            }
            $('#reConfirmacion').removeClass('is-invalid');
            var $btn = $('#reBtnAplicar').prop('disabled', true);
            RE.api.llamar('Aplicar', 'POST', { idCarga: r.IdCarga, confirmacion: conf }, function (a) {
                $btn.prop('disabled', false);
                U.toast(a.Mensaje + (a.EmulacionesCerradas ? ' Se cerraron ' + a.EmulacionesCerradas + ' emulaciones de personas dadas de baja.' : ''), 'ok');
                self.verDetalle(r.IdCarga);
                self.cargarHistorial();
            }, function (resp) {
                $btn.prop('disabled', false);
                U.toast(resp.Mensaje, 'error');
            });
        },

        descartar: function () {
            var self = this, r = this.actual ? this.actual.Resumen : null;
            if (!r) { return; }
            RE.api.llamar('Cancelar', 'POST', { idCarga: r.IdCarga }, function (x, resp) {
                U.toast(resp.Mensaje, 'ok');
                $('#reResultado').addClass('d-none');
                $('#reSinResultado').removeClass('d-none');
                self.actual = null;
                self.cargarHistorial();
            });
        },

        cargarHistorial: function () {
            RE.api.llamar('Historial', 'GET', null, function (lista) {
                var $tb = $('#reTablaHistorial tbody').empty();
                if (!lista.length) {
                    $tb.append('<tr><td colspan="12" class="text-center text-secondary py-3">Aún no hay cargas.</td></tr>');
                    return;
                }
                for (var i = 0; i < lista.length; i++) {
                    var c = lista[i];
                    $tb.append($('<tr role="button"></tr>').attr('data-id', c.IdCarga)
                        .append($('<td></td>').text(c.IdCarga))
                        .append($('<td></td>').text(c.TipoCarga === 'CARTERA' ? 'Cartera' : 'Plantilla'))
                        .append($('<td></td>').text(c.Origen))
                        .append($('<td class="small"></td>').text(c.NombreArchivo || ''))
                        .append($('<td></td>').append($('<span class="badge"></span>').addClass(ESTADOS[c.Estado] || 'text-bg-light').text(c.Estado)))
                        .append($('<td class="text-end"></td>').text(c.TotalFilas))
                        .append($('<td class="text-end"></td>').text(c.Altas))
                        .append($('<td class="text-end"></td>').text(c.Bajas))
                        .append($('<td class="text-end"></td>').text(c.Cambios))
                        .append($('<td class="text-end"></td>').text(c.Errores))
                        .append($('<td class="small"></td>').text(c.UsrAplicacion || c.UsrCrea))
                        .append($('<td class="small text-nowrap"></td>').text(U.formatoFecha(c.FecAplicacion || c.FecCrea))));
                }
            });
        }
    };

    $(function () { RE.cargas.iniciar(); });
})(RadarEditor, jQuery);
