/* ==========================================================================
   RADAR · Administrador de noticias (P7)
   12-noticias-comun: piezas que usan el administrador y el editor de páginas.

   - RN.comodines      Comodines de plantilla que reemplaza RADAR_SP_GET_NOTICIAS_SECCION.
   - RN.vista          Arma el HTML de una noticia igual que el SP (con datos de
                       ejemplo o en modo esqueleto) y lo pinta en un iframe aislado.
   - RN.ui             Selector de iconos, selector de colores, leer / llenar /
                       validar formularios con data-campo.

   Reglas de código (sección 8): JavaScript ES5 + jQuery 3.7.1.
   ========================================================================== */

var RadarNoticias = window.RadarNoticias || {};

(function (RN, RE, $) {
    'use strict';

    var U = RE.util;

    /** P8: etiqueta "sin publicar" según los cambios pendientes del elemento ("modificar,desactivar"). */
    RN.marcaPendiente = function (marca) {
        if (!marca) { return ''; }
        var ops = marca.split(','), txt = [];
        var nombres = { nuevo: 'nuevo', crear: 'nueva', modificar: 'cambios', activar: 'se reactiva', desactivar: 'se inactiva' };
        for (var i = 0; i < ops.length; i++) { if (nombres[ops[i]]) { txt.push(nombres[ops[i]]); } }
        if (ops.length === 1 && ops[0] === 'nuevo') {
            return ' <span class="ra-op ra-op-nuevo" title="Recién creado: todavía no lo usa nada publicado"><i class="bi bi-stars"></i>nuevo</span>';
        }
        return ' <span class="ra-pendiente" title="Hay cambios guardados que todavía no se publican: el portal muestra lo anterior. Se publican en Publicación.">' +
            '<i class="bi bi-hourglass-split"></i>sin publicar · ' + U.escapar(txt.join(', ')) + '</span>';
    };

    // ----------------------------------------------------------------------
    // Comodines (mismo orden y significado que el SP)
    // ----------------------------------------------------------------------
    RN.comodines = [
        { c: 'txt1', grupo: 'Textos', campo: 'Val1', etiqueta: 'Texto 1', ejemplo: 'Título de la noticia' },
        { c: 'txt2', grupo: 'Textos', campo: 'Val2', etiqueta: 'Texto 2', ejemplo: '1.8M' },
        { c: 'txt3', grupo: 'Textos', campo: 'Val3', etiqueta: 'Texto 3', ejemplo: 'NTB: 2 de 4' },
        { c: 'txt4', grupo: 'Textos', campo: 'Val4', etiqueta: 'Texto 4', ejemplo: 'UPG: 3 de 5' },
        { c: 'txt5', grupo: 'Textos', campo: 'Val5', etiqueta: 'Texto 5', ejemplo: 'Nuevo' },
        { c: 'ico', grupo: 'Iconos', campo: 'Icono', etiqueta: 'Icono principal', ejemplo: 'bi bi-star', icono: true },
        { c: 'ico_mini1', grupo: 'Iconos', campo: 'IconoMini1', etiqueta: 'Icono chico 1', ejemplo: 'bi bi-caret-up-fill', icono: true },
        { c: 'ico_mini2', grupo: 'Iconos', campo: 'IconoMini2', etiqueta: 'Icono chico 2', ejemplo: 'bi bi-caret-down-fill', icono: true },
        { c: 'ico_mini3', grupo: 'Iconos', campo: 'IconoMini3', etiqueta: 'Icono chico 3', ejemplo: 'bi bi-dot', icono: true },
        { c: 'clr_ico', grupo: 'Colores', campo: 'ColorIcono', etiqueta: 'Color del icono', ejemplo: '#787878', color: true },
        { c: 'clr_ico_mini1', grupo: 'Colores', campo: 'ColorIconoMini1', etiqueta: 'Color icono chico 1', ejemplo: '#a6f2c9', color: true },
        { c: 'clr_ico_mini2', grupo: 'Colores', campo: 'ColorIconoMini2', etiqueta: 'Color icono chico 2', ejemplo: '#ff8e8e', color: true },
        { c: 'clr_ico_mini3', grupo: 'Colores', campo: 'ColorIconoMini3', etiqueta: 'Color icono chico 3', ejemplo: '#e6d900', color: true },
        { c: 'clr_txt1', grupo: 'Colores', campo: 'ColorVal1', etiqueta: 'Color texto 1', ejemplo: '#3f3f3f', color: true },
        { c: 'clr_txt2', grupo: 'Colores', campo: 'ColorVal2', etiqueta: 'Color texto 2', ejemplo: '#646363', color: true },
        { c: 'clr_txt3', grupo: 'Colores', campo: 'ColorVal3', etiqueta: 'Color texto 3', ejemplo: '#646363', color: true },
        { c: 'clr_txt4', grupo: 'Colores', campo: 'ColorVal4', etiqueta: 'Color texto 4', ejemplo: '#646363', color: true },
        { c: 'clr_txt5', grupo: 'Colores', campo: 'ColorVal5', etiqueta: 'Color texto 5', ejemplo: '#c8102e', color: true },
        { c: 'clr_brd', grupo: 'Colores', campo: 'ColorBorder', etiqueta: 'Color de borde', ejemplo: '#c6c6c6', color: true },
        { c: 'clr_bkg', grupo: 'Colores', campo: 'ColorBackground', etiqueta: 'Color de fondo', ejemplo: '#ffffff', color: true },
        { c: 'onClic', grupo: 'Acción', etiqueta: 'Clic de la acción (onclick)', sistema: true },
        { c: 'elementoModal', grupo: 'Acción', etiqueta: 'Atributos del modal', sistema: true },
        { c: 'href-target', grupo: 'Acción', etiqueta: 'Liga (href)', sistema: true },
        { c: 'target_objeto', grupo: 'Acción', etiqueta: 'Destino (target)', sistema: true },
        { c: 'clases', grupo: 'Acción', etiqueta: 'Clases CSS de la acción', sistema: true },
        { c: 'noticia_nom', grupo: 'Sistema', etiqueta: 'Nombre de la plantilla (para clases CSS únicas)', sistema: true },
        { c: 'fila', grupo: 'Sistema', etiqueta: 'Número de renglón (para clases CSS únicas)', sistema: true },
        // Requisito1: para poner data-atributos en la plantilla (p. ej. data-vista-destino="{id_vista_destino}")
        { c: 'id_vista_destino', grupo: 'Conexión', etiqueta: 'Id de la vista destino', sistema: true },
        { c: 'id_seccion_destino', grupo: 'Conexión', etiqueta: 'Id de la sección destino', sistema: true },
        { c: 'id_grupo_destino', grupo: 'Conexión', etiqueta: 'Id del grupo destino', sistema: true },
        { c: 'id_encuesta', grupo: 'Conexión', etiqueta: 'Id de la encuesta (ENCUESTA DINAMICA)', sistema: true }
    ];

    /** Requisito1 · punto 2: ¿el tipo de acción es ENCUESTA DINAMICA? */
    RN.esEncuesta = function (tipo) {
        if (!tipo || !tipo.Nombre) { return false; }
        var n = tipo.Nombre.toUpperCase().replace(/_/g, ' ').replace(/Á/g, 'A');
        return n === 'ENCUESTA DINAMICA';
    };

    /**
     * Requisito1 · punto 1: opciones de vista / sección / grupo destino con su ruta.
     * nivel: vista | seccion | grupo. sel: el id elegido (se muestra aunque esté inactivo).
     */
    RN.opcionesDestino = function (arbol, nivel, sel) {
        var h = '<option value="">(ninguna)</option>', i, x, v, s, nom;
        var buscar = function (lista, campo, id) { return U.buscar(lista, function (y) { return y[campo] === id; }); };
        var lista = nivel === 'vista' ? arbol.Vistas : (nivel === 'seccion' ? arbol.Secciones : arbol.Grupos);
        var campo = nivel === 'vista' ? 'IdVista' : (nivel === 'seccion' ? 'IdSeccion' : 'IdGrupo');
        for (i = 0; i < lista.length; i++) {
            x = lista[i];
            if (!x.Activo && x[campo] !== sel) { continue; }
            if (nivel === 'vista') { nom = x.Nombre; }
            else if (nivel === 'seccion') { v = buscar(arbol.Vistas, 'IdVista', x.IdVista); nom = (v ? v.Nombre + ' › ' : '') + x.Nombre; }
            else {
                s = buscar(arbol.Secciones, 'IdSeccion', x.IdSeccion);
                v = s ? buscar(arbol.Vistas, 'IdVista', s.IdVista) : null;
                nom = (v ? v.Nombre + ' › ' : '') + (s ? s.Nombre + ' › ' : '') + x.Nombre;
            }
            h += '<option value="' + x[campo] + '">' + U.escapar(nom + (x.Activo ? '' : ' (inactiva)')) + '</option>';
        }
        return h;
    };

    /** Texto corto de la conexión de una noticia: "Vista X · Sección Y · Grupo Z". */
    RN.textoDestino = function (n) {
        var p = [];
        if (n.NombreVistaDestino || n.IdVistaDestino) { p.push('Vista ' + (n.NombreVistaDestino || '#' + n.IdVistaDestino)); }
        if (n.NombreSeccionDestino || n.IdSeccionDestino) { p.push('Sección ' + (n.NombreSeccionDestino || '#' + n.IdSeccionDestino)); }
        if (n.NombreGrupoDestino || n.IdGrupoNoticiaDestino) { p.push('Grupo ' + (n.NombreGrupoDestino || '#' + n.IdGrupoNoticiaDestino)); }
        return p.join(' · ');
    };

    RN.comodin = function (c) {
        return U.buscar(RN.comodines, function (x) { return x.c === c; });
    };

    /** Comodines {xxx} que usa una plantilla: { usados: [..], desconocidos: [..] } */
    RN.comodinesDe = function (html) {
        var r = { usados: [], desconocidos: [] }, re = /\{([a-zA-Z0-9_\-]+)\}/g, m;
        while ((m = re.exec(html || '')) !== null) {
            var c = m[1];
            if (RN.comodin(c)) {
                if (r.usados.indexOf(c) < 0) { r.usados.push(c); }
            } else if (r.desconocidos.indexOf(c) < 0) {
                r.desconocidos.push(c);
            }
        }
        return r;
    };

    // ----------------------------------------------------------------------
    // Vista previa: mismo reemplazo que RADAR_SP_GET_NOTICIAS_SECCION
    // ----------------------------------------------------------------------
    RN.vista = {
        cssExtra: [],

        /** fn_obtieneOnclic */
        onClic: function (n, objeto, tipo) {
            if (!objeto || !tipo) { return ''; }
            var ultimo = tipo.Clase === 'Modal_Popup' ? (n.AccionPersona || '') : (objeto.Nombre || '');
            return 'onclick="ValidarLink( this,' + objeto.IdTipoObjeto + ', 1, ' + (n.IdNoticia || 0) + ',\'' + (tipo.Clase || '') +
                '\',\'' + ultimo + '\',\'' + (objeto.Descripcion || '') + '\')"';
        },

        /** fn_obtieneModal */
        elementoModal: function (objeto, tipo) {
            if (!objeto || !tipo) { return ''; }
            if (tipo.Clase === 'Modal' || tipo.Clase === 'Modal_Popup') {
                return ' ' + (objeto.DataTarget || '') + '"' + (tipo.Popup || '') + '" ' + (objeto.Vinculo || '') + ' ';
            }
            return '';
        },

        /**
         * Valores de cada comodín.
         * op.simular: rellena lo vacío con datos de ejemplo.
         */
        valores: function (n, plantilla, objeto, tipo, op) {
            var v = {}, i, d;
            n = n || {};
            for (i = 0; i < RN.comodines.length; i++) {
                d = RN.comodines[i];
                if (d.campo) {
                    v[d.c] = n[d.campo] || (op.simular ? d.ejemplo : '');
                }
            }
            v.noticia_nom = plantilla ? (plantilla.Nombre || 'plantilla') : 'plantilla';
            v.fila = op.fila || 1;
            v.target_objeto = objeto ? (objeto.Target || '') : '';
            v['href-target'] = objeto ? (objeto.Vinculo || '') : (op.simular ? 'href="#"' : '');
            v.clases = objeto ? (objeto.Clase || '') : '';
            v.onClic = this.onClic(n, objeto, tipo);
            v.elementoModal = this.elementoModal(objeto, tipo);
            v.id_vista_destino = n.IdVistaDestino || (op.simular ? '0' : '');
            v.id_seccion_destino = n.IdSeccionDestino || (op.simular ? '0' : '');
            v.id_grupo_destino = n.IdGrupoNoticiaDestino || (op.simular ? '0' : '');
            v.id_encuesta = n.IdEncuesta || (op.simular ? '0' : '');
            return v;
        },

        /**
         * HTML final de la noticia.
         * op.modo: 'datos' (por defecto) | 'esqueleto' (los comodines de texto se ven
         * como etiquetas y cada elemento lleva un contorno punteado).
         */
        html: function (detalle, n, plantilla, objeto, tipo, op) {
            op = op || {};
            var vals = this.valores(n, plantilla, objeto, tipo, { simular: op.simular !== false, fila: op.fila });
            var reCom = /\{([a-zA-Z0-9_\-]+)\}/g;
            if (op.modo !== 'esqueleto') {
                return String(detalle || '').replace(reCom, function (m, c) {
                    return vals.hasOwnProperty(c) ? String(vals[c]) : m;
                });
            }
            // Esqueleto: en el texto visible el comodín se ve como etiqueta; dentro de
            // etiquetas HTML y de <style> se pone un valor de ejemplo para no romper el código.
            var partes = String(detalle || '').split(/(<style[\s\S]*?<\/style>|<[^>]+>)/i);
            for (var i = 0; i < partes.length; i++) {
                var esCodigo = i % 2 === 1;
                partes[i] = partes[i].replace(reCom, function (m, c) {
                    if (!vals.hasOwnProperty(c)) { return m; }
                    if (esCodigo) { return String(vals[c]); }
                    return '<span class="rn-ph">' + U.escapar(c) + '</span>';
                });
            }
            return partes.join('');
        },

        documento: function (cuerpo, op) {
            op = op || {};
            var css = '', i;
            for (i = 0; i < this.cssExtra.length; i++) {
                css += '<link rel="stylesheet" href="' + U.escapar(this.cssExtra[i]) + '">';
            }
            var marco = 'padding:12px;border-radius:8px;' +
                (op.borde ? 'border:1px solid ' + op.borde + ';' : '') +
                (op.fondo ? 'background:' + op.fondo + ';' : 'background:#fff;');
            return '<!DOCTYPE html><html lang="es"><head><meta charset="utf-8">' +
                '<link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/bootstrap@5.2.3/dist/css/bootstrap.min.css">' +
                '<link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/bootstrap-icons@1.10.5/font/bootstrap-icons.css">' + css +
                '<style>html,body{margin:0;background:#f5f5f7;font-family:system-ui,Segoe UI,Arial,sans-serif}' +
                'body{padding:12px}a{pointer-events:none}' +
                '.rn-ph{display:inline-block;background:#fff3cd;border:1px dashed #c8102e;color:#c8102e;font:600 11px/1.4 Consolas,monospace;padding:0 4px;border-radius:3px}' +
                '.rn-esqueleto *{outline:1px dashed rgba(200,16,46,.35);outline-offset:-1px}' +
                '.rn-hijas{margin-top:8px;padding-left:12px;border-left:3px solid #c6c6c6}' +
                '.rn-hijas-titulo{font:600 11px system-ui;color:#6c757d;text-transform:uppercase;margin:4px 0}</style>' +
                '</head><body><div class="' + (op.modo === 'esqueleto' ? 'rn-esqueleto' : '') + '" style="' + marco + '">' +
                cuerpo + '</div></body></html>';
        },

        /** Pinta en un iframe con sandbox (sin scripts) y ajusta el alto al contenido. */
        pintar: function ($iframe, cuerpo, op) {
            var f = $iframe[0];
            if (!f) { return; }
            $iframe.attr('sandbox', 'allow-same-origin');
            $iframe.off('load.rn').on('load.rn', function () {
                try {
                    var doc = f.contentDocument;
                    var ajustar = function () {
                        var alto = Math.max(doc.body ? doc.body.scrollHeight : 0, 80);
                        $iframe.css('height', Math.min(alto + 4, op && op.altoMax ? op.altoMax : 900) + 'px');
                    };
                    ajustar();
                    setTimeout(ajustar, 400);   // fuentes e iconos del CDN
                } catch (e) { /* sin acceso: se queda el alto por defecto */ }
            });
            f.srcdoc = this.documento(cuerpo, op);
        }
    };

    // ----------------------------------------------------------------------
    // UI: campos con selector de icono y de color, formularios
    // ----------------------------------------------------------------------
    var catIconos = [], catColores = [];

    RN.ui = {
        /** Catálogos que usan los selectores (RADAR_TC_ICONO / RADAR_TC_COLOR). */
        catalogos: function (iconos, colores) {
            catIconos = iconos || [];
            catColores = colores || [];
        },

        reColor: /^#([0-9a-fA-F]{3}|[0-9a-fA-F]{6})$/,
        reIcono: /^bi bi-[a-z0-9-]+$/,

        id: function () { RN.ui._n = (RN.ui._n || 0) + 1; return 'rnc' + RN.ui._n; },

        campoTexto: function (campo, etiqueta, op) {
            op = op || {};
            var id = RN.ui.id();
            var control = op.multilinea
                ? '<textarea id="' + id + '" class="form-control form-control-sm' + (op.mono ? ' font-monospace' : '') + '" rows="' + (op.filas || 3) + '" data-campo="' + campo + '"'
                : '<input id="' + id + '" type="' + (op.tipo || 'text') + '" class="form-control form-control-sm" data-campo="' + campo + '"';
            control += (op.max ? ' maxlength="' + op.max + '"' : '') + (op.requerido ? ' required' : '') +
                (op.min !== undefined ? ' min="' + op.min + '"' : '') +
                (op.placeholder ? ' placeholder="' + U.escapar(op.placeholder) + '"' : '') +
                (op.patron ? ' data-patron="' + op.patron + '"' : '') +
                (op.lectura ? ' readonly' : '') + ' data-etiqueta="' + U.escapar(etiqueta) + '"' +
                (op.multilinea ? '></textarea>' : '>');
            return '<div class="' + (op.col || 'mb-2') + '"><label class="form-label small mb-1" for="' + id + '">' + U.escapar(etiqueta) +
                (op.requerido ? ' <span class="text-radar">*</span>' : '') + '</label>' + control +
                '<div class="invalid-feedback"></div>' +
                (op.ayuda ? '<div class="form-text">' + op.ayuda + '</div>' : '') + '</div>';
        },

        campoSelect: function (campo, etiqueta, opciones, op) {
            op = op || {};
            var id = RN.ui.id(), html = '';
            if (op.vacio !== undefined) { html += '<option value="">' + U.escapar(op.vacio) + '</option>'; }
            for (var i = 0; i < opciones.length; i++) {
                html += '<option value="' + U.escapar(opciones[i].v) + '">' + U.escapar(opciones[i].t) + '</option>';
            }
            return '<div class="' + (op.col || 'mb-2') + '"><label class="form-label small mb-1" for="' + id + '">' + U.escapar(etiqueta) +
                (op.requerido ? ' <span class="text-radar">*</span>' : '') + '</label>' +
                '<select id="' + id + '" class="form-select form-select-sm" data-campo="' + campo + '"' + (op.requerido ? ' required' : '') +
                ' data-etiqueta="' + U.escapar(etiqueta) + '">' + html + '</select><div class="invalid-feedback"></div>' +
                (op.ayuda ? '<div class="form-text">' + op.ayuda + '</div>' : '') + '</div>';
        },

        campoCheck: function (campo, etiqueta, op) {
            op = op || {};
            var id = RN.ui.id();
            return '<div class="form-check form-switch ' + (op.col || 'mb-2') + '"><input class="form-check-input" type="checkbox" role="switch" id="' + id +
                '" data-campo="' + campo + '"><label class="form-check-label small" for="' + id + '">' + U.escapar(etiqueta) + '</label></div>';
        },

        /** Texto + muestra + menú con los iconos del catálogo. */
        campoIcono: function (campo, etiqueta, op) {
            op = op || {};
            var id = RN.ui.id();
            return '<div class="' + (op.col || 'mb-2') + '"><label class="form-label small mb-1" for="' + id + '">' + U.escapar(etiqueta) + '</label>' +
                '<div class="input-group input-group-sm rn-icono dropdown">' +
                '  <span class="input-group-text rn-icono-muestra"><i class="bi bi-question-square text-secondary"></i></span>' +
                '  <input id="' + id + '" class="form-control" data-campo="' + campo + '" data-tipo="icono" maxlength="' + (op.max || 50) + '" placeholder="Sin icono" data-etiqueta="' + U.escapar(etiqueta) + '" autocomplete="off">' +
                '  <button class="btn btn-outline-secondary dropdown-toggle" type="button" data-bs-toggle="dropdown" data-bs-auto-close="outside" aria-expanded="false">Elegir</button>' +
                '  <div class="dropdown-menu dropdown-menu-end p-2 rn-icono-menu">' +
                '    <input type="search" class="form-control form-control-sm mb-2 rn-icono-buscar" placeholder="Buscar icono…" aria-label="Buscar icono">' +
                '    <div class="rn-icono-grid"></div>' +
                '    <div class="small text-secondary mt-2">¿No está? Escribe la clase (por ejemplo <code>bi bi-gift</code>) o agrégalo en <em>Iconos y colores</em>.</div>' +
                '  </div>' +
                '  <div class="invalid-feedback"></div>' +
                '</div></div>';
        },

        /** Selector nativo + texto #rrggbb + paleta del catálogo. */
        campoColor: function (campo, etiqueta, op) {
            op = op || {};
            var id = RN.ui.id();
            return '<div class="' + (op.col || 'mb-2') + '"><label class="form-label small mb-1" for="' + id + '">' + U.escapar(etiqueta) + '</label>' +
                '<div class="input-group input-group-sm rn-color dropdown">' +
                '  <input type="color" class="form-control form-control-color rn-color-nativo" value="#ffffff" aria-label="Elegir ' + U.escapar(etiqueta.toLowerCase()) + '">' +
                '  <input id="' + id + '" class="form-control" data-campo="' + campo + '" data-tipo="color" maxlength="20" placeholder="Sin color" data-etiqueta="' + U.escapar(etiqueta) + '" autocomplete="off">' +
                '  <button class="btn btn-outline-secondary dropdown-toggle" type="button" data-bs-toggle="dropdown" aria-expanded="false" title="Colores del catálogo"><i class="bi bi-palette"></i></button>' +
                '  <div class="dropdown-menu dropdown-menu-end p-2 rn-color-menu"></div>' +
                '  <div class="invalid-feedback"></div>' +
                '</div></div>';
        },

        refrescarIcono: function ($input) {
            var v = $.trim($input.val() || '');
            var $m = $input.closest('.rn-icono').find('.rn-icono-muestra');
            $m.html(v && RN.ui.reIcono.test(v) ? '<i class="' + U.escapar(v) + '"></i>' : '<i class="bi bi-question-square text-secondary"></i>');
        },

        refrescarColor: function ($input) {
            var v = $.trim($input.val() || '');
            if (v && RN.ui.reColor.test(v)) {
                if (v.length === 4) { v = '#' + v.charAt(1) + v.charAt(1) + v.charAt(2) + v.charAt(2) + v.charAt(3) + v.charAt(3); }
                $input.closest('.rn-color').find('.rn-color-nativo').val(v.toLowerCase());
            }
        },

        pintarMenuIconos: function ($menu, filtro) {
            var html = '', f = (filtro || '').toLowerCase(), n = 0;
            for (var i = 0; i < catIconos.length; i++) {
                var ic = catIconos[i];
                if (!ic.Activo) { continue; }
                if (f && (ic.Nombre + ' ' + ic.Clave).toLowerCase().indexOf(f) < 0) { continue; }
                n++;
                html += '<button type="button" class="btn btn-light rn-icono-op" data-valor="' + U.escapar(ic.Clave) + '" title="' + U.escapar(ic.Nombre + ' · ' + ic.Clave) + '">' +
                    '<i class="' + U.escapar(ic.Clave) + '"></i><span>' + U.escapar(ic.Nombre) + '</span></button>';
            }
            $menu.find('.rn-icono-grid').html(n ? html : '<div class="small text-secondary">Sin resultados</div>');
        },

        pintarMenuColores: function ($menu) {
            var html = '<div class="rn-color-grid">';
            for (var i = 0; i < catColores.length; i++) {
                var c = catColores[i];
                if (!c.Activo) { continue; }
                html += '<button type="button" class="rn-color-op" data-valor="' + U.escapar(c.Clave) + '" style="background:' + U.escapar(c.Clave) + '" title="' +
                    U.escapar(c.Nombre + ' · ' + c.Clave + (c.Descripcion ? ' · ' + c.Descripcion : '')) + '"></button>';
            }
            html += '</div><button type="button" class="btn btn-sm btn-link px-0 rn-color-op" data-valor="">Sin color</button>';
            $menu.html(html);
        },

        /** Eventos delegados de los selectores (una sola vez por página). */
        iniciar: function () {
            if (RN.ui._iniciado) { return; }
            RN.ui._iniciado = true;
            var $d = $(document);
            $d.on('show.bs.dropdown', '.rn-icono', function () {
                var $m = $(this).find('.rn-icono-menu');
                $m.find('.rn-icono-buscar').val('');
                RN.ui.pintarMenuIconos($m, '');
            });
            $d.on('shown.bs.dropdown', '.rn-icono', function () { $(this).find('.rn-icono-buscar').trigger('focus'); });
            $d.on('input', '.rn-icono-buscar', function () {
                RN.ui.pintarMenuIconos($(this).closest('.rn-icono-menu'), $.trim($(this).val()));
            });
            $d.on('click', '.rn-icono-op', function () {
                var $g = $(this).closest('.rn-icono'), $i = $g.find('[data-campo]');
                $i.val($(this).attr('data-valor')).trigger('input').trigger('change');
                var dd = bootstrap.Dropdown.getInstance($g.find('[data-bs-toggle="dropdown"]')[0]);
                if (dd) { dd.hide(); }
            });
            $d.on('input change', '.rn-icono [data-campo]', function () { RN.ui.refrescarIcono($(this)); });

            $d.on('show.bs.dropdown', '.rn-color', function () { RN.ui.pintarMenuColores($(this).find('.rn-color-menu')); });
            $d.on('click', '.rn-color-op', function () {
                var $g = $(this).closest('.rn-color');
                $g.find('[data-campo]').val($(this).attr('data-valor')).trigger('input').trigger('change');
            });
            $d.on('input', '.rn-color-nativo', function () {
                $(this).closest('.rn-color').find('[data-campo]').val($(this).val()).trigger('input').trigger('change');
            });
            $d.on('input change', '.rn-color [data-campo]', function () { RN.ui.refrescarColor($(this)); });
        },

        // ------------------------- formularios -------------------------

        fechaInput: function (v) {
            if (typeof v === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(v)) { return v.substring(0, 4) === '2999' ? '' : v; }
            var d = U.fecha(v);
            if (!d || d.getFullYear() >= 2999) { return ''; }
            return d.getFullYear() + '-' + U.dosDigitos(d.getMonth() + 1) + '-' + U.dosDigitos(d.getDate());
        },

        llenar: function ($f, obj) {
            obj = obj || {};
            $f.find('[data-campo]').each(function () {
                var $c = $(this), campo = $c.attr('data-campo'), v = obj[campo];
                if ($c.is(':checkbox')) {
                    $c.prop('checked', !!v);
                } else if ($c.attr('type') === 'date') {
                    $c.val(RN.ui.fechaInput(v));
                } else {
                    $c.val(v === null || v === undefined ? '' : String(v));
                }
                $c.removeClass('is-invalid');
                if ($c.attr('data-tipo') === 'icono') { RN.ui.refrescarIcono($c); }
                if ($c.attr('data-tipo') === 'color') { RN.ui.refrescarColor($c); }
            });
        },

        leer: function ($f, obj) {
            obj = obj || {};
            $f.find('[data-campo]').each(function () {
                var $c = $(this), campo = $c.attr('data-campo'), v;
                if ($c.is(':checkbox')) {
                    v = $c.is(':checked');
                } else {
                    v = $.trim($c.val() || '');
                    if ($c.attr('type') === 'number') { v = v === '' ? null : U.entero(v, null); }
                    else if (v === '') { v = null; }
                }
                obj[campo] = v;
            });
            return obj;
        },

        /** Revisa required / maxlength / formatos. Regresa el primer mensaje o null. */
        validar: function ($f, silencioso) {
            var primero = null;
            $f.find('[data-campo]').each(function () {
                var $c = $(this), v = $.trim($c.val() || ''), msg = null, et = $c.attr('data-etiqueta') || 'Este campo';
                if ($c.is(':checkbox') || $c.is(':disabled')) { return; }
                if ($c.prop('required') && v === '') {
                    msg = et + ': es obligatorio.';
                } else if ($c.attr('maxlength') && v.length > U.entero($c.attr('maxlength'), 99999)) {
                    msg = et + ': máximo ' + $c.attr('maxlength') + ' caracteres.';
                } else if (v && $c.attr('data-tipo') === 'color' && !RN.ui.reColor.test(v)) {
                    msg = et + ': usa un color como #c6c6c6 o déjalo vacío.';
                } else if (v && $c.attr('data-tipo') === 'icono' && !RN.ui.reIcono.test(v)) {
                    msg = et + ': debe ser una clase de Bootstrap Icons, por ejemplo bi bi-star.';
                } else if (v && $c.attr('data-patron') && !new RegExp($c.attr('data-patron')).test(v)) {
                    msg = et + ': el formato no es válido.';
                }
                if (silencioso) {
                    if (msg && !primero) { primero = msg; }
                    return;
                }
                $c.toggleClass('is-invalid', !!msg);
                $c.closest('.input-group, div').find('> .invalid-feedback').first().text(msg || '');
                if (msg && !primero) { primero = msg; $c.trigger('focus'); }
            });
            // Fechas: fin >= inicio
            var $ini = $f.find('[data-campo="FecIni"]'), $fin = $f.find('[data-campo="FecFin"]');
            if (!primero && $ini.val() && $fin.val() && $fin.val() < $ini.val()) {
                primero = 'La fecha fin no puede ser anterior a la fecha inicio.';
                if (!silencioso) { $fin.addClass('is-invalid').closest('div').find('> .invalid-feedback').text(primero); }
            }
            return primero;
        }
    };

    // ----------------------------------------------------------------------
    // Acciones (objetos agrupados por tipo de objeto)
    // ----------------------------------------------------------------------
    RN.acciones = {
        CLASES: {
            Modal: 'Abre un modal con imagen y texto',
            Modal_Popup: 'Abre un modal que carga una vista parcial (encuestas, capturas)',
            Vista: 'Carga un módulo en un contenedor de la página',
            Link: 'Abre una liga o descarga un archivo',
            Vacio: 'No hace nada al dar clic'
        },

        tipo: function (cat, idTipo) {
            return U.buscar(cat.TiposObjeto || [], function (t) { return t.IdTipoObjeto === idTipo; });
        },

        objeto: function (cat, id) {
            return U.buscar(cat.Objetos || [], function (o) { return o.IdObjeto === id; });
        },

        /** Tarjetas seleccionables agrupadas por tipo. */
        html: function (cat, seleccionado, filtro) {
            var f = (filtro || '').toLowerCase(), html = '', tipos = cat.TiposObjeto || [], i, j, n = 0;
            for (i = 0; i < tipos.length; i++) {
                var t = tipos[i], items = '';
                if (!t.Activo) { continue; }
                for (j = 0; j < cat.Objetos.length; j++) {
                    var o = cat.Objetos[j];
                    if (!o.Activo || o.IdTipoObjeto !== t.IdTipoObjeto) { continue; }
                    var texto = (o.Nombre + ' ' + (o.Descripcion || '') + ' ' + t.Nombre + ' ' + (o.Vinculo || '') + ' #' + o.IdObjeto).toLowerCase();
                    if (f && texto.indexOf(f) < 0) { continue; }
                    n++;
                    items +=
                        '<button type="button" class="rn-accion' + (o.IdObjeto === seleccionado ? ' rn-sel' : '') + '" data-id="' + o.IdObjeto + '">' +
                        '<i class="' + U.escapar(o.Icono || 'bi bi-lightning') + '" style="color:' + U.escapar(o.ColorIcono || '#6c757d') + '"></i>' +
                        '<span class="flex-grow-1 text-start"><span class="d-block fw-semibold">' + U.escapar(o.Nombre) + ' <span class="text-secondary fw-normal">#' + o.IdObjeto + '</span></span>' +
                        '<span class="d-block small text-secondary text-truncate">' + U.escapar(RN.acciones.resumen(o, t)) + '</span></span>' +
                        (o.Usos ? '<span class="badge text-bg-light border" title="Noticias que la usan">' + o.Usos + '</span>' : '') +
                        '</button>';
                }
                if (items) {
                    html += '<div class="rn-accion-tipo"><span class="fw-semibold">' + U.escapar(t.Nombre) + '</span> ' +
                        '<span class="badge text-bg-secondary">' + U.escapar(t.Clase) + '</span> ' +
                        '<span class="small text-secondary">' + U.escapar(RN.acciones.CLASES[t.Clase] || t.Descripcion || '') + '</span></div>' + items;
                }
            }
            return n ? html : '<div class="small text-secondary p-2">Sin acciones que coincidan.</div>';
        },

        /** Texto corto de qué hace una acción. */
        resumen: function (o, t) {
            if (!o) { return ''; }
            var clase = t ? t.Clase : '', m;
            if (clase === 'Link') {
                m = /href\s*=\s*"([^"]*)"/i.exec(o.Vinculo || '');
                return 'Abre ' + (m ? m[1] : (o.Vinculo || 'una liga')) + (/_blank/.test(o.Target || '') ? ' (pestaña nueva)' : '');
            }
            if (clase === 'Modal') { return 'Modal ' + (t.Popup || '') + (o.Descripcion ? ' · ' + o.Descripcion : ''); }
            if (clase === 'Modal_Popup') { return 'Vista parcial en modal ' + (t.Popup || '') + ' · usa el parámetro de la noticia'; }
            if (clase === 'Vista') { return 'Carga el módulo en ' + (o.Descripcion || 'un contenedor'); }
            if (clase === 'Vacio') { return 'Sin acción'; }
            return o.Descripcion || '';
        }
    };

    // ----------------------------------------------------------------------
    // Modal "Asignar acción" a varias noticias (administrador y editor P2)
    //   op: { urlBase, ids:[], idGrupo, titulo, cat (opcional), alTerminar }
    // ----------------------------------------------------------------------
    RN.asignarAccion = {
        abrir: function (op) {
            var self = this;
            if (op.cat) { self.mostrar(op); return; }
            RE.api.llamarUrl(op.urlBase + 'Catalogos', 'GET', null, function (cat) {
                op.cat = cat;
                RN.ui.catalogos(cat.Iconos, cat.Colores);
                self.mostrar(op);
            });
        },

        mostrar: function (op) {
            var self = this, $m = $('#rnModalAsignar');
            if (!$m.length) {
                $m = $(
                    '<div class="modal fade" id="rnModalAsignar" tabindex="-1" aria-labelledby="rnModalAsignarTitulo" aria-hidden="true">' +
                    ' <div class="modal-dialog modal-lg modal-dialog-scrollable"><div class="modal-content">' +
                    '  <div class="modal-header"><h2 class="modal-title h5" id="rnModalAsignarTitulo">Asignar acción</h2>' +
                    '   <button type="button" class="btn-close" data-bs-dismiss="modal" aria-label="Cerrar"></button></div>' +
                    '  <div class="modal-body">' +
                    '   <p class="small text-secondary rn-asignar-texto"></p>' +
                    '   <input type="search" class="form-control form-control-sm mb-2 rn-asignar-buscar" placeholder="Buscar acción…" aria-label="Buscar acción">' +
                    '   <div class="rn-acciones-lista rn-asignar-lista"></div>' +
                    // Requisito1 · punto 2: con ENCUESTA DINAMICA se elige la encuesta (obligatoria)
                    '   <div class="rn-asignar-encuesta-wrap d-none mt-3">' +
                    '    <label class="form-label small mb-1" for="rnAsignarEncuesta"><i class="bi bi-ui-checks me-1"></i>Encuesta <span class="text-radar">*</span></label>' +
                    '    <input type="search" class="form-control form-control-sm mb-1 rn-asignar-encuesta-buscar" placeholder="Buscar encuesta por nombre…" aria-label="Buscar encuesta">' +
                    '    <select id="rnAsignarEncuesta" class="form-select form-select-sm rn-asignar-encuesta" size="5"></select>' +
                    '    <div class="form-text">La acción es de tipo <strong>ENCUESTA DINAMICA</strong>: elige qué encuesta del módulo abre la noticia.</div>' +
                    '   </div>' +
                    '   <div class="rn-asignar-param-wrap">' +
                    '   <div class="form-check mt-3"><input class="form-check-input" type="checkbox" id="rnAsignarParam">' +
                    '    <label class="form-check-label small" for="rnAsignarParam">Cambiar también el parámetro de la acción</label></div>' +
                    // Modal_Popup: elegir una encuesta del módulo llena el parámetro con su vista parcial
                    '   <select class="form-select form-select-sm mt-1 d-none rn-asignar-param-encuesta" aria-label="Encuesta del módulo para el parámetro"></select>' +
                    '   <input class="form-control form-control-sm mt-1 d-none rn-asignar-param" maxlength="100" placeholder="Por ejemplo ../CapturasDinamicas/CapturaParcial/7 (vacío = sin parámetro)">' +
                    '   </div>' +
                    '  </div>' +
                    '  <div class="modal-footer"><button type="button" class="btn btn-outline-secondary" data-bs-dismiss="modal">Cancelar</button>' +
                    '   <button type="button" class="btn btn-radar rn-asignar-ok" disabled><i class="bi bi-lightning-charge me-1"></i>Asignar</button></div>' +
                    ' </div></div></div>');
                $('body').append($m);
                $m.on('input', '.rn-asignar-buscar', function () {
                    $m.find('.rn-asignar-lista').html(RN.acciones.html($m.data('op').cat, $m.data('sel'), $(this).val()));
                });
                $m.on('click', '.rn-accion', function () {
                    $m.data('sel', U.entero($(this).attr('data-id'), 0));
                    $m.find('.rn-accion').removeClass('rn-sel');
                    $(this).addClass('rn-sel');
                    self.alElegirAccion($m);
                });
                $m.on('change', '#rnAsignarParam', function () {
                    var si = $(this).is(':checked');
                    $m.find('.rn-asignar-param').toggleClass('d-none', !si);
                    $m.find('.rn-asignar-param-encuesta').toggleClass('d-none', !si || !$m.data('popup'));
                });
                $m.on('change', '.rn-asignar-encuesta', function () { self.alElegirAccion($m); });
                $m.on('input', '.rn-asignar-encuesta-buscar', function () { self.pintarEncuestas($m); });
                $m.on('change', '.rn-asignar-param-encuesta', function () {
                    var id = U.entero($(this).val(), 0);
                    if (id) { $m.find('.rn-asignar-param').val(RN.RUTA_ENCUESTA + id); }
                });
                $m.on('click', '.rn-asignar-ok', function () {
                    var o = $m.data('op'), $b = $(this);
                    $b.prop('disabled', true);
                    RE.api.llamarUrl(o.urlBase + 'AsignarAccion', 'POST', {
                        Ids: o.ids || [], IdGrupo: o.ids && o.ids.length ? null : o.idGrupo, IdObjeto: $m.data('sel'),
                        // con ENCUESTA DINAMICA el parámetro está oculto: no se cambia
                        CambiarParametro: !$m.data('encuesta') && $m.find('#rnAsignarParam').is(':checked'),
                        AccionPersona: $.trim($m.find('.rn-asignar-param').val()) || null,
                        IdEncuesta: $m.data('encuesta') ? (U.entero($m.find('.rn-asignar-encuesta').val(), 0) || null) : null
                    }, function (d, resp) {
                        bootstrap.Modal.getOrCreateInstance($m[0]).hide();
                        U.toast(resp.Mensaje || U.formato('Acción asignada a {0} noticia(s).', d.Id), 'ok');
                        if (RE.shell) { RE.shell.refrescar(); }
                        if (o.alTerminar) { o.alTerminar(d); }
                    }, function (r) {
                        $b.prop('disabled', false);
                        U.toast(r.Mensaje || RE.textos.errorInesperado, 'error');
                    });
                });
            }
            $m.data('op', op).data('sel', null);
            $m.find('.rn-asignar-texto').text(op.titulo || '');
            $m.find('.rn-asignar-buscar').val('');
            $m.find('#rnAsignarParam').prop('checked', false);
            $m.find('.rn-asignar-param').val('').addClass('d-none');
            $m.find('.rn-asignar-encuesta-buscar').val('');
            $m.find('.rn-asignar-encuesta').html('');
            $m.find('.rn-asignar-encuesta-wrap').addClass('d-none');
            $m.find('.rn-asignar-param-wrap').removeClass('d-none');
            $m.find('.rn-asignar-param-encuesta').addClass('d-none').html('');
            $m.data('encuesta', false).data('popup', false);
            $m.find('.rn-asignar-ok').prop('disabled', true);
            $m.find('.rn-asignar-lista').html(RN.acciones.html(op.cat, null, ''));
            bootstrap.Modal.getOrCreateInstance($m[0]).show();
        },

        /** Según el tipo de la acción elegida: encuesta obligatoria (ENCUESTA DINAMICA) o lista para el parámetro (Modal_Popup). */
        alElegirAccion: function ($m) {
            var cat = $m.data('op').cat, o = RN.acciones.objeto(cat, $m.data('sel')), t = o ? RN.acciones.tipo(cat, o.IdTipoObjeto) : null;
            var enc = RN.esEncuesta(t), popup = !!(t && t.Clase === 'Modal_Popup');
            if (enc !== $m.data('encuesta')) {
                $m.data('encuesta', enc);
                $m.find('.rn-asignar-encuesta-wrap').toggleClass('d-none', !enc);
                if (enc) { this.pintarEncuestas($m); }
            }
            // Con ENCUESTA DINAMICA el clic abre la encuesta elegida: el parámetro no se usa
            $m.find('.rn-asignar-param-wrap').toggleClass('d-none', enc);
            $m.data('popup', popup);
            if (popup) { $m.find('.rn-asignar-param-encuesta').html(RN.opcionesEncuesta(cat, 'Elegir encuesta del módulo para el parámetro…')); }
            $m.find('.rn-asignar-param-encuesta').toggleClass('d-none', !popup || !$m.find('#rnAsignarParam').is(':checked'));
            var falta = !o || (enc && !U.entero($m.find('.rn-asignar-encuesta').val(), 0));
            $m.find('.rn-asignar-ok').prop('disabled', falta);
        },

        pintarEncuestas: function ($m) {
            var lista = $m.data('op').cat.Encuestas || [], f = $.trim($m.find('.rn-asignar-encuesta-buscar').val()).toLowerCase();
            var sel = $m.find('.rn-asignar-encuesta').val(), h = '', i;
            for (i = 0; i < lista.length; i++) {
                if (!lista[i].Activo) { continue; }
                if (f && lista[i].Nombre.toLowerCase().indexOf(f) < 0) { continue; }
                h += '<option value="' + lista[i].Id + '">' + U.escapar(lista[i].Nombre) + '</option>';
            }
            $m.find('.rn-asignar-encuesta').html(h || '<option value="" disabled>Sin encuestas publicadas que coincidan</option>').val(sel || '');
            this.alElegirAccion($m);
        }
    };

    /** Vista parcial del módulo Captura Dinámica que abre una acción Modal_Popup (+ id de la encuesta). */
    RN.RUTA_ENCUESTA = '../CapturasDinamicas/CapturaParcial/';

    /** Opciones de encuestas vigentes del módulo, con una primera opción vacía. */
    RN.opcionesEncuesta = function (cat, textoVacio) {
        var lista = (cat && cat.Encuestas) || [], h = '<option value="">' + U.escapar(textoVacio) + '</option>', i;
        for (i = 0; i < lista.length; i++) {
            if (lista[i].Activo) { h += '<option value="' + lista[i].Id + '">' + U.escapar(lista[i].Nombre) + '</option>'; }
        }
        return h;
    };

    window.RadarNoticias = RN;
})(RadarNoticias, RadarEditor, jQuery);
