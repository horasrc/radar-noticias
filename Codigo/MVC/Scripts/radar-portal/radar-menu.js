/*
 * RADAR · Menús, acordeones, paneles y modales que no dependen del data-API de Bootstrap.
 *
 * El layout del portal carga ~/Scripts/bootstrap.js (5.2.3) SIN Popper: con data-bs-toggle="dropdown"
 * los menús no abren ("Bootstrap's dropdowns require Popper"). Otros layouts cargan Bootstrap dos
 * veces y cada copia atiende el mismo clic (el menú se abre y se cierra). Por eso RADAR usa
 * data-ra-toggle en lugar de data-bs-toggle:
 *
 *   data-ra-toggle="dropdown"   menú .dropdown-menu hermano (data-bs-auto-close="outside" se respeta)
 *   data-ra-toggle="collapse"   data-bs-target="#id" (con data-bs-parent en el colapsable para acordeón)
 *   data-ra-toggle="offcanvas"  data-bs-target="#id"
 *   data-ra-toggle="modal"      data-bs-target="#id"
 *
 * El menú dispara los mismos eventos que Bootstrap (show/shown/hide/hidden.bs.dropdown)
 * sobre el botón; burbujean hasta el .dropdown. API: RadarMenu.abrir(boton),
 * RadarMenu.cerrar(boton), RadarMenu.cerrarTodos().
 *
 * ES5. Se registra una sola vez aunque la página cargue el archivo en dos bundles.
 */
(function ($) {
    'use strict';
    if (!$ || window.RadarMenu) { return; }

    var SEL = '[data-ra-toggle="dropdown"]';

    function menuDe($b) {
        var $m = $b.siblings('.dropdown-menu').first();
        if (!$m.length) { $m = $b.closest('.dropdown, .dropup, .btn-group, .input-group').find('.dropdown-menu').first(); }
        return $m;
    }

    function evento($b, tipo) {
        var e = $.Event(tipo + '.bs.dropdown', { relatedTarget: $b[0] });
        $b.trigger(e);
        return !e.isDefaultPrevented();
    }

    var M = window.RadarMenu = {
        abierto: function (boton) { return $(boton).hasClass('show'); },

        abrir: function (boton) {
            var $b = $(boton);
            if (!$b.length || $b.hasClass('show') || $b.is(':disabled, .disabled')) { return; }
            M.cerrarTodos($b[0]);
            var $m = menuDe($b);
            if (!$m.length || !evento($b, 'show')) { return; }
            // data-bs-popper="static": Bootstrap lo coloca abajo del botón (y a la derecha con dropdown-menu-end) sin Popper
            $m.attr('data-bs-popper', 'static').addClass('show');
            $b.addClass('show').attr('aria-expanded', 'true');
            evento($b, 'shown');
        },

        cerrar: function (boton) {
            var $b = $(boton);
            if (!$b.hasClass('show')) { return; }
            if (!evento($b, 'hide')) { return; }
            menuDe($b).removeClass('show');
            $b.removeClass('show').attr('aria-expanded', 'false');
            evento($b, 'hidden');
        },

        alternar: function (boton) {
            if (M.abierto(boton)) { M.cerrar(boton); } else { M.abrir(boton); }
        },

        cerrarTodos: function (excepto) {
            $(SEL + '.show').each(function () { if (this !== excepto) { M.cerrar(this); } });
        }
    };

    function objetivo(el) {
        var s = $(el).attr('data-bs-target') || $(el).attr('href');
        return s && s.charAt(0) === '#' ? document.getElementById(s.substring(1)) : null;
    }

    // Acordeón: los botones de RADAR no los conoce Bootstrap, así que aquí se actualizan
    function marcarBotones(colapsable, abierto) {
        if (!colapsable || !colapsable.id) { return; }
        $('[data-ra-toggle="collapse"][data-bs-target="#' + colapsable.id + '"]')
            .toggleClass('collapsed', !abierto).attr('aria-expanded', abierto ? 'true' : 'false');
    }

    $(document)
        .on('click', SEL, function (e) {
            e.preventDefault();
            M.alternar(this);
        })
        .on('click', '[data-ra-toggle="collapse"]', function (e) {
            e.preventDefault();
            var t = objetivo(this);
            if (t && window.bootstrap) { bootstrap.Collapse.getOrCreateInstance(t, { toggle: false }).toggle(); }
        })
        .on('click', '[data-ra-toggle="offcanvas"]', function (e) {
            e.preventDefault();
            var t = objetivo(this);
            if (t && window.bootstrap) { bootstrap.Offcanvas.getOrCreateInstance(t).toggle(this); }
        })
        .on('click', '[data-ra-toggle="modal"]', function (e) {
            e.preventDefault();
            var t = objetivo(this);
            if (t && window.bootstrap) { bootstrap.Modal.getOrCreateInstance(t).toggle(this); }
        })
        .on('show.bs.collapse', '.collapse', function (e) { if (e.target === this) { marcarBotones(this, true); } })
        .on('hide.bs.collapse', '.collapse', function (e) { if (e.target === this) { marcarBotones(this, false); } })
        // Clic fuera: cierra los menús abiertos. Dentro del menú se cierra al elegir una
        // opción, salvo en campos de formulario o con data-bs-auto-close="outside".
        .on('click', function (e) {
            $(SEL + '.show').each(function () {
                var $b = $(this), $m = menuDe($b);
                if ($b[0] === e.target || $.contains($b[0], e.target)) { return; }
                if ($m[0] && ($m[0] === e.target || $.contains($m[0], e.target))) {
                    if ($b.attr('data-bs-auto-close') === 'outside' || $b.attr('data-bs-auto-close') === 'false') { return; }
                    if (/input|select|option|textarea|form|label/i.test(e.target.tagName)) { return; }
                }
                M.cerrar(this);
            });
        })
        .on('keydown', function (e) {
            if (e.which === 27 && $(SEL + '.show').length) {
                var $abierto = $(SEL + '.show').last();
                M.cerrarTodos();
                $abierto.trigger('focus');
                e.stopPropagation();
            }
        });
})(window.jQuery);
