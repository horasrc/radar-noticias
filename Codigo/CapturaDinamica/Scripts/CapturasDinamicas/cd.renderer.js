/* =====================================================================
   MÓDULO CAPTURA DINÁMICA - Renderizador de encuestas (cd.renderer.js)

   Dibuja la encuesta tal como la ve quien responde. Se usa en:
     - La "Vista previa" del administrador (modo 'preview').
     - La vista previa de una sola pregunta en el constructor (soloPreguntas).
     - La pantalla real de captura (modo 'captura').

   Responsabilidades:
     1. Pintar cada tipo de pregunta.
     2. Guardar en memoria lo que el usuario contesta (this.respuestas).
     3. Aplicar la LÓGICA CONDICIONAL (mostrar / ocultar / ir a / finalizar).
     4. Validar (obligatorias, mín/máx de caracteres, selecciones, números...).
     5. Armar el paquete de respuestas para el servidor (modelo dinámico).

   Uso:
     var r = new CD.Renderer($('#contenedor'), encuesta, {
         modo: 'captura',               // 'preview' | 'captura'
         dispositivo: 'desktop',        // 'desktop' | 'tablet' | 'movil'
         alEnviar: function (respuestas, renderer) { ... }
     });
     r.render();
   ===================================================================== */

(function (CD) {
    'use strict';

    var util = CD.util;
    var OTRO = CD.CLAVE_OTRO;

    function Renderer($contenedor, encuesta, opciones) {
        this.$c = $contenedor;
        this.encuesta = encuesta;
        this.op = opciones || {};
        this.op.modo = this.op.modo || 'preview';
        this.op.dispositivo = this.op.dispositivo || 'desktop';
        this.respuestas = {};     // clavePregunta -> objeto respuesta
        this.ordenes = {};        // clavePregunta -> opciones en el orden a mostrar
        this.mapa = {};           // clavePregunta -> pregunta
        this.enviado = false;
    }

    // ==================================================================
    //  RENDER GENERAL
    // ==================================================================
    Renderer.prototype.render = function () {
        var e = this.encuesta;
        var preguntas = e.Preguntas || [];
        var html = [];
        var i;

        this.mapa = {};
        this.ordenes = {};
        for (i = 0; i < preguntas.length; i++) {
            var p = preguntas[i];
            this.mapa[p.Clave] = p;
            var ops = p.Opciones || [];
            this.ordenes[p.Clave] = (p.OrdenAleatorio && p.Tipo !== 'sino') ? util.mezclar(ops) : ops;
        }

        if (!this.op.soloPreguntas && !this.op.soloLectura) {
            if (this.op.modo === 'preview') {
                html.push('<div class="cd-preview-aviso"><i class="bi bi-eye me-1"></i>Vista previa · las respuestas no se guardan</div>');
            }
            html.push(this.htmlPortada());
        }

        if (preguntas.length === 0) {
            html.push('<div class="cd-form-pregunta text-center text-cd-muted">La encuesta todavía no tiene preguntas.</div>');
        }

        // Numeración con secciones (14, 14.1, 14.2…). El editor manda la de la encuesta completa.
        var numeros = this.op.numeros || CD.numeracion(preguntas);
        for (i = 0; i < preguntas.length; i++) {
            html.push(CD.esSeccion(preguntas[i])
                ? this.htmlSeccion(preguntas[i], numeros[preguntas[i].Clave])
                : this.htmlPregunta(preguntas[i], numeros[preguntas[i].Clave]));
        }

        if (!this.op.soloPreguntas && !this.op.soloLectura && preguntas.length > 0) {
            html.push('<div class="cd-finaliza-aviso cd-oculto"><i class="bi bi-flag me-1"></i>' +
                'Según tus respuestas la encuesta termina aquí. Puedes enviarla.</div>');
            html.push('<div class="text-end mb-4"><button type="button" class="btn btn-cd-rojo px-4 cd-enviar">' +
                '<i class="bi bi-send me-1"></i>Enviar respuestas</button></div>');
        }

        this.$c.html('<div class="cd-form' + (this.op.soloLectura ? ' cd-solo-lectura' : '') + '">' + html.join('') + '</div>');
        this.enlazarEventos();
        this.actualizar();
        if (this.op.soloLectura) { this.aplicarSoloLectura(); }
    };

    /**
     * MODO SOLO LECTURA (Mis respuestas): muestra lo que se capturó sin permitir cambios.
     * Uso: var r = new CD.Renderer($c, encuesta, { soloLectura: true });
     *      r.cargarRespuestas(filasGuardadas); r.render();
     * Las preguntas que quedaron ocultas por la lógica condicional no se muestran;
     * las visibles sin respuesta muestran "Sin respuesta".
     */
    Renderer.prototype.aplicarSoloLectura = function () {
        var self = this;
        this.$c.off('.cdr');
        this.$c.find('input, select, textarea, button').prop('disabled', true).attr('tabindex', '-1');
        jQuery('.cd-form-pregunta', this.$c).each(function () {
            var clave = jQuery(this).attr('data-cd-pregunta');
            var p = self.mapa[clave];
            if (p && !CD.esSeccion(p) && !jQuery(this).hasClass('cd-oculto') && !self.respondida(p, self.respuestas[clave])) {
                jQuery(this).addClass('sin-respuesta').find('.cd-form-control')
                    .html('<span class="cd-sin-respuesta"><i class="bi bi-dash-circle me-1"></i>Sin respuesta</span>');
            }
        });
    };

    Renderer.prototype.htmlPortada = function () {
        var e = this.encuesta;
        var pub = e.Publicacion || {};
        var meta = [];
        if (pub.Anonima) { meta.push('<span><i class="bi bi-incognito me-1"></i>Respuestas anónimas</span>'); }
        if (pub.FechaCierre) { meta.push('<span><i class="bi bi-calendar-check me-1"></i>Disponible hasta ' + util.fecha(pub.FechaCierre) + '</span>'); }
        else if (!pub.FechaInicio) { meta.push('<span><i class="bi bi-infinity me-1"></i>Sin fecha límite</span>'); }
        return '<div class="cd-form-portada">' +
            '<h2>' + util.esc(e.Nombre) + '</h2>' +
            (pub.MensajeInicial ? '<div>' + util.esc(pub.MensajeInicial) + '</div>' : '') +
            (meta.length ? '<div class="cd-form-meta">' + meta.join('') + '</div>' : '') +
            '<div class="cd-progreso"><div class="cd-progreso-barra"></div></div>' +
            '<div class="cd-form-meta cd-progreso-texto"></div>' +
            '</div>';
    };

    /** Encabezado de sección: no se contesta; agrupa y numera las preguntas que le siguen. */
    Renderer.prototype.htmlSeccion = function (p, numero) {
        return '<div class="cd-form-seccion" data-cd-pregunta="' + util.esc(p.Clave) + '" data-cd-seccion="1">' +
            '<div class="cd-form-seccion-titulo"><span class="cd-seccion-num">' + util.esc(numero) + '</span><span>' +
            (util.vacio(p.Texto) ? '<span class="text-cd-muted">(Sección sin título)</span>' : util.esc(p.Texto)) + '</span></div>' +
            (p.Descripcion ? '<div class="cd-form-desc">' + util.esc(p.Descripcion) + '</div>' : '') +
            '</div>';
    };

    Renderer.prototype.htmlPregunta = function (p, numero) {
        return '<div class="cd-form-pregunta" data-cd-pregunta="' + util.esc(p.Clave) + '">' +
            '<div class="cd-form-titulo"><span class="cd-num rojo">' + numero + '</span><span>' +
            (util.vacio(p.Texto) ? '<span class="text-cd-muted">(Pregunta sin texto)</span>' : util.esc(p.Texto)) +
            (p.Obligatoria ? '<span class="cd-requerido">*</span>' : '') + '</span></div>' +
            (p.Descripcion ? '<div class="cd-form-desc">' + util.esc(p.Descripcion) + '</div>' : this.htmlAyuda(p)) +
            '<div class="cd-form-control">' + this.htmlControl(p) + this.htmlComentario(p) + '</div>' +
            (p.EsLlave && !this.op.soloPreguntas && !this.op.soloLectura ? '<div class="cd-llave-estado">' + this.htmlEstadoLlave() + '</div>' : '') +
            '<div class="cd-form-error"></div>' +
            '</div>';
    };

    /** Texto de ayuda automático cuando la pregunta no tiene descripción. */
    Renderer.prototype.htmlAyuda = function (p) {
        var t = '';
        if (p.Tipo === 'multiple') {
            if (p.MinSelecciones && p.MaxSelecciones) { t = 'Elige de ' + p.MinSelecciones + ' a ' + p.MaxSelecciones + ' opciones.'; }
            else if (p.MaxSelecciones) { t = 'Elige hasta ' + p.MaxSelecciones + ' opciones.'; }
            else if (p.MinSelecciones) { t = 'Elige al menos ' + p.MinSelecciones + ' opciones.'; }
            else { t = 'Puedes elegir varias opciones.'; }
        } else if (p.Tipo === 'matriz') {
            t = 'Selecciona una opción por fila.';
        }
        return t ? '<div class="cd-form-desc">' + t + '</div>' : '';
    };

    // ==================================================================
    //  CONTROLES POR TIPO
    // ==================================================================
    Renderer.prototype.htmlControl = function (p) {
        switch (p.Tipo) {
            case 'unica': return this.htmlOpciones(p, 'radio');
            case 'multiple': return this.htmlOpciones(p, 'checkbox');
            case 'sino': return this.htmlSiNo(p);
            case 'desplegable': return this.htmlDesplegable(p);
            case 'texto': return this.htmlTexto(p);
            case 'escala': return this.htmlEscala(p);
            case 'fecha': return this.htmlFecha(p);
            case 'numero': return this.htmlNumero(p);
            case 'matriz': return this.htmlMatriz(p);
            case 'dependiente': return this.htmlDependiente(p);
        }
        return '<div class="text-cd-muted">Tipo de pregunta no soportado.</div>';
    };

    Renderer.prototype.nombreGrupo = function (p) {
        // El prefijo evita choques si hay dos renderers en la misma página
        return 'cd_' + (this.op.prefijo || 'r') + '_' + p.Clave;
    };

    // ------------------------------------------------------------------
    //  DATO ADICIONAL POR OPCIÓN y COMENTARIO
    //  Opción con Detalle 'texto' -> campo de texto (formato libre, correo, teléfono o número)
    //  Opción con Detalle 'lista' -> lista para elegir UNA sub-opción (ej. el producto de un KPI)
    //  Se muestra junto a la opción solo cuando está elegida. Estado: r.detalles[claveOpcion].
    // ------------------------------------------------------------------
    function tieneDetalle(o) {
        return !!o && (o.Detalle === 'texto' || o.Detalle === 'lista');
    }

    Renderer.prototype.htmlDetalleControl = function (p, o) {
        var r = this.respuestas[p.Clave] || {};
        var valor = (r.detalles || {})[o.Clave];
        var etiqueta = o.DetalleEtiqueta || (o.Detalle === 'lista' ? 'Selecciona' : 'Especifica');
        var marca = o.DetalleObligatorio ? ' *' : '';
        var attrs = ' data-cd-q="' + util.esc(p.Clave) + '" data-cd-detalle="' + util.esc(o.Clave) + '" aria-label="' + util.esc(etiqueta + ' de ' + o.Texto) + '"';
        if (o.Detalle === 'lista') {
            var subs = o.DetalleOpciones || [];
            var h = '<select class="form-select form-select-sm"' + attrs + '><option value="">' + util.esc(etiqueta) + marca + '...</option>';
            for (var i = 0; i < subs.length; i++) {
                h += '<option value="' + util.esc(subs[i].Clave) + '"' + (valor === subs[i].Clave ? ' selected' : '') + '>' + util.esc(subs[i].Texto) + '</option>';
            }
            return h + '</select>';
        }
        var tipo = o.DetalleFormato === 'correo' ? 'email' : (o.DetalleFormato === 'telefono' ? 'tel' : 'text');
        var extra = o.DetalleFormato === 'telefono' ? ' maxlength="15" inputmode="tel"'
            : (o.DetalleFormato === 'numero' ? ' maxlength="20" inputmode="decimal"' : ' maxlength="200"');
        return '<input type="' + tipo + '" class="form-control form-control-sm"' + attrs + extra +
            ' placeholder="' + util.esc(etiqueta) + marca + '" value="' + util.esc(valor || '') + '">';
    };

    Renderer.prototype.htmlDetalle = function (p, o, elegida) {
        return '<div class="cd-opcion-detalle' + (elegida ? '' : ' cd-oculto') + '" data-cd-detalle-de="' + util.esc(o.Clave) + '">' +
            this.htmlDetalleControl(p, o) + '</div>';
    };

    /** Casilla de comentario libre debajo de la pregunta (si la pregunta lo permite). */
    Renderer.prototype.htmlComentario = function (p) {
        if (!p.PermitirComentario) { return ''; }
        var r = this.respuestas[p.Clave] || {};
        if (this.op.soloLectura && util.vacio(r.comentario)) { return ''; }
        return '<div class="cd-form-comentario"><input type="text" class="form-control form-control-sm" maxlength="500"' +
            ' data-cd-q="' + util.esc(p.Clave) + '" data-cd-comentario="1" placeholder="Comentario (opcional)" aria-label="Comentario"' +
            ' value="' + util.esc(r.comentario || '') + '"></div>';
    };

    /** Muestra el dato adicional de las opciones elegidas y oculta el de las demás. */
    Renderer.prototype.mostrarDetalles = function (clave) {
        var p = this.mapa[clave];
        if (!p) { return; }
        var r = this.respuestas[clave] || {};
        var elegidas = p.Tipo === 'multiple' ? (r.opciones || []) : (r.opcion ? [r.opcion] : []);
        jQuery('[data-cd-pregunta="' + clave + '"] [data-cd-detalle-de]', this.$c).each(function () {
            jQuery(this).toggleClass('cd-oculto', !util.contiene(elegidas, jQuery(this).attr('data-cd-detalle-de')));
        });
    };

    /** Error del dato adicional de las opciones elegidas (obligatorio y formato). */
    Renderer.prototype.errorDetalles = function (p, r) {
        var elegidas = p.Tipo === 'multiple' ? (r.opciones || []) : (r.opcion ? [r.opcion] : []);
        for (var i = 0; i < elegidas.length; i++) {
            var o = util.buscar(p.Opciones, 'Clave', elegidas[i]);
            if (!tieneDetalle(o)) { continue; }
            var v = (r.detalles || {})[o.Clave];
            var nombre = o.DetalleEtiqueta || (o.Detalle === 'lista' ? 'una opción' : 'el dato');
            if (util.vacio(v)) {
                if (o.DetalleObligatorio) {
                    return (o.Detalle === 'lista' ? 'Elige ' : 'Completa ') + '«' + nombre + '» de «' + o.Texto + '».';
                }
                continue;
            }
            if (o.Detalle === 'texto') {
                var t = String(v).replace(/^\s+|\s+$/g, '');
                if (o.DetalleFormato === 'correo' && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(t)) {
                    return 'Escribe un correo válido en «' + o.Texto + '».';
                }
                if (o.DetalleFormato === 'telefono' && !/^\d{10}$/.test(t.replace(/[\s\-().]/g, ''))) {
                    return 'El teléfono de «' + o.Texto + '» debe tener 10 dígitos.';
                }
                if (o.DetalleFormato === 'numero' && util.numero(t) === null) {
                    return 'Escribe un número en «' + o.Texto + '».';
                }
            }
        }
        return null;
    };

    Renderer.prototype.htmlOpciones = function (p, tipoInput) {
        var r = this.respuestas[p.Clave] || {};
        var ops = this.ordenes[p.Clave] || [];
        var html = [];
        var nombre = this.nombreGrupo(p);
        for (var i = 0; i < ops.length; i++) {
            var marcada = tipoInput === 'radio' ? r.opcion === ops[i].Clave : util.contiene(r.opciones, ops[i].Clave);
            var conDetalle = tieneDetalle(ops[i]);
            var label = '<label class="cd-opcion-resp' + (marcada ? ' marcada' : '') + (conDetalle ? ' mb-0' : '') + '">' +
                '<input class="form-check-input" type="' + tipoInput + '" name="' + nombre + '" value="' + util.esc(ops[i].Clave) +
                '" data-cd-q="' + util.esc(p.Clave) + '"' + (marcada ? ' checked' : '') + '>' +
                '<span>' + util.esc(ops[i].Texto) + '</span></label>';
            // Con dato adicional: la opción a la izquierda y su campo a la derecha (en móvil, abajo)
            html.push(conDetalle
                ? '<div class="cd-opcion-con-detalle' + (this.op.dispositivo === 'movil' ? ' apilado' : '') + '">' + label + this.htmlDetalle(p, ops[i], marcada) + '</div>'
                : label);
        }
        if (p.PermitirOtro && CD.tipo(p.Tipo).permiteOtro) {
            var otroMarcado = tipoInput === 'radio' ? r.opcion === OTRO : util.contiene(r.opciones, OTRO);
            html.push('<label class="cd-opcion-resp' + (otroMarcado ? ' marcada' : '') + '">' +
                '<input class="form-check-input" type="' + tipoInput + '" name="' + nombre + '" value="' + OTRO +
                '" data-cd-q="' + util.esc(p.Clave) + '"' + (otroMarcado ? ' checked' : '') + '>' +
                '<span>Otro</span></label>');
            html.push('<input type="text" class="form-control mb-2 cd-otro-texto' + (otroMarcado ? '' : ' cd-oculto') +
                '" maxlength="200" placeholder="Especifica..." data-cd-q="' + util.esc(p.Clave) + '" value="' + util.esc(r.otro) + '">');
        }
        if (ops.length === 0) { html.push('<div class="text-cd-muted small">Sin opciones configuradas.</div>'); }
        return html.join('');
    };

    Renderer.prototype.htmlSiNo = function (p) {
        var r = this.respuestas[p.Clave] || {};
        var ops = p.Opciones || [];
        var nombre = this.nombreGrupo(p);
        var html = '<div class="row g-2" style="max-width:420px">';
        for (var i = 0; i < ops.length; i++) {
            var marcada = r.opcion === ops[i].Clave;
            html += '<div class="col-6"><label class="cd-opcion-resp mb-0' + (marcada ? ' marcada' : '') + '">' +
                '<input class="form-check-input" type="radio" name="' + nombre + '" value="' + util.esc(ops[i].Clave) +
                '" data-cd-q="' + util.esc(p.Clave) + '"' + (marcada ? ' checked' : '') + '>' +
                '<span>' + util.esc(ops[i].Texto) + '</span></label></div>';
        }
        html += '</div>';
        // Dato adicional de Sí / No (ej. "Sí" -> ¿cuál?)
        for (var j = 0; j < ops.length; j++) {
            if (tieneDetalle(ops[j])) {
                html += '<div class="mt-2" style="max-width:420px">' + this.htmlDetalle(p, ops[j], r.opcion === ops[j].Clave) + '</div>';
            }
        }
        return html;
    };

    Renderer.prototype.htmlDesplegable = function (p) {
        var r = this.respuestas[p.Clave] || {};
        var ops = this.ordenes[p.Clave] || [];
        var html = '<select class="form-select" data-cd-q="' + util.esc(p.Clave) + '" data-cd-select="1">' +
            '<option value="">Selecciona una opción</option>';
        for (var i = 0; i < ops.length; i++) {
            html += '<option value="' + util.esc(ops[i].Clave) + '"' + (r.opcion === ops[i].Clave ? ' selected' : '') + '>' +
                util.esc(ops[i].Texto) + '</option>';
        }
        html += '</select>';
        // Dato adicional de la opción elegida en el desplegable
        for (var j = 0; j < ops.length; j++) {
            if (tieneDetalle(ops[j])) { html += '<div class="mt-2">' + this.htmlDetalle(p, ops[j], r.opcion === ops[j].Clave) + '</div>'; }
        }
        return html;
    };

    Renderer.prototype.htmlTexto = function (p) {
        var r = this.respuestas[p.Clave] || {};
        var max = p.MaxCaracteres ? ' maxlength="' + p.MaxCaracteres + '"' : '';
        var valor = util.esc(r.texto || '');
        var control = p.TextoLargo && !p.EsLlave
            ? '<textarea class="form-control" rows="3"' + max + ' data-cd-q="' + util.esc(p.Clave) + '" data-cd-texto="1" placeholder="Escribe tu respuesta">' + valor + '</textarea>'
            : '<input type="text" class="form-control"' + max + ' data-cd-q="' + util.esc(p.Clave) + '" data-cd-texto="1"' +
              (p.EsLlave ? ' data-cd-llave="1" autocomplete="off"' : '') + ' placeholder="Escribe tu respuesta" value="' + valor + '">';
        if (p.EsLlave) { return this.envolverLlave(p, control); }
        return control + '<div class="cd-contador-car" data-cd-contador="' + util.esc(p.Clave) + '">' + this.textoContador(p, (r.texto || '').length) + '</div>';
    };

    // ==================================================================
    //  CAMPO LLAVE: buscar la última captura con el mismo valor
    // ==================================================================

    /** Agrega el botón "Buscar" junto al control del campo llave. */
    Renderer.prototype.envolverLlave = function (p, control) {
        if (this.op.soloLectura) { return control; }
        if (this.op.soloPreguntas) {
            return control + '<div class="small text-cd-muted mt-1"><i class="bi bi-key me-1"></i>Campo llave: al capturarlo se busca la última captura con ese valor.</div>';
        }
        return '<div class="input-group" style="max-width:420px">' + control +
            '<button type="button" class="btn btn-cd-borde" data-cd-buscar-llave="' + util.esc(p.Clave) + '">' +
            '<i class="bi bi-search me-1"></i>Buscar</button></div>';
    };

    /** Aviso que se muestra bajo el campo llave según el resultado de la búsqueda. */
    Renderer.prototype.htmlEstadoLlave = function () {
        var e = this.estadoLlave;
        if (!e) {
            return '<div class="small text-cd-muted mt-2"><i class="bi bi-key me-1"></i>Al capturar este dato se buscará su última captura.</div>';
        }
        if (e.tipo === 'buscando') {
            return '<div class="small text-cd-muted mt-2"><span class="spinner-border spinner-border-sm me-1"></span>Buscando capturas anteriores...</div>';
        }
        if (e.tipo === 'encontrada') {
            return '<div class="cd-llave-aviso encontrada mt-2"><i class="bi bi-arrow-repeat me-1"></i>' +
                'Se cargó la última captura de <strong>' + util.esc(e.valor) + '</strong>: ' + util.fecha(e.fecha) +
                (e.usuario ? ' · ' + util.esc(e.usuario) : '') +
                (e.total > 1 ? ' · ' + e.total + ' capturas en total' : '') +
                '.<br>Revisa y envía para guardarla como una <strong>nueva captura</strong> (la anterior queda en el historial).' +
                '<div class="mt-2"><button type="button" class="btn btn-sm btn-cd-borde" data-cd-limpiar-llave="1">' +
                '<i class="bi bi-eraser me-1"></i>Empezar en blanco</button></div></div>';
        }
        if (e.tipo === 'limpia') {
            return '<div class="cd-llave-aviso nueva mt-2"><i class="bi bi-eraser me-1"></i>Captura en blanco para <strong>' +
                util.esc(e.valor) + '</strong>. Al enviar se guardará como una nueva captura.</div>';
        }
        if (e.tipo === 'nueva') {
            return '<div class="cd-llave-aviso nueva mt-2"><i class="bi bi-plus-circle me-1"></i>No hay capturas con <strong>' +
                util.esc(e.valor) + '</strong>: será una captura nueva.</div>';
        }
        return '<div class="cd-llave-aviso error mt-2"><i class="bi bi-exclamation-triangle me-1"></i>' + util.esc(e.mensaje) + '</div>';
    };

    Renderer.prototype.pintarEstadoLlave = function (clave) {
        jQuery('[data-cd-pregunta="' + clave + '"] .cd-llave-estado', this.$c).html(this.htmlEstadoLlave());
    };

    /** Valor capturado en el campo llave (texto). */
    Renderer.prototype.valorLlave = function (p) {
        var r = this.respuestas[p.Clave] || {};
        var v = p.Tipo === 'numero' ? r.crudo : r.texto;
        return util.vacio(v) ? '' : String(v).replace(/^\s+|\s+$/g, '');
    };

    /** Busca la última captura con el valor del campo llave y carga sus respuestas. */
    Renderer.prototype.buscarLlave = function (clave) {
        var self = this;
        var p = this.mapa[clave];
        if (!p || !p.EsLlave || this.op.soloPreguntas) { return; }
        var valor = this.valorLlave(p);
        if (!valor || valor === this.ultimaLlaveBuscada) { return; }
        this.ultimaLlaveBuscada = valor;

        if (!CD.api || !CD.api.puedeBuscarPorLlave()) {
            this.estadoLlave = { tipo: 'error', mensaje: 'La búsqueda por campo llave no está configurada en esta pantalla.' };
            this.pintarEstadoLlave(clave);
            return;
        }
        if (!this.encuesta.IdEncuesta) {
            this.estadoLlave = { tipo: 'error', mensaje: 'Guarda la encuesta para poder buscar capturas.' };
            this.pintarEstadoLlave(clave);
            return;
        }

        this.estadoLlave = { tipo: 'buscando' };
        this.pintarEstadoLlave(clave);

        CD.api.buscarPorLlave(this.encuesta.IdEncuesta, clave, valor)
            .done(function (res) {
                if (self.valorLlave(p) !== valor) { return; }   // el usuario cambió el valor mientras se buscaba
                if (res && res.Encontrada) {
                    self.cargarRespuestas(res.Respuestas, clave);
                    self.estadoLlave = { tipo: 'encontrada', valor: valor, fecha: res.FechaRespuesta, usuario: res.Usuario, total: res.TotalCapturas };
                    self.render();     // vuelve a pintar todo con las respuestas cargadas
                } else {
                    self.estadoLlave = { tipo: 'nueva', valor: valor };
                    self.pintarEstadoLlave(clave);
                }
            })
            .fail(function (msg) {
                self.ultimaLlaveBuscada = null;
                self.estadoLlave = { tipo: 'error', mensaje: msg };
                self.pintarEstadoLlave(clave);
            });
    };

    /**
     * Convierte las filas guardadas (RespuestaPregunta) al estado interno del formulario.
     * Ignora preguntas u opciones que ya no existan en esta versión.
     * La pregunta claveConservar (campo llave) se deja como la capturó el usuario.
     */
    Renderer.prototype.cargarRespuestas = function (filas, claveConservar) {
        var nuevas = {};
        // El mapa clave -> pregunta se arma aquí también, por si se llama antes de render()
        var lista = this.encuesta.Preguntas || [];
        this.mapa = {};
        for (var m = 0; m < lista.length; m++) { this.mapa[lista[m].Clave] = lista[m]; }
        if (claveConservar && this.respuestas[claveConservar]) { nuevas[claveConservar] = this.respuestas[claveConservar]; }

        for (var i = 0; i < (filas || []).length; i++) {
            var f = filas[i];
            var p = this.mapa[f.ClavePregunta];
            if (!p || f.ClavePregunta === claveConservar) { continue; }
            var r = nuevas[p.Clave] || (nuevas[p.Clave] = {});
            if (f.ClaveOpcion === '__comentario') {
                if (p.PermitirComentario) { r.comentario = f.ValorTexto || ''; }
                continue;
            }
            var opcionDef = f.ClaveOpcion ? util.buscar(p.Opciones, 'Clave', f.ClaveOpcion) : null;
            var existeOpcion = f.ClaveOpcion && (opcionDef || (f.ClaveOpcion === OTRO && p.PermitirOtro));
            // Dato adicional guardado con la opción
            if (opcionDef && tieneDetalle(opcionDef)) {
                r.detalles = r.detalles || {};
                r.detalles[opcionDef.Clave] = opcionDef.Detalle === 'lista' ? (f.ClaveDetalle || '') : (f.ValorTexto || '');
            }

            switch (p.Tipo) {
                case 'unica':
                case 'desplegable':
                case 'sino':
                    if (existeOpcion) {
                        r.opcion = f.ClaveOpcion;
                        if (f.ClaveOpcion === OTRO) { r.otro = f.ValorTexto || ''; }
                    }
                    break;
                case 'multiple':
                    if (existeOpcion) {
                        r.opciones = r.opciones || [];
                        r.opciones.push(f.ClaveOpcion);
                        if (f.ClaveOpcion === OTRO) { r.otro = f.ValorTexto || ''; }
                    }
                    break;
                case 'texto':
                    r.texto = f.ValorTexto || '';
                    break;
                case 'escala':
                case 'numero':
                    if (f.ValorNumero !== null && f.ValorNumero !== undefined) {
                        r.numero = Number(f.ValorNumero);
                        r.crudo = String(Number(f.ValorNumero));
                    }
                    break;
                case 'fecha':
                    r.fecha = f.ValorFecha ? String(f.ValorFecha).substring(0, 10) : null;
                    if (f.ValorTexto) { r.hora = f.ValorTexto; }
                    break;
                case 'matriz':
                    if (util.buscar(p.Filas, 'Clave', f.ClaveFila) && util.buscar(p.Columnas, 'Clave', f.ClaveOpcion)) {
                        r.filas = r.filas || {};
                        r.filas[f.ClaveFila] = f.ClaveOpcion;
                    }
                    break;
                case 'dependiente':
                    var od = util.buscar(p.OpcionesDependientes, 'Clave', f.ClaveOpcion);
                    if (od) {
                        r.niveles = r.niveles || {};
                        r.niveles[od.Nivel] = r.niveles[od.Nivel] || [];
                        r.niveles[od.Nivel].push(od.Clave);
                    }
                    break;
            }
        }
        this.respuestas = nuevas;
    };

    /** Quita las respuestas cargadas y deja solo el campo llave. */
    Renderer.prototype.limpiarCapturaCargada = function () {
        var llave = null;
        var preguntas = this.encuesta.Preguntas || [];
        for (var i = 0; i < preguntas.length; i++) { if (preguntas[i].EsLlave) { llave = preguntas[i].Clave; } }
        var conservar = {};
        if (llave && this.respuestas[llave]) { conservar[llave] = this.respuestas[llave]; }
        this.respuestas = conservar;
        this.estadoLlave = { tipo: 'limpia', valor: llave ? this.valorLlave(this.mapa[llave]) : '' };
        this.render();
    };

    Renderer.prototype.textoContador = function (p, largo) {
        var t = largo + (p.MaxCaracteres ? ' / ' + p.MaxCaracteres : '') + ' caracteres';
        if (p.MinCaracteres) { t += ' (mínimo ' + p.MinCaracteres + ')'; }
        return t;
    };

    Renderer.prototype.htmlEscala = function (p) {
        var r = this.respuestas[p.Clave] || {};
        var min = p.EscalaMinimo === null || p.EscalaMinimo === undefined ? 1 : p.EscalaMinimo;
        var max = p.EscalaMaximo === null || p.EscalaMaximo === undefined ? 5 : p.EscalaMaximo;
        var html = '<div class="cd-escala">';
        for (var v = min; v <= max; v++) {
            html += '<button type="button" class="cd-escala-btn' + (r.numero === v ? ' marcada' : '') + '" data-cd-q="' +
                util.esc(p.Clave) + '" data-cd-escala="' + v + '">' + v + '</button>';
        }
        html += '</div>';
        if (p.EtiquetaMinimo || p.EtiquetaMaximo) {
            html += '<div class="cd-escala-etiquetas" style="max-width:' + ((max - min + 1) * 46) + 'px"><span>' + util.esc(p.EtiquetaMinimo) +
                '</span><span>' + util.esc(p.EtiquetaMaximo) + '</span></div>';
        }
        return html;
    };

    Renderer.prototype.htmlFecha = function (p) {
        var r = this.respuestas[p.Clave] || {};
        var clave = util.esc(p.Clave);
        var html = '<input type="date" class="form-control" style="max-width:260px" placeholder="aaaa-mm-dd" data-cd-q="' + clave +
            '" data-cd-fecha="1"' + (p.FechaMinima ? ' min="' + p.FechaMinima + '"' : '') + (p.FechaMaxima ? ' max="' + p.FechaMaxima + '"' : '') +
            ' value="' + util.esc(r.fecha || '') + '">';

        if (p.PermitirCalendario && this.op.soloLectura) {
            // Solo lectura: muestra la hora capturada (si hay) y no la casilla de Outlook
            if (r.hora) {
                html += '<div class="small text-cd-muted mt-2"><i class="bi bi-clock me-1"></i>Hora: <strong>' + util.esc(r.hora) + '</strong></div>';
            }
        } else if (p.PermitirCalendario) {
            if (p.CalendarioPedirHora) {
                html += '<div class="d-flex align-items-center mt-2"><label class="small text-cd-muted me-2 mb-0" for="cdHora_' + this.nombreGrupo(p) + '">Hora (opcional)</label>' +
                    '<input type="time" class="form-control form-control-sm" style="max-width:140px" id="cdHora_' + this.nombreGrupo(p) + '"' +
                    ' placeholder="hh:mm" data-cd-q="' + clave + '" data-cd-hora="1" value="' + util.esc(r.hora || '') + '"></div>';
            }
            // Por defecto marcada (r.calendario === undefined)
            var marcado = r.calendario !== false;
            html += '<div class="form-check mt-2"><input class="form-check-input" type="checkbox" id="cdCal_' + this.nombreGrupo(p) + '"' +
                ' data-cd-q="' + clave + '" data-cd-calendario="1"' + (marcado ? ' checked' : '') + '>' +
                '<label class="form-check-label" for="cdCal_' + this.nombreGrupo(p) + '"><i class="bi bi-calendar-plus me-1"></i>' +
                'Agregar a mi calendario de Outlook al enviar</label></div>';
        }
        return html;
    };

    Renderer.prototype.htmlNumero = function (p) {
        var r = this.respuestas[p.Clave] || {};
        var rango = '';
        if (p.ValorMinimo !== null && p.ValorMinimo !== undefined && p.ValorMaximo !== null && p.ValorMaximo !== undefined) {
            rango = 'Valor entre ' + p.ValorMinimo + ' y ' + p.ValorMaximo;
        } else if (p.ValorMinimo !== null && p.ValorMinimo !== undefined) {
            rango = 'Valor mínimo ' + p.ValorMinimo;
        } else if (p.ValorMaximo !== null && p.ValorMaximo !== undefined) {
            rango = 'Valor máximo ' + p.ValorMaximo;
        }
        var input = '<input type="number" class="form-control"' + (p.EsLlave ? ' data-cd-llave="1"' : ' style="max-width:220px"') +
            ' step="' + (p.PermitirDecimales ? 'any' : '1') + '"' +
            (p.ValorMinimo !== null && p.ValorMinimo !== undefined ? ' min="' + p.ValorMinimo + '"' : '') +
            (p.ValorMaximo !== null && p.ValorMaximo !== undefined ? ' max="' + p.ValorMaximo + '"' : '') +
            ' data-cd-q="' + util.esc(p.Clave) + '" data-cd-numero="1" value="' + util.esc(r.crudo !== undefined ? r.crudo : '') + '">';
        return (p.EsLlave ? this.envolverLlave(p, input) : input) +
            (rango ? '<div class="small text-cd-muted mt-1">' + rango + '</div>' : '');
    };

    Renderer.prototype.htmlMatriz = function (p) {
        var r = this.respuestas[p.Clave] || {};
        var filasResp = r.filas || {};
        var filas = p.Filas || [];
        var cols = p.Columnas || [];
        var i, j, nombre, marcada;
        if (filas.length === 0 || cols.length === 0) {
            return '<div class="text-cd-muted small">Configura filas y columnas.</div>';
        }

        // En vista móvil: un bloque por fila
        if (this.op.dispositivo === 'movil') {
            var h = '<div class="cd-matriz-movil">';
            for (i = 0; i < filas.length; i++) {
                nombre = this.nombreGrupo(p) + '_' + filas[i].Clave;
                h += '<div class="cd-matriz-bloque"><strong>' + util.esc(filas[i].Texto) + '</strong>';
                for (j = 0; j < cols.length; j++) {
                    marcada = filasResp[filas[i].Clave] === cols[j].Clave;
                    h += '<label class="cd-opcion-resp' + (marcada ? ' marcada' : '') + '"><input class="form-check-input" type="radio" name="' + nombre +
                        '" value="' + util.esc(cols[j].Clave) + '" data-cd-q="' + util.esc(p.Clave) + '" data-cd-fila="' + util.esc(filas[i].Clave) + '"' +
                        (marcada ? ' checked' : '') + '><span>' + util.esc(cols[j].Texto) + '</span></label>';
                }
                h += '</div>';
            }
            return h + '</div>';
        }

        var html = '<div class="cd-matriz-scroll"><table class="cd-matriz"><thead><tr><th></th>';
        for (j = 0; j < cols.length; j++) { html += '<th>' + util.esc(cols[j].Texto) + '</th>'; }
        html += '</tr></thead><tbody>';
        for (i = 0; i < filas.length; i++) {
            nombre = this.nombreGrupo(p) + '_' + filas[i].Clave;
            html += '<tr><td class="cd-matriz-fila">' + util.esc(filas[i].Texto) + '</td>';
            for (j = 0; j < cols.length; j++) {
                marcada = filasResp[filas[i].Clave] === cols[j].Clave;
                html += '<td><input class="form-check-input" type="radio" name="' + nombre + '" value="' + util.esc(cols[j].Clave) +
                    '" title="' + util.esc(cols[j].Texto) + '" data-cd-q="' + util.esc(p.Clave) + '" data-cd-fila="' + util.esc(filas[i].Clave) + '"' +
                    (marcada ? ' checked' : '') + '></td>';
            }
            html += '</tr>';
        }
        return html + '</tbody></table></div>';
    };

    /**
     * Multiselección dependiente: un bloque por nivel. Las opciones de cada
     * nivel son las hijas de lo seleccionado en el nivel anterior.
     */
    Renderer.prototype.htmlDependiente = function (p) {
        var r = this.respuestas[p.Clave] || {};
        var sel = r.niveles || {};
        var niveles = (p.Niveles || []).slice(0).sort(function (a, b) { return a.Nivel - b.Nivel; });
        var todas = p.OpcionesDependientes || [];
        var html = '';
        var nivelAnterior = null;

        for (var n = 0; n < niveles.length; n++) {
            var nivel = niveles[n];
            var seleccion = sel[nivel.Nivel] || [];
            html += '<div class="cd-dep-nivel"><label class="cd-label">' + util.esc(nivel.Nombre || ('Nivel ' + nivel.Nivel)) +
                (nivel.PermitirMultiple ? ' <span class="opcional">(puedes elegir varias)</span>' : '') + '</label>';

            // Grupos de opciones disponibles: [{padre, opciones[]}]
            var grupos = [];
            var i, j;
            if (n === 0) {
                var raiz = [];
                for (i = 0; i < todas.length; i++) { if (todas[i].Nivel === nivel.Nivel) { raiz.push(todas[i]); } }
                grupos.push({ padre: null, opciones: raiz });
            } else {
                var padres = sel[nivelAnterior.Nivel] || [];
                for (i = 0; i < padres.length; i++) {
                    var padre = util.buscar(todas, 'Clave', padres[i]);
                    var hijas = [];
                    for (j = 0; j < todas.length; j++) { if (todas[j].ClavePadre === padres[i]) { hijas.push(todas[j]); } }
                    if (hijas.length > 0) { grupos.push({ padre: padre, opciones: hijas }); }
                }
            }

            var total = 0;
            for (i = 0; i < grupos.length; i++) { total += grupos[i].opciones.length; }

            if (total === 0) {
                html += '<div class="small text-cd-muted">' + (n === 0 ? 'Sin opciones configuradas.' :
                    'Selecciona primero ' + util.esc((nivelAnterior.Nombre || '').toLowerCase()) + '.') + '</div>';
            } else if (!nivel.PermitirMultiple) {
                html += '<select class="form-select" style="max-width:420px" data-cd-q="' + util.esc(p.Clave) + '" data-cd-dep="' + nivel.Nivel + '">' +
                    '<option value="">Selecciona...</option>';
                for (i = 0; i < grupos.length; i++) {
                    if (grupos.length > 1 && grupos[i].padre) { html += '<optgroup label="' + util.esc(grupos[i].padre.Texto) + '">'; }
                    for (j = 0; j < grupos[i].opciones.length; j++) {
                        var o = grupos[i].opciones[j];
                        html += '<option value="' + util.esc(o.Clave) + '"' + (util.contiene(seleccion, o.Clave) ? ' selected' : '') + '>' + util.esc(o.Texto) + '</option>';
                    }
                    if (grupos.length > 1 && grupos[i].padre) { html += '</optgroup>'; }
                }
                html += '</select>';
            } else {
                for (i = 0; i < grupos.length; i++) {
                    if (grupos.length > 1 && grupos[i].padre) { html += '<div class="cd-dep-grupo">' + util.esc(grupos[i].padre.Texto) + '</div>'; }
                    for (j = 0; j < grupos[i].opciones.length; j++) {
                        var oc = grupos[i].opciones[j];
                        var marcada = util.contiene(seleccion, oc.Clave);
                        html += '<label class="cd-chip-opcion' + (marcada ? ' marcada' : '') + '"><input type="checkbox" value="' + util.esc(oc.Clave) +
                            '" data-cd-q="' + util.esc(p.Clave) + '" data-cd-dep="' + nivel.Nivel + '"' + (marcada ? ' checked' : '') + '>' +
                            (marcada ? '<i class="bi bi-check2 me-1"></i>' : '') + util.esc(oc.Texto) + '</label>';
                    }
                }
            }
            html += '</div>';
            nivelAnterior = nivel;
        }
        if (niveles.length === 0) { html = '<div class="text-cd-muted small">Configura los niveles.</div>'; }
        return html;
    };

    // ==================================================================
    //  EVENTOS (delegados en el contenedor)
    // ==================================================================
    Renderer.prototype.enlazarEventos = function () {
        var self = this;
        var $c = this.$c;
        $c.off('.cdr');

        // Radios: opción única, sí/no, matriz
        $c.on('change.cdr', 'input[type=radio][data-cd-q]', function () {
            var clave = jQuery(this).attr('data-cd-q');
            var r = self.resp(clave);
            var fila = jQuery(this).attr('data-cd-fila');
            if (fila) {
                r.filas = r.filas || {};
                r.filas[fila] = this.value;
            } else {
                r.opcion = this.value;
                self.mostrarOtro(clave, this.value === OTRO);
                self.mostrarDetalles(clave);
            }
            jQuery('input[name="' + this.name + '"]', $c).each(function () {
                jQuery(this).closest('.cd-opcion-resp').toggleClass('marcada', this.checked);
            });
            self.alCambiar(clave);
        });

        // Checkboxes: selección múltiple
        $c.on('change.cdr', 'input[type=checkbox][data-cd-q]:not([data-cd-dep]):not([data-cd-calendario])', function () {
            var clave = jQuery(this).attr('data-cd-q');
            var p = self.mapa[clave];
            var $grupo = jQuery('input[name="' + this.name + '"]', $c);
            var marcadas = $grupo.filter(':checked');
            if (this.checked && p.MaxSelecciones && marcadas.length > p.MaxSelecciones) {
                this.checked = false;
                self.marcarError(clave, 'Puedes elegir máximo ' + p.MaxSelecciones + ' opciones.');
                return;
            }
            var lista = [];
            $grupo.filter(':checked').each(function () { lista.push(this.value); });
            var r = self.resp(clave);
            r.opciones = lista;
            self.mostrarOtro(clave, util.contiene(lista, OTRO));
            self.mostrarDetalles(clave);
            jQuery(this).closest('.cd-opcion-resp').toggleClass('marcada', this.checked);
            self.alCambiar(clave);
        });

        // Dato adicional de una opción (texto o lista)
        $c.on('input.cdr change.cdr', '[data-cd-detalle]', function () {
            var clave = jQuery(this).attr('data-cd-q');
            var r = self.resp(clave);
            r.detalles = r.detalles || {};
            r.detalles[jQuery(this).attr('data-cd-detalle')] = this.value;
            self.alCambiar(clave);
        });

        // Comentario libre de la pregunta
        $c.on('input.cdr change.cdr', '[data-cd-comentario]', function () {
            self.resp(jQuery(this).attr('data-cd-q')).comentario = this.value;
        });

        // Texto de "Otro"
        $c.on('input.cdr keyup.cdr', '.cd-otro-texto', function () {
            self.resp(jQuery(this).attr('data-cd-q')).otro = this.value;
        });

        // Desplegable
        $c.on('change.cdr', 'select[data-cd-select]', function () {
            var clave = jQuery(this).attr('data-cd-q');
            self.resp(clave).opcion = this.value || null;
            self.mostrarDetalles(clave);
            self.alCambiar(clave);
        });

        // Texto libre + contador
        $c.on('input.cdr keyup.cdr change.cdr', '[data-cd-texto]', function () {
            var clave = jQuery(this).attr('data-cd-q');
            var p = self.mapa[clave];
            self.resp(clave).texto = this.value;
            var largo = this.value.length;
            jQuery('[data-cd-contador="' + clave + '"]', $c)
                .text(self.textoContador(p, largo))
                .toggleClass('excedido', (p.MaxCaracteres && largo > p.MaxCaracteres) || (p.MinCaracteres && largo > 0 && largo < p.MinCaracteres));
            self.alCambiar(clave);
        });

        // Escala
        $c.on('click.cdr', '.cd-escala-btn', function (e) {
            e.preventDefault();
            var clave = jQuery(this).attr('data-cd-q');
            var r = self.resp(clave);
            var v = parseInt(jQuery(this).attr('data-cd-escala'), 10);
            r.numero = r.numero === v ? null : v;     // segundo clic deselecciona
            jQuery(this).siblings().removeClass('marcada');
            jQuery(this).toggleClass('marcada', r.numero === v);
            self.alCambiar(clave);
        });

        // Número
        $c.on('input.cdr change.cdr', '[data-cd-numero]', function () {
            var clave = jQuery(this).attr('data-cd-q');
            var r = self.resp(clave);
            r.crudo = this.value;
            r.numero = util.numero(this.value);
            self.alCambiar(clave);
        });

        // Fecha
        $c.on('change.cdr input.cdr', '[data-cd-fecha]', function () {
            var clave = jQuery(this).attr('data-cd-q');
            self.resp(clave).fecha = this.value || null;
            self.alCambiar(clave);
        });

        // Multiselección dependiente (select o chips)
        $c.on('change.cdr', '[data-cd-dep]', function () {
            var clave = jQuery(this).attr('data-cd-q');
            var nivel = parseInt(jQuery(this).attr('data-cd-dep'), 10);
            var r = self.resp(clave);
            r.niveles = r.niveles || {};
            if (this.tagName === 'SELECT') {
                r.niveles[nivel] = this.value ? [this.value] : [];
            } else {
                var actual = r.niveles[nivel] || [];
                var nueva = [];
                for (var i = 0; i < actual.length; i++) { if (actual[i] !== this.value) { nueva.push(actual[i]); } }
                if (this.checked) { nueva.push(this.value); }
                r.niveles[nivel] = nueva;
            }
            self.podarDependiente(self.mapa[clave], r);
            jQuery('[data-cd-pregunta="' + clave + '"] .cd-form-control', $c).html(self.htmlDependiente(self.mapa[clave]));
            self.alCambiar(clave);
        });

        // Fecha: hora opcional y casilla de calendario de Outlook
        $c.on('change.cdr input.cdr', '[data-cd-hora]', function () {
            self.resp(jQuery(this).attr('data-cd-q')).hora = this.value || null;
        });
        $c.on('change.cdr', '[data-cd-calendario]', function () {
            self.resp(jQuery(this).attr('data-cd-q')).calendario = this.checked;
        });

        // Campo llave: buscar con el botón, con Enter o al salir del campo
        $c.on('click.cdr', '[data-cd-buscar-llave]', function (e) {
            e.preventDefault();
            var clave = jQuery(this).attr('data-cd-buscar-llave');
            self.ultimaLlaveBuscada = null;      // el botón siempre vuelve a buscar
            self.buscarLlave(clave);
        });
        $c.on('keydown.cdr', '[data-cd-llave]', function (e) {
            if (e.which === 13) {
                e.preventDefault();
                self.buscarLlave(jQuery(this).attr('data-cd-q'));
            }
        });
        $c.on('change.cdr', '[data-cd-llave]', function () {
            self.buscarLlave(jQuery(this).attr('data-cd-q'));
        });
        $c.on('click.cdr', '[data-cd-limpiar-llave]', function (e) {
            e.preventDefault();
            self.limpiarCapturaCargada();
        });

        // Enviar
        $c.on('click.cdr', '.cd-enviar', function (e) {
            e.preventDefault();
            self.enviar();
        });
    };

    Renderer.prototype.resp = function (clave) {
        if (!this.respuestas[clave]) { this.respuestas[clave] = {}; }
        return this.respuestas[clave];
    };

    Renderer.prototype.mostrarOtro = function (clave, mostrar) {
        var $otro = jQuery('[data-cd-pregunta="' + clave + '"] .cd-otro-texto', this.$c);
        $otro.toggleClass('cd-oculto', !mostrar);
        if (mostrar) { $otro.trigger('focus'); }
    };

    /** Quita selecciones de niveles inferiores que ya no dependen de lo elegido arriba. */
    Renderer.prototype.podarDependiente = function (p, r) {
        var niveles = (p.Niveles || []).slice(0).sort(function (a, b) { return a.Nivel - b.Nivel; });
        for (var n = 1; n < niveles.length; n++) {
            var padres = r.niveles[niveles[n - 1].Nivel] || [];
            var actuales = r.niveles[niveles[n].Nivel] || [];
            var validas = [];
            for (var i = 0; i < actuales.length; i++) {
                var op = util.buscar(p.OpcionesDependientes, 'Clave', actuales[i]);
                if (op && util.contiene(padres, op.ClavePadre)) { validas.push(actuales[i]); }
            }
            r.niveles[niveles[n].Nivel] = validas;
        }
    };

    Renderer.prototype.alCambiar = function (clave) {
        // Si la pregunta tenía error y ya es válida, se limpia el mensaje
        var $q = jQuery('[data-cd-pregunta="' + clave + '"]', this.$c);
        if ($q.hasClass('con-error') && !this.errorPregunta(this.mapa[clave])) {
            $q.removeClass('con-error');
        }
        this.actualizar();
        if (this.op.alCambiar) { this.op.alCambiar(clave, this); }
    };

    // ==================================================================
    //  LÓGICA CONDICIONAL
    // ==================================================================

    /**
     * Recorre las preguntas en orden y calcula cuáles se muestran.
     * - Una pregunta destino de una regla "mostrar" inicia oculta y solo
     *   aparece si alguna regla la activa.
     * - "ocultar" la esconde cuando se cumple la condición.
     * - "irA" salta (oculta) todas las preguntas intermedias.
     * - "finalizar" oculta todo lo que sigue.
     * - Secciones: si la sección queda oculta (por "mostrar" u "ocultar"), también
     *   sus preguntas; el encabezado se muestra solo si alguna de ellas es visible.
     * Las preguntas ocultas no se validan ni se envían.
     */
    Renderer.prototype.calcularVisibilidad = function () {
        var preguntas = this.encuesta.Preguntas || [];
        var destinosMostrar = {};
        var seccionDe = CD.seccionDe(preguntas);
        var seccionOculta = {};   // claveSeccion -> true si una regla la ocultó o no la mostró
        var i, j, p, regla;

        for (i = 0; i < preguntas.length; i++) {
            var reglas = preguntas[i].Reglas || [];
            for (j = 0; j < reglas.length; j++) {
                if (reglas[j].Accion === 'mostrar' && reglas[j].ClaveDestino) { destinosMostrar[reglas[j].ClaveDestino] = true; }
            }
        }

        var visibles = {};
        var mostradas = {};
        var ocultas = {};
        var saltarHasta = null;
        var finalizadaPor = null;

        for (i = 0; i < preguntas.length; i++) {
            p = preguntas[i];
            if (finalizadaPor) { visibles[p.Clave] = false; continue; }
            if (saltarHasta) {
                if (p.Clave !== saltarHasta) { visibles[p.Clave] = false; continue; }
                saltarHasta = null;
            }
            var visible = true;
            if (destinosMostrar[p.Clave] && !mostradas[p.Clave]) { visible = false; }
            if (ocultas[p.Clave]) { visible = false; }
            if (CD.esSeccion(p)) {
                // El encabezado se decide al final; aquí solo se registra si la sección quedó oculta
                if (!visible) { seccionOculta[p.Clave] = true; }
                visibles[p.Clave] = visible;
                continue;
            }
            if (seccionDe[p.Clave] && seccionOculta[seccionDe[p.Clave]]) { visible = false; }
            visibles[p.Clave] = visible;
            if (!visible) { continue; }

            var rs = p.Reglas || [];
            for (j = 0; j < rs.length; j++) {
                regla = rs[j];
                if (!this.cumpleRegla(p, regla)) { continue; }
                if (regla.Accion === 'mostrar') { mostradas[regla.ClaveDestino] = true; }
                else if (regla.Accion === 'ocultar') { ocultas[regla.ClaveDestino] = true; }
                else if (regla.Accion === 'irA' && this.estaDespues(p.Clave, regla.ClaveDestino)) { saltarHasta = regla.ClaveDestino; }
                else if (regla.Accion === 'finalizar') { finalizadaPor = p.Clave; }
            }
        }

        // Encabezado de sección: visible si alguna de sus preguntas lo es
        // (una sección sin preguntas conserva su propia visibilidad)
        var conPreguntas = {}, algunaVisible = {};
        for (i = 0; i < preguntas.length; i++) {
            var sec = seccionDe[preguntas[i].Clave];
            if (sec) {
                conPreguntas[sec] = true;
                if (visibles[preguntas[i].Clave] !== false) { algunaVisible[sec] = true; }
            }
        }
        for (i = 0; i < preguntas.length; i++) {
            p = preguntas[i];
            if (CD.esSeccion(p) && conPreguntas[p.Clave]) { visibles[p.Clave] = !!algunaVisible[p.Clave]; }
        }
        return { visibles: visibles, finalizadaPor: finalizadaPor };
    };

    Renderer.prototype.estaDespues = function (claveOrigen, claveDestino) {
        var preguntas = this.encuesta.Preguntas || [];
        var io = util.indice(preguntas, 'Clave', claveOrigen);
        var id = util.indice(preguntas, 'Clave', claveDestino);
        return id > io && io >= 0;
    };

    /** Evalúa SI (respuesta Operador Valor). */
    Renderer.prototype.cumpleRegla = function (p, regla) {
        var r = this.respuestas[p.Clave];
        if (!r || !this.respondida(p, r)) { return false; }
        var op = regla.Operador || 'igual';
        var valor = regla.Valor;
        var lista, n, v, t;

        switch (p.Tipo) {
            case 'unica':
            case 'desplegable':
            case 'sino':
                if (op === 'distinto') { return r.opcion !== valor; }
                return r.opcion === valor;

            case 'multiple':
                lista = r.opciones || [];
                if (op === 'distinto') { return !util.contiene(lista, valor); }
                return util.contiene(lista, valor);

            case 'dependiente':
                lista = this.seleccionDependiente(r);
                if (op === 'distinto') { return !util.contiene(lista, valor); }
                return util.contiene(lista, valor);

            case 'escala':
            case 'numero':
                n = r.numero;
                v = util.numero(valor);
                if (v === null) { return false; }
                if (op === 'mayor') { return n > v; }
                if (op === 'menor') { return n < v; }
                if (op === 'distinto') { return n !== v; }
                return n === v;

            case 'fecha':
                if (op === 'mayor') { return r.fecha > valor; }
                if (op === 'menor') { return r.fecha < valor; }
                if (op === 'distinto') { return r.fecha !== valor; }
                return r.fecha === valor;

            case 'texto':
                t = String(r.texto || '').toLowerCase();
                v = String(valor || '').toLowerCase();
                if (op === 'contiene') { return t.indexOf(v) >= 0; }
                if (op === 'distinto') { return t !== v; }
                return t === v;

            case 'matriz':
                var filas = r.filas || {};
                var encontrado = false;
                for (var k in filas) { if (filas.hasOwnProperty(k) && filas[k] === valor) { encontrado = true; } }
                return op === 'distinto' ? !encontrado : encontrado;
        }
        return false;
    };

    Renderer.prototype.seleccionDependiente = function (r) {
        var lista = [];
        var niveles = r.niveles || {};
        for (var k in niveles) {
            if (niveles.hasOwnProperty(k)) { lista = lista.concat(niveles[k] || []); }
        }
        return lista;
    };

    /** Aplica visibilidad y actualiza el progreso. */
    Renderer.prototype.actualizar = function () {
        if (this.op.soloPreguntas) { return; }
        var res = this.calcularVisibilidad();
        var preguntas = this.encuesta.Preguntas || [];
        var total = 0;
        var respondidas = 0;
        for (var i = 0; i < preguntas.length; i++) {
            var p = preguntas[i];
            var vis = res.visibles[p.Clave] !== false;
            jQuery('[data-cd-pregunta="' + p.Clave + '"]', this.$c).toggleClass('cd-oculto', !vis);
            if (vis && !CD.esSeccion(p)) {
                total++;
                if (this.respondida(p, this.respuestas[p.Clave])) { respondidas++; }
            }
        }
        jQuery('.cd-finaliza-aviso', this.$c).toggleClass('cd-oculto', !res.finalizadaPor);
        var pct = total > 0 ? Math.round(respondidas * 100 / total) : 0;
        jQuery('.cd-progreso-barra', this.$c).css('width', pct + '%');
        jQuery('.cd-progreso-texto', this.$c).text(respondidas + ' de ' + total + ' preguntas respondidas');
        this.visibilidad = res;
    };

    // ==================================================================
    //  VALIDACIÓN
    // ==================================================================
    Renderer.prototype.respondida = function (p, r) {
        if (!r) { return false; }
        switch (p.Tipo) {
            case 'unica':
            case 'desplegable':
            case 'sino':
                return !!r.opcion;
            case 'multiple':
                return !!(r.opciones && r.opciones.length);
            case 'texto':
                return !util.vacio(r.texto);
            case 'escala':
                return r.numero !== null && r.numero !== undefined;
            case 'numero':
                return !util.vacio(r.crudo);
            case 'fecha':
                return !!r.fecha;
            case 'matriz':
                for (var k in (r.filas || {})) { if (r.filas.hasOwnProperty(k)) { return true; } }
                return false;
            case 'dependiente':
                return this.seleccionDependiente(r).length > 0;
        }
        return false;
    };

    /** Regresa el mensaje de error de la pregunta o null si es válida. */
    Renderer.prototype.errorPregunta = function (p) {
        if (CD.esSeccion(p)) { return null; }
        var r = this.respuestas[p.Clave];
        var respondida = this.respondida(p, r);
        if (!respondida) {
            return p.Obligatoria ? 'Esta pregunta es obligatoria.' : null;
        }
        var i;
        // Dato adicional de las opciones elegidas (obligatorio / formato)
        if (p.Tipo === 'unica' || p.Tipo === 'multiple' || p.Tipo === 'sino' || p.Tipo === 'desplegable') {
            var errorDetalle = this.errorDetalles(p, r);
            if (errorDetalle) { return errorDetalle; }
        }
        switch (p.Tipo) {
            case 'unica':
                if (r.opcion === OTRO && util.vacio(r.otro)) { return 'Especifica tu respuesta en «Otro».'; }
                break;
            case 'multiple':
                var n = r.opciones.length;
                if (p.MinSelecciones && n < p.MinSelecciones) { return 'Elige al menos ' + p.MinSelecciones + ' opciones.'; }
                if (p.MaxSelecciones && n > p.MaxSelecciones) { return 'Puedes elegir máximo ' + p.MaxSelecciones + ' opciones.'; }
                if (util.contiene(r.opciones, OTRO) && util.vacio(r.otro)) { return 'Especifica tu respuesta en «Otro».'; }
                break;
            case 'texto':
                var largo = String(r.texto).length;
                if (p.MinCaracteres && largo < p.MinCaracteres) { return 'Escribe al menos ' + p.MinCaracteres + ' caracteres (llevas ' + largo + ').'; }
                if (p.MaxCaracteres && largo > p.MaxCaracteres) { return 'Máximo ' + p.MaxCaracteres + ' caracteres.'; }
                break;
            case 'numero':
                if (r.numero === null) { return 'Ingresa un número válido.'; }
                if (!p.PermitirDecimales && Math.floor(r.numero) !== r.numero) { return 'Solo se permiten números enteros.'; }
                if (p.ValorMinimo !== null && p.ValorMinimo !== undefined && r.numero < p.ValorMinimo) { return 'El valor mínimo es ' + p.ValorMinimo + '.'; }
                if (p.ValorMaximo !== null && p.ValorMaximo !== undefined && r.numero > p.ValorMaximo) { return 'El valor máximo es ' + p.ValorMaximo + '.'; }
                break;
            case 'fecha':
                if (!/^\d{4}-\d{2}-\d{2}$/.test(r.fecha)) { return 'Ingresa la fecha con formato aaaa-mm-dd.'; }
                if (p.FechaMinima && r.fecha < p.FechaMinima) { return 'La fecha debe ser a partir del ' + util.fecha(p.FechaMinima) + '.'; }
                if (p.FechaMaxima && r.fecha > p.FechaMaxima) { return 'La fecha debe ser hasta el ' + util.fecha(p.FechaMaxima) + '.'; }
                if (r.hora && !/^\d{2}:\d{2}$/.test(r.hora)) { return 'Ingresa la hora con formato hh:mm (24 horas).'; }
                break;
            case 'matriz':
                var faltan = 0;
                for (i = 0; i < (p.Filas || []).length; i++) { if (!r.filas[p.Filas[i].Clave]) { faltan++; } }
                if (faltan > 0 && p.Obligatoria) { return 'Responde todas las filas (faltan ' + faltan + ').'; }
                break;
            case 'dependiente':
                if (p.Obligatoria) {
                    var niveles = (p.Niveles || []).slice(0).sort(function (a, b) { return a.Nivel - b.Nivel; });
                    for (i = 0; i < niveles.length; i++) {
                        var sel = (r.niveles || {})[niveles[i].Nivel] || [];
                        if (sel.length === 0 && this.nivelTieneOpciones(p, r, i, niveles)) {
                            return 'Selecciona ' + String(niveles[i].Nombre || 'una opción').toLowerCase() + '.';
                        }
                    }
                }
                break;
        }
        return null;
    };

    Renderer.prototype.nivelTieneOpciones = function (p, r, indice, niveles) {
        if (indice === 0) { return true; }
        var padres = (r.niveles || {})[niveles[indice - 1].Nivel] || [];
        for (var i = 0; i < (p.OpcionesDependientes || []).length; i++) {
            if (util.contiene(padres, p.OpcionesDependientes[i].ClavePadre)) { return true; }
        }
        return false;
    };

    Renderer.prototype.marcarError = function (clave, mensaje) {
        var $q = jQuery('[data-cd-pregunta="' + clave + '"]', this.$c);
        $q.addClass('con-error').find('.cd-form-error').html('<i class="bi bi-exclamation-circle me-1"></i>' + util.esc(mensaje));
    };

    /** Valida las preguntas visibles. Regresa true si todo está correcto. */
    Renderer.prototype.validar = function () {
        this.actualizar();
        var preguntas = this.encuesta.Preguntas || [];
        var primera = null;
        for (var i = 0; i < preguntas.length; i++) {
            var p = preguntas[i];
            var $q = jQuery('[data-cd-pregunta="' + p.Clave + '"]', this.$c);
            if (this.visibilidad.visibles[p.Clave] === false) { $q.removeClass('con-error'); continue; }
            var error = this.errorPregunta(p);
            if (error) {
                this.marcarError(p.Clave, error);
                if (!primera) { primera = $q; }
            } else {
                $q.removeClass('con-error');
            }
        }
        if (primera) {
            var $scroll = jQuery('html, body');
            $scroll.animate({ scrollTop: Math.max(0, primera.offset().top - 90) }, 250);
            return false;
        }
        return true;
    };

    // ==================================================================
    //  ARMADO DEL PAQUETE DE RESPUESTAS (modelo dinámico)
    // ==================================================================
    Renderer.prototype.construirRespuestas = function () {
        var lista = [];
        var preguntas = this.encuesta.Preguntas || [];
        var vis = this.calcularVisibilidad().visibles;

        function fila(clave, opcion, filaClave, texto, numero, fecha, claveDetalle) {
            lista.push({ ClavePregunta: clave, ClaveOpcion: opcion || null, ClaveFila: filaClave || null,
                ValorTexto: texto || null, ValorNumero: numero === undefined ? null : numero, ValorFecha: fecha || null,
                ClaveDetalle: claveDetalle || null });
        }

        // Opción elegida con su dato adicional: texto -> ValorTexto, lista -> ClaveDetalle
        function filaOpcion(p, r, claveOpcion) {
            if (claveOpcion === OTRO) { fila(p.Clave, claveOpcion, null, r.otro); return; }
            var o = util.buscar(p.Opciones, 'Clave', claveOpcion);
            var det = (r.detalles || {})[claveOpcion];
            var texto = o && o.Detalle === 'texto' && !util.vacio(det) ? String(det).replace(/^\s+|\s+$/g, '') : null;
            // Teléfono: se guarda solo con los 10 dígitos (sin espacios, guiones ni paréntesis)
            if (texto && o.DetalleFormato === 'telefono') { texto = texto.replace(/[^\d]/g, ''); }
            var claveDet = o && o.Detalle === 'lista' && det ? det : null;
            fila(p.Clave, claveOpcion, null, texto, undefined, null, claveDet);
        }

        for (var i = 0; i < preguntas.length; i++) {
            var p = preguntas[i];
            var r = this.respuestas[p.Clave];
            if (vis[p.Clave] === false || !this.respondida(p, r)) { continue; }
            var j, k;
            switch (p.Tipo) {
                case 'unica':
                case 'desplegable':
                case 'sino':
                    filaOpcion(p, r, r.opcion);
                    break;
                case 'multiple':
                    for (j = 0; j < r.opciones.length; j++) {
                        filaOpcion(p, r, r.opciones[j]);
                    }
                    break;
                case 'texto':
                    fila(p.Clave, null, null, r.texto);
                    break;
                case 'escala':
                case 'numero':
                    fila(p.Clave, null, null, null, r.numero);
                    break;
                case 'fecha':
                    // La hora (opcional, para el calendario) viaja en ValorTexto
                    fila(p.Clave, null, null, p.PermitirCalendario && p.CalendarioPedirHora ? r.hora : null, null, r.fecha);
                    break;
                case 'matriz':
                    for (k in r.filas) { if (r.filas.hasOwnProperty(k)) { fila(p.Clave, r.filas[k], k); } }
                    break;
                case 'dependiente':
                    var sel = this.seleccionDependiente(r);
                    for (j = 0; j < sel.length; j++) { fila(p.Clave, sel[j]); }
                    break;
            }
            // Comentario libre (fila aparte con ClaveOpcion '__comentario')
            if (p.PermitirComentario && !util.vacio(r.comentario)) {
                fila(p.Clave, '__comentario', null, String(r.comentario).replace(/^\s+|\s+$/g, ''));
            }
        }
        return lista;
    };

    Renderer.prototype.enviar = function () {
        if (this.enviado) { return; }
        if (!this.validar()) {
            CD.ui.toast('Revisa las preguntas marcadas en rojo.', 'error');
            return;
        }
        var respuestas = this.construirRespuestas();
        if (this.op.alEnviar) {
            this.op.alEnviar(respuestas, this);
        } else {
            this.mostrarFinal((this.encuesta.Publicacion || {}).MensajeFinal);
        }
    };

    Renderer.prototype.setEnviando = function (enviando) {
        jQuery('.cd-enviar', this.$c).prop('disabled', enviando)
            .html(enviando ? '<span class="spinner-border spinner-border-sm me-1"></span>Enviando...' : '<i class="bi bi-send me-1"></i>Enviar respuestas');
    };

    /**
     * Eventos para el calendario de Outlook: preguntas de fecha visibles, con calendario
     * habilitado, fecha capturada y la casilla "Agregar a mi calendario" marcada.
     */
    Renderer.prototype.eventosCalendario = function () {
        var eventos = [];
        var preguntas = this.encuesta.Preguntas || [];
        var vis = this.calcularVisibilidad().visibles;
        for (var i = 0; i < preguntas.length; i++) {
            var p = preguntas[i];
            var r = this.respuestas[p.Clave];
            if (p.Tipo !== 'fecha' || !p.PermitirCalendario || vis[p.Clave] === false) { continue; }
            if (!r || !r.fecha || r.calendario === false) { continue; }
            eventos.push({
                Titulo: !util.vacio(p.CalendarioTitulo) ? p.CalendarioTitulo : p.Texto,
                Descripcion: (this.encuesta.Nombre || '') + (this.encuesta.Nombre ? ' - ' : '') + (p.Texto || ''),
                Fecha: r.fecha,
                Hora: p.CalendarioPedirHora && r.hora ? r.hora : null,
                Duracion: p.CalendarioDuracion || 60
            });
        }
        return eventos;
    };

    /** Descarga el .ics con un iframe oculto (no cambia de página). */
    Renderer.prototype.descargarCalendario = function (url) {
        if (!url) { return; }
        var $f = jQuery('#cdIframeCalendario');
        if ($f.length === 0) {
            $f = jQuery('<iframe id="cdIframeCalendario" style="display:none" title="calendario"></iframe>').appendTo('body');
        }
        $f.attr('src', url);
    };

    Renderer.prototype.mostrarFinal = function (mensaje) {
        this.enviado = true;
        var eventos = this.eventosCalendario();
        var urlCal = CD.api && CD.api.urlCalendario ? CD.api.urlCalendario(eventos) : null;

        var calendario = '';
        if (urlCal) {
            calendario = '<div class="cd-calendario-aviso mt-3"><i class="bi bi-calendar-plus me-1"></i>' +
                'Se descargó el evento para tu calendario. Ábrelo y elige <strong>Guardar y cerrar</strong> en Outlook.' +
                '<div class="mt-2"><a class="btn btn-sm btn-cd-borde" href="' + util.esc(urlCal) + '">' +
                '<i class="bi bi-download me-1"></i>Descargar evento de nuevo</a></div></div>';
        }
        var tieneLlave = false;
        var preguntas = this.encuesta.Preguntas || [];
        for (var i = 0; i < preguntas.length; i++) { if (preguntas[i].EsLlave) { tieneLlave = true; } }

        var extra = this.op.modo === 'preview'
            ? '<div class="small text-cd-muted mt-2">(Vista previa: no se guardó ninguna respuesta)</div>' +
              '<button type="button" class="btn btn-cd-borde btn-sm mt-3 cd-reiniciar-preview"><i class="bi bi-arrow-counterclockwise me-1"></i>Volver a probar</button>'
            : (tieneLlave
                ? '<button type="button" class="btn btn-cd-rojo mt-3 me-2 cd-reiniciar-preview"><i class="bi bi-plus-lg me-1"></i>Capturar otro registro</button>'
                : '');
        // "Ver mis respuestas" (solo en captura real y si la pantalla lo tiene configurado)
        if (this.op.modo === 'captura' && (typeof CD.config.abrirMisRespuestas === 'function' || CD.config.urls.misRespuestas)) {
            extra += '<button type="button" class="btn btn-cd-borde mt-3 cd-ver-mis-respuestas"><i class="bi bi-journal-check me-1"></i>Ver mis respuestas</button>';
        }
        this.$c.html('<div class="cd-form-final"><i class="bi bi-check-circle"></i><h4 class="mt-2">' +
            util.esc(mensaje || '¡Gracias por tu respuesta!') + '</h4>' + calendario + extra + '</div>');
        this.descargarCalendario(urlCal);
        var self = this;
        this.$c.off('click.cdrf').on('click.cdrf', '.cd-reiniciar-preview', function () { self.reiniciar(); });
        this.$c.on('click.cdrf', '.cd-ver-mis-respuestas', function () {
            if (typeof CD.config.abrirMisRespuestas === 'function') { CD.config.abrirMisRespuestas(); }
            else { window.location.href = CD.config.urls.misRespuestas; }
        });
        jQuery('html, body').animate({ scrollTop: Math.max(0, this.$c.offset().top - 90) }, 200);
    };

    Renderer.prototype.reiniciar = function () {
        this.respuestas = {};
        this.enviado = false;
        this.estadoLlave = null;
        this.ultimaLlaveBuscada = null;
        this.render();
    };

    CD.Renderer = Renderer;

})(window.CD);
