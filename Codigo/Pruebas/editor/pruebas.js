/* Escenario de prueba del editor: simula mouse y teclado y deja resultados en #resultados. */
(function (RE, $) {
    var E = RE.estado, res = [], errores = [];
    window.onerror = function (m, f, l) { errores.push(m + ' @' + (f || '').split('/').pop() + ':' + l); };

    function ok(cond, txt) { res.push((cond ? 'OK    ' : 'FALLO ') + txt); }
    function centro(el) { var r = el.getBoundingClientRect(); return { x: r.left + r.width / 2, y: r.top + r.height / 2 }; }
    function ev(tipo, target, x, y, extra) {
        var o = $.extend({ which: 1, button: 0, clientX: x, clientY: y, pageX: x + window.pageXOffset, pageY: y + window.pageYOffset }, extra || {});
        $(target).trigger($.Event(tipo, o));
    }
    function arrastrar(el, x, y) {
        var c = centro(el);
        ev('mousedown', el, c.x, c.y);
        ev('mousemove', document, c.x + 10, c.y + 10);
        ev('mousemove', document, x, y);
        ev('mousemove', document, x, y);
        ev('mouseup', document, x, y);
    }
    function tecla(code) { $(document.body).trigger($.Event('keydown', { which: code, keyCode: code })); }
    function item(nivel, nombre) {
        return $('#rePaleta .re-paleta-item[data-nivel="' + nivel + '"]').filter(function () {
            return $(this).clone().children('.badge, .re-sub').remove().end().text().replace(/^\s+|\s+$/g, '').indexOf(nombre) === 0;
        }).first();
    }
    function grid(zona) { return $('#reLienzo .re-zona[data-zona="' + zona + '"] .re-grid')[0]; }
    function puntoEn(zona, col, filaY) {
        var r = grid(zona).getBoundingClientRect();
        return { x: r.left + (r.width / 12) * (col - 0.5), y: r.top + (filaY || 20) };
    }
    function bloquePorNombre(n) { return RE.util.buscar(E.bloques, function (b) { return E.nombre(b) === n; }); }
    function el(b) { return RE.lienzo.elementoDe(b.IdBloque)[0]; }

    var pasos = [
        function () {
            ok(E.paleta.Tipos.length === 6, 'paleta cargada: ' + E.paleta.Tipos.length + ' tipos, ' + E.paleta.Elementos.length + ' elementos');
            ok($('#reContador').text() === '0 / 20 bloques', 'contador inicial: ' + $('#reContador').text());
            ok($('#reMigas li').length === 1 && $('#reMigas li').text() === 'Inicio', 'migas en la raíz');
            ok(item('grupo', 'Grupo General').hasClass('re-deshabilitado'), 'RN-05: los grupos no se pueden poner en la raíz');
            ok(!item('seccion', 'Indicadores').hasClass('re-deshabilitado'), 'la sección Indicadores está disponible en la raíz');
        },
        function () {   // arrastrar de la paleta a "arriba"
            var p = puntoEn('arriba', 1);
            arrastrar(item('seccion', 'Indicadores')[0], p.x, p.y);
        },
        function () {
            var b = bloquePorNombre('Indicadores');
            ok(!!b && b.Zona === 'arriba' && b.ColumnaInicio === 1 && b.Ancho === 12 && b.FilaInicio === 1, 'arrastre desde la paleta: Indicadores en arriba, col 1, ancho 12');
            ok(E.sucio && !$('#reBtnGuardar').prop('disabled'), 'queda "sin guardar" y el botón Guardar se activa');
            ok(item('seccion', 'Indicadores').hasClass('re-deshabilitado'), 'RN-06: Indicadores queda "en uso" en la paleta');
            // clic sin arrastre: zona por defecto
            item('seccion', 'Centro de Herramientas').trigger('click');
            item('seccion', 'Accesos Rápidos').trigger('click');
        },
        function () {
            var a = bloquePorNombre('Centro de Herramientas'), b = bloquePorNombre('Accesos Rápidos');
            ok(a && a.Zona === 'centro' && a.FilaInicio === 1, 'clic en la paleta agrega en la zona por defecto (centro, fila 1)');
            ok(b && b.Zona === 'centro' && b.FilaInicio === 2, 'RN-04: el segundo bloque se recorre a la fila 2');
            var p = puntoEn('centro', 1, grid('centro').getBoundingClientRect().height - 12);
            arrastrar(item('vista', 'Vista Mis Oportunidades')[0], p.x, p.y);  // franja libre al final -> fila nueva
        },
        function () {
            var v = bloquePorNombre('Vista Mis Oportunidades');
            ok(v && v.Zona === 'centro' && v.FilaInicio === 3, 'soltar debajo de la última fila crea la fila 3 (fila ' + (v && v.FilaInicio) + ')');
            // mover Accesos rápidos a "abajo"
            var b = bloquePorNombre('Accesos Rápidos'), p = puntoEn('abajo', 1);
            var cab = $(el(b)).find('.re-bloque-titulo')[0];
            arrastrar(cab, p.x, p.y);
        },
        function () {
            var b = bloquePorNombre('Accesos Rápidos');
            ok(b.Zona === 'abajo' && b.FilaInicio === 1, 'mover un bloque a la zona abajo');
            // redimensionar Centro de Herramientas a la mitad
            var a = bloquePorNombre('Centro de Herramientas'), $e = $(el(a)), m = $e.find('.re-manija')[0];
            var c = centro(m), ancho = el(a).getBoundingClientRect().width;
            ev('mousedown', m, c.x, c.y);
            ev('mousemove', document, c.x - ancho / 2, c.y);
            ev('mouseup', document, c.x - ancho / 2, c.y);
        },
        function () {
            var a = bloquePorNombre('Centro de Herramientas');
            ok(a.Ancho === 6 && a.AltoPx === null, 'redimensionar: ancho 12 -> ' + a.Ancho + ' columnas, alto automático');
            // teclado: flecha derecha mueve una columna
            RE.lienzo.seleccionar({ tipo: 'bloque', id: a.IdBloque });
            tecla(39); tecla(39);
            ok(a.ColumnaInicio === 3, 'flecha derecha x2: columna ' + a.ColumnaInicio);
            for (var i = 0; i < 10; i++) { tecla(39); }
            ok(a.ColumnaInicio === 7 && a.ColumnaInicio + a.Ancho - 1 === 12, 'RN-03: no se sale de la cuadrícula (col ' + a.ColumnaInicio + ')');
            tecla(38);
            ok(a.FilaInicio === 1, 'flecha arriba en la fila 1 no hace nada');
            // propiedades
            ok($('#rePropBody [data-prop="Ancho"]').val() === '6', 'el panel de propiedades muestra el bloque seleccionado');
            $('#rePropBody [data-prop="Ancho"]').val('9').trigger('change');
            ok(a.Ancho === 9 && a.ColumnaInicio === 4, 'propiedades: ancho 9 en col 7 se acomoda a col ' + a.ColumnaInicio + ' (RN-03)');
            ok($('#rePropBody [data-prop="ColumnaInicio"]').val() === '4', 'el panel refleja la columna corregida');
            $('#rePropBody [data-prop="Titulo"]').val('Herramientas').trigger('change');
            ok(a.Titulo === 'Herramientas' && $(el(a)).find('.re-bloque-titulo').text() === 'Herramientas', 'propiedades: título');
            $('#rePropBody [data-prop="ColorBorder"]').val('rojo').trigger('change');
            ok(a.ColorBorder === null, 'color inválido rechazado');
            $('#rePropBody [data-prop="ColorBorder"]').val('#c8102e').trigger('change');
            ok(a.ColorBorder === '#c8102e', 'color válido aceptado');
        },
        function () {   // conectar Indicadores -> Vista
            var a = bloquePorNombre('Indicadores'), v = bloquePorNombre('Vista Mis Oportunidades');
            el(v).scrollIntoView();
            var punto = $(el(a)).find('.re-punto')[0], c = centro(punto), d = centro(el(v));
            ev('mousedown', punto, c.x, c.y);
            ev('mousemove', document, d.x, d.y);
            ok($('#reLienzo .re-linea-temporal').length === 1, 'línea punteada mientras se conecta');
            ev('mouseup', document, d.x, d.y);
            ok(E.conexiones.length === 1 && $('#reLienzo .re-linea').length === 1, 'conexión creada y dibujada en SVG');
            // repetida y lazo: se ignoran (RN-07)
            ok(!E.agregarConexion(a.IdBloque, v.IdBloque) && !E.agregarConexion(a.IdBloque, a.IdBloque), 'RN-07: repetida y consigo mismo se ignoran');
            ok($('#reLienzo .re-linea.re-sel').length === 1, 'la conexión nueva queda seleccionada');
            ok($('#rePropBody [data-prop="Etiqueta"]').length === 1, 'propiedades de la conexión');
            $('#rePropBody [data-prop="Etiqueta"]').val('KPI -> detalle').trigger('change');
            ok($('#reLienzo .re-etiqueta').text() === 'KPI -> detalle', 'etiqueta visible en la línea');
        },
        function () {   // guardar
            $('#reBtnGuardar').trigger('click');
        },
        function () {
            var todosReales = true;
            for (var i = 0; i < E.bloques.length; i++) { if (E.bloques[i].IdBloque <= 0) { todosReales = false; } }
            ok(todosReales, 'guardar aplica el mapa idTemporal -> idReal');
            ok(E.conexiones[0].Origen > 0 && E.conexiones[0].Destino > 0, 'las conexiones también quedan con ids reales');
            ok(!E.sucio && $('#reBtnGuardar').prop('disabled'), 'sin cambios pendientes después de guardar');
            ok($('#reIndicador').text().indexOf('Guardado') === 0, 'indicador: ' + $('#reIndicador').text());
            ok(window.MOCK_DB.bloques.length === 4, 'el servidor tiene 4 bloques');
            // abrir la Vista como lienzo con doble clic
            $(el(bloquePorNombre('Vista Mis Oportunidades'))).trigger('dblclick');
        },
        function () {
            ok(E.idPadre !== null && E.bloques.length === 0, 'doble clic abre el lienzo de la Vista');
            ok($('#reMigas li').length === 2 && $('#reMigas li:last').text() === 'Vista Mis Oportunidades', 'migas: Inicio › Vista Mis Oportunidades');
            ok(!item('seccion', 'Ops - KPIs Botonera').hasClass('re-deshabilitado'), 'RN-05: secciones de esta Vista disponibles');
            ok(item('seccion', 'Sección General').hasClass('re-deshabilitado'), 'RN-05: secciones de otra Vista bloqueadas');
            ok(!item('vista', 'Vista Tarjeta').hasClass('re-deshabilitado'), 'una Vista puede ir dentro de otra (mock)');
            item('seccion', 'Ops - KPIs Botonera').trigger('click');
            item('vista', 'Vista Tarjeta').trigger('click');
        },
        function () {
            var t = bloquePorNombre('Vista Tarjeta');
            $('#rePropBody [data-prop="FilaInicio"]').val('1').trigger('change');
            ok(t.FilaInicio === 2, 'RN-04 desde propiedades: fila 1 ocupada, se recorre a la 2');
            $('#rePropBody [data-prop="Ancho"]').val('5').trigger('change');
            $('#rePropBody [data-prop="ColumnaInicio"]').val('8').trigger('change');
            var k = bloquePorNombre('Ops - KPIs Botonera');
            RE.lienzo.seleccionar({ tipo: 'bloque', id: k.IdBloque });
            $('#rePropBody [data-prop="Ancho"]').val('7').trigger('change');
            RE.lienzo.seleccionar({ tipo: 'bloque', id: t.IdBloque });
            $('#rePropBody [data-prop="FilaInicio"]').val('1').trigger('change');
            ok(t.FilaInicio === 1 && t.ColumnaInicio === 8, 'dos bloques lado a lado en la fila 1 (7 + 5 columnas)');
            // volver a Inicio por las migas: guarda antes
            $('#reMigas a[data-padre=""]').trigger('click');
        },
        function () {
            ok(E.idPadre === null && E.bloques.length === 4, 'las migas regresan a la raíz');
            ok(window.MOCK_DB.bloques.length === 6, 'el lienzo hijo se guardó antes de salir (6 bloques)');
            var v = bloquePorNombre('Vista Mis Oportunidades');
            ok(v.NumDescendientes === 2 && $(el(v)).text().indexOf('2 internos') >= 0, 'la Vista muestra "2 internos"');
            RE.lienzo.seleccionar({ tipo: 'bloque', id: v.IdBloque });
            tecla(46);  // Supr
        },
        function () {
            var visible = $('#reModalConfirmar').hasClass('show') || $('#reModalConfirmar').is(':visible');
            ok(visible && $('#reModalConfirmar .modal-body p').text() === 'Se quitarán 2 bloques internos. ¿Continuar?', 'RN-08: confirmación "Se quitarán 2 bloques internos"');
            $('#reModalConfirmar .re-confirmar-ok').trigger('click');
        },
        function () {
            ok(!bloquePorNombre('Vista Mis Oportunidades') && E.conexiones.length === 0, 'el bloque y su conexión se quitan');
            ok(!item('vista', 'Vista Mis Oportunidades').hasClass('re-deshabilitado'), 'la Vista vuelve a estar libre en la paleta');
            // RN-01: llenar hasta 20 con contenedores
            var n = E.bloques.length;
            for (var i = n; i < 20; i++) { item('contenedor', 'Espaciador').trigger('click'); }
            ok(E.bloques.length === 20, '20 bloques en el lienzo');
            ok($('#reContador').text() === '20 / 20 bloques' && $('#reContador').hasClass('bg-radar'), 'contador en rojo al llegar a 20');
            ok(item('contenedor', 'Espaciador').hasClass('re-deshabilitado'), 'RN-01: la paleta se deshabilita');
            item('contenedor', 'Espaciador').trigger('click');
            ok(E.bloques.length === 20, 'RN-01: el bloque 21 no entra');
            // quitar los espaciadores
            for (var j = E.bloques.length - 1; j >= 0; j--) {
                if (E.bloques[j].ClaveBloque === 'CONT_ESPACIO') { E.quitarBloque(E.bloques[j].IdBloque); }
            }
            RE.editor.cambio();
            RE.editor.abrirPublicar();
        },
        function () {
            $('#reBtnConfirmarPublicar').trigger('click');
            ok($('#reComentario').hasClass('is-invalid'), 'publicar sin comentario: campo marcado');
            $('#reComentario').val('vencida');
            $('#reBtnConfirmarPublicar').trigger('click');
        },
        function () {
            ok(!$('#rePublicarErrores').hasClass('d-none') && $('#rePublicarErrores li').length === 1, 'RN-10: lista de bloques con referencia vencida');
            $('#reComentario').val('Primera versión');
            $('#reBtnConfirmarPublicar').trigger('click');
        },
        function () {
            ok($('#reEstado').text() === 'Publicada · v1', 'estado: ' + $('#reEstado').text());
            ok(!E.sucio, 'publicar guardó antes los cambios pendientes');
        },
        function () {
            RE.editor.abrirVersiones();
        },
        function () {
            ok($('#reTablaVersiones tbody tr').length === 1 && $('#reTablaVersiones tbody').text().indexOf('Primera versión') >= 0, 'P3: versiones listadas');
            bootstrap.Modal.getOrCreateInstance($('#reModalVersiones')[0]).hide();
            // solo lectura (RN-11)
            RE.editor.pasarASoloLectura('La página la está editando otro desde 10:15.');
        },
        function () {
            ok(!$('#reBandaLectura').hasClass('d-none') && $('#reBtnGuardar').prop('disabled') && $('#reBtnPublicar').prop('disabled'), 'RN-11: banda de solo lectura y botones deshabilitados');
            ok($('#rePaleta .re-paleta-item').not('.re-deshabilitado').length === 0, 'RN-11: la paleta queda deshabilitada');
            ok($('#reLienzo .re-menu-btn').length === 0, 'RN-11: sin menú ⋮ en los bloques');
        }
    ];

    function correr(i) {
        if (i >= pasos.length) { terminar(); return; }
        try { pasos[i](); } catch (ex) { res.push('FALLO paso ' + i + ': ' + ex.message); }
        window.setTimeout(function () { correr(i + 1); }, 400);
    }
    function terminar() {
        ok(errores.length === 0, 'sin errores de JavaScript' + (errores.length ? ': ' + errores.join(' | ') : ''));
        $('#resultados').text(res.join('\n'));
    }

    $(function () {
        if (window.location.search.indexOf('demo') >= 0) { return; }
        window.setTimeout(function () { correr(0); }, 600);
    });
})(RadarEditor, jQuery);
