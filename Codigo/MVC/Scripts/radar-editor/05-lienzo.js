/* ==========================================================================
   RADAR · Editor visual de secciones
   05 - lienzo: dibuja las 5 zonas y sus bloques; arrastrar, redimensionar,
   conectar y mover con teclado.

   Cada zona es una cuadrícula de 12 columnas (CSS grid). El ancho siempre
   se guarda en columnas (1-12) y el alto en px o automático (ajuste P7).
   Arrastre con mousedown / mousemove / mouseup de jQuery, sin librerías.
   ========================================================================== */

(function (RE, $) {
    'use strict';

    var U = RE.util, T = RE.textos;
    var UMBRAL_PX = 4;          // movimiento mínimo para considerar que es arrastre
    var PASO_ALTO_PX = 10;      // el alto se acomoda de 10 en 10 px
    var ALTO_MIN_PX = 20;

    RE.lienzo = {
        $raiz: null,
        arr: null,              // arrastre en curso
        ultimoArrastre: 0,      // marca de tiempo para ignorar el clic que sigue a un arrastre

        iniciar: function ($raiz) {
            var self = this;
            this.$raiz = $raiz;
            $raiz.find('.re-grid').attr('data-vacio', T.zonaVacia);

            // --- mousedown en un bloque: mover, redimensionar o conectar ---
            $raiz.on('mousedown', '.re-bloque', function (e) {
                if (e.which !== 1) { return; }
                var $t = $(e.target);
                if ($t.closest('.dropdown').length) { return; }
                var id = U.entero($(this).attr('data-id'), 0);
                if (RE.estado.soloLectura) { self.seleccionar({ tipo: 'bloque', id: id }); return; }

                e.preventDefault();
                if ($t.closest('.re-manija').length) { self.iniciarRedimension(id, e); return; }
                if ($t.closest('.re-punto').length) { self.iniciarConexion(id, e); return; }
                self.iniciarMovimiento(id, e);
            });

            $raiz.on('dblclick', '.re-bloque', function (e) {
                if ($(e.target).closest('.dropdown, .re-punto, .re-manija').length) { return; }
                var b = RE.estado.bloque(U.entero($(this).attr('data-id'), 0));
                if (b && RE.estado.puedeAbrirse(b)) { RE.editor.abrirLienzo(b.IdBloque); }
            });

            $raiz.on('focus', '.re-bloque', function () {
                var id = U.entero($(this).attr('data-id'), 0);
                var s = RE.estado.seleccion;
                if (!s || s.tipo !== 'bloque' || s.id !== id) { self.seleccionar({ tipo: 'bloque', id: id }); }
            });

            // Menú ⋮ de cada bloque
            $raiz.on('click', '.re-menu-accion', function (e) {
                e.preventDefault();
                var id = U.entero($(this).closest('.re-bloque').attr('data-id'), 0);
                var accion = $(this).attr('data-accion');
                if (accion === 'abrir') { RE.editor.abrirLienzo(id); }
                if (accion === 'duplicar') { self.duplicar(id); }
                if (accion === 'quitar') { RE.editor.quitarBloque(id); }
            });

            // Clic en el fondo: quitar selección
            $raiz.on('mousedown', function (e) {
                if (!$(e.target).closest('.re-bloque, .re-linea-hit').length) { self.seleccionar(null); }
            });

            $(document).on('mousemove.reLienzo', function (e) { self.alMover(e); });
            $(document).on('mouseup.reLienzo', function (e) { self.alSoltar(e); });
            $(document).on('keydown.reLienzo', function (e) { self.alTeclear(e); });
        },

        acabaDeArrastrar: function () {
            return (new Date()).getTime() - this.ultimoArrastre < 250;
        },

        // ==================================================================
        // Dibujo
        // ==================================================================

        render: function () {
            var e = RE.estado, $grids = {}, i, z;
            for (i = 0; i < RE.reglas.ZONAS.length; i++) {
                z = RE.reglas.ZONAS[i];
                $grids[z] = this.$raiz.find('.re-zona[data-zona="' + z + '"] .re-grid').empty();
            }
            for (i = 0; i < e.bloques.length; i++) {
                var b = e.bloques[i];
                var $g = $grids[b.Zona] || $grids.centro;
                $g.append(this.htmlBloque(b));
            }
            this.$raiz.toggleClass('re-solo-lectura', !!e.soloLectura);
            this.marcarSeleccion();
            RE.conexiones.dibujar();
        },

        htmlBloque: function (b) {
            var e = RE.estado, tipo = e.tipo(b.IdTipoBloque) || {};
            var nivel = tipo.Nivel || b.Nivel || '';
            var nombre = e.nombre(b);
            var cuerpo = '';

            if (b.Titulo && b.NombreReferencia && b.Titulo !== b.NombreReferencia && nivel !== 'contenedor') {
                cuerpo += '<div>' + U.escapar(T.apuntaA) + ': ' + U.escapar(b.NombreReferencia) + '</div>';
            }
            if (e.puedeAbrirse(b)) { cuerpo += '<div><i class="bi bi-box-arrow-in-down-right"></i> ' + T.lienzoPropio + '</div>'; }
            if (b.NumDescendientes > 0) { cuerpo += '<div>' + U.formato(T.internos, b.NumDescendientes) + '</div>'; }

            var menu = '';
            if (!e.soloLectura) {
                menu =
                    '<div class="dropdown">' +
                    '  <button type="button" class="btn btn-sm re-menu-btn" data-bs-toggle="dropdown" aria-expanded="false" aria-label="Acciones del bloque">' +
                    '    <i class="bi bi-three-dots-vertical"></i></button>' +
                    '  <ul class="dropdown-menu dropdown-menu-end">' +
                    (e.puedeAbrirse(b) ? '<li><a class="dropdown-item re-menu-accion" href="#" data-accion="abrir"><i class="bi bi-box-arrow-in-down-right me-2"></i>' + T.abrirLienzo + '</a></li>' : '') +
                    (nivel === 'contenedor' ? '<li><a class="dropdown-item re-menu-accion" href="#" data-accion="duplicar"><i class="bi bi-files me-2"></i>' + T.duplicar + '</a></li>' : '') +
                    '    <li><a class="dropdown-item text-radar re-menu-accion" href="#" data-accion="quitar"><i class="bi bi-trash me-2"></i>' + T.quitar + '</a></li>' +
                    '  </ul>' +
                    '</div>';
            }

            var $b = $(
                '<div class="card re-bloque" tabindex="0" role="button">' +
                '  <div class="re-bloque-cab">' +
                '    <i class="bi ' + U.escapar(tipo.Icono || 'bi-square') + '"></i>' +
                '    <span class="re-bloque-titulo"></span>' +
                (b.OcultoMovil ? '<i class="bi bi-eye-slash text-secondary" title="Oculto en celular"></i>' : '') +
                '    <span class="badge text-bg-light border">' + U.escapar(T.niveles[nivel] || nivel) + '</span>' +
                menu +
                '  </div>' +
                (cuerpo ? '<div class="re-bloque-cuerpo">' + cuerpo + '</div>' : '') +
                '  <span class="re-punto" title="Arrastra hasta otro bloque para conectar"></span>' +
                '  <span class="re-manija" title="Arrastra para cambiar el tamaño"></span>' +
                '</div>');

            $b.attr('data-id', b.IdBloque).attr('aria-label', nombre);
            $b.find('.re-bloque-titulo').text(nombre).attr('title', nombre);
            $b.toggleClass('re-oculto-movil', !!b.OcultoMovil);
            this.aplicarGeometria($b[0], b);
            if (U.colorValido(b.ColorBorder) && b.ColorBorder) { $b.css('border-color', b.ColorBorder); }
            if (U.colorValido(b.ColorBackground) && b.ColorBackground) {
                $b.css('background-color', b.ColorBackground);
                $b.toggleClass('re-fondo-oscuro', U.esOscuro(b.ColorBackground));
            }
            return $b;
        },

        aplicarGeometria: function (el, b) {
            el.style.gridColumn = b.ColumnaInicio + ' / span ' + b.Ancho;
            el.style.gridRow = String(b.FilaInicio);
            el.style.height = b.AltoPx ? b.AltoPx + 'px' : '';
        },

        elementoDe: function (id) {
            return this.$raiz.find('.re-bloque[data-id="' + id + '"]');
        },

        // ==================================================================
        // Selección
        // ==================================================================

        seleccionar: function (sel) {
            RE.estado.seleccion = sel;
            this.marcarSeleccion();
            RE.conexiones.dibujar();
            RE.propiedades.render();
        },

        marcarSeleccion: function () {
            var s = RE.estado.seleccion;
            this.$raiz.find('.re-bloque.re-sel').removeClass('re-sel');
            if (s && s.tipo === 'bloque') { this.elementoDe(s.id).addClass('re-sel'); }
        },

        // ==================================================================
        // Alta de bloques
        // ==================================================================

        /** info = { nivel, tipo, elemento } de la paleta. */
        agregar: function (info, zona, columna, fila) {
            var e = RE.estado;
            if (RE.reglas.lienzoLleno()) { U.toast(T.lienzoLleno, 'aviso'); return null; }

            var t = info.tipo, el = info.elemento;
            var b = {
                IdBloque: e.nuevoId(),
                IdBloquePadre: e.idPadre,
                IdTipoBloque: t.IdTipoBloque,
                ClaveBloque: t.ClaveBloque,
                Nivel: t.Nivel,
                Icono: t.Icono,
                IdVista: info.nivel === 'vista' && el ? el.IdRef : null,
                IdSeccion: info.nivel === 'seccion' && el ? el.IdRef : null,
                IdGpoNoticia: info.nivel === 'grupo' && el ? el.IdRef : null,
                NombreReferencia: el ? el.Nombre : t.NombreBloque,
                Titulo: null,
                Zona: zona || t.ZonaDefault || 'centro',
                ColumnaInicio: columna || 1,
                FilaInicio: fila || 1,
                Ancho: t.AnchoDefault || 12,
                AltoPx: t.AltoDefault || null,
                Orden: e.bloques.length + 1,
                EsLienzo: !!t.EsLienzo,
                OcultoMovil: false,
                ColorBorder: null,
                ColorBackground: null,
                NumDescendientes: 0
            };
            RE.reglas.ajustarCuadricula(b);
            RE.reglas.acomodarFila(b);
            e.bloques.push(b);
            e.seleccion = { tipo: 'bloque', id: b.IdBloque };
            RE.editor.cambio();
            return b;
        },

        duplicar: function (id) {
            var e = RE.estado, o = e.bloque(id);
            if (!o) { return; }
            if (RE.reglas.lienzoLleno()) { U.toast(T.lienzoLleno, 'aviso'); return; }
            var b = U.clonar(o);
            b.IdBloque = e.nuevoId();
            b.NumDescendientes = 0;
            b.FilaInicio = o.FilaInicio + 1;
            RE.reglas.acomodarFila(b);
            e.bloques.push(b);
            e.seleccion = { tipo: 'bloque', id: b.IdBloque };
            RE.editor.cambio();
        },

        // ==================================================================
        // Cálculo de la celda bajo el mouse
        // ==================================================================

        medidasGrid: function (grid) {
            var r = grid.getBoundingClientRect();
            var cs = window.getComputedStyle(grid);
            var gapX = parseFloat(cs.columnGap) || 0;
            var gapY = parseFloat(cs.rowGap) || 0;
            var filas = [];
            var plantilla = cs.gridTemplateRows;
            if (plantilla && plantilla !== 'none') {
                var partes = plantilla.split(' ');
                for (var i = 0; i < partes.length; i++) {
                    var px = parseFloat(partes[i]);
                    if (!isNaN(px)) { filas.push(px); }
                }
            }
            return { rect: r, gapX: gapX, gapY: gapY, colW: (r.width + gapX) / 12, filas: filas };
        },

        /**
         * Zona, columna y fila bajo el punto (x, y) de la ventana.
         * desfaseCols: columnas entre el borde izquierdo del bloque y el mouse.
         */
        destinoEn: function (x, y, desfaseCols) {
            var $zonas = this.$raiz.find('.re-zona'), zona = null, grid = null;
            for (var i = 0; i < $zonas.length; i++) {
                var r = $zonas[i].getBoundingClientRect();
                if (x >= r.left && x <= r.right && y >= r.top && y <= r.bottom) {
                    zona = $zonas.eq(i).attr('data-zona');
                    grid = $zonas.eq(i).find('.re-grid')[0];
                    break;
                }
            }
            if (!zona) { return null; }

            var m = this.medidasGrid(grid);
            var col = Math.floor((x - m.rect.left) / m.colW) + 1 - (desfaseCols || 0);
            col = U.limitar(col, 1, 12);

            var fila = 1, tope = m.rect.top, encontrada = false;
            // Ignora la fila que agrega la propia sombra al final
            for (var f = 0; f < m.filas.length; f++) {
                if (y < tope + m.filas[f] + m.gapY / 2) { fila = f + 1; encontrada = true; break; }
                tope = tope + m.filas[f] + m.gapY;
            }
            if (!encontrada) { fila = m.filas.length + 1; }
            return { zona: zona, columna: col, fila: Math.max(1, fila), grid: grid };
        },

        // ==================================================================
        // Arrastres
        // ==================================================================

        iniciarArrastreNuevo: function (info, e) {
            this.arr = { modo: 'nuevo', info: info, x0: e.clientX, y0: e.clientY, activo: false,
                ancho: info.tipo.AnchoDefault || 12, desfase: 0, nombre: info.nombre };
        },

        iniciarMovimiento: function (id, e) {
            var b = RE.estado.bloque(id);
            if (!b) { return; }
            var el = this.elementoDe(id)[0];
            var m = this.medidasGrid(el.parentNode);
            var desfase = Math.floor((e.clientX - el.getBoundingClientRect().left) / m.colW);
            this.arr = { modo: 'mover', id: id, x0: e.clientX, y0: e.clientY, activo: false,
                ancho: b.Ancho, desfase: U.limitar(desfase, 0, b.Ancho - 1), nombre: RE.estado.nombre(b) };
        },

        iniciarRedimension: function (id, e) {
            var b = RE.estado.bloque(id), el = this.elementoDe(id)[0];
            if (!b || !el) { return; }
            var r = el.getBoundingClientRect();
            this.arr = { modo: 'redimensionar', id: id, x0: e.clientX, y0: e.clientY, activo: true,
                w0: r.width, h0: r.height, medidas: this.medidasGrid(el.parentNode), alto: b.AltoPx, ancho: b.Ancho };
            this.seleccionar({ tipo: 'bloque', id: id });
            $('body').addClass('re-arrastre');
        },

        iniciarConexion: function (id, e) {
            this.arr = { modo: 'conectar', id: id, x0: e.clientX, y0: e.clientY, activo: true };
            RE.conexiones.iniciarTemporal(id);
            RE.conexiones.moverTemporal(e.clientX, e.clientY);
            $('body').addClass('re-arrastre');
        },

        alMover: function (e) {
            var a = this.arr;
            if (!a) { return; }

            if (!a.activo) {
                if (Math.abs(e.clientX - a.x0) < UMBRAL_PX && Math.abs(e.clientY - a.y0) < UMBRAL_PX) { return; }
                a.activo = true;
                $('body').addClass('re-arrastre');
                a.$fantasma = $('<div class="re-fantasma"></div>').text(a.nombre).appendTo('body');
                if (a.modo === 'mover') { this.elementoDe(a.id).addClass('re-arrastrando'); }
            }
            e.preventDefault();

            if (a.modo === 'nuevo' || a.modo === 'mover') {
                a.$fantasma.css({ left: e.clientX + 12, top: e.clientY + 12 });
                this.mostrarSombra(this.destinoEn(e.clientX, e.clientY, a.desfase), a);
            } else if (a.modo === 'redimensionar') {
                this.redimensionarEnVivo(e, a);
            } else if (a.modo === 'conectar') {
                RE.conexiones.moverTemporal(e.clientX, e.clientY);
            }
        },

        /** Muestra dónde caerá el bloque ya con RN-03 y RN-04 aplicadas. */
        mostrarSombra: function (d, a) {
            this.$raiz.find('.re-sombra').remove();
            this.$raiz.find('.re-zona').removeClass('re-destino');
            a.destino = null;
            if (!d) { return; }

            var prueba = { IdBloque: a.modo === 'mover' ? a.id : 0, Zona: d.zona, ColumnaInicio: d.columna, FilaInicio: d.fila, Ancho: a.ancho };
            RE.reglas.ajustarCuadricula(prueba);
            RE.reglas.acomodarFila(prueba);
            a.destino = prueba;

            $(d.grid).closest('.re-zona').addClass('re-destino');
            var s = $('<div class="re-sombra"></div>')[0];
            s.style.gridColumn = prueba.ColumnaInicio + ' / span ' + prueba.Ancho;
            s.style.gridRow = String(prueba.FilaInicio);
            d.grid.appendChild(s);
        },

        redimensionarEnVivo: function (e, a) {
            var b = RE.estado.bloque(a.id), el = this.elementoDe(a.id)[0];
            if (!b || !el) { return; }
            var m = a.medidas, dx = e.clientX - a.x0, dy = e.clientY - a.y0;
            var ancho = Math.round((a.w0 + dx + m.gapX) / m.colW);
            a.ancho = U.limitar(ancho, 1, 13 - b.ColumnaInicio);
            if (Math.abs(dy) > UMBRAL_PX || a.alto) {
                a.alto = Math.max(ALTO_MIN_PX, Math.round((a.h0 + dy) / PASO_ALTO_PX) * PASO_ALTO_PX);
            }
            el.style.gridColumn = b.ColumnaInicio + ' / span ' + a.ancho;
            el.style.height = a.alto ? a.alto + 'px' : '';
            RE.conexiones.dibujar();
        },

        alSoltar: function (e) {
            var a = this.arr;
            if (!a) { return; }
            this.arr = null;
            $('body').removeClass('re-arrastre');
            if (a.$fantasma) { a.$fantasma.remove(); }
            this.$raiz.find('.re-sombra').remove();
            this.$raiz.find('.re-zona').removeClass('re-destino');
            this.$raiz.find('.re-arrastrando').removeClass('re-arrastrando');

            if (!a.activo) {
                // Fue un clic
                if (a.modo === 'mover') { this.seleccionar({ tipo: 'bloque', id: a.id }); }
                return;
            }
            this.ultimoArrastre = (new Date()).getTime();

            if (a.modo === 'nuevo') {
                if (a.destino) {
                    this.agregar(a.info, a.destino.Zona, a.destino.ColumnaInicio, a.destino.FilaInicio);
                }
            } else if (a.modo === 'mover') {
                var b = RE.estado.bloque(a.id);
                if (b && a.destino) {
                    b.Zona = a.destino.Zona;
                    b.ColumnaInicio = a.destino.ColumnaInicio;
                    b.FilaInicio = a.destino.FilaInicio;
                    RE.estado.seleccion = { tipo: 'bloque', id: b.IdBloque };
                    RE.editor.cambio();
                } else {
                    this.render();
                }
            } else if (a.modo === 'redimensionar') {
                var r = RE.estado.bloque(a.id);
                if (r) {
                    r.Ancho = a.ancho;
                    r.AltoPx = a.alto || null;
                    RE.reglas.ajustarCuadricula(r);
                    if (RE.reglas.acomodarFila(r)) { U.toast(U.formato(T.recorrido, r.FilaInicio), 'aviso'); }
                    RE.editor.cambio();
                }
            } else if (a.modo === 'conectar') {
                RE.conexiones.quitarTemporal();
                var el = document.elementFromPoint(e.clientX, e.clientY);
                var $destino = el ? $(el).closest('.re-bloque') : $();
                if ($destino.length) {
                    var destino = U.entero($destino.attr('data-id'), 0);
                    if (RE.estado.agregarConexion(a.id, destino)) {
                        RE.estado.seleccion = { tipo: 'conexion', origen: a.id, destino: destino };
                        RE.editor.cambio();
                    }
                }
            }
        },

        // ==================================================================
        // Teclado: flechas mueven una celda, Supr quita, Esc deselecciona
        // ==================================================================

        alTeclear: function (e) {
            var t = e.target, tag = t && t.tagName ? t.tagName.toLowerCase() : '';
            if (tag === 'input' || tag === 'textarea' || tag === 'select' || (t && t.isContentEditable)) { return; }
            if (U.hayModalAbierto()) { return; }

            var s = RE.estado.seleccion;
            if (e.which === 27) { if (s) { this.seleccionar(null); } return; }
            if (!s || RE.estado.soloLectura) { return; }

            if (e.which === 46) {               // Supr
                e.preventDefault();
                if (s.tipo === 'bloque') { RE.editor.quitarBloque(s.id); }
                else { RE.estado.quitarConexion(s.origen, s.destino); RE.editor.cambio(); }
                return;
            }

            if (s.tipo !== 'bloque' || e.which < 37 || e.which > 40) { return; }
            if ($(t).closest('.dropdown-menu').length) { return; }
            e.preventDefault();

            var b = RE.estado.bloque(s.id);
            if (!b) { return; }
            var antes = { c: b.ColumnaInicio, f: b.FilaInicio };
            if (e.which === 37 && b.ColumnaInicio > 1) { b.ColumnaInicio = b.ColumnaInicio - 1; }
            if (e.which === 39 && b.ColumnaInicio + b.Ancho - 1 < 12) { b.ColumnaInicio = b.ColumnaInicio + 1; }
            if (e.which === 38 && b.FilaInicio > 1) { b.FilaInicio = b.FilaInicio - 1; }
            if (e.which === 40) { b.FilaInicio = b.FilaInicio + 1; }

            if (RE.reglas.hayEncime(b)) {
                if (e.which === 40) {
                    RE.reglas.acomodarFila(b);
                } else {
                    b.ColumnaInicio = antes.c;
                    b.FilaInicio = antes.f;
                    return;
                }
            }
            if (antes.c !== b.ColumnaInicio || antes.f !== b.FilaInicio) {
                RE.editor.cambio();
                this.elementoDe(b.IdBloque).trigger('focus');
            }
        }
    };
})(RadarEditor, jQuery);
