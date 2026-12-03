/* ==========================================================================
   RADAR · P8 · Roles y accesos (3a, 3b). ES5 + jQuery.
   ========================================================================== */
(function (RE, $) {
    'use strict';

    var U = RE.util;
    var ICONO = { ADMIN: 'bi-shield-lock', STAFF: 'bi-pencil-square', GESTOR: 'bi-collection' };

    RE.roles = {
        cat: null,
        lista: [],
        rol: null,

        iniciar: function () {
            var $r = $('#raRoles');
            if (!$r.length) { return; }
            RE.api.iniciar($r.attr('data-url-base'));
            var self = this;
            $('#raNuevoRol, #raRolCancelar').on('click', function () { self.limpiar(); $('#raRolUsuario').trigger('focus'); });
            $('#raRolOpciones').on('click', '.ra-rol-tarjeta', function () { self.elegirRol($(this).attr('data-rol')); });
            $('#raRolGuardar').on('click', function () { self.guardar(); });
            $('#raRolInactivos').on('change', function () { self.cargar(); });
            $('#raRolBuscar').on('input', function () { self.pintar(); });
            $('#raRolGruposBuscar').on('input', function () {
                var q = $.trim($(this).val()).toLowerCase();
                $('#raRolGrupos .form-check').each(function () { $(this).toggle($(this).text().toLowerCase().indexOf(q) >= 0); });
            });
            $('#raRolesTabla').on('click', '.ra-rol-editar', function () { self.editar(parseInt($(this).attr('data-id'), 10)); })
                .on('click', '.ra-rol-activar', function () { self.activar(parseInt($(this).attr('data-id'), 10), $(this).attr('data-activo') === '1'); });

            RE.api.llamar('Catalogos', 'GET', null, function (c) {
                self.cat = c;
                self.pintarOpciones();
                self.limpiar();
                self.cargar();
            });
        },

        pintarOpciones: function () {
            var $t = $('#raRolesTarjetas').empty(), $o = $('#raRolOpciones').empty();
            for (var i = 0; i < this.cat.Roles.length; i++) {
                var r = this.cat.Roles[i];
                $t.append('<div class="col-md-4"><div class="ra-tarjeta h-100"><div class="fw-semibold mb-1"><i class="bi ' + ICONO[r.Clave] + ' text-radar me-1"></i>' +
                    U.escapar(r.Nombre) + ' <span class="ra-detalle" data-cuenta="' + r.Clave + '"></span></div><div class="ra-detalle">' + U.escapar(r.Descripcion) + '</div></div></div>');
                $o.append('<div class="col-sm-4"><div class="ra-rol-tarjeta" role="button" tabindex="0" data-rol="' + r.Clave + '"><div class="fw-semibold small"><i class="bi ' +
                    ICONO[r.Clave] + ' me-1"></i>' + U.escapar(r.Nombre) + '</div></div></div>');
            }
            var $g = $('#raRolGrupos').empty(), vista = null;
            for (var j = 0; j < this.cat.Grupos.length; j++) {
                var g = this.cat.Grupos[j];
                if (!g.Activo) { continue; }
                if (g.Vista !== vista) { vista = g.Vista; $g.append($('<div class="ra-subtitulo mt-1"></div>').text(vista)); }
                $g.append('<div class="form-check"><input class="form-check-input" type="checkbox" value="' + g.IdGrupo + '" id="raG' + g.IdGrupo +
                    '"><label class="form-check-label small" for="raG' + g.IdGrupo + '">' + U.escapar(g.Seccion) + ' › <strong>' + U.escapar(g.Nombre) + '</strong></label></div>');
            }
        },

        elegirRol: function (clave) {
            this.rol = clave;
            $('#raRolOpciones .ra-rol-tarjeta').removeClass('ra-sel').filter('[data-rol="' + clave + '"]').addClass('ra-sel');
            $('#raRolGruposWrap').toggleClass('d-none', clave !== 'GESTOR');
        },

        cargar: function () {
            var self = this;
            RE.api.llamar('Lista', 'GET', { soloActivos: !$('#raRolInactivos').is(':checked') }, function (l) {
                self.lista = l;
                self.pintar();
            });
        },

        pintar: function () {
            var $tb = $('#raRolesTabla tbody').empty(), q = $.trim($('#raRolBuscar').val()).toLowerCase(), cuenta = {};
            for (var i = 0; i < this.lista.length; i++) {
                var u = this.lista[i];
                if (u.Activo) { cuenta[u.ClaveRol] = (cuenta[u.ClaveRol] || 0) + 1; }
                var texto = (u.Usuario + ' ' + (u.Nombre || '') + ' ' + (u.Grupos || '') + ' ' + u.NombreRol).toLowerCase();
                if (q && texto.indexOf(q) < 0) { continue; }
                var $tr = $('<tr></tr>').toggleClass('text-secondary', !u.Activo);
                $tr.append($('<td></td>').append($('<div class="fw-semibold"></div>').text(u.Usuario)).append($('<div class="ra-detalle"></div>').text(u.Nombre || '')));
                $tr.append('<td><i class="bi ' + ICONO[u.ClaveRol] + ' text-radar me-1"></i>' + U.escapar(u.NombreRol) + '</td>');
                $tr.append($('<td class="small"></td>').text(u.ClaveRol === 'GESTOR' ? (u.Grupos || '(ninguno)') : 'Todos'));
                $tr.append($('<td class="small text-nowrap"></td>').text(U.formatoFecha(u.FecIni).substring(0, 10) + ' – ' +
                    (u.FecFin && U.formatoFecha(u.FecFin).indexOf('2999') < 0 ? U.formatoFecha(u.FecFin).substring(0, 10) : 'sin fin')));
                $tr.append('<td>' + (u.Activo ? '<span class="badge text-bg-success">Activo</span>' : '<span class="badge text-bg-secondary">Inactivo</span>') + '</td>');
                $tr.append($('<td class="text-end"></td>').append($('<div class="ra-iconos"></div>')
                    .append($('<button type="button" class="ra-ico ra-rol-editar" title="Editar"><i class="bi bi-pencil"></i></button>')
                        .attr('data-id', u.IdUsuarioRol).attr('aria-label', 'Editar el rol de ' + u.Usuario))
                    .append($('<button type="button" class="ra-ico ra-rol-activar"></button>')
                        .addClass(u.Activo ? 'ra-ico-rojo' : 'ra-ico-verde')
                        .attr('data-id', u.IdUsuarioRol).attr('data-activo', u.Activo ? '0' : '1')
                        .attr('title', u.Activo ? 'Desactivar' : 'Activar').attr('aria-label', (u.Activo ? 'Desactivar' : 'Activar') + ' el rol de ' + u.Usuario)
                        .html('<i class="bi ' + (u.Activo ? 'bi-person-dash' : 'bi-person-check') + '"></i>'))));
                $tb.append($tr);
            }
            if (!$tb.children().length) { $tb.append('<tr><td colspan="6" class="text-center text-secondary py-3">Sin personas con rol.</td></tr>'); }
            $('[data-cuenta]').each(function () { var n = cuenta[$(this).attr('data-cuenta')] || 0; $(this).text('· ' + n + ' persona(s)'); });
        },

        limpiar: function () {
            $('#raRolFormTitulo').text('Asignar rol');
            $('#raRolId, #raRolUsuario, #raRolNombre, #raRolComentario, #raRolFin').val('');
            $('#raRolIni').val(new Date().toISOString().substring(0, 10));
            $('#raRolGrupos input').prop('checked', false);
            $('#raRolForm .is-invalid').removeClass('is-invalid');
            this.elegirRol('STAFF');
        },

        editar: function (id) {
            var u = null;
            for (var i = 0; i < this.lista.length; i++) { if (this.lista[i].IdUsuarioRol === id) { u = this.lista[i]; } }
            if (!u) { return; }
            this.limpiar();
            $('#raRolFormTitulo').text('Editar rol de ' + u.Usuario);
            $('#raRolId').val(u.IdUsuarioRol);
            $('#raRolUsuario').val(u.Usuario);
            $('#raRolNombre').val(u.Nombre || '');
            $('#raRolComentario').val(u.Comentario || '');
            $('#raRolIni').val(this.iso(u.FecIni));
            var fin = this.iso(u.FecFin);
            $('#raRolFin').val(fin.indexOf('2999') === 0 ? '' : fin);
            this.elegirRol(u.ClaveRol);
            for (var j = 0; j < (u.IdsGrupos || []).length; j++) { $('#raG' + u.IdsGrupos[j]).prop('checked', true); }
            $('#raRolForm')[0].scrollIntoView({ behavior: 'smooth', block: 'start' });
        },

        iso: function (v) {
            var d = U.fecha(v);
            if (!d) { return ''; }
            return d.getFullYear() + '-' + U.dosDigitos(d.getMonth() + 1) + '-' + U.dosDigitos(d.getDate());
        },

        guardar: function () {
            var self = this, $u = $('#raRolUsuario'), grupos = [];
            $('#raRolGrupos input:checked').each(function () { grupos.push(parseInt($(this).val(), 10)); });
            $u.toggleClass('is-invalid', !$.trim($u.val()));
            if (!$.trim($u.val())) { $u.trigger('focus'); return; }
            if (this.rol === 'GESTOR' && !grupos.length) { U.toast('Elige al menos un grupo de noticias para el gestor.', 'aviso'); return; }
            var datos = {
                IdUsuarioRol: $('#raRolId').val() ? parseInt($('#raRolId').val(), 10) : null,
                Usuario: $.trim($u.val()), Nombre: $.trim($('#raRolNombre').val()), ClaveRol: this.rol,
                IdsGrupos: grupos, Comentario: $.trim($('#raRolComentario').val()),
                FecIni: $('#raRolIni').val() || null, FecFin: $('#raRolFin').val() || null
            };
            RE.api.llamar('Guardar', 'POST', { datos: datos }, function (d, resp) {
                U.toast(resp.Mensaje, 'ok');
                self.limpiar();
                self.cargar();
            });
        },

        activar: function (id, activo) {
            var self = this;
            RE.api.llamar('Activar', 'POST', { id: id, activo: activo }, function (d, resp) {
                U.toast(resp.Mensaje, 'ok');
                self.cargar();
            });
        }
    };

    $(function () { RE.roles.iniciar(); });
})(RadarEditor, jQuery);
