/* ==========================================================================
   RADAR · Editor visual de secciones
   04 - paleta: accordion con Vistas, Secciones, Grupos y Contenedores.

   Cada elemento se arrastra al lienzo, o se agrega con clic / Enter en la
   zona por defecto de su tipo (accesibilidad mínima, sección 8).
   ========================================================================== */

(function (RE, $) {
    'use strict';

    var U = RE.util, T = RE.textos;

    var GRUPOS = [
        { id: 'Vistas', nivel: 'vista', titulo: 'Vistas', abierto: false },
        { id: 'Secciones', nivel: 'seccion', titulo: 'Secciones', abierto: true },
        { id: 'Grupos', nivel: 'grupo', titulo: 'Grupos', abierto: false },
        { id: 'Contenedores', nivel: 'contenedor', titulo: 'Contenedores', abierto: false }
    ];

    RE.paleta = {
        $raiz: null,
        filtro: '',

        iniciar: function ($raiz) {
            var self = this;
            this.$raiz = $raiz;
            this.construir();

            $raiz.on('input', '.re-paleta-buscar', function () {
                self.filtro = $.trim($(this).val()).toLowerCase();
                self.refrescar();
            });

            // Arrastrar
            $raiz.on('mousedown', '.re-paleta-item', function (e) {
                if (e.which !== 1) { return; }
                var info = self.infoItem($(this));
                if (!info.motivo) {
                    RE.lienzo.iniciarArrastreNuevo(info, e);
                }
            });

            // Clic sin arrastre o Enter: agregar en la zona por defecto
            $raiz.on('click', '.re-paleta-item', function () {
                if (RE.lienzo.acabaDeArrastrar()) { return; }
                self.agregarDesdeItem($(this));
            });
            $raiz.on('keydown', '.re-paleta-item', function (e) {
                if (e.which === 13 || e.which === 32) {
                    e.preventDefault();
                    self.agregarDesdeItem($(this));
                }
            });
        },

        construir: function () {
            var html = '<div class="p-2 border-bottom">' +
                '<input type="search" class="form-control form-control-sm re-paleta-buscar" placeholder="Buscar…" aria-label="Buscar en la paleta">' +
                '</div><div class="accordion accordion-flush" id="reAccordionPaleta">';
            for (var i = 0; i < GRUPOS.length; i++) {
                var g = GRUPOS[i];
                html +=
                    '<div class="accordion-item">' +
                    '  <h2 class="accordion-header" id="reCab' + g.id + '">' +
                    '    <button class="accordion-button' + (g.abierto ? '' : ' collapsed') + '" type="button" data-bs-toggle="collapse"' +
                    '            data-bs-target="#reCol' + g.id + '" aria-expanded="' + g.abierto + '" aria-controls="reCol' + g.id + '">' +
                    U.escapar(g.titulo) + ' <span class="badge rounded-pill text-bg-light ms-2 re-paleta-cuenta" data-nivel="' + g.nivel + '"></span>' +
                    '    </button>' +
                    '  </h2>' +
                    '  <div id="reCol' + g.id + '" class="accordion-collapse collapse' + (g.abierto ? ' show' : '') + '" aria-labelledby="reCab' + g.id + '">' +
                    '    <div class="accordion-body" data-nivel="' + g.nivel + '"></div>' +
                    '  </div>' +
                    '</div>';
            }
            html += '</div>';
            this.$raiz.html(html);
        },

        /** Qué representa un elemento de la paleta y, si no se puede usar, por qué. */
        infoItem: function ($item) {
            var e = RE.estado, nivel = $item.attr('data-nivel'), info;
            if (nivel === 'contenedor') {
                var tipo = e.tipo(U.entero($item.attr('data-tipo'), 0));
                info = { nivel: nivel, tipo: tipo, elemento: null, nombre: tipo ? tipo.NombreBloque : '' };
            } else {
                var el = e.elemento(nivel, U.entero($item.attr('data-id'), 0));
                info = { nivel: nivel, tipo: e.tipoDeNivel(nivel), elemento: el, nombre: el ? el.Nombre : '' };
            }
            info.motivo = this.motivoNoDisponible(info);
            return info;
        },

        motivoNoDisponible: function (info) {
            if (RE.estado.soloLectura) { return T.soloLectura; }
            if (!info.tipo) { return T.noVaAqui; }
            if (RE.reglas.lienzoLleno()) { return T.lienzoLleno; }
            if (info.elemento && RE.reglas.enUso(info.elemento)) { return T.enUso; }
            if (!RE.reglas.permitido(info.nivel, info.elemento)) { return T.noVaAqui; }
            return null;
        },

        agregarDesdeItem: function ($item) {
            var info = this.infoItem($item);
            if (info.motivo) {
                U.toast(info.motivo, 'aviso');
                return;
            }
            RE.lienzo.agregar(info, info.tipo.ZonaDefault, 1, null);
        },

        refrescar: function () {
            if (!this.$raiz) { return; }
            var e = RE.estado, f = this.filtro, i, j;
            for (i = 0; i < GRUPOS.length; i++) {
                var g = GRUPOS[i], items = [], html = '', ultimoPadre = null;

                if (g.nivel === 'contenedor') {
                    for (j = 0; j < e.paleta.Tipos.length; j++) {
                        var t = e.paleta.Tipos[j];
                        if (t.Nivel === 'contenedor') {
                            items.push({ nivel: 'contenedor', idTipo: t.IdTipoBloque, nombre: t.NombreBloque, sub: t.DescBloque, icono: t.Icono, padre: null, vigente: true });
                        }
                    }
                } else {
                    var tipoNivel = e.tipoDeNivel(g.nivel);
                    for (j = 0; j < e.paleta.Elementos.length; j++) {
                        var el = e.paleta.Elementos[j];
                        if (el.Nivel === g.nivel) {
                            items.push({ nivel: el.Nivel, id: el.IdRef, nombre: el.Nombre, sub: el.Descripcion,
                                icono: tipoNivel ? tipoNivel.Icono : 'bi-square', padre: el.NombrePadre, vigente: el.Vigente });
                        }
                    }
                }

                var visibles = 0;
                for (j = 0; j < items.length; j++) {
                    var it = items[j];
                    var texto = (it.nombre + ' ' + (it.sub || '') + ' ' + (it.padre || '')).toLowerCase();
                    if (f && texto.indexOf(f) < 0) { continue; }
                    visibles++;

                    var $tmp = $('<div>').attr({ 'data-nivel': it.nivel, 'data-id': it.id, 'data-tipo': it.idTipo });
                    var motivo = this.infoItem($tmp).motivo;

                    if (it.padre && it.padre !== ultimoPadre) {
                        html += '<div class="re-paleta-grupo">' + U.escapar(it.padre) + '</div>';
                        ultimoPadre = it.padre;
                    }
                    html +=
                        '<div class="re-paleta-item' + (motivo ? ' re-deshabilitado' : '') + '" tabindex="0" role="button"' +
                        ' data-nivel="' + it.nivel + '"' +
                        (it.id ? ' data-id="' + it.id + '"' : '') +
                        (it.idTipo ? ' data-tipo="' + it.idTipo + '"' : '') +
                        ' title="' + U.escapar(motivo || 'Arrastra al lienzo o haz clic para agregar') + '"' +
                        (motivo ? ' aria-disabled="true"' : '') + '>' +
                        '<i class="bi ' + U.escapar(it.icono || 'bi-square') + ' mt-1"></i>' +
                        '<span class="flex-grow-1">' + U.escapar(it.nombre) +
                        (motivo === T.enUso ? ' <span class="badge text-bg-secondary">en uso</span>' : '') +
                        (it.vigente ? '' : ' <span class="badge text-bg-warning" title="' + U.escapar(T.noVigente) + '">vencida</span>') +
                        (it.sub ? '<span class="re-sub">' + U.escapar(it.sub) + '</span>' : '') +
                        '</span></div>';
                }
                if (!visibles) { html = '<div class="small text-secondary px-2 py-1">' + T.sinResultados + '</div>'; }

                this.$raiz.find('.accordion-body[data-nivel="' + g.nivel + '"]').html(html);
                this.$raiz.find('.re-paleta-cuenta[data-nivel="' + g.nivel + '"]').text(visibles);
            }
        }
    };
})(RadarEditor, jQuery);
