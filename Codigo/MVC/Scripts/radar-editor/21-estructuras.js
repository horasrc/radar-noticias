/* ==========================================================================
   RADAR · Estructuras y puestos
   Lista en acordeón (#raEstructuras), formulario de estructura (#raEstForm)
   y formulario de puesto (#raPuestoForm). ES5 + jQuery.
   ========================================================================== */
(function (RE, $) {
    'use strict';

    var U = RE.util;
    var CLAVE_AVISO = 'radar.estructuras.aviso';

    /** Alcance (tramo de control): orden 1 = más amplio. */
    var ALCANCES = [
        { clave: 'ESTRUCTURA', orden: 1, texto: 'Toda la estructura', opcion: 'Toda la estructura (nacional)' },
        { clave: 'DIVISIONAL', orden: 2, texto: 'Su divisional', opcion: 'Su divisional' },
        { clave: 'SUBDIRECCION', orden: 3, texto: 'Su subdirección', opcion: 'Su subdirección' },
        { clave: 'SUCURSAL', orden: 4, texto: 'Su sucursal', opcion: 'Su sucursal' },
        { clave: 'PROPIO', orden: 5, texto: 'Solo su información', opcion: 'Propio: solo su información (ejecutivos)' }
    ];

    function alcance(clave) {
        for (var i = 0; i < ALCANCES.length; i++) { if (ALCANCES[i].clave === clave) { return ALCANCES[i]; } }
        return null;
    }

    function idUrl(v) { var n = parseInt(v, 10); return isNaN(n) ? null : n; }

    /** Muestra en la lista el mensaje que dejó el formulario antes de regresar. */
    function avisoPendiente() {
        try {
            var a = window.sessionStorage.getItem(CLAVE_AVISO);
            if (a) { window.sessionStorage.removeItem(CLAVE_AVISO); return JSON.parse(a); }
        } catch (e) { /* sin sessionStorage */ }
        return null;
    }

    function regresar(urlLista, mensaje, idEstructura) {
        try { window.sessionStorage.setItem(CLAVE_AVISO, JSON.stringify({ mensaje: mensaje, id: idEstructura })); } catch (e) { /* nada */ }
        window.location.href = urlLista;
    }

    function mostrarError($e, resp) {
        $e.removeClass('d-none').text((resp && resp.Mensaje) || RE.textos.errorInesperado);
    }

    // ======================================================================
    // Lista
    // ======================================================================
    RE.estructuras = {
        datos: null,
        abiertas: {},

        iniciar: function () {
            var $r = $('#raEstructuras');
            if (!$r.length) { return; }
            RE.api.iniciar($r.attr('data-url-base'));
            this.base = $r.attr('data-url-base');
            var self = this, aviso = avisoPendiente();
            if (aviso) {
                if (aviso.id) { this.abiertas[aviso.id] = true; }
                if (aviso.mensaje) { U.toast(aviso.mensaje, 'ok'); }
            }
            $('#raEstBuscar').on('input', function () { self.pintar(); });
            $('#raEstInactivos').on('change', function () { self.pintar(); });
            $('#raEstLista').on('click', '.ra-est-cabeza', function () {
                var id = $(this).attr('data-id');
                self.abiertas[id] = !self.abiertas[id];
                self.pintar();
            });
            RE.api.llamar('Lista', 'GET', null, function (d) {
                self.datos = d;
                if (d.Estructuras.length && $.isEmptyObject(self.abiertas)) {
                    self.abiertas[d.Estructuras[0].IdEstructura] = true;
                }
                self.pintar();
            });
        },

        puestosDe: function (idEstructura, inactivos) {
            var r = [], p = this.datos.Puestos;
            for (var i = 0; i < p.length; i++) {
                if (p[i].IdEstructura === idEstructura && (inactivos || p[i].Activo)) { r.push(p[i]); }
            }
            return r;
        },

        pintar: function () {
            var $l = $('#raEstLista').empty(), q = $.trim($('#raEstBuscar').val()).toLowerCase();
            var inactivos = $('#raEstInactivos').is(':checked'), est = this.datos.Estructuras, n = 0;
            for (var i = 0; i < est.length; i++) {
                var e = est[i];
                if (!e.Activo && !inactivos) { continue; }
                var puestos = this.puestosDe(e.IdEstructura, inactivos), visibles = puestos;
                if (q) {
                    var enEstructura = (e.NombreEstructura + ' ' + e.ClaveEstructura).toLowerCase().indexOf(q) >= 0;
                    visibles = [];
                    for (var j = 0; j < puestos.length; j++) {
                        var p = puestos[j];
                        if ((p.NombrePuesto + ' ' + p.ClavePuesto + ' ' + (p.ClaveNivel || '')).toLowerCase().indexOf(q) >= 0) { visibles.push(p); }
                    }
                    if (!enEstructura && !visibles.length) { continue; }
                    if (enEstructura) { visibles = puestos; }
                }
                var abierta = q ? true : !!this.abiertas[e.IdEstructura];
                $l.append(this.tarjeta(e, visibles, abierta));
                n++;
            }
            if (!n) {
                $l.append('<div class="ra-tarjeta text-secondary">' + (q ? 'Nada coincide con la búsqueda.' : 'Todavía no hay estructuras.') + '</div>');
            }
        },

        tarjeta: function (e, puestos, abierta) {
            var $it = $('<div class="accordion-item ra-est-item"></div>').toggleClass('ra-est-inactiva', !e.Activo);
            var $btn = $('<button type="button" class="accordion-button ra-est-cabeza"></button>')
                .toggleClass('collapsed', !abierta).attr('aria-expanded', abierta ? 'true' : 'false').attr('data-id', e.IdEstructura);
            $btn.append($('<span class="ra-est-nombre"></span>').text(e.NombreEstructura))
                .append($('<span class="ra-est-clave"></span>').text(e.ClaveEstructura))
                .append($('<span class="ra-est-cuenta"></span>').text(e.Puestos + ' puesto' + (e.Puestos === 1 ? '' : 's') + ' · ' +
                    e.Empleados + ' empleado' + (e.Empleados === 1 ? '' : 's')));
            if (!e.Activo) { $btn.append('<span class="badge text-bg-secondary ms-2">Inactiva</span>'); }
            if (e.EsStaff) { $btn.append('<span class="badge text-bg-light border ms-2">Staff</span>'); }
            $it.append($('<h2 class="accordion-header"></h2>').append($btn));
            if (!abierta) { return $it; }

            var $cuerpo = $('<div class="accordion-collapse collapse show"><div class="accordion-body p-0"></div></div>');
            var $b = $cuerpo.find('.accordion-body');
            $b.append($('<div class="ra-est-acciones"></div>')
                .append($('<a class="btn btn-sm btn-outline-secondary"><i class="bi bi-pencil me-1"></i>Editar estructura</a>')
                    .attr('href', this.base + 'Estructura/' + e.IdEstructura))
                .append($('<a class="btn btn-sm btn-radar"><i class="bi bi-plus-lg me-1"></i>Agregar puesto</a>')
                    .attr('href', this.base + 'Puesto?estructura=' + e.IdEstructura)));

            var $t = $('<table class="table table-hover align-middle mb-0 ra-est-tabla"><thead><tr><th>Puesto</th><th>Clave puesto</th><th>Nivel</th>' +
                '<th>Alcance (tramo)</th><th class="text-center">Empleados</th><th></th></tr></thead><tbody></tbody></table>');
            var $tb = $t.find('tbody');
            for (var i = 0; i < puestos.length; i++) {
                var p = puestos[i], a = alcance(p.Alcance);
                var $tr = $('<tr></tr>').toggleClass('text-secondary', !p.Activo);
                $tr.append($('<td></td>').text(p.NombrePuesto).append(p.Activo ? '' : ' <span class="badge text-bg-secondary">Inactivo</span>'));
                $tr.append($('<td></td>').text(p.ClavePuesto));
                $tr.append($('<td></td>').text(p.ClaveNivel || '–'));
                $tr.append($('<td></td>').text(a ? a.texto : (p.Alcance || '–')));
                $tr.append($('<td class="text-center"></td>').text(p.Empleados));
                $tr.append($('<td class="text-end"></td>').append(
                    $('<a class="ra-ico" title="Editar puesto"><i class="bi bi-pencil"></i></a>')
                        .attr('href', this.base + 'Puesto/' + p.IdEstructuraPuesto).attr('aria-label', 'Editar el puesto ' + p.NombrePuesto)));
                $tb.append($tr);
            }
            if (!puestos.length) {
                $tb.append('<tr><td colspan="6" class="text-center text-secondary py-3">Sin puestos. Usa «Agregar puesto».</td></tr>');
            }
            $b.append($('<div class="table-responsive"></div>').append($t));
            return $it.append($cuerpo);
        }
    };

    // ======================================================================
    // Formulario de estructura
    // ======================================================================
    RE.estructuraForm = {
        iniciar: function () {
            var $r = $('#raEstForm');
            if (!$r.length) { return; }
            RE.api.iniciar($r.attr('data-url-base'));
            this.id = idUrl($r.attr('data-id'));
            this.urlLista = $r.attr('data-url-lista');
            this.actual = null;
            var self = this;
            $('#raEstGuardar').on('click', function () { self.guardar(); });
            $('#raEstClave').on('input', function () {
                var v = $(this).val(), limpio = v.toUpperCase().replace(/\s+/g, '_');
                if (v !== limpio) { $(this).val(limpio); }
            });
            $('#raEstActiva').on('change', function () { self.aviso(); });
            $('#raEstForm input').on('keydown', function (ev) { if (ev.which === 13) { self.guardar(); } });

            if (this.id) {
                $('#raEstGuardar').prop('disabled', true);
                RE.api.llamar('Lista', 'GET', null, function (d) {
                    for (var i = 0; i < d.Estructuras.length; i++) { if (d.Estructuras[i].IdEstructura === self.id) { self.actual = d.Estructuras[i]; } }
                    if (!self.actual) { mostrarError($('#raEstError'), { Mensaje: 'La estructura ya no existe.' }); return; }
                    $('#raEstNombre').val(self.actual.NombreEstructura);
                    $('#raEstClave').val(self.actual.ClaveEstructura);
                    $('#raEstOrden').val(self.actual.Posicion);
                    $('#raEstActiva').prop('checked', self.actual.Activo);
                    $('#raEstGuardar').prop('disabled', false);
                    self.aviso();
                });
            } else {
                $('#raEstNombre').trigger('focus');
            }
        },

        aviso: function () {
            var a = this.actual, apaga = a && a.Activo && !$('#raEstActiva').is(':checked');
            $('#raEstAviso').toggleClass('d-none', !(apaga && a.Empleados))
                .text(apaga && a.Empleados ? 'Al desactivarla, sus ' + a.Empleados + ' empleado(s) de la plantilla vigente dejan de entrar a Radar con esta estructura.' : '');
        },

        guardar: function () {
            var self = this, $n = $('#raEstNombre'), $c = $('#raEstClave'), ok = true;
            $('#raEstError').addClass('d-none');
            $n.toggleClass('is-invalid', !$.trim($n.val()));
            $c.toggleClass('is-invalid', !/^[A-Z0-9_]+$/.test($.trim($c.val())));
            if ($n.hasClass('is-invalid')) { $n.trigger('focus'); ok = false; } else if ($c.hasClass('is-invalid')) { $c.trigger('focus'); ok = false; }
            if (!ok) { return; }
            var datos = {
                IdEstructura: this.id, NombreEstructura: $.trim($n.val()), ClaveEstructura: $.trim($c.val()),
                Posicion: U.entero($('#raEstOrden').val(), 0), Activo: $('#raEstActiva').is(':checked')
            };
            var $btn = $('#raEstGuardar').prop('disabled', true);
            RE.api.llamar('GuardarEstructura', 'POST', { datos: datos }, function (d, resp) {
                regresar(self.urlLista, resp.Mensaje, d.Id);
            }, function (resp) {
                $btn.prop('disabled', false);
                mostrarError($('#raEstError'), resp);
            });
        }
    };

    // ======================================================================
    // Formulario de puesto
    // ======================================================================
    RE.puestoForm = {
        iniciar: function () {
            var $r = $('#raPuestoForm');
            if (!$r.length) { return; }
            RE.api.iniciar($r.attr('data-url-base'));
            this.id = idUrl($r.attr('data-id'));
            this.idEstructura = idUrl($r.attr('data-estructura'));
            this.urlLista = $r.attr('data-url-lista');
            this.actual = null;
            var self = this;
            $('#raPueGuardar').on('click', function () { self.guardar(); });
            $('#raPueNivel').on('change', function () { self.pintarAlcances(null, true); });
            $('#raPueActivo, #raPueEstructura').on('change', function () { self.aviso(); });
            $('#raPueClave').on('input', function () { self.aviso(); });
            $('#raPuestoForm input').on('keydown', function (ev) { if (ev.which === 13) { self.guardar(); } });

            $('#raPueGuardar').prop('disabled', true);
            RE.api.llamar('Lista', 'GET', null, function (d) {
                self.datos = d;
                if (self.id) {
                    for (var i = 0; i < d.Puestos.length; i++) { if (d.Puestos[i].IdEstructuraPuesto === self.id) { self.actual = d.Puestos[i]; } }
                    if (!self.actual) { mostrarError($('#raPueError'), { Mensaje: 'El puesto ya no existe.' }); return; }
                    self.idEstructura = self.actual.IdEstructura;
                }
                self.pintarCatalogos();
                if (self.actual) {
                    var p = self.actual;
                    $('#raPueNombre').val(p.NombrePuesto);
                    $('#raPueClave').val(p.ClavePuesto);
                    $('#raPueNivel').val(p.IdNivel);
                    $('#raPueOrden').val(p.Posicion);
                    $('#raPueActivo').prop('checked', p.Activo);
                    self.pintarAlcances(p.Alcance);
                } else {
                    $('#raPueOrden').val(self.siguienteOrden());
                    self.pintarAlcances(null);
                    $('#raPueNombre').trigger('focus');
                }
                $('#raPueGuardar').prop('disabled', false);
                self.aviso();
            });
        },

        pintarCatalogos: function () {
            var $e = $('#raPueEstructura').empty(), $n = $('#raPueNivel').empty(), d = this.datos, i;
            for (i = 0; i < d.Estructuras.length; i++) {
                var e = d.Estructuras[i];
                if (!e.Activo && e.IdEstructura !== this.idEstructura) { continue; }
                $e.append($('<option></option>').val(e.IdEstructura).text(e.NombreEstructura + (e.Activo ? '' : ' (inactiva)')));
            }
            if (this.idEstructura) { $e.val(this.idEstructura); }
            for (i = 0; i < d.Niveles.length; i++) {
                $n.append($('<option></option>').val(d.Niveles[i].IdNivel).text(d.Niveles[i].ClaveNivel).attr('data-orden', d.Niveles[i].Orden));
            }
            $n.val(d.Niveles.length ? d.Niveles[d.Niveles.length - 1].IdNivel : '');
        },

        siguienteOrden: function () {
            var max = 0, id = U.entero($('#raPueEstructura').val(), 0), p = this.datos.Puestos;
            for (var i = 0; i < p.length; i++) { if (p[i].IdEstructura === id && p[i].Posicion > max) { max = p[i].Posicion; } }
            return max + 10;
        },

        /** Solo alcances iguales o más reducidos que el nivel del puesto. */
        pintarAlcances: function (elegido, porNivel) {
            var $a = $('#raPueAlcance'), previo = porNivel ? null : (elegido || $a.val());
            var orden = U.entero($('#raPueNivel option:selected').attr('data-orden'), 1);
            $a.empty();
            for (var i = 0; i < ALCANCES.length; i++) {
                if (ALCANCES[i].orden < orden) { continue; }
                $a.append($('<option></option>').val(ALCANCES[i].clave).text(ALCANCES[i].opcion));
            }
            if (previo && $a.find('option[value="' + previo + '"]').length) { $a.val(previo); }
            else { $a.val(orden >= 4 ? 'PROPIO' : $a.find('option').first().val()); }
        },

        aviso: function () {
            var p = this.actual, textos = [];
            if (p && p.Empleados) {
                if (p.Activo && !$('#raPueActivo').is(':checked')) {
                    textos.push('Al desactivarlo, sus ' + p.Empleados + ' empleado(s) de la plantilla vigente ya no podrán entrar a Radar con este puesto.');
                }
                if (U.entero($('#raPueClave').val(), 0) !== p.ClavePuesto || U.entero($('#raPueEstructura').val(), 0) !== p.IdEstructura) {
                    textos.push('Este puesto tiene ' + p.Empleados + ' empleado(s): no se puede cambiar la clave ni la estructura.');
                }
            }
            $('#raPueAviso').toggleClass('d-none', !textos.length).text(textos.join(' '));
        },

        guardar: function () {
            var self = this, $n = $('#raPueNombre'), $c = $('#raPueClave');
            $('#raPueError').addClass('d-none');
            var clave = U.entero($c.val(), 0);
            $n.toggleClass('is-invalid', !$.trim($n.val()));
            $c.toggleClass('is-invalid', !(clave > 0));
            if ($n.hasClass('is-invalid')) { $n.trigger('focus'); return; }
            if ($c.hasClass('is-invalid')) { $c.trigger('focus'); return; }
            var datos = {
                IdEstructuraPuesto: this.id, IdEstructura: U.entero($('#raPueEstructura').val(), 0),
                NombrePuesto: $.trim($n.val()), ClavePuesto: clave, IdNivel: U.entero($('#raPueNivel').val(), 0),
                Posicion: U.entero($('#raPueOrden').val(), 0), Alcance: $('#raPueAlcance').val(),
                Activo: $('#raPueActivo').is(':checked')
            };
            var $btn = $('#raPueGuardar').prop('disabled', true);
            RE.api.llamar('GuardarPuesto', 'POST', { datos: datos }, function (d, resp) {
                regresar(self.urlLista, resp.Mensaje, datos.IdEstructura);
            }, function (resp) {
                $btn.prop('disabled', false);
                mostrarError($('#raPueError'), resp);
            });
        }
    };

    $(function () {
        RE.estructuras.iniciar();
        RE.estructuraForm.iniciar();
        RE.puestoForm.iniciar();
    });
})(RadarEditor, jQuery);
