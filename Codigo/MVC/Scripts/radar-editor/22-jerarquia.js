/* ==========================================================================
   RADAR · Jerarquía de las estructuras (fase 4)
   Pestañas Estado, Árbol, Cargas y Poblaciones de #raJerarquia. ES5 + jQuery.
   Las filas llegan con los nombres de columna del SQL (id_estructura, nom_nodo...).
   ========================================================================== */
(function (RE, $) {
    'use strict';

    var U = RE.util;
    var MESES = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

    var SITUACION = {
        VIGENTE: { texto: 'En uso', clase: 'text-bg-success', ayuda: 'Mi equipo y Solo su línea usan esta jerarquía.' },
        SIN_JERARQUIA: { texto: 'Sin jerarquía', clase: 'text-bg-secondary', ayuda: 'No hay jerarquía publicada: usa Generar.' },
        SUCIA: { texto: 'Pendiente de regenerar', clase: 'text-bg-warning', ayuda: 'Alguien cambió el árbol a mano: usa Regenerar.' },
        DESACTUALIZADA: { texto: 'Plantilla más nueva', clase: 'text-bg-warning', ayuda: 'La plantilla cambió después de la última jerarquía: usa Generar.' },
        APAGADA: { texto: 'Apagada', clase: 'text-bg-secondary', ayuda: 'El portal usa la regla de la plantilla.' },
        INACTIVA: { texto: 'Estructura inactiva', clase: 'text-bg-light border', ayuda: '' }
    };

    var ESTADO_CARGA = {
        PUBLICADA: { texto: 'Publicada', clase: 'text-bg-success' },
        SIN_CAMBIOS: { texto: 'Sin cambios', clase: 'text-bg-light border' },
        VALIDADA: { texto: 'Validada, sin publicar', clase: 'text-bg-info' },
        INVALIDA: { texto: 'Inválida', clase: 'text-bg-danger' },
        ERROR: { texto: 'Error', clase: 'text-bg-danger' },
        RECIBIDA: { texto: 'Recibida', clase: 'text-bg-warning' },
        PUBLICANDO: { texto: 'Publicando', clase: 'text-bg-warning' }
    };

    var ACCION = { ALTA: 'Alta', TRANSFERENCIA: 'Cambia de lugar', CAMBIO: 'Cambio de datos', BAJA: 'Baja', IGUAL: 'Igual' };

    function mesTexto(m) {
        if (!m) { return '–'; }
        var n = parseInt(m, 10);
        return MESES[(n % 100) - 1] + ' ' + Math.floor(n / 100);
    }

    function insignia(mapa, clave) {
        var s = mapa[clave] || { texto: clave || '–', clase: 'text-bg-light border' };
        return $('<span class="badge"></span>').addClass(s.clase).text(s.texto);
    }

    function n(v) { return v === null || v === undefined ? 0 : v; }

    function modal(titulo, $cuerpo, $botones) {
        var $m = $('#raJerModal');
        $('#raJerModalTitulo').text(titulo);
        $('#raJerModalCuerpo').empty().append($cuerpo);
        var $pie = $('#raJerModalPie').empty();
        if ($botones) { $pie.append($botones); }
        $pie.append('<button type="button" class="btn btn-outline-secondary" data-bs-dismiss="modal">Cerrar</button>');
        bootstrap.Modal.getOrCreateInstance($m[0]).show();
    }

    function cerrarModal() { bootstrap.Modal.getOrCreateInstance($('#raJerModal')[0]).hide(); }

    function tabla(encabezados, filas) {
        var $t = $('<table class="table table-sm align-middle mb-0"><thead><tr></tr></thead><tbody></tbody></table>');
        for (var i = 0; i < encabezados.length; i++) { $t.find('thead tr').append($('<th></th>').text(encabezados[i])); }
        var $b = $t.find('tbody');
        for (var j = 0; j < filas.length; j++) {
            var $tr = $('<tr></tr>');
            for (var k = 0; k < filas[j].length; k++) {
                var v = filas[j][k];
                $tr.append(v instanceof $ ? $('<td></td>').append(v) : $('<td></td>').text(v === null || v === undefined ? '' : v));
            }
            $b.append($tr);
        }
        return $('<div class="table-responsive"></div>').append($t);
    }

    RE.jerarquia = {
        resumen: [],
        arboles: {},           // id_estructura -> { info, nodos, porId, hijos }
        abiertos: {},          // clave_nodo -> true
        seleccion: null,
        encuestas: null,

        iniciar: function () {
            var $r = $('#raJerarquia');
            if (!$r.length) { return; }
            RE.api.iniciar($r.attr('data-url-base'));
            var self = this;

            $('#raJerGenerarTodas').on('click', function () {
                U.confirmar('Generar todas', 'Se vuelve a generar la jerarquía de todas las estructuras desde su fuente. Solo se publica lo que cambió.', 'Generar', function () {
                    self.generar(null);
                });
            });
            $('#raJerResumen').on('click', '[data-accion]', function () {
                var id = parseInt($(this).attr('data-id'), 10), a = $(this).attr('data-accion');
                if (a === 'generar') { self.generar(id); }
                if (a === 'regenerar') { self.post('Regenerar', { IdEstructura: id }, function (d) { self.resumen = d; self.pintarResumen(); }); }
                if (a === 'arbol') { $('#raJerArbolEst').val(String(id)); bootstrap.Tab.getOrCreateInstance($('#raJerBtnArbol')[0]).show(); self.cargarArbol(); }
            });
            $('#raJerResumen').on('change', '.ra-jer-usa', function () {
                var id = parseInt($(this).attr('data-id'), 10), usa = $(this).is(':checked');
                self.post('Usar', { IdEstructura: id, Usa: usa }, function (d) { self.resumen = d; self.pintarResumen(); },
                    function (resp) { U.toast(resp.Mensaje, 'error'); self.pintarResumen(); });
            });

            $('#raJerArbolEst').on('change', function () { self.seleccion = null; self.cargarArbol(); });
            $('#raJerArbolBuscar').on('input', function () { self.pintarArbol(); });
            $('#raJerArbol').on('click', '.ra-jer-caret', function (e) {
                e.stopPropagation();
                var c = $(this).closest('li').attr('data-clave');
                self.abiertos[c] = !self.abiertos[c];
                self.pintarArbol();
            });
            $('#raJerArbol').on('click', '.ra-jer-fila', function () {
                self.seleccionar(parseInt($(this).closest('li').attr('data-id'), 10));
            });
            $('#raJerNodo').on('click', '#raJerMover', function () { self.revisarMovimiento(); });

            $('#raJerCargasEst').on('change', function () { self.cargarCargas(); });
            $('#raJerCargas').on('click', '[data-carga]', function () { self.verCarga(parseInt($(this).attr('data-carga'), 10)); });
            $('#raJerBtnCargas').on('shown.bs.tab', function () { self.cargarCargas(); });

            $('#raJerBtnPob').on('shown.bs.tab', function () { self.cargarPoblaciones(); });
            $('#raJerPobCanceladas').on('change', function () { self.cargarPoblaciones(); });
            $('#raJerPob').on('click', '[data-ver]', function () { self.verPoblacion(parseInt($(this).attr('data-ver'), 10)); });
            $('#raJerPob').on('click', '[data-cancelar]', function () { self.cancelar(parseInt($(this).attr('data-cancelar'), 10)); });
            $('#raJerPobNueva').on('click', function () { self.nuevaPoblacion(); });
            $('#raJerPobTipo').on('change', function () { self.formTipo(); });
            $('#raJerPobEst, #raJerPobModo').on('change', function () { self.formRaiz(); });
            $('#raJerPobSimular').on('click', function () { self.congelar(true); });
            $('#raJerPobCongelar').on('click', function () { self.congelar(false); });

            this.cargarResumen();
        },

        post: function (accion, datos, ok, error) {
            return RE.api.llamar(accion, 'POST', datos, function (d, resp) {
                if (resp.Mensaje) { U.toast(resp.Mensaje, 'ok'); }
                if (ok) { ok(d, resp); }
            }, error);
        },

        // ==================================================================
        // Estado
        // ==================================================================
        cargarResumen: function () {
            var self = this;
            RE.api.llamar('Resumen', 'GET', null, function (d) {
                self.resumen = d;
                self.pintarResumen();
                self.llenarEstructuras();
                if (!$('#raJerArbolEst').val() && d.length) { $('#raJerArbolEst').val(String(d[0].id_estructura)); }
                self.cargarArbol();
            });
        },

        generar: function (id) {
            var self = this, $b = $('#raJerGenerarTodas').prop('disabled', true);
            this.post('Generar', { IdEstructura: id }, function (d) {
                $b.prop('disabled', false);
                self.resumen = d;
                self.arboles = {};
                self.pintarResumen();
                self.cargarArbol();
            }, function (resp) { $b.prop('disabled', false); U.toast(resp.Mensaje, 'error'); });
        },

        pintarResumen: function () {
            var $b = $('#raJerResumen').empty(), d = this.resumen;
            if (!d.length) { $b.append('<tr><td colspan="7" class="text-secondary">No hay estructuras.</td></tr>'); return; }
            for (var i = 0; i < d.length; i++) {
                var e = d[i], s = SITUACION[e.situacion] || {};
                var $tr = $('<tr></tr>').toggleClass('text-secondary', !e.activo);
                $tr.append($('<td></td>').append($('<div class="fw-semibold"></div>').text(e.nombre_estructura))
                    .append($('<div class="small text-secondary"></div>').text(e.fuente_jerarquia ? 'Fuente: ' + e.fuente_jerarquia : 'Desde la plantilla')));
                $tr.append($('<td></td>').append(insignia(SITUACION, e.situacion)).append($('<div class="small text-secondary"></div>').text(s.ayuda || '')));
                $tr.append($('<td></td>').text(mesTexto(e.cve_mes)));
                $tr.append($('<td class="text-center"></td>').text(e.cve_mes ? n(e.personas) : '–'));
                var $c = $('<td class="small"></td>');
                if (e.ultima_carga) {
                    $c.append(insignia(ESTADO_CARGA, e.estado_carga)).append(' ')
                      .append($('<span class="text-secondary"></span>').text(U.formatoFecha(e.fec_carga) + ' · ' + (e.usr_carga || '')));
                } else { $c.text('–'); }
                $tr.append($c);
                var $sw = $('<div class="form-check form-switch mb-0"><input class="form-check-input ra-jer-usa" type="checkbox" role="switch"></div>');
                $sw.find('input').attr('data-id', e.id_estructura).prop('checked', !!e.usa_jerarquia).prop('disabled', !e.activo)
                    .attr('aria-label', 'Usar la jerarquía de ' + e.nombre_estructura + ' en el portal');
                $tr.append($('<td></td>').append($sw));
                var $acc = $('<td class="text-end text-nowrap"></td>');
                if (e.activo) {
                    $acc.append($('<button type="button" class="btn btn-sm btn-outline-secondary me-1" data-accion="generar"><i class="bi bi-arrow-repeat me-1"></i>Generar</button>').attr('data-id', e.id_estructura));
                }
                if (e.situacion === 'SUCIA') {
                    $acc.append($('<button type="button" class="btn btn-sm btn-outline-warning me-1" data-accion="regenerar">Regenerar</button>').attr('data-id', e.id_estructura));
                }
                if (e.cve_mes) {
                    $acc.append($('<button type="button" class="btn btn-sm btn-outline-secondary" data-accion="arbol"><i class="bi bi-diagram-2 me-1"></i>Árbol</button>').attr('data-id', e.id_estructura));
                }
                $tr.append($acc);
                $b.append($tr);
            }
        },

        llenarEstructuras: function () {
            var d = this.resumen;
            $('#raJerArbolEst, #raJerPobEst').each(function () {
                var $s = $(this), v = $s.val();
                $s.empty();
                for (var i = 0; i < d.length; i++) {
                    if (d[i].activo) { $s.append($('<option></option>').val(String(d[i].id_estructura)).text(d[i].nombre_estructura)); }
                }
                if (v) { $s.val(v); }
            });
            var $c = $('#raJerCargasEst'), vc = $c.val();
            $c.empty().append('<option value="">Todas las estructuras</option>');
            for (var j = 0; j < d.length; j++) { $c.append($('<option></option>').val(String(d[j].id_estructura)).text(d[j].nombre_estructura)); }
            if (vc) { $c.val(vc); }
        },

        // ==================================================================
        // Árbol
        // ==================================================================
        traerArbol: function (id, alListo) {
            var self = this;
            if (this.arboles[id]) { alListo(this.arboles[id]); return; }
            RE.api.llamar('Arbol', 'GET', { idEstructura: id }, function (d) {
                var a = { info: d.Encabezado || {}, nodos: d.Filas || [], porId: {}, hijos: {}, raiz: null };
                for (var i = 0; i < a.nodos.length; i++) {
                    var x = a.nodos[i];
                    a.porId[x.id_nodo] = x;
                    if (x.tipo_nodo === 'R') { a.raiz = x; }
                    var p = x.id_nodo_padre || 0;
                    (a.hijos[p] = a.hijos[p] || []).push(x);
                }
                self.arboles[id] = a;
                alListo(a);
            });
        },

        cargarArbol: function () {
            var id = parseInt($('#raJerArbolEst').val(), 10), self = this;
            if (isNaN(id)) { return; }
            this.traerArbol(id, function (a) {
                if (a.raiz && $.isEmptyObject(self.abiertos)) {
                    self.abiertos[a.raiz.clave_nodo] = true;
                    var h = a.hijos[a.raiz.id_nodo] || [];
                    for (var i = 0; i < h.length; i++) { self.abiertos[h[i].clave_nodo] = true; }
                }
                self.pintarArbol();
                self.pintarNodo();
            });
        },

        arbolActual: function () { return this.arboles[parseInt($('#raJerArbolEst').val(), 10)]; },

        pintarArbol: function () {
            var a = this.arbolActual(), $c = $('#raJerArbol').empty();
            if (!a) { return; }
            if (!a.raiz) {
                $('#raJerArbolInfo').text('');
                $c.append('<span class="text-secondary">Esta estructura no tiene jerarquía publicada. Genérala en la pestaña Estado.</span>');
                return;
            }
            var personas = 0;
            for (var i = 0; i < a.nodos.length; i++) { if (a.nodos[i].tipo_nodo === 'P') { personas++; } }
            $('#raJerArbolInfo').text(mesTexto(a.info.cve_mes) + ' · ' + personas + ' personas' +
                (a.info.estado_cierre && a.info.estado_cierre !== 'LISTA' ? ' · pendiente de regenerar' : ''));

            var q = $.trim($('#raJerArbolBuscar').val()).toLowerCase(), visibles = null;
            if (q) {
                visibles = {};
                for (var j = 0; j < a.nodos.length; j++) {
                    var x = a.nodos[j];
                    if ((x.nom_nodo + ' ' + x.clave_nodo + ' ' + (x.num_empleado || '') + ' ' + (x.nombre_puesto || '')).toLowerCase().indexOf(q) >= 0) {
                        for (var y = x; y; y = a.porId[y.id_nodo_padre]) { visibles[y.id_nodo] = true; }
                    }
                }
                if ($.isEmptyObject(visibles)) { $c.append('<span class="text-secondary">Nada coincide con la búsqueda.</span>'); return; }
            }
            $c.append($('<ul class="ra-jer-raiz"></ul>').append(this.rama(a, a.raiz, visibles)));
        },

        rama: function (a, x, visibles) {
            var hijos = a.hijos[x.id_nodo] || [], abierto = visibles ? true : !!this.abiertos[x.clave_nodo];
            var $li = $('<li></li>').attr('data-id', x.id_nodo).attr('data-clave', x.clave_nodo);
            var $f = $('<div class="ra-jer-fila"></div>').toggleClass('ra-jer-sel', this.seleccion === x.id_nodo);
            var $caret = $('<span class="ra-jer-caret"></span>');
            if (hijos.length) { $caret.append($('<i class="bi"></i>').addClass(abierto ? 'bi-caret-down-fill' : 'bi-caret-right-fill')); }
            $f.append($caret);
            if (x.tipo_nodo === 'P') {
                $f.append('<i class="bi bi-person me-1 text-secondary"></i>')
                  .append($('<span class="ra-jer-nombre"></span>').text(x.nom_nodo))
                  .append($('<span class="ra-jer-dato"></span>').text(x.num_empleado + (x.nombre_puesto ? ' · ' + x.nombre_puesto : '')));
                if (x.es_titular) { $f.append('<span class="badge text-bg-light border ms-1">Titular</span>'); }
                if (!x.puesto_activo) { $f.append('<span class="badge text-bg-secondary ms-1" title="Su puesto está inactivo: no entra a Radar">Puesto inactivo</span>'); }
            } else {
                $f.append($('<i class="bi me-1 text-radar"></i>').addClass(x.tipo_nodo === 'R' ? 'bi-diagram-3' : 'bi-building'))
                  .append($('<span class="ra-jer-nombre fw-semibold"></span>').text(x.nom_nodo))
                  .append($('<span class="ra-jer-dato"></span>').text(n(x.personas_debajo) + ' personas'));
            }
            $li.append($f);
            if (hijos.length && abierto) {
                var $ul = $('<ul></ul>');
                for (var i = 0; i < hijos.length; i++) {
                    if (!visibles || visibles[hijos[i].id_nodo]) { $ul.append(this.rama(a, hijos[i], visibles)); }
                }
                $li.append($ul);
            }
            return $li;
        },

        seleccionar: function (idNodo) {
            this.seleccion = idNodo;
            this.pintarArbol();
            this.pintarNodo();
        },

        pintarNodo: function () {
            var a = this.arbolActual(), $p = $('#raJerNodo').empty(), x = a && this.seleccion ? a.porId[this.seleccion] : null;
            if (!x) {
                $p.append('<span class="text-secondary">Da clic en una persona o unidad para ver sus superiores y dependientes, o para moverla.</span>');
                return;
            }
            var padre = a.porId[x.id_nodo_padre];
            $p.append($('<h2 class="h6 mb-1"></h2>').text(x.nom_nodo));
            $p.append($('<div class="small text-secondary mb-2"></div>').text(
                (x.tipo_nodo === 'P' ? 'Registro ' + x.num_empleado + (x.nombre_puesto ? ' · ' + x.nombre_puesto : '') : 'Unidad ' + x.clave_nodo) +
                (padre ? ' · cuelga de ' + padre.nom_nodo : '')));

            if (x.tipo_nodo === 'P') {
                var $sup = $('<div class="mb-2"><div class="small fw-semibold">Superiores</div><div class="small text-secondary">Cargando…</div></div>');
                var $dep = $('<div class="mb-3"><div class="small fw-semibold">Dependientes</div><div class="small text-secondary">Cargando…</div></div>');
                $p.append($sup).append($dep);
                this.consulta(x, 'SUPERIORES', $sup);
                this.consulta(x, 'DEPENDIENTES', $dep);
            } else if (x.tipo_nodo === 'U') {
                $p.append($('<div class="small mb-3"></div>').text(n(x.personas_debajo) + ' personas cuelgan de esta unidad.'));
            }

            if (x.tipo_nodo === 'R') { return; }
            var $sel = $('<select class="form-select form-select-sm" id="raJerMoverA" aria-label="Nuevo lugar"></select>');
            var destinos = [];
            for (var i = 0; i < a.nodos.length; i++) {
                var d = a.nodos[i];
                if (d.tipo_nodo === 'P' || d.id_nodo === x.id_nodo || d.id_nodo === x.id_nodo_padre || this.esDescendiente(a, d, x)) { continue; }
                destinos.push(d);
            }
            destinos.sort(function (m, o) { return m.nom_nodo < o.nom_nodo ? -1 : (m.nom_nodo > o.nom_nodo ? 1 : 0); });
            $sel.append('<option value="">Elige el nuevo lugar…</option>');
            for (var j = 0; j < destinos.length; j++) {
                $sel.append($('<option></option>').val(destinos[j].clave_nodo).text(destinos[j].nom_nodo + ' (' + destinos[j].clave_nodo + ')'));
            }
            var $m = $('<div class="border-top pt-3"></div>')
                .append('<label class="form-label small fw-semibold" for="raJerMoverA">Mover a</label>')
                .append($('<div class="d-flex gap-2"></div>').append($sel)
                    .append('<button type="button" class="btn btn-sm btn-radar text-nowrap" id="raJerMover">Revisar el cambio</button>'));
            if (!a.info.fuente_jerarquia) {
                $m.append('<div class="small text-secondary mt-2"><i class="bi bi-info-circle me-1"></i>Esta estructura se genera desde la plantilla: la próxima vez que se genere (al final del ETL) vuelve a quedar como diga la plantilla. Un cambio que deba durar va en la plantilla.</div>');
            }
            if (!destinos.length) { $sel.prop('disabled', true); $m.find('#raJerMover').prop('disabled', true); }
            $p.append($m);
        },

        esDescendiente: function (a, d, x) {
            for (var y = a.porId[d.id_nodo_padre]; y; y = a.porId[y.id_nodo_padre]) { if (y.id_nodo === x.id_nodo) { return true; } }
            return false;
        },

        consulta: function (x, modo, $caja) {
            var id = parseInt($('#raJerArbolEst').val(), 10);
            RE.api.llamar('Consulta', 'GET', { idEstructura: id, registro: x.num_empleado, modo: modo }, function (d) {
                var $l = $caja.find('div').eq(1).empty().removeClass('text-secondary');
                if (!d.length) { $l.addClass('text-secondary').text(modo === 'SUPERIORES' ? 'Nadie arriba.' : 'Nadie depende de esta persona.'); return; }
                var $ul = $('<ul class="list-unstyled small mb-0"></ul>');
                for (var i = 0; i < d.length; i++) {
                    $ul.append($('<li></li>').text(d[i].nom_nodo + ' · ' + d[i].num_empleado + (d[i].nom_unidad ? ' · ' + d[i].nom_unidad : '') +
                        (d[i].es_titular ? ' (titular)' : '')));
                }
                $l.append($ul);
            }, function (resp) { $caja.find('div').eq(1).text(resp.Mensaje); });
        },

        revisarMovimiento: function () {
            var a = this.arbolActual(), x = a.porId[this.seleccion], destino = $('#raJerMoverA').val(), self = this;
            if (!x) { return; }
            if (!destino) { U.toast('Elige a dónde moverlo.', 'aviso'); return; }
            this.post('Mover', { IdEstructura: parseInt($('#raJerArbolEst').val(), 10), ClaveNodo: x.clave_nodo, ClaveNuevoPadre: destino },
                function (d) { self.mostrarCarga(d, true); });
        },

        // ==================================================================
        // Cargas
        // ==================================================================
        cargarCargas: function () {
            var id = $('#raJerCargasEst').val(), $b = $('#raJerCargas').empty();
            $b.append('<tr><td colspan="9" class="text-secondary"><span class="spinner-border spinner-border-sm me-2"></span>Cargando…</td></tr>');
            RE.api.llamar('Cargas', 'GET', id ? { idEstructura: id } : null, function (d) {
                $b.empty();
                if (!d.length) { $b.append('<tr><td colspan="9" class="text-secondary">Todavía no hay cargas.</td></tr>'); return; }
                for (var i = 0; i < d.length; i++) {
                    var c = d[i];
                    $b.append($('<tr></tr>')
                        .append($('<td></td>').text(c.id_carga))
                        .append($('<td></td>').text(c.nombre_estructura || c.id_estructura))
                        .append($('<td></td>').text(mesTexto(c.cve_mes)))
                        .append($('<td class="small"></td>').text(c.origen === 'MANUAL' ? 'Manual' : (c.origen === 'RADAR_SP_FUENTE_ESTRUCTURA_PLANTILLA' ? 'Plantilla' : c.origen)))
                        .append($('<td></td>').append(insignia(ESTADO_CARGA, c.estado)))
                        .append($('<td class="text-center small"></td>').text(n(c.total_altas) + ' · ' + n(c.total_cambios) + ' · ' + n(c.total_transferencias) + ' · ' + n(c.total_bajas) + ' · ' + n(c.total_errores)))
                        .append($('<td class="small"></td>').text(U.formatoFecha(c.fec_fin || c.fec_inicio)))
                        .append($('<td class="small"></td>').text(c.usuario || ''))
                        .append($('<td class="text-end"></td>').append($('<button type="button" class="btn btn-sm btn-outline-secondary">Ver</button>').attr('data-carga', c.id_carga))));
                }
            });
        },

        verCarga: function (id) {
            var self = this;
            RE.api.llamar('DetalleCarga', 'GET', { id: id }, function (d) { self.mostrarCarga(d, false); });
        },

        /** Detalle de una carga; si es un cambio por revisar (VALIDADA), con el botón Publicar. */
        mostrarCarga: function (d, esRevision) {
            var c = d.Encabezado || {}, f = d.Filas || [], self = this, $c = $('<div></div>');
            $c.append($('<p class="mb-2"></p>').append(insignia(ESTADO_CARGA, c.estado)).append(' ').append($('<span></span>').text(c.mensaje || '')));
            var filas = [];
            for (var i = 0; i < f.length; i++) {
                var r = f[i];
                filas.push([r.error ? $('<span class="text-danger"></span>').text(r.error) : (ACCION[r.accion] || r.accion || ''),
                    r.nom_nodo, r.clave_nodo, r.clave_padre_anterior || '–', r.accion === 'BAJA' ? '–' : (r.clave_nodo_padre || '–')]);
            }
            if (filas.length) { $c.append(tabla(['Qué pasa', 'Nodo', 'Clave', 'Colgaba de', 'Cuelga de'], filas)); }
            else if (c.estado !== 'SIN_CAMBIOS') { $c.append('<p class="text-secondary small mb-0">Sin diferencias que mostrar.</p>'); }

            var $botones = null;
            if (esRevision && c.estado === 'VALIDADA') {
                $c.append('<p class="small text-secondary mt-3 mb-0">Revisa el cambio. Al publicar, Mi equipo y Solo su línea lo toman de inmediato; las poblaciones ya congeladas no cambian.</p>');
                $botones = $('<button type="button" class="btn btn-radar"><i class="bi bi-check-lg me-1"></i>Publicar</button>').on('click', function () {
                    var $b = $(this).prop('disabled', true);
                    self.post('PublicarCarga', { IdCarga: c.id_carga }, function () {
                        cerrarModal();
                        var id = parseInt($('#raJerArbolEst').val(), 10);
                        delete self.arboles[id];
                        self.cargarArbol();
                        RE.api.llamar('Resumen', 'GET', null, function (r) { self.resumen = r; self.pintarResumen(); });
                    }, function (resp) { $b.prop('disabled', false); U.toast(resp.Mensaje, 'error'); });
                });
            }
            modal((esRevision ? 'Cambio por publicar' : 'Carga') + ' #' + c.id_carga + ' · ' + mesTexto(c.cve_mes), $c, $botones);
        },

        // ==================================================================
        // Poblaciones
        // ==================================================================
        cargarPoblaciones: function () {
            var $b = $('#raJerPob').empty(), todas = $('#raJerPobCanceladas').is(':checked');
            $b.append('<tr><td colspan="9" class="text-secondary"><span class="spinner-border spinner-border-sm me-2"></span>Cargando…</td></tr>');
            RE.api.llamar('Ejecuciones', 'GET', todas ? null : { estado: 'CONGELADA' }, function (d) {
                $b.empty();
                if (!d.length) { $b.append('<tr><td colspan="9" class="text-secondary">Todavía no hay poblaciones congeladas. Usa <strong>Nueva población</strong>.</td></tr>'); return; }
                for (var i = 0; i < d.length; i++) {
                    var x = d[i], cancelada = x.estado === 'CANCELADA';
                    var para = x.tipo_ejecucion === 'ENCUESTA' ? (x.nombre_encuesta || 'Encuesta ' + x.id_version) : 'Noticia' + (x.id_version ? ' ' + x.id_version : '');
                    var dirigida = x.registro_raiz ? 'Dependientes de ' + (x.nom_raiz || x.registro_raiz)
                        : (x.clave_nodo_raiz === 'R' ? 'Toda la estructura' : (x.nom_raiz || x.clave_nodo_raiz));
                    var filtros = [];
                    if (x.profundidad_max !== null && x.profundidad_max !== undefined) { filtros.push(x.profundidad_max + ' nivel(es)'); }
                    if (x.solo_operativos) { filtros.push('solo operativos'); }
                    if (x.clave_puesto) { filtros.push('puesto ' + x.clave_puesto); }
                    var $acc = $('<td class="text-end text-nowrap"></td>')
                        .append($('<button type="button" class="btn btn-sm btn-outline-secondary me-1"></button>').attr('data-ver', x.id_ejecucion)
                            .text(x.tipo_ejecucion === 'ENCUESTA' && !cancelada ? 'Avance' : 'Ver'));
                    if (!cancelada) { $acc.append($('<button type="button" class="ra-ico" title="Cancelar"><i class="bi bi-x-circle"></i></button>').attr('data-cancelar', x.id_ejecucion)); }
                    $b.append($('<tr></tr>').toggleClass('text-secondary', cancelada)
                        .append($('<td></td>').text(x.id_ejecucion))
                        .append($('<td></td>').text(x.nombre || '–'))
                        .append($('<td class="small"></td>').text(para))
                        .append($('<td class="small"></td>').text(x.nombre_estructura || ''))
                        .append($('<td class="small"></td>').text(dirigida + (filtros.length ? ' · ' + filtros.join(', ') : '')))
                        .append($('<td class="text-center"></td>').text(x.total_usuarios))
                        .append($('<td></td>').append($('<span class="badge"></span>').addClass(cancelada ? 'text-bg-secondary' : 'text-bg-info').text(cancelada ? 'Cancelada' : 'Congelada')))
                        .append($('<td class="small"></td>').text(U.formatoFecha(x.fec_congelado) + ' · ' + mesTexto(x.cve_mes)))
                        .append($acc));
                }
            });
        },

        verPoblacion: function (id) {
            RE.api.llamar('Ejecucion', 'GET', { id: id }, function (d) {
                var x = d.Encabezado || {}, personas = d.Filas || [];
                var pintar = function (avance) {
                    var $c = $('<div></div>'), filas = [], i;
                    if (avance) {
                        var r = avance.Encabezado || {};
                        $c.append($('<div class="d-flex flex-wrap gap-3 mb-3"></div>')
                            .append($('<div class="ra-jer-kpi"></div>').append($('<div class="ra-jer-kpi-v"></div>').text(n(r.porcentaje) + ' %')).append('<div class="small text-secondary">contestaron</div>'))
                            .append($('<div class="ra-jer-kpi"></div>').append($('<div class="ra-jer-kpi-v"></div>').text(n(r.contestaron) + ' de ' + n(r.total_usuarios))).append('<div class="small text-secondary">personas</div>'))
                            .append($('<div class="ra-jer-kpi"></div>').append($('<div class="ra-jer-kpi-v"></div>').text(n(r.pendientes))).append('<div class="small text-secondary">faltan</div>'))
                            .append($('<div class="ra-jer-kpi"></div>').append($('<div class="ra-jer-kpi-v"></div>').text(n(r.fuera_poblacion))).append('<div class="small text-secondary">respuestas de fuera de la lista</div>')));
                        var p = avance.Filas || [];
                        for (i = 0; i < p.length; i++) {
                            filas.push([p[i].nombre, p[i].registro, p[i].nom_unidad || '',
                                p[i].contesto ? $('<span class="badge text-bg-success"></span>').text('Sí · ' + p[i].respuestas) : $('<span class="badge text-bg-light border">Falta</span>'),
                                p[i].ultima_respuesta ? U.formatoFecha(p[i].ultima_respuesta) : '']);
                        }
                        $c.append(tabla(['Persona', 'Registro', 'Unidad', 'Contestó', 'Última respuesta'], filas));
                    } else {
                        for (i = 0; i < personas.length; i++) {
                            filas.push([personas[i].nombre, personas[i].registro, personas[i].nom_unidad || '', personas[i].es_titular ? 'Titular' : '', personas[i].profundidad]);
                        }
                        $c.append(tabla(['Persona', 'Registro', 'Unidad', '', 'Nivel'], filas));
                    }
                    if (x.estado === 'CANCELADA') {
                        $c.prepend($('<div class="alert alert-secondary small"></div>').text('Cancelada el ' + U.formatoFecha(x.fec_cancela) + (x.motivo_cancela ? ': ' + x.motivo_cancela : '') + '. La lista se conserva como evidencia.'));
                    }
                    modal((x.nombre || 'Población #' + x.id_ejecucion) + ' · ' + n(x.total_usuarios) + ' personas', $c, null);
                };
                if (x.tipo_ejecucion === 'ENCUESTA') {
                    RE.api.llamar('Avance', 'GET', { id: id }, function (a) { pintar(a); }, function () { pintar(null); });
                } else { pintar(null); }
            });
        },

        cancelar: function (id) {
            var self = this;
            U.confirmar('Cancelar población', 'La lista se conserva como evidencia, pero ya no se usa para generar noticias ni para medir la encuesta.', 'Cancelar población', function () {
                self.post('Cancelar', { IdEjecucion: id }, function () { self.cargarPoblaciones(); });
            });
        },

        nuevaPoblacion: function () {
            var self = this;
            $('#raJerPobError, #raJerPobPrevia').addClass('d-none').empty();
            $('#raJerPobNombre, #raJerPobProf, #raJerPobPuesto, #raJerPobVersion').val('');
            $('#raJerPobOper').prop('checked', false);
            $('#raJerPobModo').val('TODA');
            var abrir = function () {
                self.formTipo();
                self.formRaiz();
                bootstrap.Modal.getOrCreateInstance($('#raJerPobModal')[0]).show();
            };
            if (this.encuestas) { abrir(); return; }
            RE.api.llamar('Encuestas', 'GET', null, function (d) {
                self.encuestas = d;
                var $s = $('#raJerPobEncuesta').empty();
                for (var i = 0; i < d.length; i++) {
                    $s.append($('<option></option>').val(String(d[i].id_version))
                        .text(d[i].nombre + ' · v' + d[i].numero_version + ' (' + d[i].estatus + ')'));
                }
                if (!d.length) { $('#raJerPobTipo').val('NOTICIA'); }
                abrir();
            });
        },

        formTipo: function () {
            var enc = $('#raJerPobTipo').val() === 'ENCUESTA';
            $('#raJerPobEncuestaCaja').toggleClass('d-none', !enc);
            $('#raJerPobVersionCaja').toggleClass('d-none', enc);
            $('#raJerPobPrevia').addClass('d-none');
        },

        formRaiz: function () {
            var modo = $('#raJerPobModo').val(), id = parseInt($('#raJerPobEst').val(), 10);
            $('#raJerPobPrevia').addClass('d-none');
            $('#raJerPobRaizCaja').toggleClass('d-none', modo === 'TODA');
            if (modo === 'TODA' || isNaN(id)) { return; }
            $('#raJerPobRaizEtiqueta').text(modo === 'PERSONA' ? 'Persona' : 'Unidad');
            this.traerArbol(id, function (a) {
                var $s = $('#raJerPobRaiz').empty(), lista = [];
                for (var i = 0; i < a.nodos.length; i++) {
                    var x = a.nodos[i];
                    if ((modo === 'PERSONA' && x.tipo_nodo === 'P' && (x.es_titular || (a.hijos[x.id_nodo] || []).length)) ||
                        (modo === 'NODO' && x.tipo_nodo === 'U')) { lista.push(x); }
                }
                lista.sort(function (m, o) { return m.nom_nodo < o.nom_nodo ? -1 : (m.nom_nodo > o.nom_nodo ? 1 : 0); });
                for (var j = 0; j < lista.length; j++) {
                    var y = lista[j], padre = a.porId[y.id_nodo_padre];
                    $s.append($('<option></option>').val(modo === 'PERSONA' ? String(y.num_empleado) : y.clave_nodo)
                        .text(y.nom_nodo + (modo === 'PERSONA' ? ' · ' + y.num_empleado + (padre ? ' · ' + padre.nom_nodo : '') : ' (' + y.clave_nodo + ')')));
                }
                if (!lista.length) { $s.append('<option value="">Nadie con dependientes en esta estructura</option>'); }
            });
        },

        datosPoblacion: function () {
            var modo = $('#raJerPobModo').val(), tipo = $('#raJerPobTipo').val(), raiz = $('#raJerPobRaiz').val();
            var ver = tipo === 'ENCUESTA' ? $('#raJerPobEncuesta').val() : $.trim($('#raJerPobVersion').val());
            var prof = $.trim($('#raJerPobProf').val()), puesto = $.trim($('#raJerPobPuesto').val());
            return {
                Tipo: tipo,
                IdVersion: ver ? parseInt(ver, 10) : null,
                IdEstructura: parseInt($('#raJerPobEst').val(), 10),
                RegistroRaiz: modo === 'PERSONA' && raiz ? parseInt(raiz, 10) : null,
                ClaveNodoRaiz: modo === 'NODO' ? raiz : null,
                ProfundidadMax: prof === '' ? null : parseInt(prof, 10),
                SoloOperativos: $('#raJerPobOper').is(':checked'),
                ClavePuesto: puesto === '' ? null : parseInt(puesto, 10),
                Nombre: $.trim($('#raJerPobNombre').val())
            };
        },

        congelar: function (simular) {
            var datos = this.datosPoblacion(), self = this, $e = $('#raJerPobError').addClass('d-none');
            if (($('#raJerPobModo').val() !== 'TODA') && !(datos.RegistroRaiz || datos.ClaveNodoRaiz)) {
                $e.removeClass('d-none').text('Elige a quién va dirigida.');
                return;
            }
            var $botones = $('#raJerPobSimular, #raJerPobCongelar').prop('disabled', true);
            RE.api.llamar(simular ? 'Simular' : 'Congelar', 'POST', datos, function (d, resp) {
                $botones.prop('disabled', false);
                if (simular) {
                    var $p = $('#raJerPobPrevia').removeClass('d-none').empty(), filas = [];
                    for (var i = 0; i < d.length; i++) { filas.push([d[i].nombre, d[i].registro, d[i].nom_unidad || '', d[i].es_titular ? 'Titular' : '', d[i].profundidad]); }
                    $p.append($('<div class="fw-semibold mb-2"></div>').text(d.length ? d.length + ' persona' + (d.length === 1 ? '' : 's') + ' quedarían en la lista' : 'Nadie cumple: la lista quedaría vacía.'));
                    if (filas.length) { $p.append(tabla(['Persona', 'Registro', 'Unidad', '', 'Nivel'], filas)); }
                    return;
                }
                bootstrap.Modal.getOrCreateInstance($('#raJerPobModal')[0]).hide();
                U.toast(resp.Mensaje, 'ok');
                self.encuestas = null;
                self.cargarPoblaciones();
            }, function (resp) {
                $botones.prop('disabled', false);
                $e.removeClass('d-none').text(resp.Mensaje || RE.textos.errorInesperado);
            });
        }
    };

    $(function () { RE.jerarquia.iniciar(); });
})(RadarEditor, jQuery);
