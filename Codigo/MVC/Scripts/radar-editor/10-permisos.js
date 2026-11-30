/* ==========================================================================
   RADAR · P5 · Permisos de emulación (sección 10.8)
   Requiere 01-nucleo.js y 02-api.js. JavaScript ES5 + jQuery 3.7.1.
   ========================================================================== */

(function (RE, $) {
    'use strict';

    var U = RE.util;

    // ----------------------------------------------------------------------
    // Buscador de personas reutilizable (.re-buscador con data-destino)
    //   - Desde 3 caracteres busca en la plantilla vigente.
    //   - Si se escribe un registro (5 a 9 dígitos) se acepta aunque no esté en
    //     la plantilla (p. ej., un analista fuera de ella).
    // ----------------------------------------------------------------------
    RE.buscadorPersonas = {
        iniciar: function ($raiz, accion) {
            $raiz.find('.re-buscador').each(function () {
                var $b = $(this), $txt = $b.find('.re-buscador-texto'), $menu = $b.find('.dropdown-menu');
                var $destino = $($b.attr('data-destino'));
                var $elegido = $b.nextAll('.re-buscador-elegido').first();
                var temporizador = null;

                function elegir(registro, texto) {
                    $destino.val(registro).trigger('change');
                    $elegido.text(texto || '');
                    $menu.removeClass('show');
                }

                $txt.on('input', function () {
                    var t = $.trim($txt.val());
                    window.clearTimeout(temporizador);
                    if (/^\d{5,9}$/.test(t)) {
                        elegir(t, 'Registro ' + t);
                    } else {
                        $destino.val('');
                        $elegido.text('');
                    }
                    if (t.length < 3) { $menu.removeClass('show'); return; }
                    temporizador = window.setTimeout(function () {
                        RE.api.llamar(accion, 'GET', { texto: t }, function (lista) {
                            $menu.empty();
                            if (!lista.length) {
                                $menu.append('<span class="dropdown-item-text small text-secondary">Sin resultados en la plantilla vigente.</span>');
                            }
                            for (var i = 0; i < lista.length; i++) {
                                var p = lista[i];
                                var detalle = p.NombreEstructura + ' · ' + (p.NombrePuesto || p.ClavePuesto) + (p.Sucursal ? ' · ' + p.Sucursal : '');
                                $menu.append($('<a href="#" class="dropdown-item"></a>')
                                    .attr({ 'data-registro': p.Registro, 'data-texto': p.Nombre + ' (' + p.Registro + ')' })
                                    .append($('<strong></strong>').text(p.Nombre))
                                    .append(document.createTextNode(' · ' + p.Registro))
                                    .append($('<small class="d-block text-secondary"></small>').text(detalle)));
                            }
                            $menu.addClass('show');
                        });
                    }, 250);
                });
                $menu.on('click', '.dropdown-item', function (e) {
                    e.preventDefault();
                    elegir($(this).attr('data-registro'), $(this).attr('data-texto'));
                    $txt.val($(this).attr('data-texto'));
                });
                $(document).on('mousedown', function (e) {
                    if (!$(e.target).closest($b).length) { $menu.removeClass('show'); }
                });
            });
        },

        limpiar: function ($raiz) {
            $raiz.find('.re-buscador-texto').val('');
            $raiz.find('.re-buscador-elegido').text('');
            $raiz.find('.re-buscador').each(function () { $($(this).attr('data-destino')).val(''); });
        }
    };

    // ----------------------------------------------------------------------
    RE.permisos = {
        cat: null,
        paso: 1,

        iniciar: function () {
            var self = this, $c = $('#rePermisos');
            if (!$c.length) { return; }
            RE.api.iniciar($c.attr('data-url-base'));
            RE.buscadorPersonas.iniciar($c, 'BuscarPersona');

            $('#reFiltroEstado, #reFiltroQuien, #reFiltroEstructura').on('change', function () { self.cargarLista(); });
            $('#reBtnNuevaRegla').on('click', function () { self.abrirRegla(); });
            $('#reBtnProbar').on('click', function () { self.abrirProbar(); });
            $('#reTablaReglas').on('click', '.re-desactivar', function () {
                self.desactivar(U.entero($(this).attr('data-id'), 0), $(this).attr('data-desc'));
            });

            // Asistente de 3 pasos
            $('input[name="QuienTipo"]').on('change', function () {
                var t = $('input[name="QuienTipo"]:checked').val();
                $('.re-quien').addClass('d-none').filter('[data-quien="' + t + '"]').removeClass('d-none');
            });
            $('#reObjEstructura, #reObjNivel').on('change', function () { self.llenarPuestosObjetivo(); });
            $('#reReglaSiguiente').on('click', function () { self.irAPaso(self.paso + 1); });
            $('#reReglaAtras').on('click', function () { self.irAPaso(self.paso - 1); });
            $('#reFormRegla').on('submit', function (e) { e.preventDefault(); self.guardarRegla(); });

            $('#reFormProbar').on('submit', function (e) { e.preventDefault(); self.probar(); });

            // Bitácora
            var hoy = new Date(), hace30 = new Date(hoy.getTime() - 30 * 86400000);
            $('#reBitDesde').val(this.isoFecha(hace30));
            $('#reBitHasta').val(this.isoFecha(hoy));
            $('#reFormBitacora').on('submit', function (e) { e.preventDefault(); self.cargarBitacora(); });
            $('#reBtnTabBitacora').on('shown.bs.tab', function () { self.cargarBitacora(); });

            RE.api.llamar('Catalogos', 'GET', null, function (cat) {
                self.cat = cat;
                self.llenarCatalogos();
                self.cargarLista();
            });
        },

        isoFecha: function (d) {
            return d.getFullYear() + '-' + U.dosDigitos(d.getMonth() + 1) + '-' + U.dosDigitos(d.getDate());
        },

        llenarCatalogos: function () {
            var c = this.cat, i;
            $('.re-sel-estructura').each(function () {
                var $s = $(this);
                for (i = 0; i < c.Estructuras.length; i++) {
                    $s.append($('<option></option>').val(c.Estructuras[i].IdEstructura).text(c.Estructuras[i].NombreEstructura));
                }
            });
            var $ec = $('.re-sel-estructura-clave');
            for (i = 0; i < c.Estructuras.length; i++) {
                $ec.append($('<option></option>').val(c.Estructuras[i].ClaveEstructura).text(c.Estructuras[i].NombreEstructura));
            }
            $('.re-sel-nivel').each(function () {
                for (i = 0; i < c.Niveles.length; i++) {
                    $(this).append($('<option></option>').val(c.Niveles[i].IdNivel).text(c.Niveles[i].NombreNivel));
                }
            });
            // Puestos únicos con sus nombres en cada estructura
            var vistos = {}, lista = [];
            for (i = 0; i < c.Puestos.length; i++) {
                var p = c.Puestos[i];
                if (!vistos[p.ClavePuesto]) { vistos[p.ClavePuesto] = []; lista.push(p.ClavePuesto); }
                if ($.inArray(p.NombrePuesto, vistos[p.ClavePuesto]) < 0) { vistos[p.ClavePuesto].push(p.NombrePuesto); }
            }
            var $pt = $('.re-sel-puesto-todos');
            for (i = 0; i < lista.length; i++) {
                $pt.append($('<option></option>').val(lista[i]).text(lista[i] + ' · ' + vistos[lista[i]].join(' / ')));
            }
            this.llenarPuestosObjetivo();
        },

        llenarPuestosObjetivo: function () {
            var est = U.entero($('#reObjEstructura').val(), 0), niv = U.entero($('#reObjNivel').val(), 0);
            var $s = $('#reObjPuesto'), actual = $s.val(), vistos = {};
            $s.find('option:not(:first)').remove();
            for (var i = 0; i < this.cat.Puestos.length; i++) {
                var p = this.cat.Puestos[i];
                if ((est && p.IdEstructura !== est) || (niv && p.IdNivel !== niv) || vistos[p.ClavePuesto]) { continue; }
                vistos[p.ClavePuesto] = true;
                $s.append($('<option></option>').val(p.ClavePuesto).text(p.ClavePuesto + ' · ' + p.NombrePuesto));
            }
            $s.val(actual);
            if ($s.val() === null) { $s.val(''); }
        },

        // ---------------- Lista ----------------

        cargarLista: function () {
            var $tb = $('#reTablaReglas tbody');
            $tb.html('<tr><td colspan="7" class="text-center text-secondary py-4"><span class="spinner-border spinner-border-sm"></span></td></tr>');
            RE.api.llamar('Lista', 'GET', {
                estado: $('#reFiltroEstado').val(),
                quienTipo: $('#reFiltroQuien').val(),
                idEstructura: $('#reFiltroEstructura').val()
            }, function (lista) {
                $tb.empty();
                if (!lista.length) {
                    $tb.append('<tr><td colspan="7" class="text-center text-secondary py-4">No hay reglas con estos filtros.</td></tr>');
                    return;
                }
                var colores = { Vigente: 'text-bg-success', Programada: 'text-bg-info', Vencida: 'text-bg-secondary', Inactiva: 'text-bg-dark' };
                for (var i = 0; i < lista.length; i++) {
                    var r = lista[i];
                    var fin = U.fecha(r.FecFin), vigencia = U.formatoFecha(r.FecIni).substring(0, 10) + ' – ' +
                        (fin && fin.getFullYear() < 2999 ? U.formatoFecha(r.FecFin).substring(0, 10) : 'sin fin');
                    var $tr = $('<tr></tr>');
                    $tr.append($('<td></td>').append($('<span class="badge"></span>').addClass(colores[r.Estado] || 'text-bg-light').text(r.Estado)));
                    $tr.append($('<td></td>').text(r.QuienDescripcion));
                    $tr.append($('<td></td>').text(r.ObjDescripcion || 'Cualquiera'));
                    $tr.append($('<td class="text-nowrap small"></td>').text(vigencia));
                    $tr.append($('<td class="small"></td>').text(r.Motivo));
                    $tr.append($('<td class="small text-secondary"></td>').text(r.AutorizadoPor));
                    $tr.append($('<td class="text-end"></td>').append(r.Activo
                        ? $('<button type="button" class="btn btn-sm btn-outline-radar re-desactivar"></button>')
                            .attr({ 'data-id': r.IdPermiso, 'data-desc': r.QuienDescripcion }).text('Desactivar')
                        : ''));
                    $tb.append($tr);
                }
            });
        },

        desactivar: function (id, descripcion) {
            var self = this;
            U.confirmar('Desactivar regla', '¿Desactivar la regla de "' + descripcion + '"? Quien esté emulando con ella regresará a su vista.',
                'Desactivar', function () {
                    RE.api.llamar('Desactivar', 'POST', { idPermiso: id }, function (d, resp) {
                        U.toast(resp.Mensaje, 'ok');
                        self.cargarLista();
                    });
                });
        },

        // ---------------- Nueva regla ----------------

        abrirRegla: function () {
            var $f = $('#reFormRegla');
            $f[0].reset();
            RE.buscadorPersonas.limpiar($f);
            $('#reQuienRegistro').prop('checked', true).trigger('change');
            $('#reFecIni').val(this.isoFecha(new Date()));
            $f.find('.re-error-form').addClass('d-none');
            $('#reMotivo').removeClass('is-invalid');
            this.llenarPuestosObjetivo();
            this.irAPaso(1);
            bootstrap.Modal.getOrCreateInstance($('#reModalRegla')[0]).show();
        },

        datosRegla: function () {
            var tipo = $('input[name="QuienTipo"]:checked').val(), valor = null;
            if (tipo === 'registro') { valor = $('#reQuienRegistroValor').val(); }
            if (tipo === 'puesto') { valor = $('#reQuienPuestoValor').val(); }
            if (tipo === 'estructura') { valor = $('#reQuienEstructuraValor').val(); }
            function v(sel) { var x = $.trim($(sel).val()); return x === '' ? null : x; }
            return {
                QuienTipo: tipo,
                QuienValor: valor || null,
                ObjIdEstructura: v('#reObjEstructura'),
                ObjIdNivel: v('#reObjNivel'),
                ObjClavePuesto: v('#reObjPuesto'),
                ObjClaveDivisional: v('#reObjDivisional'),
                ObjClaveSubdireccion: v('#reObjSubdireccion'),
                ObjClaveSucursal: v('#reObjSucursal'),
                ObjRegistro: v('#reObjRegistro'),
                SoloSuLinea: $('#reObjLinea').is(':checked'),
                FecIni: v('#reFecIni'),
                FecFin: v('#reFecFin'),
                Motivo: $.trim($('#reMotivo').val())
            };
        },

        irAPaso: function (n) {
            var $f = $('#reFormRegla'), $err = $f.find('.re-error-form').addClass('d-none');
            if (n > this.paso && this.paso === 1) {
                var d = this.datosRegla();
                if (d.QuienTipo !== 'staff' && !d.QuienValor) {
                    $err.removeClass('d-none').text('Indica a quién se le da el permiso.');
                    return;
                }
            }
            this.paso = U.limitar(n, 1, 3);
            $f.find('.re-paso').addClass('d-none').filter('[data-paso="' + this.paso + '"]').removeClass('d-none');
            var self = this;
            $f.find('.re-pasos li').each(function () {
                var p = U.entero($(this).attr('data-paso'), 0);
                $(this).toggleClass('fw-semibold', p === self.paso)
                    .find('.badge').toggleClass('bg-radar', p <= self.paso).toggleClass('text-bg-light border', p > self.paso);
            });
            $('#reReglaAtras').prop('disabled', this.paso === 1);
            $('#reReglaSiguiente').toggleClass('d-none', this.paso === 3);
            $('#reReglaCrear').toggleClass('d-none', this.paso !== 3);
            if (this.paso === 3) { this.pintarResumen(); }
        },

        pintarResumen: function () {
            var d = this.datosRegla(), quien;
            if (d.QuienTipo === 'staff') { quien = 'Todo el staff'; }
            else if (d.QuienTipo === 'registro') { quien = $('#reQuienRegistroValor').closest('.re-quien').find('.re-buscador-elegido').text() || ('Registro ' + d.QuienValor); }
            else { quien = (d.QuienTipo === 'puesto' ? 'Puesto ' : 'Estructura ') + $('#' + (d.QuienTipo === 'puesto' ? 'reQuienPuestoValor' : 'reQuienEstructuraValor') + ' option:selected').text(); }

            var partes = [];
            if (d.ObjIdEstructura) { partes.push($('#reObjEstructura option:selected').text()); }
            if (d.ObjIdNivel) { partes.push('nivel ' + $('#reObjNivel option:selected').text()); }
            if (d.ObjClavePuesto) { partes.push('puesto ' + $('#reObjPuesto option:selected').text()); }
            if (d.ObjClaveDivisional) { partes.push('divisional ' + d.ObjClaveDivisional); }
            if (d.ObjClaveSubdireccion) { partes.push('subdirección ' + d.ObjClaveSubdireccion); }
            if (d.ObjClaveSucursal) { partes.push('sucursal ' + d.ObjClaveSucursal); }
            if (d.ObjRegistro) { partes.push($('#reObjRegistro').closest('.re-paso').find('.re-buscador-elegido').text() || ('registro ' + d.ObjRegistro)); }
            if (d.SoloSuLinea) { partes.push('solo su línea'); }

            $('#reResumenRegla').empty()
                .append($('<strong></strong>').text(quien))
                .append(document.createTextNode(' podrá ver como: '))
                .append($('<strong></strong>').text(partes.length ? partes.join(' · ') : 'cualquier persona'))
                .append(document.createTextNode('.'));
        },

        guardarRegla: function () {
            var self = this, d = this.datosRegla(), $f = $('#reFormRegla');
            if (!d.Motivo) { $('#reMotivo').addClass('is-invalid').trigger('focus'); return; }
            $('#reMotivo').removeClass('is-invalid');
            var $btn = $('#reReglaCrear').prop('disabled', true);
            RE.api.llamar('Guardar', 'POST', d, function (id, resp) {
                $btn.prop('disabled', false);
                bootstrap.Modal.getOrCreateInstance($('#reModalRegla')[0]).hide();
                U.toast(resp.Mensaje, 'ok');
                self.cargarLista();
            }, function (resp) {
                $btn.prop('disabled', false);
                $f.find('.re-error-form').removeClass('d-none').text(resp.Mensaje);
            });
        },

        // ---------------- Probar ----------------

        abrirProbar: function () {
            var $f = $('#reFormProbar');
            RE.buscadorPersonas.limpiar($f);
            $('#reResultadoProbar').empty();
            bootstrap.Modal.getOrCreateInstance($('#reModalProbar')[0]).show();
        },

        probar: function () {
            var real = U.entero($('#reProbarReal').val(), 0), emulado = U.entero($('#reProbarEmulado').val(), 0);
            var $r = $('#reResultadoProbar');
            if (!real || !emulado) {
                $r.html('<div class="alert alert-warning small mb-0">Elige a las dos personas.</div>');
                return;
            }
            RE.api.llamar('Probar', 'GET', { registroReal: real, registroEmulado: emulado }, function (d) {
                var $a = $('<div class="alert small mb-0"></div>').addClass(d.Permitido ? 'alert-success' : 'alert-secondary');
                $a.append($('<strong></strong>').text(d.Permitido ? 'Sí' : 'No')).append(document.createTextNode(' · ' + d.Mensaje));
                if (d.Reglas && d.Reglas.length) {
                    var $ul = $('<ul class="mb-0 mt-1"></ul>');
                    for (var i = 0; i < d.Reglas.length; i++) {
                        $ul.append($('<li></li>').text('Regla ' + d.Reglas[i].IdPermiso + ' (' + d.Reglas[i].NombreEstructura + '): ' + d.Reglas[i].Motivo));
                    }
                    $a.append($ul);
                }
                $r.empty().append($a);
            });
        },

        // ---------------- Bitácora ----------------

        filtrosBitacora: function () {
            return {
                desde: $('#reBitDesde').val(),
                hasta: $('#reBitHasta').val(),
                real: $.trim($('#reBitReal').val()),
                registroEmulado: $.trim($('#reBitEmulado').val())
            };
        },

        cargarBitacora: function () {
            var f = this.filtrosBitacora(), $tb = $('#reTablaBitacora tbody');
            $('#reBitCsv').attr('href', RE.api.base + 'BitacoraCsv?' + $.param(f));
            $tb.html('<tr><td colspan="8" class="text-center text-secondary py-4"><span class="spinner-border spinner-border-sm"></span></td></tr>');
            RE.api.llamar('Bitacora', 'GET', f, function (lista) {
                $tb.empty();
                if (!lista.length) {
                    $tb.append('<tr><td colspan="8" class="text-center text-secondary py-4">Sin registros en estas fechas.</td></tr>');
                    return;
                }
                for (var i = 0; i < lista.length; i++) {
                    var b = lista[i], min = Math.floor(b.Segundos / 60);
                    var $tr = $('<tr></tr>');
                    $tr.append($('<td class="text-nowrap small"></td>').text(U.formatoFecha(b.FecInicio)));
                    $tr.append($('<td class="small"></td>').text(b.FecFin ? (min ? min + ' min' : b.Segundos + ' s') : 'en curso'));
                    $tr.append($('<td class="small"></td>').text((b.NombreReal || b.UsuarioReal) + (b.RegistroReal ? ' (' + b.RegistroReal + ')' : '') + (b.EsAdministrador ? ' · admin' : '')));
                    $tr.append($('<td class="small"></td>').text((b.NombreEmulado || '') + ' (' + b.RegistroEmulado + ')'));
                    $tr.append($('<td class="small"></td>').text(b.NombreEstructura || ''));
                    $tr.append($('<td class="small"></td>').text(b.IdPermiso || (b.EsAdministrador ? 'D12' : '')));
                    $tr.append($('<td class="small"></td>').text(b.Origen === 'vista_previa' ? 'Vista previa' : 'Portal'));
                    $tr.append($('<td class="small text-secondary"></td>').text(b.MotivoFin || ''));
                    $tb.append($tr);
                }
            });
        }
    };

    $(function () { RE.permisos.iniciar(); });
})(RadarEditor, jQuery);
