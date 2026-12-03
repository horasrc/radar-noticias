/* ==========================================================================
   RADAR · Editor visual de secciones (P2) + Administrador de noticias (P7)
   13-noticias-editor: integra el administrador de noticias con el editor.

   - Paleta: liga al administrador y botón para recargarla sin salir del editor
     (lo que se da de alta en P7 aparece aquí).
   - Propiedades de un bloque de Grupo o Sección: sus noticias, con su acción,
     y "Asignar acción" a una o a todas (las acciones no se arrastran al lienzo).
   - Requisito1 · punto 1: "Conectar" una noticia con cualquier vista, sección o
     grupo (IdVistaDestino / IdSeccionDestino / IdGrupoNoticiaDestino). Se elige en
     listas o haciendo clic en un bloque del lienzo; la conexión se dibuja como
     flecha punteada morada desde el bloque de la noticia hasta el bloque destino.
   ========================================================================== */

(function (RN, RE, $) {
    'use strict';

    var U = RE.util;

    var NE = RN.enEditor = {
        url: '',
        cat: null,

        iniciar: function () {
            var $e = $('#reEditor');
            NE.url = $e.attr('data-url-noticias') || '';
            if (!$e.length || !NE.url || !RE.propiedades) { return; }
            RN.ui.iniciar();

            // Paleta
            $('#rePaleta').closest('.re-paleta').append(
                '<div class="px-3 pb-2 small d-flex flex-wrap gap-2 justify-content-between">' +
                '<a href="' + U.escapar(NE.url) + '" target="_blank" rel="noopener"><i class="bi bi-box-arrow-up-right me-1"></i>Administrar contenido</a>' +
                '<button type="button" class="btn btn-link btn-sm p-0 re-recargar-paleta" title="Trae las vistas, secciones y grupos nuevos"><i class="bi bi-arrow-clockwise me-1"></i>Recargar</button>' +
                '</div>');
            $(document).on('click', '.re-recargar-paleta', function () {
                RE.editor.cargarPaleta(function () { U.toast('Paleta actualizada.', 'ok'); });
            });

            // Propiedades
            var original = RE.propiedades.renderBloque;
            RE.propiedades.renderBloque = function (b) {
                original.call(this, b);
                NE.panel(this.$raiz, b);
            };

            // Requisito1 · punto 1: conexiones de noticias en el lienzo
            NE.iniciarConexiones();
            $(document).on('click', '.re-prop-conectar', function () {
                NE.abrirConectar(U.entero($(this).attr('data-noticia'), 0), $(this).attr('data-nombre'));
            });

            $(document).on('click', '.re-prop-asignar', function () {
                var idGrupo = U.entero($(this).attr('data-grupo'), 0), ids = [];
                var una = U.entero($(this).attr('data-noticia'), 0);
                if (una) { ids.push(una); }
                NE.catalogos(function (cat) {
                    RN.asignarAccion.abrir({
                        urlBase: NE.url, cat: cat, ids: ids, idGrupo: idGrupo || null,
                        titulo: una ? 'Se asignará la acción a la noticia #' + una + '.'
                            : 'Se asignará la acción a TODAS las noticias activas de este grupo (de todas las personas).',
                        alTerminar: function () { RE.propiedades.render(); }
                    });
                });
            });
        },

        /** Catálogos de acciones (una vez por página; se recargan al asignar). */
        catalogos: function (listo) {
            RE.api.llamarUrl(NE.url + 'Catalogos', 'GET', null, function (cat) {
                NE.cat = cat;
                RN.ui.catalogos(cat.Iconos, cat.Colores);
                listo(cat);
            });
        },

        panel: function ($raiz, b) {
            var tipo = RE.estado.tipo(b.IdTipoBloque) || {};
            if (tipo.Nivel !== 'grupo' && tipo.Nivel !== 'seccion') { return; }
            var esGrupo = tipo.Nivel === 'grupo', id = esGrupo ? b.IdGpoNoticia : b.IdSeccion;
            if (!id) { return; }

            var $p = $(
                '<div class="re-prop-noticias">' +
                '  <div class="d-flex align-items-center mb-1"><strong class="small me-auto"><i class="bi bi-card-text me-1"></i>Noticias</strong>' +
                '  <span class="badge rounded-pill text-bg-light border re-prop-not-total">…</span></div>' +
                '  <ul class="list-unstyled small mb-2"><li class="text-secondary">Cargando…</li></ul>' +
                '  <div class="d-grid gap-1">' +
                (esGrupo ? '<button type="button" class="btn btn-sm btn-outline-secondary re-prop-asignar" data-grupo="' + id + '"><i class="bi bi-lightning-charge me-1"></i>Asignar acción a todas</button>' : '') +
                '    <a class="btn btn-sm btn-outline-secondary" target="_blank" rel="noopener" href="' + U.escapar(NE.url + '#' + (esGrupo ? 'grupo' : 'seccion') + '=' + id) + '">' +
                '      <i class="bi bi-box-arrow-up-right me-1"></i>' + (esGrupo ? 'Ver y crear noticias del grupo' : 'Ver la sección en el administrador') + '</a>' +
                '  </div>' +
                '</div>');
            $raiz.append($p);

            var datos = { soloActivas: true, top: 20 };
            if (esGrupo) { datos.idGrupo = id; } else { datos.idSeccion = id; }
            RE.api.llamarUrl(NE.url + 'Lista', 'GET', datos, function (d) {
                if (!$.contains(document, $p[0])) { return; }   // el usuario ya eligió otro bloque
                $p.find('.re-prop-not-total').text(d.Total);
                var html = '';
                for (var i = 0; i < d.Filas.length; i++) {
                    var n = d.Filas[i];
                    html += '<li class="d-flex align-items-start gap-1 py-1 border-bottom">' +
                        '<i class="' + U.escapar(n.Icono || 'bi bi-card-text') + ' mt-1"></i>' +
                        '<span class="flex-grow-1" style="min-width:0">' + (n.IdNoticiaPadre ? '<i class="bi bi-arrow-return-right text-secondary"></i> ' : '') +
                        U.escapar(n.Val1 || n.Val2 || '(sin texto)') + ' <span class="text-secondary">#' + n.IdNoticia + '</span>' +
                        '<span class="d-block text-secondary text-truncate" title="Acción">' +
                        '<i class="bi bi-lightning-charge"></i> ' + U.escapar(n.NombreObjeto + ' · ' + (n.TipoObjeto || '')) +
                        (esGrupo ? '' : ' · ' + U.escapar(n.NombreGrupo)) + '</span>' +
                        (RN.textoDestino(n) ? '<span class="d-block rn-destino-linea text-truncate" title="Se conecta con"><i class="bi bi-bezier2"></i> ' + U.escapar(RN.textoDestino(n)) + '</span>' : '') +
                        RN.marcaPendiente(n.Pendiente) + '</span>' +
                        '<span class="ra-iconos"><button type="button" class="ra-ico ra-ico-sm ra-ico-morado re-prop-conectar" data-noticia="' + n.IdNoticia + '" data-nombre="' + U.escapar(n.Val1 || n.Val2 || '') + '" title="Conectar con una vista, sección o grupo" aria-label="Conectar la noticia ' + n.IdNoticia + '">' +
                        '<i class="bi bi-bezier2"></i></button>' +
                        '<button type="button" class="ra-ico ra-ico-sm ra-ico-naranja re-prop-asignar" data-noticia="' + n.IdNoticia + '" title="Cambiar la acción de esta noticia" aria-label="Cambiar la acción de la noticia ' + n.IdNoticia + '">' +
                        '<i class="bi bi-lightning-charge"></i></button></span></li>';
                }
                if (!html) { html = '<li class="text-secondary">Sin noticias activas. Créalas en el administrador.</li>'; }
                else if (d.Total > d.Filas.length) { html += '<li class="text-secondary pt-1">… y ' + (d.Total - d.Filas.length) + ' más (de todas las personas).</li>'; }
                $p.find('ul').html(html);
            }, function () {
                if ($.contains(document, $p[0])) { $p.find('ul').html('<li class="text-secondary">No se pudieron leer las noticias.</li>'); }
            });
        },

        // ==================================================================
        // Requisito1 · punto 1: conectar noticias con otros elementos
        // ==================================================================
        conexiones: [],       // noticias con destino de los bloques del lienzo abierto
        llaveConexiones: '',

        iniciarConexiones: function () {
            if (!RE.conexiones || !RE.conexiones.dibujar) { return; }
            // Capa y punta de flecha propias, dentro del SVG de conexiones del editor
            var dibujarOriginal = RE.conexiones.dibujar;
            RE.conexiones.dibujar = function () {
                dibujarOriginal.apply(this, arguments);
                NE.dibujarConexiones();
            };
            NE.crearModal();
            // Elegir el destino haciendo clic en un bloque del lienzo
            document.addEventListener('mousedown', function (e) {
                if (!NE.eligiendo) { return; }
                var $b = $(e.target).closest('.re-bloque');
                e.preventDefault();
                e.stopPropagation();
                if (!$b.length) { NE.terminarEleccion(null); return; }
                NE.terminarEleccion(U.entero($b.attr('data-id'), 0));
            }, true);
            $(document).on('keydown', function (e) { if (NE.eligiendo && e.key === 'Escape') { NE.terminarEleccion(null); } });
        },

        /** Bloques del lienzo abierto que pueden tener noticias: grupos y secciones. */
        refsLienzo: function () {
            var g = [], s = [], bs = RE.estado.bloques || [];
            for (var i = 0; i < bs.length; i++) {
                if (bs[i].IdGpoNoticia) { g.push(bs[i].IdGpoNoticia); }
                if (bs[i].IdSeccion) { s.push(bs[i].IdSeccion); }
            }
            return { grupos: g.join(','), secciones: s.join(',') };
        },

        /** Recarga las noticias con destino si cambió lo que hay en el lienzo (o si se pide). */
        cargarConexiones: function (forzar) {
            var r = NE.refsLienzo(), llave = r.grupos + '|' + r.secciones;
            if (!forzar && llave === NE.llaveConexiones) { return; }
            NE.llaveConexiones = llave;
            if (!r.grupos && !r.secciones) { NE.conexiones = []; return; }
            RE.api.llamarUrl(NE.url + 'Conexiones', 'GET', r, function (lista) {
                NE.conexiones = lista || [];
                RE.conexiones.dibujar();
            }, function () { NE.conexiones = []; });
        },

        /** Bloque del lienzo que apunta a esa vista / sección / grupo. */
        bloqueDe: function (campo, id) {
            if (!id) { return null; }
            return U.buscar(RE.estado.bloques || [], function (b) { return b[campo] === id; });
        },

        dibujarConexiones: function () {
            var C = RE.conexiones;
            if (!C.capa) { return; }
            NE.cargarConexiones(false);
            if (!C.svg.querySelector('#reFlechaNoticia')) {
                var defs = C.svg.querySelector('defs');
                var m = document.createElementNS('http://www.w3.org/2000/svg', 'marker');
                var at = { id: 'reFlechaNoticia', viewBox: '0 0 10 10', refX: '9', refY: '5', markerWidth: '7', markerHeight: '7', orient: 'auto-start-reverse' };
                for (var k in at) { if (at.hasOwnProperty(k)) { m.setAttribute(k, at[k]); } }
                var pa = document.createElementNS('http://www.w3.org/2000/svg', 'path');
                pa.setAttribute('d', 'M 0 0 L 10 5 L 0 10 z');
                pa.setAttribute('fill', '#7c3aed');
                m.appendChild(pa);
                defs.appendChild(m);
            }
            for (var i = 0; i < NE.conexiones.length; i++) {
                var c = NE.conexiones[i];
                var origen = NE.bloqueDe('IdGpoNoticia', c.IdGrupo) || NE.bloqueDe('IdSeccion', c.IdSeccion);
                if (!origen) { continue; }
                var destinos = [NE.bloqueDe('IdVista', c.IdVistaDestino), NE.bloqueDe('IdSeccion', c.IdSeccionDestino), NE.bloqueDe('IdGpoNoticia', c.IdGrupoNoticiaDestino)];
                for (var j = 0; j < destinos.length; j++) {
                    var dst = destinos[j];
                    if (!dst || dst.IdBloque === origen.IdBloque) { continue; }
                    var $a = RE.lienzo.elementoDe(origen.IdBloque), $b = RE.lienzo.elementoDe(dst.IdBloque);
                    if (!$a.length || !$b.length) { continue; }
                    var p = C.puntos(C.relativo($a[0].getBoundingClientRect()), C.relativo($b[0].getBoundingClientRect()));
                    var path = document.createElementNS('http://www.w3.org/2000/svg', 'path');
                    path.setAttribute('d', C.curva(p));
                    path.setAttribute('class', 're-linea-noticia');
                    path.setAttribute('marker-end', 'url(#reFlechaNoticia)');
                    var tit = document.createElementNS('http://www.w3.org/2000/svg', 'title');
                    tit.appendChild(document.createTextNode('Noticia #' + c.IdNoticia + ' · ' + c.Nombre + (c.Pendiente ? ' (sin publicar)' : '')));
                    path.appendChild(tit);
                    C.capa.appendChild(path);
                    var txt = document.createElementNS('http://www.w3.org/2000/svg', 'text');
                    txt.setAttribute('x', (p.x1 + p.x2) / 2 + 4);
                    txt.setAttribute('y', (p.y1 + p.y2) / 2 + 12);
                    txt.setAttribute('class', 're-etiqueta-noticia');
                    txt.appendChild(document.createTextNode('#' + c.IdNoticia));
                    C.capa.appendChild(txt);
                }
            }
        },

        // ---------------- Modal "Conectar noticia" ----------------
        crearModal: function () {
            if ($('#reModalConectar').length) { return; }
            $('body').append(
                '<div class="modal fade" id="reModalConectar" tabindex="-1" aria-labelledby="reModalConectarTitulo" aria-hidden="true">' +
                '<div class="modal-dialog modal-lg modal-dialog-centered"><div class="modal-content">' +
                '<div class="modal-header"><div><h2 class="modal-title h5 mb-0" id="reModalConectarTitulo">Conectar noticia</h2>' +
                '<div class="small text-secondary">Puede ser cualquier vista, sección o grupo, aunque no sea el suyo (superior o inferior). Elige uno, varios o ninguno.</div></div>' +
                '<button type="button" class="btn-close" data-bs-dismiss="modal" aria-label="Cerrar"></button></div>' +
                '<div class="modal-body">' +
                '<div class="row g-3">' +
                NE.campoDestino('vista', 'Vista destino', 'IdVistaDestino') +
                NE.campoDestino('seccion', 'Sección destino', 'IdSeccionDestino') +
                NE.campoDestino('grupo', 'Grupo destino', 'IdGrupoNoticiaDestino') +
                '</div>' +
                '<p class="small text-secondary mt-3 mb-0"><i class="bi bi-cursor me-1"></i>Con <strong>Elegir en el lienzo</strong> se cierra esta ventana y el siguiente bloque al que des clic queda como destino. ' +
                'La conexión se guarda como cambio pendiente: se ve en el portal al publicar.</p>' +
                '</div>' +
                '<div class="modal-footer"><button type="button" class="btn btn-outline-secondary me-auto re-con-quitar"><i class="bi bi-x-circle me-1"></i>Quitar conexiones</button>' +
                '<button type="button" class="btn btn-outline-secondary" data-bs-dismiss="modal">Cancelar</button>' +
                '<button type="button" class="btn btn-radar re-con-guardar"><i class="bi bi-bezier2 me-1"></i>Guardar conexión</button></div>' +
                '</div></div></div>');
            var $m = $('#reModalConectar');
            $m.on('click', '.re-con-elegir', function () { NE.empezarEleccion(); });
            $m.on('click', '.re-con-quitar', function () { $m.find('.re-con-sel').val(''); });
            $m.on('click', '.re-con-guardar', function () { NE.guardarConexion(); });
        },

        campoDestino: function (nivel, etiqueta, campo) {
            return '<div class="col-md-4"><label class="form-label small mb-1" for="reCon' + campo + '">' + etiqueta + '</label>' +
                '<select class="form-select form-select-sm re-con-sel" id="reCon' + campo + '" data-nivel="' + nivel + '" data-campo="' + campo + '"></select></div>';
        },

        /** Opciones de la paleta (vistas, secciones y grupos activos), con su vista / sección. */
        opcionesPaleta: function (nivel) {
            var el = (RE.estado.paleta && RE.estado.paleta.Elementos) || [], h = '<option value="">(ninguna)</option>';
            for (var i = 0; i < el.length; i++) {
                if (el[i].Nivel !== nivel) { continue; }
                h += '<option value="' + el[i].IdRef + '">' + U.escapar((el[i].NombrePadre ? el[i].NombrePadre + ' › ' : '') + el[i].Nombre) + '</option>';
            }
            return h;
        },

        abrirConectar: function (idNoticia, nombre) {
            if (!idNoticia) { return; }
            var $m = $('#reModalConectar');
            NE.conectando = idNoticia;
            $m.find('.modal-title').text('Conectar noticia #' + idNoticia + (nombre ? ' · ' + nombre : ''));
            $m.find('.re-con-sel').each(function () { $(this).html(NE.opcionesPaleta($(this).attr('data-nivel'))); });
            if (!$m.find('.re-con-elegir').length) {
                $m.find('.modal-body').append('<button type="button" class="btn btn-sm btn-outline-secondary mt-2 re-con-elegir"><i class="bi bi-cursor me-1"></i>Elegir en el lienzo</button>');
            }
            RE.api.llamarUrl(NE.url + 'Noticia', 'GET', { id: idNoticia }, function (n) {
                NE.noticia = n;
                $m.find('.re-con-sel').each(function () {
                    var v = n[$(this).attr('data-campo')];
                    if (v && !$(this).find('option[value="' + v + '"]').length) {
                        $(this).append('<option value="' + v + '">#' + v + ' (inactivo o fuera de la paleta)</option>');
                    }
                    $(this).val(v ? String(v) : '');
                });
                bootstrap.Modal.getOrCreateInstance($m[0]).show();
            });
        },

        empezarEleccion: function () {
            NE.eligiendo = true;
            bootstrap.Modal.getOrCreateInstance($('#reModalConectar')[0]).hide();
            $('body').addClass('re-eligiendo-destino');
            U.toast('Haz clic en el bloque del lienzo que será el destino (Esc para cancelar).', 'aviso');
        },

        terminarEleccion: function (idBloque) {
            NE.eligiendo = false;
            $('body').removeClass('re-eligiendo-destino');
            var $m = $('#reModalConectar');
            var b = idBloque ? U.buscar(RE.estado.bloques, function (x) { return x.IdBloque === idBloque; }) : null;
            if (b) {
                var campo = b.IdVista ? 'IdVistaDestino' : (b.IdSeccion ? 'IdSeccionDestino' : (b.IdGpoNoticia ? 'IdGrupoNoticiaDestino' : null));
                var id = b.IdVista || b.IdSeccion || b.IdGpoNoticia;
                if (campo) { $m.find('.re-con-sel[data-campo="' + campo + '"]').val(String(id)); }
                else { U.toast('Ese bloque es un contenedor: elige una vista, sección o grupo.', 'aviso'); }
            }
            bootstrap.Modal.getOrCreateInstance($m[0]).show();
        },

        guardarConexion: function () {
            var $m = $('#reModalConectar'), d = { IdNoticia: NE.conectando };
            $m.find('.re-con-sel').each(function () { d[$(this).attr('data-campo')] = U.entero($(this).val(), 0) || null; });
            var $b = $m.find('.re-con-guardar').prop('disabled', true);
            RE.api.llamarUrl(NE.url + 'GuardarDestino', 'POST', { datos: d }, function (r, resp) {
                $b.prop('disabled', false);
                bootstrap.Modal.getOrCreateInstance($m[0]).hide();
                U.toast(resp.Mensaje || 'Conexión guardada.', r.Estado === 'sin_cambios' ? 'aviso' : 'ok');
                NE.cargarConexiones(true);
                if (RE.propiedades && RE.propiedades.render) { RE.propiedades.render(); }
            }, function (resp) {
                $b.prop('disabled', false);
                U.toast(resp.Mensaje || RE.textos.errorInesperado, 'error');
            });
        }
    };

    $(function () { NE.iniciar(); });
})(RadarNoticias, RadarEditor, jQuery);
