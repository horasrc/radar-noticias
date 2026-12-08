/* ==========================================================================
   RADAR · Administrador de noticias (P7)
   15-noticias-asistente: crear / editar una noticia en 6 pasos, con la
   vista previa de la plantilla siempre a la vista.

     1 Ubicación y destinatario   (Vista > Sección > Grupo, y la persona)
     2 Diseño                     (plantilla)
     3 Contenido                  (solo los campos que usa la plantilla)
     4 Acción                     (objeto: modal, liga, vista, vacío)
     5 Relación                   (principal / hija de otra / sus hijas)
     6 Vigencia y orden
   ========================================================================== */

(function (RN, RE, $) {
    'use strict';

    var U = RE.util;
    var PASOS = 6;

    var W = RN.asistente = {
        n: null,
        paso: 1,
        candidatos: [],
        llaveCandidatos: '',
        modo: 'datos',
        $m: null,

        iniciar: function () {
            var $m = W.$m = $('#rnModalNoticia');
            if (!$m.length) { return; }
            W.construirContenido();

            $m.on('click', '.rn-paso-ir', function () { W.irA(U.entero($(this).attr('data-paso'), 1)); });
            $m.on('click', '.rn-anterior', function () { W.irA(W.paso - 1); });
            $m.on('click', '.rn-siguiente', function () {
                var e = W.errorPaso(W.paso);
                if (e) { U.toast(e, 'aviso'); return; }
                W.irA(W.paso + 1);
            });
            $m.on('click', '.rn-guardar-noticia', function () { W.guardar(); });

            // Cualquier cambio de campo actualiza el modelo y la vista previa
            $m.on('input change', '[data-campo]', function () { W.leer(); W.previa(); });

            // Ubicación en cascada
            $m.on('change', '.rn-sel-vista', function () { W.pintarSecciones(); W.pintarGrupos(); W.alCambiarGrupo(); });
            $m.on('change', '.rn-sel-seccion', function () { W.pintarGrupos(); W.alCambiarGrupo(); });
            $m.on('change', '[data-campo="IdGrupo"]', function () { W.alCambiarGrupo(); });

            // Destinatario
            $m.on('submit', '.rn-buscar-persona', function (e) { e.preventDefault(); W.buscarPersona(); });
            $m.on('click', '.rn-persona', function () {
                var p = $(this).data('persona');
                W.$m.find('[data-campo="Registro"]').val(p.Registro);
                W.$m.find('[data-campo="CvePuesto"]').val(p.ClavePuesto);
                W.$m.find('[data-campo="Cencos"]').val(p.Cencos === null || p.Cencos === undefined ? '' : p.Cencos);
                W.$m.find('[data-campo="IdEstructura"]').val(p.IdEstructura);
                W.$m.find('.rn-personas').empty();
                W.leer();
                W.pintarDestinatario(p);
                W.previa();
            });
            $m.on('change', '[data-campo="Registro"], [data-campo="CvePuesto"], [data-campo="Cencos"]', function () { W.pintarDestinatario(null); });

            // Plantilla
            $m.on('input', '.rn-plantilla-buscar', function () { W.pintarPlantillas(); });
            $m.on('click', '.rn-plantilla', function () {
                W.n.IdPlantilla = U.entero($(this).attr('data-id'), 0);
                W.pintarPlantillas();
                W.mostrarCamposContenido();
                W.previa();
            });
            $m.on('change', '.rn-todos-campos', function () { W.mostrarCamposContenido(); });

            // Acción
            $m.on('input', '.rn-accion-buscar', function () { W.pintarAcciones(); });
            $m.on('click', '.rn-acciones-paso .rn-accion', function () {
                W.n.IdObjeto = U.entero($(this).attr('data-id'), 0);
                W.pintarAcciones();
                W.previa();
            });

            // Requisito1 · punto 2: encuesta
            $m.on('change', '.rn-sel-encuesta', function () { W.n.IdEncuesta = U.entero($(this).val(), 0) || null; W.previa(); });
            $m.on('input', '.rn-encuesta-buscar', function () { W.pintarEncuestas(); });
            // Modal_Popup: la encuesta elegida llena el parámetro con la vista parcial del módulo Captura Dinámica
            $m.on('change', '.rn-param-encuesta', function () {
                var id = U.entero($(this).val(), 0);
                if (!id) { return; }
                $m.find('#rnAccionPersona').val(W.RUTA_ENCUESTA + id).trigger('change');
            });
            $m.on('input', '#rnAccionPersona', function () { W.pintarParamEncuesta(); });

            // Requisito1 · punto 1: conexión con otros elementos
            $m.on('change', '.rn-dest', function () {
                W.n[$(this).attr('data-campo')] = U.entero($(this).val(), 0) || null;
                W.pintarDiagrama();
                W.previa();
            });

            // Relación
            $m.on('change', 'input[name="rnRelacion"]', function () {
                if ($(this).val() === 'principal') { W.n.IdNoticiaPadre = 0; }
                else if (!W.n.IdNoticiaPadre) { W.n.IdNoticiaPadre = U.entero($m.find('.rn-sel-padre').val(), 0); }
                W.pintarRelacion();
            });
            $m.on('change', '.rn-sel-padre', function () { W.n.IdNoticiaPadre = U.entero($(this).val(), 0); W.pintarRelacion(); });
            $m.on('change', '.rn-hija', function () {
                var ids = [];
                $m.find('.rn-hija:checked').each(function () { ids.push(U.entero($(this).val(), 0)); });
                W.n.Hijas = ids;
                W.pintarDiagrama();
            });

            // Vista previa
            $m.on('click', '.rn-previa-modo', function () {
                W.modo = $(this).attr('data-modo');
                $m.find('.rn-previa-modo').removeClass('active');
                $(this).addClass('active');
                W.previa();
            });
            $m.on('change', '.rn-simular', function () { W.previa(); });
        },

        // ------------------------------------------------------------------
        /** op: { idGrupo } para nueva, { idNoticia, duplicar } para editar / duplicar. */
        abrir: function (op) {
            var A = RN.adm;
            if (!A.cat || !A.arbol) { return; }
            if (op.idNoticia) {
                RE.api.llamar('Noticia', 'GET', { id: op.idNoticia }, function (n) {
                    if (op.duplicar) {
                        n.IdNoticia = null;
                        n.IdNoticiaPadre = 0;
                        n.Hijas = [];
                        n.Activo = true;
                    }
                    W.mostrar(n, op.duplicar ? 'Duplicar noticia #' + op.idNoticia : 'Noticia #' + n.IdNoticia, !!op.duplicar);
                });
                return;
            }
            W.mostrar(W.nueva(op.idGrupo), 'Nueva noticia', false);
        },

        nueva: function (idGrupo) {
            var c = RN.adm.cat, vacio = null, i;
            for (i = 0; i < c.Objetos.length && !vacio; i++) {
                var t = RN.acciones.tipo(c, c.Objetos[i].IdTipoObjeto);
                if (c.Objetos[i].Activo && t && t.Activo && t.Clase === 'Vacio') { vacio = c.Objetos[i]; }
            }
            var consulta = U.buscar(c.Consultas, function (x) { return x.Activo; });
            var hoy = new Date();
            return {
                IdNoticia: null, IdGrupo: idGrupo || 0, IdPlantilla: 0, IdObjeto: vacio ? vacio.IdObjeto : 0,
                IdOrigen: c.Origenes.length ? c.Origenes[0].Id : 0, IdConsulta: consulta ? consulta.Id : 0,
                Registro: null, CvePuesto: null, Cencos: null, IdEstructura: null,
                EsPrincipal: false, Posicion: 0, IdNoticiaPadre: 0, Hijas: [], Activo: true,
                FecIni: hoy.getFullYear() + '-' + U.dosDigitos(hoy.getMonth() + 1) + '-' + U.dosDigitos(hoy.getDate()),
                FechaMetrica: null, FecFin: null
            };
        },

        mostrar: function (n, titulo, duplicando) {
            var $m = W.$m;
            W.n = n;
            if (!W.n.Hijas) { W.n.Hijas = []; }
            W.candidatos = [];
            W.llaveCandidatos = '';
            $m.find('.rn-asistente-titulo').text(titulo);
            $m.find('.rn-aviso-duplicar').toggleClass('d-none', !duplicando);
            $m.find('.rn-plantilla-buscar, .rn-accion-buscar').val('');
            $m.find('.rn-personas').empty();
            $m.find('.rn-buscar-persona input').val('');
            $m.find('.rn-todos-campos').prop('checked', false);

            // Selects de catálogo
            var opt = function (lista, sel) {
                var h = '';
                for (var i = 0; i < lista.length; i++) {
                    if (!lista[i].Activo && lista[i].Id !== sel) { continue; }
                    h += '<option value="' + lista[i].Id + '">' + U.escapar(lista[i].Nombre + (lista[i].Activo ? '' : ' (inactiva)')) + '</option>';
                }
                return h;
            };
            $m.find('[data-campo="IdOrigen"]').html(opt(RN.adm.cat.Origenes, n.IdOrigen));
            $m.find('[data-campo="IdConsulta"]').html(opt(RN.adm.cat.Consultas, n.IdConsulta));
            $m.find('.rn-encuesta-buscar').val('');
            W.pintarEncuestas();
            $m.find('.rn-dest').each(function () {
                $(this).html(RN.opcionesDestino(RN.adm.arbol, $(this).attr('data-nivel'), n[$(this).attr('data-campo')]));
            });

            // Ubicación
            var r = RN.adm.ruta(n.IdGrupo);
            W.pintarVistas(r.vista ? r.vista.IdVista : null);
            W.pintarSecciones(r.seccion ? r.seccion.IdSeccion : null);
            W.pintarGrupos(n.IdGrupo);

            RN.ui.llenar($m.find('.rn-asistente-campos'), n);
            W.pintarDestinatario(null);
            W.pintarPlantillas();
            W.mostrarCamposContenido();
            W.pintarAcciones();
            W.irA(1);
            bootstrap.Modal.getOrCreateInstance($m[0]).show();
            W.previa();
        },

        leer: function () {
            RN.ui.leer(W.$m.find('.rn-asistente-campos'), W.n);
            W.n.IdGrupo = U.entero(W.n.IdGrupo, 0);
        },

        irA: function (paso) {
            paso = U.limitar(paso, 1, PASOS);
            W.paso = paso;
            var $m = W.$m;
            $m.find('.rn-paso').addClass('d-none').filter('[data-paso="' + paso + '"]').removeClass('d-none');
            $m.find('.rn-paso-ir').each(function () {
                var p = U.entero($(this).attr('data-paso'), 0);
                $(this).toggleClass('active', p === paso).attr('aria-current', p === paso ? 'step' : null);
                $(this).find('.rn-paso-ok').toggleClass('d-none', !!W.errorPaso(p, true) || p === paso);
            });
            $m.find('.rn-anterior').prop('disabled', paso === 1);
            $m.find('.rn-siguiente').toggleClass('d-none', paso === PASOS);
            if (paso === 5) { W.cargarCandidatos(); }
        },

        /** Lo mínimo de cada paso para continuar (el servidor valida todo al guardar). */
        errorPaso: function (p, silencioso) {
            var n = W.n;
            if (!n) { return null; }
            if (p === 1) {
                if (!n.IdGrupo) { return 'Elige el grupo de noticias (vista › sección › grupo).'; }
                if (!n.Registro || !n.CvePuesto || n.Cencos === null || n.Cencos === undefined) { return 'Elige para quién es la noticia: busca a la persona o escribe registro, puesto y centro de costos.'; }
            }
            if (p === 2 && !n.IdPlantilla) { return 'Elige una plantilla.'; }
            if (p === 3) { return RN.ui.validar(W.$m.find('.rn-paso[data-paso="3"]'), silencioso); }
            if (p === 4 && !n.IdObjeto) { return 'Elige la acción (si no debe hacer nada, una de tipo Vacio).'; }
            if (p === 4 && W.esEncuesta() && !U.entero(n.IdEncuesta, 0)) { return 'Elige la encuesta: la acción es de tipo ENCUESTA DINAMICA.'; }
            if (p === 5 && n.IdNoticiaPadre && n.IdNoticiaPadre === n.IdNoticia) { return 'Una noticia no puede ser hija de sí misma.'; }
            if (p === 6) { return RN.ui.validar(W.$m.find('.rn-paso[data-paso="6"]'), silencioso); }
            return null;
        },

        // ------------------------------------------------------------------
        // Paso 1 · Ubicación y destinatario
        // ------------------------------------------------------------------
        pintarVistas: function (sel) {
            var A = RN.adm, h = '<option value="">Elige una vista…</option>';
            for (var i = 0; i < A.arbol.Vistas.length; i++) {
                var v = A.arbol.Vistas[i];
                if (v.Activo || v.IdVista === sel) { h += '<option value="' + v.IdVista + '">' + U.escapar(v.Nombre) + '</option>'; }
            }
            W.$m.find('.rn-sel-vista').html(h).val(sel ? String(sel) : '');
        },

        pintarSecciones: function (sel) {
            var A = RN.adm, idV = U.entero(W.$m.find('.rn-sel-vista').val(), 0), h = '<option value="">Elige una sección…</option>';
            for (var i = 0; i < A.arbol.Secciones.length; i++) {
                var s = A.arbol.Secciones[i];
                if (s.IdVista === idV && (s.Activo || s.IdSeccion === sel)) { h += '<option value="' + s.IdSeccion + '">' + U.escapar(s.Nombre) + '</option>'; }
            }
            W.$m.find('.rn-sel-seccion').html(h).val(sel ? String(sel) : '');
        },

        pintarGrupos: function (sel) {
            var A = RN.adm, idS = U.entero(W.$m.find('.rn-sel-seccion').val(), 0), h = '<option value="">Elige un grupo…</option>';
            for (var i = 0; i < A.arbol.Grupos.length; i++) {
                var g = A.arbol.Grupos[i];
                if (g.IdSeccion === idS && (g.Activo || g.IdGrupo === sel)) {
                    h += '<option value="' + g.IdGrupo + '">' + U.escapar(g.Nombre) + ' (' + g.HijosActivos + ' noticias)</option>';
                }
            }
            W.$m.find('[data-campo="IdGrupo"]').html(h).val(sel ? String(sel) : '');
        },

        alCambiarGrupo: function () {
            W.leer();
            W.pintarRuta();
            W.previa();
        },

        pintarRuta: function () {
            var r = RN.adm.ruta(W.n.IdGrupo), $r = W.$m.find('.rn-ruta-noticia');
            if (!r.grupo) { $r.html('<span class="text-secondary">Elige vista, sección y grupo.</span>'); return; }
            $r.html('<i class="bi bi-diagram-3 me-1"></i>Esta noticia pertenece al grupo <strong>' + U.escapar(r.grupo.Nombre) +
                '</strong>, que pertenece a la sección <strong>' + U.escapar(r.seccion ? r.seccion.Nombre : '?') +
                '</strong> de la vista <strong>' + U.escapar(r.vista ? r.vista.Nombre : '?') + '</strong>.');
        },

        buscarPersona: function () {
            var texto = $.trim(W.$m.find('.rn-buscar-persona input').val());
            if (texto.length < 2) { U.toast('Escribe al menos 2 letras o el registro.', 'aviso'); return; }
            RE.api.llamar('BuscarPersona', 'GET', { texto: texto }, function (lista) {
                var $l = W.$m.find('.rn-personas').empty();
                if (!lista.length) { $l.html('<div class="small text-secondary">Nadie en la plantilla vigente coincide.</div>'); return; }
                for (var i = 0; i < lista.length && i < 20; i++) {
                    var p = lista[i];
                    $('<button type="button" class="list-group-item list-group-item-action rn-persona">')
                        .data('persona', p)
                        .html('<strong>' + U.escapar(p.Nombre) + '</strong> <span class="text-secondary">· ' + p.Registro + '</span>' +
                            '<div class="small text-secondary">' + U.escapar(p.NombrePuesto || ('Puesto ' + p.ClavePuesto)) + ' · ' + U.escapar(p.NombreEstructura || '') +
                            (p.Sucursal ? ' · ' + U.escapar(p.Sucursal) : '') + ' · cc ' + U.escapar(p.Cencos === null ? '—' : p.Cencos) + '</div>')
                        .appendTo($l);
                }
            });
        },

        pintarDestinatario: function (p) {
            var n = W.n, $d = W.$m.find('.rn-destinatario');
            if (p) {
                $d.html('<i class="bi bi-person-check me-1"></i>Para <strong>' + U.escapar(p.Nombre) + '</strong> (' + p.Registro + ', ' +
                    U.escapar(p.NombrePuesto || p.ClavePuesto) + (p.Cencos === null ? ', <span class="text-radar">sin centro de costos: escríbelo</span>' : '') + ').');
            } else if (n.Registro) {
                $d.html('<i class="bi bi-person me-1"></i>Para el registro <strong>' + U.escapar(n.Registro) + '</strong>, puesto ' + U.escapar(n.CvePuesto || '—') +
                    ', centro de costos ' + U.escapar(n.Cencos === null || n.Cencos === undefined ? '—' : n.Cencos) + '.');
            } else {
                $d.html('<span class="text-secondary">La noticia se muestra solo a la persona con ese registro, puesto y centro de costos.</span>');
            }
        },

        // ------------------------------------------------------------------
        // Paso 2 · Plantilla
        // ------------------------------------------------------------------
        plantilla: function () {
            var id = W.n.IdPlantilla;
            return U.buscar(RN.adm.cat.Plantillas, function (p) { return p.IdPlantilla === id; });
        },

        pintarPlantillas: function () {
            var f = $.trim(W.$m.find('.rn-plantilla-buscar').val() || '').toLowerCase(), html = '', lista = RN.adm.cat.Plantillas;
            for (var i = 0; i < lista.length; i++) {
                var p = lista[i];
                if (!p.Activo && p.IdPlantilla !== W.n.IdPlantilla) { continue; }
                if (f && (p.Nombre + ' ' + (p.Descripcion || '')).toLowerCase().indexOf(f) < 0) { continue; }
                var c = RN.comodinesDe(p.Detalle), t = 0, ic = 0, co = 0;
                for (var j = 0; j < c.usados.length; j++) {
                    var d = RN.comodin(c.usados[j]);
                    if (d.icono) { ic++; } else if (d.color) { co++; } else if (d.grupo === 'Textos') { t++; }
                }
                html += '<button type="button" class="rn-plantilla' + (p.IdPlantilla === W.n.IdPlantilla ? ' rn-sel' : '') + '" data-id="' + p.IdPlantilla + '">' +
                    '<span class="fw-semibold d-block">' + U.escapar(p.Nombre) + (p.Activo ? '' : ' <span class="badge text-bg-secondary">inactiva</span>') + '</span>' +
                    '<span class="small text-secondary d-block">' + U.escapar(p.Descripcion || '') + '</span>' +
                    '<span class="small d-block mt-1"><span class="badge text-bg-light border">' + t + ' textos</span> ' +
                    '<span class="badge text-bg-light border">' + ic + ' iconos</span> <span class="badge text-bg-light border">' + co + ' colores</span>' +
                    (p.Usos ? ' <span class="badge text-bg-light border">' + p.Usos + ' noticias</span>' : '') + '</span></button>';
            }
            W.$m.find('.rn-plantillas').html(html || '<div class="small text-secondary">Sin plantillas que coincidan.</div>');
            var pl = W.plantilla();
            W.$m.find('.rn-plantilla-elegida').html(pl ? 'Plantilla elegida: <strong>' + U.escapar(pl.Nombre) + '</strong>' : 'Aún no eliges plantilla.');
        },

        // ------------------------------------------------------------------
        // Paso 3 · Contenido (campos según los comodines de la plantilla)
        // ------------------------------------------------------------------
        construirContenido: function () {
            var ui = RN.ui, h = '', k;
            for (k = 1; k <= 5; k++) {
                h += '<div class="row g-2 rn-fila-campo" data-usa="txt' + k + ' clr_txt' + k + '">' +
                    ui.campoTexto('Val' + k, 'Texto ' + k, { max: 250, col: 'col-md-8', placeholder: RN.comodin('txt' + k).ejemplo }) +
                    ui.campoColor('ColorVal' + k, 'Color del texto ' + k, { col: 'col-md-4' }) + '</div>';
            }
            h += '<div class="row g-2 rn-fila-campo" data-usa="ico clr_ico">' +
                ui.campoIcono('Icono', 'Icono principal', { col: 'col-md-8' }) + ui.campoColor('ColorIcono', 'Color del icono', { col: 'col-md-4' }) + '</div>';
            for (k = 1; k <= 3; k++) {
                h += '<div class="row g-2 rn-fila-campo" data-usa="ico_mini' + k + ' clr_ico_mini' + k + '">' +
                    ui.campoIcono('IconoMini' + k, 'Icono chico ' + k, { col: 'col-md-8' }) +
                    ui.campoColor('ColorIconoMini' + k, 'Color icono chico ' + k, { col: 'col-md-4' }) + '</div>';
            }
            h += '<div class="row g-2 rn-fila-campo" data-usa="clr_brd clr_bkg">' +
                ui.campoColor('ColorBorder', 'Color de borde de la noticia', { col: 'col-md-6' }) +
                ui.campoColor('ColorBackground', 'Color de fondo de la noticia', { col: 'col-md-6' }) + '</div>';
            W.$m.find('.rn-campos-contenido').html(h);
        },

        mostrarCamposContenido: function () {
            var pl = W.plantilla(), usados = pl ? RN.comodinesDe(pl.Detalle).usados : [], todos = W.$m.find('.rn-todos-campos').is(':checked');
            var visibles = 0;
            W.$m.find('.rn-fila-campo').each(function () {
                var usa = $(this).attr('data-usa').split(' '), ok = todos;
                for (var i = 0; i < usa.length && !ok; i++) { if (usados.indexOf(usa[i]) >= 0) { ok = true; } }
                // Dentro de la fila, se ocultan los campos que la plantilla no usa
                $(this).find('[data-campo]').each(function () {
                    var campo = $(this).attr('data-campo');
                    var c = U.buscar(RN.comodines, function (x) { return x.campo === campo; });
                    $(this).closest('[class^="col-"], [class*=" col-"]').toggleClass('d-none', !todos && !!c && usados.indexOf(c.c) < 0);
                });
                $(this).toggleClass('d-none', !ok);
                if (ok) { visibles++; }
            });
            W.$m.find('.rn-sin-campos').toggleClass('d-none', visibles > 0 || !pl);
            var sist = [];
            for (var j = 0; j < usados.length; j++) {
                var d = RN.comodin(usados[j]);
                if (d.sistema) { sist.push('{' + d.c + '}'); }
            }
            W.$m.find('.rn-comodines-sistema').html(sist.length
                ? '<i class="bi bi-info-circle me-1"></i>RADAR llena solo: ' + U.escapar(sist.join(' ')) + ' (con la acción del paso 4 y el nombre de la plantilla).' : '');
        },

        // ------------------------------------------------------------------
        // Paso 4 · Acción
        // ------------------------------------------------------------------
        pintarAcciones: function () {
            var c = RN.adm.cat;
            W.$m.find('.rn-acciones-paso').html(RN.acciones.html(c, W.n.IdObjeto, W.$m.find('.rn-accion-buscar').val()));
            var o = RN.acciones.objeto(c, W.n.IdObjeto), t = o ? RN.acciones.tipo(c, o.IdTipoObjeto) : null;
            W.$m.find('.rn-accion-elegida').html(o
                ? 'Acción elegida: <strong>' + U.escapar(o.Nombre) + '</strong> · ' + U.escapar(RN.acciones.resumen(o, t))
                : 'Aún no eliges acción.');
            var popup = !!(t && t.Clase === 'Modal_Popup');
            W.$m.find('.rn-ayuda-param').toggleClass('text-radar', popup);
            // Requisito1 · punto 2: con ENCUESTA DINAMICA se elige la encuesta; con otra acción no aplica
            var enc = RN.esEncuesta(t);
            W.$m.find('.rn-encuesta-wrap').toggleClass('d-none', !enc);
            if (!enc && W.n.IdEncuesta) { W.n.IdEncuesta = null; W.$m.find('.rn-sel-encuesta').val(''); }
            // Con ENCUESTA DINAMICA el clic abre la encuesta elegida arriba: el parámetro no se usa
            W.$m.find('.rn-param-wrap').toggleClass('d-none', enc);
            // Con Modal_Popup se puede elegir una encuesta del módulo para llenar el parámetro
            W.$m.find('.rn-param-encuesta-wrap').toggleClass('d-none', !popup);
            if (popup) { W.pintarParamEncuesta(); }
        },

        /** Vista parcial del módulo Captura Dinámica que abre una acción Modal_Popup (+ id de la encuesta). */
        RUTA_ENCUESTA: '../CapturasDinamicas/CapturaParcial/',

        /** Lista de encuestas del módulo para el parámetro de Modal_Popup; marca la que ya trae el parámetro. */
        pintarParamEncuesta: function () {
            var lista = RN.adm.cat.Encuestas || [], i, h = '<option value="">Elegir encuesta del módulo para el parámetro…</option>';
            var m = /CapturasDinamicas\/Captura(?:Parcial)?\/(\d+)/i.exec(W.$m.find('#rnAccionPersona').val() || '');
            var sel = m ? U.entero(m[1], 0) : 0;
            for (i = 0; i < lista.length; i++) {
                if (!lista[i].Activo && lista[i].Id !== sel) { continue; }
                h += '<option value="' + lista[i].Id + '">' + U.escapar(lista[i].Nombre + (lista[i].Activo ? '' : ' (no publicada o fuera de vigencia)')) + '</option>';
            }
            W.$m.find('.rn-param-encuesta').html(h).val(sel ? String(sel) : '');
        },

        esEncuesta: function () {
            var c = RN.adm.cat, o = RN.acciones.objeto(c, W.n.IdObjeto);
            return RN.esEncuesta(o ? RN.acciones.tipo(c, o.IdTipoObjeto) : null);
        },

        /** Encuestas activas (y la elegida aunque ya no lo esté), filtradas por nombre. */
        pintarEncuestas: function () {
            var lista = RN.adm.cat.Encuestas || [], f = $.trim(W.$m.find('.rn-encuesta-buscar').val()).toLowerCase(), h = '', i, sel = W.n ? (U.entero(W.n.IdEncuesta, 0) || null) : null;
            for (i = 0; i < lista.length; i++) {
                var e = lista[i];
                if (!e.Activo && e.Id !== sel) { continue; }
                if (f && e.Nombre.toLowerCase().indexOf(f) < 0 && e.Id !== sel) { continue; }
                h += '<option value="' + e.Id + '">' + U.escapar(e.Nombre + (e.Activo ? '' : ' (inactiva)')) + '</option>';
            }
            W.$m.find('.rn-sel-encuesta').html(h || '<option value="" disabled>Sin encuestas que coincidan</option>').val(sel ? String(sel) : '');
        },

        // ------------------------------------------------------------------
        // Paso 5 · Relación padre / hija
        // ------------------------------------------------------------------
        cargarCandidatos: function () {
            var n = W.n, llave = n.IdGrupo + '|' + n.Registro + '|' + n.CvePuesto + '|' + n.Cencos;
            if (!n.IdGrupo || !n.Registro) {
                W.candidatos = [];
                W.pintarRelacion();
                return;
            }
            if (llave === W.llaveCandidatos) { W.pintarRelacion(); return; }
            W.$m.find('.rn-candidatos').html('<div class="small text-secondary">Cargando…</div>');
            RE.api.llamar('Lista', 'GET', { idGrupo: n.IdGrupo, registro: n.Registro, soloActivas: true, top: 500 }, function (d) {
                var r = [];
                for (var i = 0; i < d.Filas.length; i++) {
                    var f = d.Filas[i];
                    if (f.IdNoticia !== n.IdNoticia && f.CvePuesto === n.CvePuesto && f.Cencos === n.Cencos) { r.push(f); }
                }
                W.candidatos = r;
                W.llaveCandidatos = llave;
                // Si cambió el grupo o la persona, el padre / hijas anteriores ya no aplican
                if (n.IdNoticiaPadre && !W.candidato(n.IdNoticiaPadre)) { n.IdNoticiaPadre = 0; }
                var hijas = [];
                for (var j = 0; j < (n.Hijas || []).length; j++) { if (W.candidato(n.Hijas[j])) { hijas.push(n.Hijas[j]); } }
                n.Hijas = hijas;
                W.pintarRelacion();
            });
        },

        candidato: function (id) {
            return U.buscar(W.candidatos, function (c) { return c.IdNoticia === id; });
        },

        /** true si id es descendiente de la noticia que se edita (no puede ser su padre). */
        esDescendiente: function (id) {
            var yo = W.n.IdNoticia, actual = W.candidato(id), vueltas = 0;
            if (!yo) { return false; }
            while (actual && vueltas < 50) {
                if (actual.IdNoticiaPadre === yo) { return true; }
                actual = W.candidato(actual.IdNoticiaPadre);
                vueltas++;
            }
            return false;
        },

        /** Ancestros del padre elegido (no pueden ser hijas). */
        ancestros: function () {
            var r = [], actual = W.candidato(W.n.IdNoticiaPadre), vueltas = 0;
            while (actual && vueltas < 50) { r.push(actual.IdNoticia); actual = W.candidato(actual.IdNoticiaPadre); vueltas++; }
            return r;
        },

        nombreCandidato: function (c) {
            return '#' + c.IdNoticia + ' · ' + (c.Val1 || c.Val2 || '(sin texto)');
        },

        pintarRelacion: function () {
            var n = W.n, $m = W.$m, i;
            if (!n.Registro || !n.IdGrupo) {
                $m.find('.rn-candidatos').html('<div class="alert alert-light border small mb-0">Primero elige el grupo y la persona (paso 1): la noticia padre y las hijas deben ser del mismo grupo y de la misma persona.</div>');
                $m.find('.rn-relacion-opciones').addClass('d-none');
                W.pintarDiagrama();
                return;
            }
            $m.find('.rn-relacion-opciones').removeClass('d-none');
            var esHija = !!n.IdNoticiaPadre;
            $m.find('input[name="rnRelacion"][value="' + (esHija ? 'hija' : 'principal') + '"]').prop('checked', true);

            var hPadre = '<option value="">Elige la noticia padre…</option>';
            for (i = 0; i < W.candidatos.length; i++) {
                var c = W.candidatos[i];
                if (W.esDescendiente(c.IdNoticia) || (n.Hijas || []).indexOf(c.IdNoticia) >= 0) { continue; }
                hPadre += '<option value="' + c.IdNoticia + '">' + U.escapar(W.nombreCandidato(c)) + '</option>';
            }
            $m.find('.rn-sel-padre').html(hPadre).val(esHija ? String(n.IdNoticiaPadre) : '').prop('disabled', !esHija);

            var anc = W.ancestros(), hHijas = '', cuantas = 0;
            for (i = 0; i < W.candidatos.length; i++) {
                var h = W.candidatos[i];
                if (h.IdNoticia === n.IdNoticiaPadre || anc.indexOf(h.IdNoticia) >= 0) { continue; }
                cuantas++;
                var marcada = (n.Hijas || []).indexOf(h.IdNoticia) >= 0;
                var otroPadre = h.IdNoticiaPadre && h.IdNoticiaPadre !== n.IdNoticia;
                hHijas += '<div class="form-check"><input class="form-check-input rn-hija" type="checkbox" value="' + h.IdNoticia + '" id="rnHija' + h.IdNoticia + '"' + (marcada ? ' checked' : '') + '>' +
                    '<label class="form-check-label small" for="rnHija' + h.IdNoticia + '"><i class="' + U.escapar(h.Icono || 'bi bi-card-text') + ' me-1"></i>' + U.escapar(W.nombreCandidato(h)) +
                    (otroPadre ? ' <span class="text-secondary">(hoy es hija de #' + h.IdNoticiaPadre + '; pasaría a ser hija de esta)</span>' : '') + '</label></div>';
            }
            $m.find('.rn-candidatos').html(cuantas ? hHijas : '<div class="small text-secondary">No hay otras noticias de esta persona en el grupo.</div>');
            W.pintarDiagrama();
        },

        /** Nombres de la vista / sección / grupo destino elegidos. */
        textoDestino: function () {
            var $m = W.$m, p = [];
            $m.find('.rn-dest').each(function () {
                if (!$(this).val()) { return; }
                var et = { vista: 'Vista', seccion: 'Sección', grupo: 'Grupo' }[$(this).attr('data-nivel')];
                p.push(et + ': ' + $(this).find('option:selected').text());
            });
            return p.join(' · ');
        },

        pintarDiagrama: function () {
            var n = W.n, $d = W.$m.find('.rn-diagrama'), i;
            var caja = function (texto, clase) { return '<div class="rn-caja ' + (clase || '') + '">' + U.escapar(texto) + '</div>'; };
            var h = '';
            if (n.IdNoticiaPadre) {
                var p = W.candidato(n.IdNoticiaPadre);
                h += caja(p ? W.nombreCandidato(p) : '#' + n.IdNoticiaPadre, 'rn-caja-padre') + '<div class="rn-flecha"><i class="bi bi-arrow-down"></i></div>';
            }
            h += caja(n.IdNoticia ? 'Esta noticia (#' + n.IdNoticia + ')' : 'Esta noticia (nueva)', 'rn-caja-esta');
            if (n.Hijas && n.Hijas.length) {
                h += '<div class="rn-flecha"><i class="bi bi-arrow-down"></i></div><div class="d-flex flex-wrap gap-2 justify-content-center">';
                for (i = 0; i < n.Hijas.length; i++) {
                    var c = W.candidato(n.Hijas[i]);
                    h += caja(c ? W.nombreCandidato(c) : '#' + n.Hijas[i], 'rn-caja-hija');
                }
                h += '</div>';
            }
            var destino = W.textoDestino();
            if (destino) {
                h += '<div class="rn-flecha rn-flecha-destino"><i class="bi bi-arrow-right"></i> se conecta con</div>' + caja(destino, 'rn-caja-destino');
            }
            $d.html(h);
            W.$m.find('.rn-relacion-texto').text(n.IdNoticiaPadre
                ? 'Es hija: en el portal se muestra dentro de su noticia padre (oculta hasta que se abre).'
                : 'Es principal: se muestra directo en el grupo.' + (n.Hijas && n.Hijas.length ? ' Sus ' + n.Hijas.length + ' hija(s) se muestran dentro de ella.' : ''));
        },

        // ------------------------------------------------------------------
        // Vista previa
        // ------------------------------------------------------------------
        previa: function () {
            if (!W.n || !W.$m) { return; }
            var c = RN.adm.cat, pl = W.plantilla(), o = RN.acciones.objeto(c, W.n.IdObjeto), t = o ? RN.acciones.tipo(c, o.IdTipoObjeto) : null;
            var r = RN.adm.ruta(W.n.IdGrupo), $m = W.$m;
            var $f = $m.find('.rn-previa-iframe'), $c = $m.find('.rn-previa-codigo');
            W.pintarRuta();
            if (!pl) {
                $f.addClass('d-none');
                $c.removeClass('d-none').text('Elige una plantilla (paso 2) para ver cómo queda la noticia.');
            } else {
                var simular = $m.find('.rn-simular').is(':checked');
                var cuerpo = RN.vista.html(pl.Detalle, W.n, pl, o, t, { simular: simular, modo: W.modo });
                if (W.modo === 'codigo') {
                    $f.addClass('d-none');
                    $c.removeClass('d-none').text(RN.vista.html(pl.Detalle, W.n, pl, o, t, { simular: simular }));
                } else {
                    $c.addClass('d-none');
                    $f.removeClass('d-none');
                    RN.vista.pintar($f, cuerpo, {
                        modo: W.modo, altoMax: 600,
                        borde: r.seccion ? r.seccion.ColorBorder : null, fondo: r.seccion ? r.seccion.ColorBackground : null
                    });
                }
            }
            var resumen = [];
            resumen.push('<li><span>Ubicación</span>' + (r.grupo ? U.escapar(RN.adm.textoRuta(W.n.IdGrupo)) : '—') + '</li>');
            resumen.push('<li><span>Para</span>' + (W.n.Registro ? U.escapar(W.n.Registro + ' · puesto ' + (W.n.CvePuesto || '—') + ' · cc ' + (W.n.Cencos === null || W.n.Cencos === undefined ? '—' : W.n.Cencos)) : '—') + '</li>');
            resumen.push('<li><span>Plantilla</span>' + (pl ? U.escapar(pl.Nombre) : '—') + '</li>');
            resumen.push('<li><span>Acción</span>' + (o ? U.escapar(o.Nombre + ' (' + (t ? t.Clase : '') + ')') : '—') + '</li>');
            if (RN.esEncuesta(t)) {
                var en = U.buscar(c.Encuestas || [], function (x) { return x.Id === U.entero(W.n.IdEncuesta, 0); });
                resumen.push('<li><span>Encuesta</span>' + (en ? U.escapar(en.Nombre) : '<span class="text-radar">falta elegirla</span>') + '</li>');
            } else if (t && t.Clase === 'Modal_Popup') {
                // Parámetro que apunta a una encuesta del módulo Captura Dinámica
                var mp = /CapturasDinamicas\/Captura(?:Parcial)?\/(\d+)/i.exec(W.n.AccionPersona || '');
                var ep = mp ? U.buscar(c.Encuestas || [], function (x) { return x.Id === U.entero(mp[1], 0); }) : null;
                if (mp) { resumen.push('<li><span>Encuesta</span>' + (ep ? U.escapar(ep.Nombre) : 'Encuesta #' + mp[1]) + '</li>'); }
            }
            var dest = W.textoDestino();
            if (dest) { resumen.push('<li><span>Conexión</span>' + U.escapar(dest) + '</li>'); }
            resumen.push('<li><span>Relación</span>' + (W.n.IdNoticiaPadre ? 'hija de #' + W.n.IdNoticiaPadre : 'principal') +
                (W.n.Hijas && W.n.Hijas.length ? ' · ' + W.n.Hijas.length + ' hija(s)' : '') + '</li>');
            $m.find('.rn-resumen').html(resumen.join(''));
        },

        // ------------------------------------------------------------------
        guardar: function () {
            W.leer();
            for (var p = 1; p <= PASOS; p++) {
                var e = W.errorPaso(p);
                if (e) { W.irA(p); U.toast(e, 'aviso'); return; }
            }
            var d = $.extend({}, W.n);
            if (!d.Posicion) { d.Posicion = 0; }
            var $b = W.$m.find('.rn-guardar-noticia').prop('disabled', true);
            RE.api.llamar('GuardarNoticia', 'POST', { datos: d }, function (r, resp) {
                $b.prop('disabled', false);
                bootstrap.Modal.getOrCreateInstance(W.$m[0]).hide();
                U.toast('Noticia #' + r.Id + ': ' + (resp.Mensaje || 'guardada.'), r.Estado === 'sin_cambios' ? 'aviso' : 'ok');
                var A = RN.adm;
                A.recargar(function () {
                    if (A.sel && A.sel.tipo === 'grupo' && A.sel.id === d.IdGrupo) { A.pintarDetalle(); }
                    else { A.seleccionar({ tipo: 'grupo', id: d.IdGrupo }); }
                });
            }, function (resp) {
                $b.prop('disabled', false);
                U.toast(resp.Mensaje || RE.textos.errorInesperado, 'error');
            });
        }
    };

    $(function () { W.iniciar(); });
})(RadarNoticias, RadarEditor, jQuery);
