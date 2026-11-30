/* ==========================================================================
   RADAR · Editor visual de secciones
   07 - propiedades: panel derecho (fijo en escritorio, offcanvas < 1200 px).

   Todo lo que se hace arrastrando también se puede hacer aquí: zona,
   columna, fila, ancho y alto (accesibilidad mínima, sección 8).
   ========================================================================== */

(function (RE, $) {
    'use strict';

    var U = RE.util, T = RE.textos;

    RE.propiedades = {
        $raiz: null,

        iniciar: function ($raiz) {
            var self = this;
            this.$raiz = $raiz;

            $raiz.on('change', '[data-prop]', function () { self.alCambiar($(this)); });
            $raiz.on('input', 'input[type="color"][data-color-de]', function () {
                var $txt = $raiz.find('[data-prop="' + $(this).attr('data-color-de') + '"]');
                $txt.val($(this).val()).trigger('change');
            });
            $raiz.on('click', '.re-prop-limpiar-color', function () {
                $raiz.find('[data-prop="' + $(this).attr('data-color-de') + '"]').val('').trigger('change');
            });
            $raiz.on('click', '.re-prop-abrir', function () {
                var s = RE.estado.seleccion;
                if (s && s.tipo === 'bloque') { RE.editor.abrirLienzo(s.id); }
            });
            $raiz.on('click', '.re-prop-quitar', function () {
                var s = RE.estado.seleccion;
                if (s && s.tipo === 'bloque') { RE.editor.quitarBloque(s.id); }
            });
            $raiz.on('click', '.re-prop-quitar-conexion', function () {
                var s = RE.estado.seleccion;
                if (s && s.tipo === 'conexion') {
                    RE.estado.quitarConexion(s.origen, s.destino);
                    RE.editor.cambio();
                }
            });
        },

        render: function () {
            if (!this.$raiz) { return; }
            var s = RE.estado.seleccion;
            if (s && s.tipo === 'bloque' && RE.estado.bloque(s.id)) {
                this.renderBloque(RE.estado.bloque(s.id));
            } else if (s && s.tipo === 'conexion') {
                this.renderConexion(s);
            } else {
                this.$raiz.html('<p class="small text-secondary mb-0">' + U.escapar(T.seleccionaAlgo) + '</p>');
            }
        },

        renderBloque: function (b) {
            var e = RE.estado, ro = e.soloLectura ? ' disabled' : '';
            var tipo = e.tipo(b.IdTipoBloque) || {};
            var zonas = '', i, z;
            for (i = 0; i < RE.reglas.ZONAS.length; i++) {
                z = RE.reglas.ZONAS[i];
                zonas += '<option value="' + z + '"' + (b.Zona === z ? ' selected' : '') + '>' + T.zonas[z] + '</option>';
            }

            var html =
                '<div class="mb-2 d-flex align-items-center gap-2">' +
                '  <i class="bi ' + U.escapar(tipo.Icono || 'bi-square') + '"></i>' +
                '  <span class="badge text-bg-light border">' + U.escapar(T.niveles[tipo.Nivel] || tipo.Nivel || '') + '</span>' +
                '  <span class="small text-secondary">' + U.escapar(tipo.NombreBloque || '') + '</span>' +
                '</div>' +
                '<div class="mb-2"><label class="form-label" for="rePropTitulo">Título</label>' +
                '  <input id="rePropTitulo" class="form-control form-control-sm" maxlength="150" data-prop="Titulo"' + ro + '></div>' +
                (tipo.Nivel !== 'contenedor'
                    ? '<div class="mb-2"><label class="form-label">' + T.apuntaA + '</label>' +
                      '  <input class="form-control form-control-sm" readonly tabindex="-1" value="' + U.escapar(b.NombreReferencia) + '"></div>'
                    : '') +
                '<div class="mb-2"><label class="form-label" for="rePropZona">Zona</label>' +
                '  <select id="rePropZona" class="form-select form-select-sm" data-prop="Zona"' + ro + '>' + zonas + '</select></div>' +
                '<div class="row g-2 mb-2">' +
                '  <div class="col-4"><label class="form-label" for="rePropCol">Columna</label>' +
                '    <input id="rePropCol" type="number" min="1" max="12" class="form-control form-control-sm" data-prop="ColumnaInicio" value="' + b.ColumnaInicio + '"' + ro + '></div>' +
                '  <div class="col-4"><label class="form-label" for="rePropAncho">Ancho</label>' +
                '    <input id="rePropAncho" type="number" min="1" max="12" class="form-control form-control-sm" data-prop="Ancho" value="' + b.Ancho + '"' + ro + '></div>' +
                '  <div class="col-4"><label class="form-label" for="rePropFila">Fila</label>' +
                '    <input id="rePropFila" type="number" min="1" class="form-control form-control-sm" data-prop="FilaInicio" value="' + b.FilaInicio + '"' + ro + '></div>' +
                '</div>' +
                '<div class="mb-2"><label class="form-label" for="rePropAlto">Alto (px)</label>' +
                '  <div class="input-group input-group-sm">' +
                '    <input id="rePropAlto" type="number" min="20" max="4000" step="10" class="form-control" placeholder="Automático" data-prop="AltoPx" value="' + (b.AltoPx || '') + '"' + ro + '>' +
                '    <span class="input-group-text">vacío = auto</span>' +
                '  </div></div>' +
                this.campoColor('ColorBorder', 'Color de borde', b.ColorBorder, ro) +
                this.campoColor('ColorBackground', 'Color de fondo', b.ColorBackground, ro) +
                '<div class="form-check form-switch mb-3">' +
                '  <input class="form-check-input" type="checkbox" role="switch" id="rePropMovil" data-prop="OcultoMovil"' + (b.OcultoMovil ? ' checked' : '') + ro + '>' +
                '  <label class="form-check-label small" for="rePropMovil">Ocultar en celular</label>' +
                '</div>' +
                '<div class="d-grid gap-2">' +
                (e.puedeAbrirse(b) ? '<button type="button" class="btn btn-sm btn-outline-secondary re-prop-abrir"><i class="bi bi-box-arrow-in-down-right me-1"></i>' + T.abrirLienzo + '</button>' : '') +
                (e.soloLectura ? '' : '<button type="button" class="btn btn-sm btn-outline-radar re-prop-quitar"><i class="bi bi-trash me-1"></i>' + T.quitarTitulo + '</button>') +
                '</div>';

            this.$raiz.html(html);
            // El título se pone con val() para no tener que escaparlo
            this.$raiz.find('#rePropTitulo').val(b.Titulo || '').attr('placeholder', b.NombreReferencia || '');
        },

        campoColor: function (prop, etiqueta, valor, ro) {
            var id = 'reProp' + prop;
            return '<div class="mb-2"><label class="form-label" for="' + id + '">' + etiqueta + '</label>' +
                '<div class="input-group input-group-sm">' +
                '  <input type="color" class="form-control form-control-color re-muestra-color" data-color-de="' + prop + '" value="' + (U.colorValido(valor) && valor && valor.length === 7 ? valor : '#ffffff') + '"' + ro + ' aria-label="Elegir ' + etiqueta.toLowerCase() + '">' +
                '  <input id="' + id + '" class="form-control" maxlength="20" placeholder="Por defecto" data-prop="' + prop + '" value="' + U.escapar(valor || '') + '"' + ro + '>' +
                (ro ? '' : '  <button class="btn btn-outline-secondary re-prop-limpiar-color" type="button" data-color-de="' + prop + '" title="Quitar color"><i class="bi bi-x-lg"></i></button>') +
                '</div></div>';
        },

        renderConexion: function (s) {
            var e = RE.estado;
            var c = U.buscar(e.conexiones, function (x) { return x.Origen === s.origen && x.Destino === s.destino; });
            if (!c) { this.$raiz.html(''); return; }
            var a = e.bloque(c.Origen), b = e.bloque(c.Destino), ro = e.soloLectura ? ' disabled' : '';
            this.$raiz.html(
                '<div class="mb-2"><span class="badge text-bg-light border">' + T.conexion + '</span></div>' +
                '<p class="small mb-2"><strong></strong> <i class="bi bi-arrow-right"></i> <strong></strong></p>' +
                '<div class="mb-3"><label class="form-label" for="rePropEtiqueta">Etiqueta</label>' +
                '  <input id="rePropEtiqueta" class="form-control form-control-sm" maxlength="100" data-prop="Etiqueta"' + ro + '></div>' +
                (ro ? '' : '<div class="d-grid"><button type="button" class="btn btn-sm btn-outline-radar re-prop-quitar-conexion"><i class="bi bi-trash me-1"></i>' + T.quitarConexion + '</button></div>'));
            var $s = this.$raiz.find('p strong');
            $s.eq(0).text(a ? e.nombre(a) : '');
            $s.eq(1).text(b ? e.nombre(b) : '');
            this.$raiz.find('#rePropEtiqueta').val(c.Etiqueta || '');
        },

        alCambiar: function ($campo) {
            var e = RE.estado, s = e.seleccion, prop = $campo.attr('data-prop'), v;
            if (!s || e.soloLectura) { return; }

            if (s.tipo === 'conexion') {
                var c = U.buscar(e.conexiones, function (x) { return x.Origen === s.origen && x.Destino === s.destino; });
                if (c && prop === 'Etiqueta') {
                    c.Etiqueta = $.trim($campo.val()) || null;
                    e.marcarSucio();
                    RE.conexiones.dibujar();
                    RE.editor.actualizarBarra();
                }
                return;
            }

            var b = e.bloque(s.id);
            if (!b) { return; }

            if (prop === 'Titulo') {
                b.Titulo = $.trim($campo.val()) || null;
            } else if (prop === 'Zona') {
                b.Zona = $campo.val();
                RE.reglas.acomodarFila(b);
            } else if (prop === 'ColumnaInicio' || prop === 'Ancho' || prop === 'FilaInicio') {
                v = U.entero($campo.val(), b[prop]);
                b[prop] = v;
                if (RE.reglas.ajustarCuadricula(b)) { U.toast(T.fueraCuadricula, 'aviso'); }
                if (RE.reglas.acomodarFila(b)) { U.toast(U.formato(T.recorrido, b.FilaInicio), 'aviso'); }
            } else if (prop === 'AltoPx') {
                v = $.trim($campo.val());
                b.AltoPx = v === '' ? null : U.limitar(U.entero(v, 20), 20, 4000);
            } else if (prop === 'ColorBorder' || prop === 'ColorBackground') {
                v = $.trim($campo.val());
                if (!U.colorValido(v)) {
                    U.toast(T.colorInvalido, 'aviso');
                    $campo.val(b[prop] || '');
                    return;
                }
                b[prop] = v || null;
            } else if (prop === 'OcultoMovil') {
                b.OcultoMovil = $campo.is(':checked');
            }

            // No se redibuja el panel (se perdería el foco al salir con Tab);
            // solo se actualizan los valores que las reglas pudieron corregir.
            RE.editor.cambio({ sinPropiedades: true });
            this.sincronizar(b);
        },

        sincronizar: function (b) {
            var $r = this.$raiz;
            $r.find('[data-prop="Zona"]').val(b.Zona);
            $r.find('[data-prop="ColumnaInicio"]').val(b.ColumnaInicio);
            $r.find('[data-prop="Ancho"]').val(b.Ancho);
            $r.find('[data-prop="FilaInicio"]').val(b.FilaInicio);
            $r.find('[data-prop="AltoPx"]').val(b.AltoPx || '');
        }
    };
})(RadarEditor, jQuery);
