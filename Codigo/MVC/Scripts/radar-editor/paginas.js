/* ==========================================================================
   RADAR · Editor visual de secciones
   P1 - Lista de páginas: búsqueda, Nueva página y Duplicar para otro puesto.
   Requiere 01-nucleo.js y 02-api.js.
   ========================================================================== */

(function (RE, $) {
    'use strict';

    var U = RE.util;

    RE.paginas = {
        catalogos: null,

        iniciar: function () {
            var self = this, $c = $('#rePaginas');
            if (!$c.length) { return; }
            this.urlEditor = $c.attr('data-url-editor');
            RE.api.iniciar($c.attr('data-url-base'));

            var error = $c.attr('data-error');
            if (error) { U.toast(error, 'error'); }

            $('#reBuscarPagina').on('input', function () { self.filtrar($.trim($(this).val()).toLowerCase()); });

            $('#reBtnNueva').on('click', function () { self.abrirNueva(); });
            $('#reFormNueva').on('submit', function (e) { e.preventDefault(); self.guardarNueva(); });

            $c.on('click', '.re-duplicar', function () {
                self.abrirDuplicar(U.entero($(this).attr('data-id'), 0), $(this).attr('data-nombre'));
            });
            $('#reFormDuplicar').on('submit', function (e) { e.preventDefault(); self.duplicar(); });

            // Variante: estructura -> puestos de esa estructura; nivel y puesto se excluyen
            $c.closest('body').on('change', '.re-var-estructura', function () { self.actualizarVariante($(this).closest('form'), 'estructura'); });
            $c.closest('body').on('change', '.re-var-nivel', function () { self.actualizarVariante($(this).closest('form'), 'nivel'); });
            $c.closest('body').on('change', '.re-var-puesto', function () { self.actualizarVariante($(this).closest('form'), 'puesto'); });

            // P4: las publicadas se ven en su versión publicada; las demás, en borrador
            $c.on('click', '.re-vista-previa', function () {
                RE.vistaPrevia.abrir({
                    idPagina: U.entero($(this).attr('data-id'), 0),
                    nombrePagina: $(this).attr('data-nombre'),
                    modo: $(this).attr('data-publicada') === 'true' ? 'publicada' : 'borrador'
                });
            });
        },

        filtrar: function (texto) {
            var visibles = 0;
            $('#rePaginas .re-col-pagina').each(function () {
                var ok = !texto || $(this).text().toLowerCase().indexOf(texto) >= 0;
                $(this).toggleClass('d-none', !ok);
                if (ok) { visibles++; }
            });
            $('#reSinPaginas').toggleClass('d-none', visibles > 0);
        },

        /** Llena los select de origen, estructura y nivel (una sola vez). */
        conCatalogos: function (alTerminar) {
            var self = this;
            if (this.catalogos) { alTerminar(this.catalogos); return; }
            RE.api.catalogos(function (datos) {
                self.catalogos = datos;
                var i, $o = $('.re-sel-origen').empty(), $e = $('.re-var-estructura').empty(), $n = $('.re-var-nivel').empty();
                for (i = 0; i < datos.Origenes.length; i++) {
                    $o.append($('<option></option>').val(datos.Origenes[i].Id).text(datos.Origenes[i].Nombre));
                }
                $e.append($('<option value=""></option>').text('Todas las estructuras'));
                for (i = 0; i < (datos.Estructuras || []).length; i++) {
                    $e.append($('<option></option>').val(datos.Estructuras[i].Id).text(datos.Estructuras[i].Nombre));
                }
                $n.append($('<option value=""></option>').text('Cualquier nivel'));
                for (i = 0; i < (datos.Niveles || []).length; i++) {
                    $n.append($('<option></option>').val(datos.Niveles[i].Id).text(datos.Niveles[i].Nombre));
                }
                $('.re-var-estructura').closest('form').each(function () { self.actualizarVariante($(this), null); });
                alTerminar(datos);
            });
        },

        /**
         * Variante (10.3): estructura + nivel + puesto.
         *   - Sin estructura: el nivel no aplica y el puesto sale del catálogo general.
         *   - Con estructura: solo los puestos que existen en ella.
         *   - Nivel y puesto se excluyen (estructura + puesto gana siempre sobre el nivel).
         */
        actualizarVariante: function ($f, cambio) {
            var c = this.catalogos, $e = $f.find('.re-var-estructura'), $n = $f.find('.re-var-nivel'), $p = $f.find('.re-var-puesto');
            var est = U.entero($e.val(), 0), i;

            if (cambio !== 'puesto' && cambio !== 'nivel') {
                var actual = $p.val();
                $p.empty().append($('<option value="0"></option>').text('General (todos los puestos)'));
                if (est) {
                    for (i = 0; i < c.PuestosEstructura.length; i++) {
                        var pe = c.PuestosEstructura[i];
                        if (pe.IdEstructura === est) {
                            $p.append($('<option></option>').val(pe.ClavePuesto).text(pe.NombrePuesto + ' (' + pe.ClavePuesto + ')'));
                        }
                    }
                } else {
                    for (i = 0; i < c.Puestos.length; i++) {
                        $p.append($('<option></option>').val(c.Puestos[i].Id).text(c.Puestos[i].Nombre + ' (' + c.Puestos[i].Id + ')'));
                    }
                }
                $p.val(actual);
                if ($p.val() === null) { $p.val('0'); }
            }
            $n.prop('disabled', !est);
            if (!est) { $n.val(''); }
            if (cambio === 'puesto' && $p.val() !== '0') { $n.val(''); }
            if (cambio === 'nivel' && $n.val() !== '') { $p.val('0'); }
        },

        datosVariante: function ($f) {
            var est = $f.find('.re-var-estructura').val(), niv = $f.find('.re-var-nivel').val();
            return {
                IdEstructura: est ? U.entero(est, null) : null,
                IdNivel: est && niv ? U.entero(niv, null) : null,
                CvePuesto: U.entero($f.find('.re-var-puesto').val(), 0)
            };
        },

        limpiarErrores: function ($form) {
            $form.find('.is-invalid').removeClass('is-invalid');
            $form.find('.re-error-form').addClass('d-none').text('');
        },

        mostrarError: function ($form, mensaje) {
            $form.find('.re-error-form').removeClass('d-none').text(mensaje);
        },

        // ---------------- Nueva página (flujo A, paso 1) ----------------

        abrirNueva: function () {
            var $f = $('#reFormNueva');
            $f[0].reset();
            this.limpiarErrores($f);
            var yo = this;
            this.conCatalogos(function () {
                yo.actualizarVariante($f, null);
                bootstrap.Modal.getOrCreateInstance($('#reModalNueva')[0]).show();
            });
        },

        guardarNueva: function () {
            var self = this, $f = $('#reFormNueva');
            this.limpiarErrores($f);
            var nombre = $.trim($f.find('[name="NombrePagina"]').val());
            if (!nombre) { $f.find('[name="NombrePagina"]').addClass('is-invalid').trigger('focus'); return; }

            var datos = $.extend({
                IdPagina: null,
                IdOrigen: U.entero($f.find('[name="IdOrigen"]').val(), 0),
                NombrePagina: nombre,
                DescPagina: $.trim($f.find('[name="DescPagina"]').val()) || null
            }, this.datosVariante($f));
            var $btn = $f.find('[type="submit"]').prop('disabled', true);
            RE.api.guardarPagina(datos, function (pagina) {
                window.location.href = self.urlEditor + '?idPagina=' + encodeURIComponent(pagina.IdPagina);
            }, function (resp) {
                $btn.prop('disabled', false);
                self.mostrarError($f, resp.Mensaje);
            });
        },

        // ---------------- Duplicar para otro puesto ----------------

        abrirDuplicar: function (idPagina, nombre) {
            var $f = $('#reFormDuplicar');
            $f[0].reset();
            this.limpiarErrores($f);
            $f.find('[name="IdPagina"]').val(idPagina);
            $f.find('.re-dup-origen').text(nombre);
            $f.find('[name="NombrePagina"]').val(nombre + ' (copia)');
            var yo = this;
            this.conCatalogos(function () {
                yo.actualizarVariante($f, null);
                bootstrap.Modal.getOrCreateInstance($('#reModalDuplicar')[0]).show();
            });
        },

        duplicar: function () {
            var self = this, $f = $('#reFormDuplicar');
            this.limpiarErrores($f);
            var nombre = $.trim($f.find('[name="NombrePagina"]').val());
            if (!nombre) { $f.find('[name="NombrePagina"]').addClass('is-invalid').trigger('focus'); return; }

            var destino = $.extend({ NombrePagina: nombre }, this.datosVariante($f));
            var $btn = $f.find('[type="submit"]').prop('disabled', true);
            RE.api.duplicarPagina(U.entero($f.find('[name="IdPagina"]').val(), 0), destino, function (pagina) {
                window.location.href = self.urlEditor + '?idPagina=' + encodeURIComponent(pagina.IdPagina);
            }, function (resp) {
                $btn.prop('disabled', false);
                self.mostrarError($f, resp.Mensaje);
            });
        }
    };

    $(function () { RE.paginas.iniciar(); });
})(RadarEditor, jQuery);
