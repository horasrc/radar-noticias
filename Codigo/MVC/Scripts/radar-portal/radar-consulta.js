/* ==========================================================================
   RADAR · Sección CONSULTA y sección ENCUESTA de /radar/home (script 16)
   Para listas que NO son capturas de una encuesta (prospectos, clientes, cartera…):

     CONSULTA  lista con lo que regresa una consulta de RADAR_TC_CONSULTA
               - al abrir la vista: la consulta del parámetro "consulta=N" (si lo tiene)
               - clic en una noticia GRID_DINAMICO (tarjeta, pestaña…): la consulta de esa noticia
               - pestañas "Todas (n) | valor (n)" si el parámetro trae "pestanas=Columna"
               - lápiz en cada renglón: abre la encuesta ("encuesta=N") con el campo llave ya puesto
                 (el valor de la columna "llave=Columna")
     ENCUESTA  donde se abre la encuesta del renglón (si la vista no la tiene, se abre en un modal)

   Datos: GET /RadarInicio/Consulta?idVista=&idSeccion=&idNoticia=
   Requiere radar-home.js (y radar-encuesta.js para el modal). JavaScript ES5.
   ========================================================================== */

(function ($) {
    'use strict';

    var esc = function (s) { return window.RadarHome.esc(s); };
    var MSJ_EMULANDO = 'Estás viendo como otra persona: no se puede capturar.';

    // ---------------- Lista (una por sección CONSULTA) ----------------

    function Lista($seccion, $vista) {
        this.$s = $seccion;
        this.$v = $vista;
        this.$z = $seccion.find('[data-rh-zona="CONSULTA"]').first();
        this.idVista = parseInt($vista.attr('data-rh-vista'), 10);
        this.idSeccion = parseInt($seccion.attr('data-rh-seccion'), 10);
        this.idNoticia = null;
        this.datos = null;
        this.pestana = '';
        this.buscar = '';
        this.seleccion = null;           // valor de la llave del renglón elegido
        this.peticion = 0;
        this.enlazar();

        var parametro = $seccion.attr('data-rh-parametro') || '';
        if (/(^|;)\s*consulta\s*=\s*\d+/i.test(parametro)) { this.cargar(null); }
        else { this.pintarVacio('bi-hand-index', 'Elige una opción para ver la lista.'); }
    }

    Lista.prototype.enlazar = function () {
        var self = this, $z = this.$z;
        $z.on('click', '[data-rc-pestana]', function () {
            self.pestana = $(this).attr('data-rc-pestana');
            self.pintar();
        });
        $z.on('input', '[data-rc-buscar]', function () {
            var cursor = this.selectionStart;
            self.buscar = $(this).val();
            self.pintarFilas();
            this.setSelectionRange(cursor, cursor);
        });
        $z.on('click', '[data-rc-capturar]', function (e) {
            e.stopPropagation();
            self.capturar(parseInt($(this).attr('data-rc-capturar'), 10));
        });
        $z.on('click', 'tbody tr[data-rc-fila]', function (e) {
            if ($(e.target).closest('a, button, input, select, label').length) { return; }
            self.capturar(parseInt($(this).attr('data-rc-fila'), 10));
        });
        $z.on('keydown', 'tbody tr[data-rc-fila]', function (e) {
            if (e.which === 13 || e.which === 32) { e.preventDefault(); self.capturar(parseInt($(this).attr('data-rc-fila'), 10)); }
        });
        $z.on('click', '[data-rc-reintentar]', function () { self.cargar(self.idNoticia); });
    };

    /** idNoticia: la noticia GRID_DINAMICO a la que se dio clic (null = la consulta de la sección). */
    Lista.prototype.cargar = function (idNoticia, conservar) {
        var self = this, n = ++this.peticion;
        this.idNoticia = idNoticia || null;
        if (!conservar) { this.pestana = ''; this.buscar = ''; this.seleccion = null; }
        if (this.datos) { this.$z.addClass('rt-actualizando'); }
        else { this.$z.html('<div class="rh-cargando"><span class="spinner-border spinner-border-sm me-2" role="status"></span>Cargando…</div>'); }

        var datos = { idVista: this.idVista, idSeccion: this.idSeccion };
        if (this.idNoticia) { datos.idNoticia = this.idNoticia; }
        $.ajax({ url: window.RadarHome.urls.consulta, data: datos, cache: false, dataType: 'json' })
            .done(function (r) {
                if (n !== self.peticion) { return; }
                self.$z.removeClass('rt-actualizando');
                if (!r || !r.Ok) { self.datos = null; self.pintarError(r ? r.Mensaje : 'Sin respuesta.'); return; }
                self.datos = r.Datos;
                self.pintar();
            })
            .fail(function (x) {
                if (n !== self.peticion) { return; }
                self.$z.removeClass('rt-actualizando');
                self.datos = null;
                self.pintarError(x.responseJSON && x.responseJSON.Mensaje ? x.responseJSON.Mensaje : 'No se pudo obtener la lista.');
            });
    };

    Lista.prototype.pintarVacio = function (icono, texto) {
        this.$z.html('<div class="rt-vacio"><i class="bi ' + icono + '"></i><p class="mb-0">' + esc(texto) + '</p></div>');
    };

    Lista.prototype.pintarError = function (msj) {
        this.$z.html('<div class="rt-vacio"><i class="bi bi-exclamation-triangle"></i><p>' + esc(msj) + '</p>' +
            '<button type="button" class="btn btn-sm btn-outline-secondary" data-rc-reintentar><i class="bi bi-arrow-clockwise me-1"></i>Reintentar</button></div>');
    };

    Lista.prototype.puedeCapturar = function () {
        var d = this.datos;
        return !!(d && d.IdEncuesta && d.Llave);
    };

    Lista.prototype.pintar = function () {
        var d = this.datos, self = this;
        if (!d) { return; }
        var titulo = d.Titulo || d.NombreConsulta || 'Lista';
        var html = '<div class="rt-grid-titulo"><span>' + esc(titulo) + ' <small class="rc-total">(' + d.Total + ')</small></span>' +
            (this.puedeCapturar() ? '<small>Da clic en el lápiz de un renglón para capturar</small>' : '') + '</div>';

        if (d.ColumnaPestanas && d.Filas.length) {
            var cuenta = {}, orden = [];
            $.each(d.Filas, function (i, f) {
                var v = f[d.ColumnaPestanas] || '';
                if (!cuenta.hasOwnProperty(v)) { cuenta[v] = 0; orden.push(v); }
                cuenta[v]++;
            });
            if (this.pestana && !cuenta.hasOwnProperty(this.pestana)) { this.pestana = ''; }
            html += '<div class="rt-filtros rc-pestanas" role="tablist" aria-label="Filtrar la lista">' + pestana('', 'Todas', d.Filas.length, self.pestana);
            $.each(orden, function (i, v) { html += pestana(v, v || 'Sin dato', cuenta[v], self.pestana); });
            html += '</div>';
        }
        if (d.Filas.length > 8) {
            html += '<div class="rc-buscar"><i class="bi bi-search" aria-hidden="true"></i>' +
                '<input type="search" class="form-control form-control-sm" data-rc-buscar placeholder="Buscar en la lista" aria-label="Buscar en la lista" value="' + esc(this.buscar) + '"></div>';
        }
        html += '<div class="rc-filas"></div>';
        if (d.Recortada) { html += '<div class="rt-pie">Se muestran los primeros ' + d.Filas.length + ' de ' + d.Total + ' renglones.</div>'; }
        this.$z.html(html);
        this.pintarFilas();
    };

    Lista.prototype.pintarFilas = function () {
        var d = this.datos, self = this, $f = this.$z.find('.rc-filas');
        var cols = $.grep(d.Columnas, function (c) { return c.Visible; });
        var lapiz = this.puedeCapturar();
        var texto = (this.buscar || '').toLowerCase();
        var filas = [];
        $.each(d.Filas, function (i, f) {
            if (d.ColumnaPestanas && self.pestana !== '' && (f[d.ColumnaPestanas] || '') !== self.pestana) { return; }
            if (texto && !coincide(f, cols, texto)) { return; }
            filas.push(i);
        });
        if (!d.Filas.length) { $f.html('<div class="rt-vacio"><i class="bi bi-inbox"></i><p class="mb-0">No hay renglones para mostrar.</p></div>'); return; }
        if (!filas.length) { $f.html('<div class="rt-vacio"><i class="bi bi-search"></i><p class="mb-0">Nada coincide con la búsqueda.</p></div>'); return; }

        var html = '<div class="table-responsive"><table class="table table-sm table-hover align-middle rt-tabla rc-tabla"><thead><tr>';
        if (lapiz) { html += '<th scope="col" class="rc-col-lapiz"><span class="visually-hidden">Capturar</span></th>'; }
        $.each(cols, function (i, c) { html += '<th scope="col" class="' + (c.Numero ? 'text-end' : '') + '">' + esc(c.Clave) + '</th>'; });
        html += '</tr></thead><tbody>';
        $.each(filas, function (k, i) {
            var f = d.Filas[i], llave = lapiz ? (f[d.Llave] || '') : '';
            var sel = lapiz && self.seleccion !== null && llave === self.seleccion;
            html += '<tr data-rc-fila="' + i + '"' + (lapiz ? ' tabindex="0"' : ' class="rc-sin-accion"') + (sel ? ' class="rt-seleccionada" aria-selected="true"' : '') + '>';
            if (lapiz) {
                html += '<td class="rc-col-lapiz">' + (llave
                    ? '<button type="button" class="btn btn-sm rc-lapiz" data-rc-capturar="' + i + '" title="Capturar" aria-label="Capturar ' + esc(nombreFila(d, f)) + '"><i class="bi bi-pencil"></i></button>'
                    : '<span class="text-muted" title="Este renglón no tiene ' + esc(d.Llave) + '">—</span>') + '</td>';
            }
            $.each(cols, function (j, c) {
                var v = f[c.Clave];
                html += '<td class="' + (c.Numero ? 'text-end' : '') + '">' + (v == null || v === '' ? '' : (c.Html ? v : esc(c.Numero ? numero(v) : v))) + '</td>';
            });
            html += '</tr>';
        });
        $f.html(html + '</tbody></table></div>');
    };

    /** Abre la encuesta del renglón i con su llave: en la sección ENCUESTA de la vista o en un modal. */
    Lista.prototype.capturar = function (i) {
        var d = this.datos;
        if (!this.puedeCapturar() || !d.Filas[i]) { return; }
        var f = d.Filas[i], llave = f[d.Llave];
        if (!llave) { return; }
        if (window.RadarHome.emulando) { window.RadarHome.avisar(MSJ_EMULANDO); return; }
        this.seleccion = llave;
        this.$z.find('tbody tr').removeClass('rt-seleccionada').removeAttr('aria-selected');
        this.$z.find('tbody tr[data-rc-fila="' + i + '"]').addClass('rt-seleccionada').attr('aria-selected', 'true');

        var panel = Panel.de(this.$v);
        if (panel) { panel.abrir(d.IdEncuesta, llave, nombreFila(d, f), this); return; }
        if (window.RadarEncuesta) {
            window.RadarHome.liberarCaptura();
            window.RadarEncuesta.abrir(null, d.IdEncuesta, null, llave);
        }
    };

    // ---------------- Panel (sección ENCUESTA) ----------------

    function Panel($seccion) {
        this.$z = $seccion.find('[data-rh-zona="ENCUESTA"]').first();
        this.actual = null;              // { idEncuesta, llave, titulo }
        this.tieneCaptura = false;
        var self = this;
        this.$z.html('<div class="rt-detalle">' +
            '<div class="rt-detalle-encabezado"><span class="rt-detalle-icono"><i class="bi bi-ui-checks"></i></span>' +
            '<div class="flex-grow-1"><div class="rt-detalle-titulo">Captura</div><div class="rt-detalle-sub"></div></div></div>' +
            '<div class="rt-detalle-cuerpo rh-zona-detalle-captura"></div></div>');
        this.vacio();
        this.$z.on('click', '[data-rc-abrir-aqui]', function () { if (self.actual) { self.cargar(); } });
        $(document).on('rh:liberar-captura', function () {
            if (!self.tieneCaptura || self.cargando) { return; }
            self.tieneCaptura = false;
            self.cuerpo().html('<div class="rt-detalle-vacio"><i class="bi bi-pause-circle"></i><p>La captura está abierta en otra parte de la página.</p>' +
                '<button type="button" class="btn btn-sm btn-outline-danger" data-rc-abrir-aqui><i class="bi bi-pencil-square me-1"></i>Abrir la captura aquí</button></div>');
        });
    }

    Panel.de = function ($vista) {
        var $s = $vista.find('.rh-seccion[data-rh-tipo="ENCUESTA"]').first();
        return $s.length ? $s.data('rc-panel') || null : null;
    };

    Panel.prototype.cuerpo = function () { return this.$z.find('.rt-detalle-cuerpo'); };

    Panel.prototype.vacio = function () {
        this.$z.find('.rt-detalle-titulo').text('Captura');
        this.$z.find('.rt-detalle-sub').text('');
        this.cuerpo().html('<div class="rt-detalle-vacio"><i class="bi bi-pencil-square"></i><p class="mb-0">Elige un renglón de la lista con el lápiz para capturar.</p></div>');
    };

    Panel.prototype.abrir = function (idEncuesta, llave, titulo, lista) {
        this.actual = { idEncuesta: idEncuesta, llave: llave, titulo: titulo };
        this.lista = lista;
        this.cargar();
        var top = this.$z.offset().top;
        if (top < $(window).scrollTop() || top > $(window).scrollTop() + $(window).height() - 80) {
            $('html, body').stop().animate({ scrollTop: top - 12 }, 300);
        }
    };

    Panel.prototype.cargar = function () {
        var self = this, a = this.actual, $c = this.cuerpo();
        this.$z.find('.rt-detalle-titulo').text(a.titulo || 'Captura');
        this.$z.find('.rt-detalle-sub').text(a.titulo && a.titulo !== a.llave ? a.llave : '');
        this.cargando = true;
        window.RadarHome.liberarCaptura();          // solo una captura del módulo en la página
        this.cargando = false;
        this.tieneCaptura = true;
        $c.html('<div class="rh-cargando"><span class="spinner-border spinner-border-sm me-2" role="status"></span>Cargando captura…</div>');
        var tituloPagina = document.title;
        $c.load(window.RadarHome.urls.captura + '/' + a.idEncuesta + '?llave=' + encodeURIComponent(a.llave), function (r, estado, xhr) {
            document.title = tituloPagina;           // la captura cambia el título de la página
            if (estado === 'error') {
                self.tieneCaptura = false;
                $c.html('<div class="alert alert-warning small mb-0">No se pudo abrir la captura (' + (xhr && xhr.status ? xhr.status : 'sin respuesta') + ').</div>');
            }
        });
    };

    // ---------------- Utilerías ----------------

    function pestana(valor, texto, n, actual) {
        var activo = valor === actual;
        return '<button type="button" class="rt-filtro' + (activo ? ' rt-activo' : '') + '" role="tab" aria-selected="' + activo + '" data-rc-pestana="' + esc(valor) + '">' +
            esc(texto) + ' <span class="rt-filtro-n">' + n + '</span></button>';
    }

    function coincide(f, cols, texto) {
        for (var i = 0; i < cols.length; i++) {
            var v = f[cols[i].Clave];
            if (v != null && String(v).replace(/<[^>]*>/g, ' ').toLowerCase().indexOf(texto) >= 0) { return true; }
        }
        return false;
    }

    function nombreFila(d, f) {
        var t = d.ColumnaTitulo ? f[d.ColumnaTitulo] : null;
        return t ? String(t).replace(/<[^>]*>/g, ' ').replace(/\s+/g, ' ').trim() : (f[d.Llave] || '');
    }

    function numero(v) {
        var n = parseFloat(v);
        if (isNaN(n) || !/^-?\d+(\.\d+)?$/.test(String(v))) { return v; }
        return n.toLocaleString('es-MX', { maximumFractionDigits: 2 });
    }

    // ---------------- API ----------------

    var RadarConsulta = {
        /** Prepara las secciones CONSULTA y ENCUESTA de una vista recién pintada. */
        iniciar: function ($vista) {
            $vista.find('.rh-seccion[data-rh-tipo="ENCUESTA"]').each(function () {
                var $s = $(this);
                if (!$s.data('rc-panel')) { $s.data('rc-panel', new Panel($s)); }
            });
            $vista.find('.rh-seccion[data-rh-tipo="CONSULTA"]').each(function () {
                var $s = $(this);
                if (!$s.data('rc-lista')) { $s.data('rc-lista', new Lista($s, $vista)); }
            });
        },

        /** La lista de la vista (la primera sección CONSULTA) o null. */
        lista: function ($vista) {
            var $s = $vista.find('.rh-seccion[data-rh-tipo="CONSULTA"]').first();
            return $s.length ? $s.data('rc-lista') || null : null;
        },

        /** Clic en una noticia GRID_DINAMICO: carga su consulta en la lista de $vista. false si la vista no tiene lista. */
        mostrar: function ($vista, idNoticia) {
            var l = this.lista($vista);
            if (!l) { return false; }
            $vista.find('[data-rh-noticia].rc-noticia-activa').removeClass('rc-noticia-activa');
            $vista.find('[data-rh-noticia="' + idNoticia + '"]').addClass('rc-noticia-activa');
            l.cargar(idNoticia);
            return true;
        }
    };

    // Al guardar una captura de la encuesta de una lista, se vuelve a leer la lista (la consulta
    // puede mostrar si el renglón ya tiene captura). Se conservan la pestaña, la búsqueda y el renglón.
    $(document).on('cd:respuesta-guardada', function (e, info) {
        if (!info) { return; }
        $('.rh-seccion[data-rh-tipo="CONSULTA"]').each(function () {
            var l = $(this).data('rc-lista');
            if (l && l.datos && l.datos.IdEncuesta === info.IdEncuesta) {
                setTimeout(function () { l.cargar(l.idNoticia, true); }, 600);
            }
        });
    });

    window.RadarConsulta = RadarConsulta;
})(jQuery);
