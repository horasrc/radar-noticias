/* ==========================================================================
   RADAR · Editor visual de secciones
   09 - vistaPrevia: modal P4 a pantalla completa ("Ver como").

   La página se pinta en el servidor (DisenoController.VistaPrevia, mismo
   render que la página final) y se muestra en un iframe escalado al ancho
   elegido: 1920, 1366 o celular (390).
   Requiere 01-nucleo.js y 02-api.js. Lo usan P1 y P2.
   ========================================================================== */

(function (RE, $) {
    'use strict';

    var U = RE.util;
    var CLAVE_RECIENTES = 'radarEditor.verComo';
    var MAX_RECIENTES = 5;          // sección 10.4: las 5 últimas personas
    var MIN_CARACTERES = 3;
    var ALTO_CELULAR = 844;

    RE.vistaPrevia = {
        iniciado: false,
        idPagina: null,
        numVersion: null,
        empleado: null,
        ancho: 1366,
        temporizador: null,
        peticion: null,

        iniciar: function () {
            var self = this, $m = $('#reModalVistaPrevia');
            if (this.iniciado || !$m.length) { return; }
            this.iniciado = true;
            this.$m = $m;

            $('#reVpBuscar')
                .on('input', function () { self.alEscribir($.trim($(this).val())); })
                .on('focus', function () { if (!$.trim($(this).val())) { self.mostrarRecientes(); } })
                .on('keydown', function (e) {
                    if (e.which === 40) { e.preventDefault(); $('#reVpResultados .dropdown-item').first().trigger('focus'); }
                    if (e.which === 27) { self.cerrarLista(); }
                });
            $('#reVpResultados')
                .on('click', '.dropdown-item', function (e) {
                    e.preventDefault();
                    self.elegir($(this).data('empleado'));
                })
                .on('keydown', '.dropdown-item', function (e) {
                    if (e.which === 40) { e.preventDefault(); $(this).next('.dropdown-item').trigger('focus'); }
                    if (e.which === 38) {
                        e.preventDefault();
                        var $prev = $(this).prev('.dropdown-item');
                        if ($prev.length) { $prev.trigger('focus'); } else { $('#reVpBuscar').trigger('focus'); }
                    }
                    if (e.which === 27) { self.cerrarLista(); $('#reVpBuscar').trigger('focus'); }
                });
            $(document).on('mousedown.reVp', function (e) {
                if (!$(e.target).closest('.re-vp-buscador').length) { self.cerrarLista(); }
            });

            $('#reVpModo').on('change', function () { self.cargar(); });
            $m.on('change', 'input[name="reVpAncho"]', function () {
                self.ancho = U.entero($(this).val(), 1366);
                self.ajustar();
            });
            $m.on('shown.bs.modal', function () { self.ajustar(); });
            $(window).on('resize.reVp', function () { if ($m.hasClass('show')) { self.ajustar(); } });
        },

        /**
         * opciones: { idPagina, modo: 'borrador' | 'publicada' | 'version', numVersion, nombrePagina }
         */
        abrir: function (opciones) {
            this.iniciar();
            var op = opciones || {};
            this.idPagina = op.idPagina;
            this.numVersion = op.modo === 'version' ? op.numVersion : null;

            var $modo = $('#reVpModo');
            $modo.find('option[value="version"]').remove();
            if (op.modo === 'version') {
                $modo.append($('<option value="version"></option>').text('Versión ' + op.numVersion));
            }
            $modo.val(op.modo || 'borrador');
            $('#reVpTitulo').html('<i class="bi bi-eye me-1"></i>').append(document.createTextNode('Vista previa' + (op.nombrePagina ? ' · ' + op.nombrePagina : '')));

            bootstrap.Modal.getOrCreateInstance(this.$m[0]).show();

            // Si no hay persona elegida, se propone la más reciente
            if (!this.empleado) {
                var r = this.recientes();
                if (r.length) { this.empleado = r[0]; }
            }
            this.pintarPersona();
            this.cargar();
            if (!this.empleado) { window.setTimeout(function () { $('#reVpBuscar').trigger('focus'); }, 350); }
        },

        // ---------------- "Ver como" ----------------

        alEscribir: function (texto) {
            var self = this;
            window.clearTimeout(this.temporizador);
            if (!texto) { this.mostrarRecientes(); return; }
            if (texto.length < MIN_CARACTERES) {
                this.lista([], 'Escribe al menos ' + MIN_CARACTERES + ' caracteres.');
                return;
            }
            this.temporizador = window.setTimeout(function () {
                if (self.peticion && self.peticion.abort) { self.peticion.abort(); }
                self.peticion = RE.api.buscarEmpleado(texto, function (datos) {
                    self.lista(datos || [], 'Sin resultados.');
                }, function (resp) {
                    if (resp && resp.Codigo === 0) { return; }   // petición cancelada
                    self.lista([], resp.Mensaje);
                });
            }, 250);
        },

        mostrarRecientes: function () {
            var r = this.recientes();
            if (r.length) { this.lista(r, '', 'Recientes'); } else { this.cerrarLista(); }
        },

        lista: function (empleados, textoVacio, encabezado) {
            var $r = $('#reVpResultados').empty();
            if (encabezado) { $r.append($('<h6 class="dropdown-header"></h6>').text(encabezado)); }
            if (!empleados.length) {
                $r.append($('<span class="dropdown-item-text small text-secondary"></span>').text(textoVacio));
            }
            for (var i = 0; i < empleados.length; i++) {
                var e = empleados[i];
                // Sección 10: una fila por persona y estructura (nombre, estructura y sucursal de la plantilla)
                var detalle = (e.NombrePuesto || ('Puesto ' + e.CvePuesto)) +
                    (e.NombreEstructura ? ' · ' + e.NombreEstructura : '') +
                    (e.Sucursal ? ' · ' + e.Sucursal : '') + ' · cencos ' + e.Cencos;
                $r.append(
                    $('<a href="#" class="dropdown-item" role="option"></a>')
                        .data('empleado', e)
                        .append($('<strong></strong>').text(e.Nombre ? e.Nombre + ' · ' + e.Registro : e.Registro))
                        .append($('<small class="d-block text-secondary"></small>').text(detalle)));
            }
            $r.addClass('show');
            $('#reVpBuscar').attr('aria-expanded', 'true');
        },

        cerrarLista: function () {
            $('#reVpResultados').removeClass('show');
            $('#reVpBuscar').attr('aria-expanded', 'false');
        },

        elegir: function (empleado) {
            this.empleado = empleado;
            this.guardarReciente(empleado);
            this.cerrarLista();
            $('#reVpBuscar').val('');
            this.pintarPersona();
            this.cargar();
        },

        pintarPersona: function () {
            var $p = $('#reVpPersona');
            if (this.empleado) {
                var e = this.empleado;
                $p.removeClass('d-none').text('Viendo como ' + (e.Nombre || e.Registro) + ' · ' + (e.NombrePuesto || e.CvePuesto) +
                    (e.NombreEstructura ? ' · ' + e.NombreEstructura : ''));
            } else {
                $p.addClass('d-none').text('');
            }
        },

        recientes: function () {
            try {
                var v = window.localStorage ? window.localStorage.getItem(CLAVE_RECIENTES) : null;
                var lista = v ? JSON.parse(v) : [];
                return $.isArray(lista) ? lista : [];
            } catch (ex) {
                return [];
            }
        },

        guardarReciente: function (empleado) {
            var lista = this.recientes(), nueva = [empleado];
            for (var i = 0; i < lista.length && nueva.length < MAX_RECIENTES; i++) {
                if (lista[i].Registro !== empleado.Registro || lista[i].IdEstructura !== empleado.IdEstructura) { nueva.push(lista[i]); }
            }
            try {
                if (window.localStorage) { window.localStorage.setItem(CLAVE_RECIENTES, JSON.stringify(nueva)); }
            } catch (ex) { /* almacenamiento lleno o bloqueado: se ignora */ }
        },

        // ---------------- iframe ----------------

        url: function () {
            var modo = $('#reVpModo').val();
            var p = { idPagina: this.idPagina, registro: this.empleado ? this.empleado.Registro : '' };
            if (this.empleado && this.empleado.IdEstructura) { p.idEstructura = this.empleado.IdEstructura; }
            if (modo === 'publicada') { p.publicada = true; }
            if (modo === 'version' && this.numVersion) { p.numVersion = this.numVersion; }
            return RE.api.base + 'VistaPrevia?' + $.param(p);
        },

        cargar: function () {
            var hay = !!this.empleado;
            this.$m.find('.re-vp-vacio').toggleClass('d-none', hay);
            this.$m.find('.re-vp-marco').toggleClass('d-none', !hay);
            if (!hay) { $('#reVpFrame').attr('src', 'about:blank'); return; }
            $('#reVpFrame').attr('src', this.url());
            this.ajustar();
        },

        /** Escala el iframe para que el ancho elegido quepa en el modal. */
        ajustar: function () {
            var $marco = this.$m.find('.re-vp-marco');
            if ($marco.hasClass('d-none')) { return; }
            var disponible = $marco.innerWidth() - 32;
            var altoDisponible = $marco.innerHeight() - 32;
            if (disponible <= 0) { return; }
            var escala = Math.min(1, disponible / this.ancho);
            var alto = this.ancho === 390 ? ALTO_CELULAR : Math.max(400, Math.round(altoDisponible / escala));
            var frame = document.getElementById('reVpFrame');
            frame.style.width = this.ancho + 'px';
            frame.style.height = alto + 'px';
            frame.style.transform = escala < 1 ? 'scale(' + escala + ')' : '';
            var lamina = this.$m.find('.re-vp-lamina')[0];
            lamina.style.width = Math.round(this.ancho * escala) + 'px';
            lamina.style.height = Math.round(alto * escala) + 'px';
        }
    };
})(RadarEditor, jQuery);
