/* ==========================================================================
   RADAR · Editor visual de secciones
   06 - conexiones: flechas entre bloques del mismo lienzo (SVG).

   Los nodos SVG se crean con document.createElementNS, nunca con innerHTML
   (ajuste P8). Las conexiones solo documentan el flujo en el editor (D5).
   ========================================================================== */

(function (RE, $) {
    'use strict';

    var NS = 'http://www.w3.org/2000/svg';
    var U = RE.util;

    function nodo(nombre, atributos) {
        var n = document.createElementNS(NS, nombre);
        for (var k in atributos) {
            if (atributos.hasOwnProperty(k)) { n.setAttribute(k, atributos[k]); }
        }
        return n;
    }

    function flecha(id, color) {
        var m = nodo('marker', { id: id, viewBox: '0 0 10 10', refX: '9', refY: '5',
            markerWidth: '7', markerHeight: '7', orient: 'auto-start-reverse' });
        m.appendChild(nodo('path', { d: 'M 0 0 L 10 5 L 0 10 z', fill: color }));
        return m;
    }

    RE.conexiones = {
        svg: null,
        capa: null,
        temporal: null,
        origenTemporal: null,

        iniciar: function ($lienzo) {
            var self = this;
            this.$lienzo = $lienzo;
            this.svg = nodo('svg', { 'class': 're-svg', 'aria-hidden': 'true' });
            var defs = nodo('defs', {});
            defs.appendChild(flecha('reFlecha', '#6c757d'));
            defs.appendChild(flecha('reFlechaSel', '#c8102e'));
            this.svg.appendChild(defs);
            this.capa = nodo('g', {});
            this.svg.appendChild(this.capa);
            $lienzo[0].appendChild(this.svg);

            $(this.svg).on('mousedown', '.re-linea-hit', function (e) {
                e.stopPropagation();
                RE.lienzo.seleccionar({
                    tipo: 'conexion',
                    origen: U.entero(this.getAttribute('data-origen'), 0),
                    destino: U.entero(this.getAttribute('data-destino'), 0)
                });
            });

            $(window).on('resize.reConexiones', function () { self.dibujar(); });
        },

        /** Coordenadas de un rectángulo relativas al lienzo. */
        relativo: function (r) {
            var base = this.$lienzo[0].getBoundingClientRect();
            var bl = this.$lienzo[0].clientLeft, bt = this.$lienzo[0].clientTop;
            return {
                left: r.left - base.left - bl, top: r.top - base.top - bt,
                right: r.right - base.left - bl, bottom: r.bottom - base.top - bt,
                width: r.width, height: r.height
            };
        },

        /** Puntos de salida y llegada según la posición relativa de los bloques. */
        puntos: function (a, b) {
            var ax = (a.left + a.right) / 2, bx = (b.left + b.right) / 2;
            var ay = (a.top + a.bottom) / 2, by = (b.top + b.bottom) / 2;
            if (b.left >= a.right) {
                return { x1: a.right, y1: ay, x2: b.left, y2: by, horizontal: true };
            }
            if (b.right <= a.left) {
                return { x1: a.left, y1: ay, x2: b.right, y2: by, horizontal: true };
            }
            if (by >= ay) {
                return { x1: ax, y1: a.bottom, x2: bx, y2: b.top, horizontal: false };
            }
            return { x1: ax, y1: a.top, x2: bx, y2: b.bottom, horizontal: false };
        },

        curva: function (p) {
            var c1x, c1y, c2x, c2y, d;
            if (p.horizontal) {
                d = Math.max(30, Math.abs(p.x2 - p.x1) / 2);
                c1x = p.x1 + (p.x2 > p.x1 ? d : -d); c1y = p.y1;
                c2x = p.x2 - (p.x2 > p.x1 ? d : -d); c2y = p.y2;
            } else {
                d = Math.max(20, Math.abs(p.y2 - p.y1) / 2);
                c1x = p.x1; c1y = p.y1 + (p.y2 > p.y1 ? d : -d);
                c2x = p.x2; c2y = p.y2 - (p.y2 > p.y1 ? d : -d);
            }
            return 'M ' + p.x1 + ' ' + p.y1 + ' C ' + c1x + ' ' + c1y + ', ' + c2x + ' ' + c2y + ', ' + p.x2 + ' ' + p.y2;
        },

        dibujar: function () {
            if (!this.capa) { return; }
            while (this.capa.firstChild) { this.capa.removeChild(this.capa.firstChild); }

            var e = RE.estado, s = e.seleccion;
            for (var i = 0; i < e.conexiones.length; i++) {
                var c = e.conexiones[i];
                var $a = RE.lienzo.elementoDe(c.Origen), $b = RE.lienzo.elementoDe(c.Destino);
                if (!$a.length || !$b.length) { continue; }

                var p = this.puntos(this.relativo($a[0].getBoundingClientRect()), this.relativo($b[0].getBoundingClientRect()));
                var d = this.curva(p);
                var sel = s && s.tipo === 'conexion' && s.origen === c.Origen && s.destino === c.Destino;

                var g = nodo('g', { 'class': 're-con' });
                g.appendChild(nodo('path', { d: d, 'class': 're-linea' + (sel ? ' re-sel' : ''),
                    'marker-end': 'url(#' + (sel ? 'reFlechaSel' : 'reFlecha') + ')' }));
                g.appendChild(nodo('path', { d: d, 'class': 're-linea-hit', 'data-origen': c.Origen, 'data-destino': c.Destino }));
                if (c.Etiqueta) {
                    var txt = nodo('text', { x: (p.x1 + p.x2) / 2 + 4, y: (p.y1 + p.y2) / 2 - 4, 'class': 're-etiqueta' });
                    txt.appendChild(document.createTextNode(c.Etiqueta));
                    g.appendChild(txt);
                }
                this.capa.appendChild(g);
            }
        },

        // ---------------- Línea punteada mientras se arrastra ----------------

        iniciarTemporal: function (idOrigen) {
            this.quitarTemporal();
            this.origenTemporal = idOrigen;
            this.temporal = nodo('path', { 'class': 're-linea-temporal' });
            this.svg.appendChild(this.temporal);
        },

        moverTemporal: function (x, y) {
            if (!this.temporal) { return; }
            var $a = RE.lienzo.elementoDe(this.origenTemporal);
            if (!$a.length) { return; }
            var a = this.relativo($a[0].getBoundingClientRect());
            var fin = this.relativo({ left: x, top: y, right: x, bottom: y, width: 0, height: 0 });
            var x1 = a.right, y1 = (a.top + a.bottom) / 2;
            this.temporal.setAttribute('d', 'M ' + x1 + ' ' + y1 + ' L ' + fin.left + ' ' + fin.top);
        },

        quitarTemporal: function () {
            if (this.temporal && this.temporal.parentNode) { this.temporal.parentNode.removeChild(this.temporal); }
            this.temporal = null;
            this.origenTemporal = null;
        }
    };
})(RadarEditor, jQuery);
