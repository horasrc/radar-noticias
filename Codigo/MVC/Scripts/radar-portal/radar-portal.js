/* ==========================================================================
   RADAR · Encabezado del portal (sección 10.3 y 10.4)
   "Ver como", cambio de estructura y solo lectura durante la emulación.
   Independiente del editor: solo requiere jQuery 3.7.1 y Bootstrap 5.2.3.
   JavaScript ES5.
   ========================================================================== */

(function ($) {
    'use strict';

    var CLAVE_RECIENTES = 'radarPortal.verComo';
    var MAX_RECIENTES = 5;       // 10.4: las 5 últimas personas emuladas
    var MIN_CARACTERES = 3;
    var MENSAJE_SOLO_LECTURA = 'Estás viendo como otra persona: no se pueden guardar cambios.';

    var Portal = {
        $raiz: null,
        base: '',
        token: '',
        temporizador: null,
        peticion: null,

        iniciar: function () {
            var self = this, $r = $('.radar-usuario').first();
            if (!$r.length) { return; }
            this.$raiz = $r;
            this.base = $r.attr('data-radar-url');
            this.token = $r.find('input[name="__RequestVerificationToken"]').val() || '';

            // RN-16: la franja va fija arriba de toda la página, aunque el parcial esté dentro del encabezado
            $('[data-radar-franja]').first().prependTo('body');

            // Aviso (p. ej., RN-23: el permiso venció y se regresó a la vista propia)
            var aviso = $r.attr('data-radar-aviso');
            if (aviso) { this.avisar(aviso); }

            // Cambio de estructura
            $r.on('click', '[data-radar-estructura]', function (e) {
                e.preventDefault();
                self.post('CambiarEstructura', { idEstructura: $(this).attr('data-radar-estructura') });
            });

            // Volver a mi vista (RN-16)
            $(document).on('click', '[data-radar-terminar]', function () { self.post('Terminar', {}); });

            // Selector "Ver como"
            var $buscar = $r.find('[data-radar-buscar]');
            if ($buscar.length) {
                $buscar.on('input', function () { self.alEscribir(); });
                $r.find('[data-radar-filtro-estructura], [data-radar-filtro-nivel]').on('change', function () { self.alEscribir(); });
                $r.on('click', '[data-radar-persona]', function (e) {
                    e.preventDefault();
                    var p = $(this).data('persona');
                    self.guardarReciente(p);
                    self.post('Iniciar', { registro: p.Registro, idEstructura: p.IdEstructura });
                });
                $r.find('[data-radar-ver-como-boton]').on('shown.bs.dropdown', function () {
                    self.cargarCatalogos();
                    if (!$.trim($buscar.val())) { self.mostrarRecientes(); }
                    $buscar.trigger('focus');
                });
                // D8: el staff entra con el selector abierto
                if ($r.attr('data-radar-abrir-ver-como') === 'true' && window.bootstrap) {
                    bootstrap.Dropdown.getOrCreateInstance($r.find('[data-radar-ver-como-boton]')[0]).show();
                }
            }

            // RN-17: solo lectura mientras se emula
            if ($r.attr('data-radar-emulando') === 'true') { this.soloLectura(); }
        },

        // ---------------- Llamadas ----------------

        post: function (accion, datos) {
            var self = this;
            $.ajax({
                url: this.base + accion,
                type: 'POST',
                data: JSON.stringify(datos),
                contentType: 'application/json; charset=utf-8',
                dataType: 'json',
                headers: { 'RequestVerificationToken': this.token },
                success: function (resp) {
                    if (resp && resp.Ok) { window.location.reload(); }
                    else { self.avisar(resp && resp.Mensaje ? resp.Mensaje : 'No se pudo completar la acción.'); }
                },
                error: function (xhr) {
                    var r = xhr.responseJSON;
                    self.avisar(r && r.Mensaje ? r.Mensaje : 'No se pudo completar la acción.');
                }
            });
        },

        catalogosCargados: false,

        cargarCatalogos: function () {
            var self = this;
            if (this.catalogosCargados) { return; }
            this.catalogosCargados = true;
            $.ajax({
                url: this.base + 'Catalogos', type: 'GET', dataType: 'json', cache: false,
                success: function (resp) {
                    if (!resp || !resp.Ok) { return; }
                    var i, $e = self.$raiz.find('[data-radar-filtro-estructura]'), $n = self.$raiz.find('[data-radar-filtro-nivel]');
                    for (i = 0; i < resp.Datos.Estructuras.length; i++) {
                        $e.append($('<option></option>').val(resp.Datos.Estructuras[i].IdEstructura).text(resp.Datos.Estructuras[i].NombreEstructura));
                    }
                    for (i = 0; i < resp.Datos.Niveles.length; i++) {
                        $n.append($('<option></option>').val(resp.Datos.Niveles[i].IdNivel).text(resp.Datos.Niveles[i].NombreNivel));
                    }
                }
            });
        },

        alEscribir: function () {
            var self = this, texto = $.trim(this.$raiz.find('[data-radar-buscar]').val());
            window.clearTimeout(this.temporizador);
            if (!texto) { this.mostrarRecientes(); return; }
            if (texto.length < MIN_CARACTERES) {
                this.lista([], 'Escribe al menos ' + MIN_CARACTERES + ' caracteres.');
                return;
            }
            this.temporizador = window.setTimeout(function () {
                if (self.peticion && self.peticion.abort) { self.peticion.abort(); }
                self.peticion = $.ajax({
                    url: self.base + 'Buscar', type: 'GET', dataType: 'json', cache: false,
                    data: {
                        texto: texto,
                        idEstructura: self.$raiz.find('[data-radar-filtro-estructura]').val(),
                        idNivel: self.$raiz.find('[data-radar-filtro-nivel]').val()
                    },
                    success: function (resp) {
                        if (resp && resp.Ok) { self.lista(resp.Datos, 'No hay personas que puedas ver con esa búsqueda.'); }
                        else { self.lista([], resp && resp.Mensaje ? resp.Mensaje : ''); }
                    },
                    error: function (xhr) {
                        if (xhr.statusText === 'abort') { return; }
                        var r = xhr.responseJSON;
                        self.lista([], r && r.Mensaje ? r.Mensaje : 'No se pudo buscar.');
                    }
                });
            }, 250);
        },

        lista: function (personas, textoVacio, encabezado) {
            var $l = this.$raiz.find('[data-radar-resultados]').empty();
            if (encabezado) { $l.append($('<div class="small text-secondary px-1 mb-1"></div>').text(encabezado)); }
            if (!personas.length) {
                $l.append($('<div class="small text-secondary px-1"></div>').text(textoVacio));
                return;
            }
            for (var i = 0; i < personas.length; i++) {
                var p = personas[i];
                var detalle = (p.NombrePuesto || p.ClavePuesto) + ' · ' + p.NombreEstructura + (p.Sucursal ? ' · ' + p.Sucursal : '');
                $l.append($('<a href="#" class="dropdown-item rounded" role="option" data-radar-persona></a>')
                    .data('persona', p)
                    .append($('<strong class="d-block"></strong>').text(p.Nombre + ' · ' + p.Registro))
                    .append($('<small class="text-secondary"></small>').text(detalle)));
            }
        },

        // ---------------- Recientes ----------------

        recientes: function () {
            try {
                var v = window.localStorage ? window.localStorage.getItem(CLAVE_RECIENTES) : null;
                var l = v ? JSON.parse(v) : [];
                return $.isArray(l) ? l : [];
            } catch (ex) { return []; }
        },

        guardarReciente: function (p) {
            var l = this.recientes(), nueva = [p];
            for (var i = 0; i < l.length && nueva.length < MAX_RECIENTES; i++) {
                if (l[i].Registro !== p.Registro || l[i].IdEstructura !== p.IdEstructura) { nueva.push(l[i]); }
            }
            try { if (window.localStorage) { window.localStorage.setItem(CLAVE_RECIENTES, JSON.stringify(nueva)); } } catch (ex) { }
        },

        mostrarRecientes: function () {
            var r = this.recientes();
            if (r.length) { this.lista(r, '', 'Recientes'); }
            else { this.lista([], 'Busca desde ' + MIN_CARACTERES + ' caracteres por registro, nombre, clave de promotor o sucursal.'); }
        },

        // ---------------- RN-17 ----------------

        /**
         * Deshabilita lo que registra algo. El servidor ya rechaza las escrituras
         * (RadarSoloLecturaEnEmulacionAttribute); esto solo evita que el usuario lo intente.
         *   - Botones o enlaces marcados con data-radar-escritura.
         *   - Formularios POST del portal (fuera de este encabezado).
         */
        soloLectura: function () {
            var self = this;
            $('[data-radar-escritura]').each(function () {
                $(this).attr({ 'aria-disabled': 'true', 'title': MENSAJE_SOLO_LECTURA }).addClass('disabled radar-deshabilitado');
                if (this.tagName === 'BUTTON' || this.tagName === 'INPUT') { $(this).prop('disabled', true); }
            });
            document.addEventListener('click', function (e) {
                var el = e.target;
                while (el && el !== document) {
                    if (el.nodeType === 1 && el.hasAttribute('data-radar-escritura')) {
                        e.preventDefault();
                        e.stopPropagation();
                        self.avisar(MENSAJE_SOLO_LECTURA);
                        return;
                    }
                    el = el.parentNode;
                }
            }, true);
            document.addEventListener('submit', function (e) {
                var f = e.target;
                if (f && (f.getAttribute('method') || '').toLowerCase() === 'post' && !$(f).closest('.radar-usuario').length) {
                    e.preventDefault();
                    e.stopPropagation();
                    self.avisar(MENSAJE_SOLO_LECTURA);
                }
            }, true);
        },

        avisar: function (mensaje) {
            var $t = $('<div class="toast align-items-center text-bg-dark border-0 radar-aviso" role="status" aria-live="polite" aria-atomic="true">' +
                '<div class="d-flex"><div class="toast-body"></div>' +
                '<button type="button" class="btn-close btn-close-white me-2 m-auto" data-bs-dismiss="toast" aria-label="Cerrar"></button></div></div>');
            $t.find('.toast-body').text(mensaje);
            $('body').append($t);
            if (window.bootstrap) {
                var t = new bootstrap.Toast($t[0], { delay: 6000 });
                $t.on('hidden.bs.toast', function () { $t.remove(); });
                t.show();
            }
        }
    };

    window.RadarPortal = Portal;
    $(function () { Portal.iniciar(); });
})(jQuery);
