/* ==========================================================================
   RADAR · Tablero de una encuesta (vista TABLERO de /radar/home)
   Llena las zonas que pinta HomeRender en cada sección del tablero:
     1 CONTEOS  total, mes, semana y hoy            → elegir uno "vuelve a empezar" (limpia 3, 4 y 5)
     2 PERIODO  semana (la actual por omisión), % de captura diaria y racha
     3 FILTROS  salen del indicador elegido; si la persona tiene equipo: Mis capturas | Mi equipo
     4 GRID     capturas con las columnas configuradas en la encuesta (o el avance del equipo)
     5 DETALLE  la captura de la encuesta: nueva, o la del renglón elegido para editarla
   Datos: GET /RadarInicio/Tablero (TableroServicio). Requiere radar-home.js. JavaScript ES5.
   ========================================================================== */

(function ($) {
    'use strict';

    var esc = function (s) { return window.RadarHome.esc(s); };
    var NOMBRES_KPI = { total: 'Total', mes: 'En el mes', semana: 'En la semana', hoy: 'Hoy' };

    function Tablero($vista) {
        this.$v = $vista;
        this.idVista = parseInt($vista.attr('data-rh-vista'), 10);
        this.idEncuesta = parseInt($vista.attr('data-rh-tablero'), 10);
        this.estado = { semana: '', kpi: 'semana', filtro: '', modo: 'mios', ejecutivo: '' };
        this.seleccion = null;
        this.datos = null;
        this.tieneCaptura = false;
        this.zona = function (tipo) { return $vista.find('[data-rh-zona="' + tipo + '"]').first(); };
        this.enlazar();
        this.cargar(true);
    }

    Tablero.prototype.enlazar = function () {
        var self = this, $v = this.$v;

        // 1 · Indicador: vuelve a empezar
        $v.on('click', '[data-rt-kpi]', function () {
            self.estado.kpi = $(this).attr('data-rt-kpi');
            self.estado.filtro = '';
            self.seleccion = null;
            self.cargar(true);
        });
        // 2 · Semana
        $v.on('change', '[data-rt-semana]', function () {
            self.estado.semana = $(this).val();
            self.estado.filtro = '';
            self.seleccion = null;
            self.cargar(true);
        });
        // 3 · Mis capturas / Mi equipo, ejecutivo y filtros
        $v.on('click', '[data-rt-modo]', function () {
            self.estado.modo = $(this).attr('data-rt-modo');
            self.estado.ejecutivo = '';
            self.estado.filtro = '';
            self.seleccion = null;
            self.cargar(true);
        });
        $v.on('change', '[data-rt-ejecutivo]', function () {
            self.estado.ejecutivo = $(this).val();
            self.estado.filtro = '';
            self.seleccion = null;
            self.cargar(true);
        });
        $v.on('click', '[data-rt-filtro]', function () {
            self.estado.filtro = $(this).attr('data-rt-filtro');
            self.seleccion = null;
            self.cargar(true);
        });
        // 4 · Renglón del grid
        $v.on('click keydown', '[data-rt-fila]', function (e) {
            if (e.type === 'keydown' && e.which !== 13 && e.which !== 32) { return; }
            e.preventDefault();
            var i = parseInt($(this).attr('data-rt-fila'), 10);
            var g = self.datos && self.datos.Grid;
            if (!g || !g.Filas[i]) { return; }
            if (g.Tipo === 'equipo') {
                self.estado.modo = 'equipo';
                self.estado.ejecutivo = g.Filas[i].Registro;
                self.estado.filtro = '';
                self.seleccion = null;
                self.cargar(true);
                return;
            }
            self.seleccion = g.Filas[i];
            self.$v.find('[data-rt-fila]').removeClass('rt-seleccionada').attr('aria-selected', 'false');
            $(this).addClass('rt-seleccionada').attr('aria-selected', 'true');
            self.pintarDetalle(true);
        });
        // 5 · Detalle
        $v.on('click', '[data-rt-nueva]', function () {
            self.seleccion = null;
            self.$v.find('[data-rt-fila]').removeClass('rt-seleccionada');
            self.pintarDetalle(true);
        });
        $v.on('click', '[data-rt-abrir-captura]', function () { self.pintarDetalle(true); });

        // Solo puede haber una captura del módulo en la página
        $(document).on('rh:liberar-captura', function () {
            if (!self.tieneCaptura) { return; }
            self.tieneCaptura = false;
            self.cuerpoDetalle().html(
                '<div class="rt-detalle-vacio"><i class="bi bi-pause-circle"></i><p>La captura está abierta en otra parte de la página.</p>' +
                '<button type="button" class="btn btn-sm btn-outline-danger" data-rt-abrir-captura><i class="bi bi-pencil-square me-1"></i>Abrir la captura aquí</button></div>');
        });
        // Al guardar una captura de esta encuesta se recalculan 1 a 4
        $(document).on('cd:respuesta-guardada', function (e, info) {
            if (info && info.IdEncuesta === self.idEncuesta) { self.cargar(false); }
        });
    };

    Tablero.prototype.cargar = function (conDetalle) {
        var self = this;
        this.zona('GRID').addClass('rt-actualizando');
        $.ajax({
            url: window.RadarHome.urls.tablero,
            data: {
                IdVista: this.idVista, Semana: this.estado.semana, Kpi: this.estado.kpi, Filtro: this.estado.filtro,
                Modo: this.estado.modo, Ejecutivo: this.estado.ejecutivo
            },
            cache: false,
            dataType: 'json'
        }).done(function (r) {
            self.zona('GRID').removeClass('rt-actualizando');
            if (!r || !r.Ok) { self.error(r ? r.Mensaje : 'Sin respuesta.'); return; }
            var d = r.Datos;
            self.datos = d;
            self.estado.kpi = d.Kpi;
            self.estado.filtro = d.Filtro;
            self.estado.modo = d.Modo;
            self.estado.ejecutivo = d.Ejecutivo || '';
            self.estado.semana = d.Periodo.Semana;
            self.pintarConteos(d);
            self.pintarPeriodo(d);
            self.pintarFiltros(d);
            self.pintarGrid(d);
            // Una acción de la persona en este tablero (conDetalle) le trae la captura aunque esté abierta en otro
            if (conDetalle || !self.cuerpoDetalle().children().length) { self.pintarDetalle(!!conDetalle); }
        }).fail(function (x) {
            self.zona('GRID').removeClass('rt-actualizando');
            self.error(x.responseJSON && x.responseJSON.Mensaje ? x.responseJSON.Mensaje : 'No se pudo cargar el tablero.');
        });
    };

    Tablero.prototype.error = function (msg) {
        var html = '<div class="alert alert-warning mb-0 small"><i class="bi bi-exclamation-triangle me-1"></i>' + esc(msg) + '</div>';
        var $z = this.zona('GRID');
        if (!$z.length) { $z = this.zona('CONTEOS'); }
        $z.html(html);
    };

    // ---------------- 1 · Conteos ----------------
    Tablero.prototype.pintarConteos = function (d) {
        var $z = this.zona('CONTEOS');
        if (!$z.length) { return; }
        var quien = d.NombreEjecutivo ? esc(d.NombreEjecutivo) : (d.Modo === 'equipo' ? 'Mi equipo' : 'Mis capturas');
        var html = '<div class="rt-quien"><i class="bi ' + (d.Modo === 'equipo' && !d.NombreEjecutivo ? 'bi-people' : 'bi-person') + ' me-1"></i>' + quien + '</div>' +
                   '<div class="rt-conteos" role="group" aria-label="Indicadores">';
        $.each(d.Conteos, function (i, c) {
            var activo = c.Clave === d.Kpi;
            html += '<button type="button" class="rt-conteo' + (activo ? ' rt-activo' : '') + '" data-rt-kpi="' + esc(c.Clave) + '" aria-pressed="' + activo + '">' +
                '<span class="rt-conteo-icono"><i class="' + esc(c.Icono) + '"></i></span>' +
                '<span class="rt-conteo-valor">' + c.Valor + '</span>' +
                '<span class="rt-conteo-titulo">' + esc(c.Titulo) + '</span>' +
                (c.Suma ? '<span class="rt-conteo-suma">' + esc(c.Suma) + '</span>' : '') +
                '</button>';
        });
        $z.html(html + '</div>');
    };

    // ---------------- 2 · Periodo ----------------
    Tablero.prototype.pintarPeriodo = function (d) {
        var $z = this.zona('PERIODO');
        if (!$z.length) { return; }
        var p = d.Periodo, opciones = '';
        $.each(p.Semanas, function (i, s) {
            opciones += '<option value="' + esc(s.Lunes) + '"' + (s.Lunes === p.Semana ? ' selected' : '') + '>' + esc(s.Etiqueta) + '</option>';
        });
        var clase = p.Racha > 0 ? 'rt-racha-buena' : (p.Racha < 0 ? 'rt-racha-mala' : '');
        var id = 'rtSemana' + this.idVista;
        $z.html(
            '<div class="rt-periodo">' +
            '  <div class="rt-semana"><span class="rt-semana-icono"><i class="bi bi-calendar-week"></i></span>' +
            '    <div class="flex-grow-1"><label for="' + id + '">' + (p.EsActual ? 'Semana actual' : 'Semana') + '</label>' +
            '    <select class="form-select form-select-sm" id="' + id + '" data-rt-semana>' + opciones + '</select></div></div>' +
            '  <div class="rt-avance" title="' + p.DiasConCaptura + ' de ' + p.DiasHabiles + ' días hábiles con captura">' +
            '    <span class="rt-avance-valor">' + formatoPct(p.PorcentajeCaptura) + '</span>' +
            '    <span class="rt-avance-texto">Captura diaria · ' + p.DiasConCaptura + ' de ' + p.DiasHabiles + ' días</span></div>' +
            '  <div class="rt-racha ' + clase + '"><i class="bi ' + (p.Racha >= 0 ? 'bi-fire' : 'bi-hourglass-split') + ' me-1"></i>Racha: ' + esc(p.TextoRacha) + '</div>' +
            '</div>');
    };

    // ---------------- 3 · Filtros ----------------
    Tablero.prototype.pintarFiltros = function (d) {
        var $z = this.zona('FILTROS');
        if (!$z.length) { return; }
        var html = '';
        if (d.TieneEquipo) {
            html += '<div class="rt-modos"><ul class="nav nav-tabs" role="tablist">' +
                '<li class="nav-item"><button type="button" class="nav-link' + (d.Modo === 'mios' ? ' active' : '') + '" data-rt-modo="mios" role="tab" aria-selected="' + (d.Modo === 'mios') + '">Mis capturas</button></li>' +
                '<li class="nav-item"><button type="button" class="nav-link' + (d.Modo === 'equipo' ? ' active' : '') + '" data-rt-modo="equipo" role="tab" aria-selected="' + (d.Modo === 'equipo') + '">Mi equipo <span class="badge rounded-pill text-bg-light">' + d.Equipo.length + '</span></button></li>' +
                '</ul>';
            if (d.Modo === 'equipo') {
                var ops = '<option value="">Todo el equipo</option>';
                $.each(d.Equipo, function (i, m) {
                    ops += '<option value="' + esc(m.Registro) + '"' + (m.Registro === d.Ejecutivo ? ' selected' : '') + '>' + esc(m.Nombre) + (m.NombrePuesto ? ' · ' + esc(m.NombrePuesto) : '') + '</option>';
                });
                html += '<select class="form-select form-select-sm rt-ejecutivo" data-rt-ejecutivo aria-label="Selecciona ejecutivo">' + ops + '</select>';
            }
            html += '</div>';
        }
        html += '<div class="rt-filtros" role="group" aria-label="Filtros de ' + esc(NOMBRES_KPI[d.Kpi] || '') + '">';
        var grupo = null;
        $.each(d.Filtros, function (i, f) {
            if (f.Grupo && f.Grupo !== grupo) { grupo = f.Grupo; html += '<span class="rt-filtros-grupo">' + esc(grupo) + '</span>'; }
            var activo = f.Clave === d.Filtro;
            html += '<button type="button" class="rt-filtro' + (activo ? ' rt-activo' : '') + '" data-rt-filtro="' + esc(f.Clave) + '" aria-pressed="' + activo + '">' +
                esc(f.Texto) + ' <span class="rt-filtro-n">' + f.Cantidad + '</span></button>';
        });
        $z.html(html + '</div>');
    };

    // ---------------- 4 · Grid ----------------
    Tablero.prototype.pintarGrid = function (d) {
        var $z = this.zona('GRID');
        if (!$z.length) { return; }
        var g = d.Grid, self = this;
        var miga = (d.NombreEjecutivo ? esc(d.NombreEjecutivo) + ' · ' : (d.Modo === 'equipo' ? 'Mi equipo · ' : '')) +
                   esc(NOMBRES_KPI[d.Kpi] || '') + (d.Filtro ? ' · ' + esc(textoFiltro(d)) : '');
        var html = '<div class="rt-grid-titulo"><span>' + miga + '</span>' +
            (g.Tipo === 'equipo' ? '<small>Elige a una persona para ver sus capturas</small>' : '<small>Elige un renglón para ver o editar la captura</small>') + '</div>';

        if (!g.Filas.length) {
            $z.html(html + '<div class="rt-vacio"><i class="bi bi-inbox"></i><p>' +
                (g.Tipo === 'equipo' ? 'Tu equipo no tiene personas en la plantilla.' : 'No hay capturas en este periodo.') + '</p></div>');
            return;
        }
        html += '<div class="table-responsive"><table class="table table-sm table-hover align-middle rt-tabla"><thead><tr>';
        $.each(g.Columnas, function (i, c) { html += '<th scope="col" class="' + (esNumero(c.Tipo) ? 'text-end' : '') + '">' + esc(c.Encabezado) + '</th>'; });
        html += '<th aria-hidden="true"></th></tr></thead><tbody>';
        $.each(g.Filas, function (i, f) {
            var sel = self.seleccion && self.seleccion.IdRespuesta === f.IdRespuesta && g.Tipo !== 'equipo';
            html += '<tr data-rt-fila="' + i + '" tabindex="0" class="' + (sel ? 'rt-seleccionada' : '') + '" aria-selected="' + !!sel + '">';
            $.each(g.Columnas, function (j, c) { html += '<td class="' + (esNumero(c.Tipo) ? 'text-end' : '') + '">' + celda(c, f.Valores[c.Clave]) + '</td>'; });
            html += '<td class="text-end text-muted"><i class="bi bi-chevron-right"></i></td></tr>';
        });
        html += '</tbody></table></div>';
        if (g.Total > g.Filas.length) { html += '<div class="rt-pie">Mostrando ' + g.Filas.length + ' de ' + g.Total + '</div>'; }
        $z.html(html);
    };

    // ---------------- 5 · Detalle ----------------
    Tablero.prototype.cuerpoDetalle = function () {
        return this.zona('DETALLE').find('.rt-detalle-cuerpo');
    };

    /** forzarCaptura: abrir la captura aunque otra esté abierta en la página. */
    Tablero.prototype.pintarDetalle = function (forzarCaptura) {
        var $z = this.zona('DETALLE'), d = this.datos;
        if (!$z.length || !d) { return; }
        if (!$z.find('.rt-detalle-cuerpo').length) {
            $z.html('<div class="rt-detalle">' +
                '<div class="rt-detalle-encabezado"><span class="rt-detalle-icono"><i class="bi bi-cart-check"></i></span>' +
                '<div class="flex-grow-1"><div class="rt-detalle-titulo"></div><div class="rt-detalle-sub"></div></div>' +
                '<button type="button" class="btn btn-sm btn-outline-danger" data-rt-nueva title="Nueva captura"><i class="bi bi-plus-lg"></i><span class="d-none d-xl-inline ms-1">Nueva</span></button></div>' +
                '<div class="rt-detalle-cuerpo rh-zona-detalle-captura"></div></div>');
        }
        var $titulo = $z.find('.rt-detalle-titulo'), $sub = $z.find('.rt-detalle-sub'), $cuerpo = this.cuerpoDetalle();
        var f = this.seleccion;

        if (f && !(f.Propia && d.ConCampoLlave && f.Llave && d.PuedeCapturar && !window.RadarHome.emulando)) {
            // Solo lectura: captura de otra persona, sin campo llave o encuesta cerrada
            $titulo.text('Detalle de la captura');
            $sub.text(f.Valores._fecha || '');
            var html = '<dl class="rt-ficha">';
            $.each(d.Grid.Columnas, function (i, c) {
                if (c.Clave === '_fecha') { return; }
                html += '<dt>' + esc(c.Encabezado) + '</dt><dd>' + (f.Valores[c.Clave] ? esc(f.Valores[c.Clave]) : '<span class="text-muted">—</span>') + '</dd>';
            });
            html += '</dl><p class="rt-nota"><i class="bi bi-info-circle me-1"></i>' +
                (!f.Propia ? 'Solo quien hizo la captura puede editarla.' : (!d.ConCampoLlave ? 'Esta encuesta no tiene campo llave: cada captura es un registro nuevo.' : 'La encuesta no está abierta para capturas.')) + '</p>';
            if (this.tieneCaptura) { this.tieneCaptura = false; }
            $cuerpo.html(html);
            return;
        }

        $titulo.text(f ? 'Editar captura' : 'Captura de ' + (d.NombreEncuesta || 'la encuesta'));
        $sub.text(f ? (d.TextoCampoLlave || 'Registro') + ': ' + f.Llave : 'Registra tu información del día');

        if (window.RadarHome.emulando) {
            $cuerpo.html('<div class="rt-detalle-vacio"><i class="bi bi-eye"></i><p>Estás viendo como otra persona: no se puede capturar.</p></div>');
            return;
        }
        if (!d.PuedeCapturar) {
            $cuerpo.html('<div class="rt-detalle-vacio"><i class="bi bi-lock"></i><p>La encuesta no está abierta para capturas.</p></div>');
            return;
        }
        // Si la captura está abierta en otra parte (modal u otro tablero), no se le quita sin que la persona lo pida
        if (!forzarCaptura && $('#cdCapturaContenido').length && !$cuerpo.find('#cdCapturaContenido').length) {
            this.tieneCaptura = false;
            $cuerpo.html('<div class="rt-detalle-vacio"><i class="bi bi-pause-circle"></i><p>La captura está abierta en otra parte de la página.</p>' +
                '<button type="button" class="btn btn-sm btn-outline-danger" data-rt-abrir-captura><i class="bi bi-pencil-square me-1"></i>Abrir la captura aquí</button></div>');
            return;
        }
        window.RadarHome.liberarCaptura();
        this.tieneCaptura = true;
        var url = window.RadarHome.urls.captura + '/' + this.idEncuesta + (f ? '?llave=' + encodeURIComponent(f.Llave) : '');
        $cuerpo.html('<div class="rh-cargando"><span class="spinner-border spinner-border-sm me-2"></span>Cargando captura…</div>');
        var tituloPagina = document.title;
        $cuerpo.load(url, function (r, estado, xhr) {
            document.title = tituloPagina;   // la captura cambia el título de la página
            if (estado === 'error') {
                $cuerpo.html('<div class="alert alert-warning small mb-0">No se pudo abrir la captura (' + (xhr && xhr.status ? xhr.status : 'sin respuesta') + ').</div>');
            }
        });
    };

    // ---------------- Utilerías ----------------

    function esNumero(tipo) { return tipo === 'numero' || tipo === 'escala'; }

    function formatoPct(n) { return (Math.round(n * 10) / 10).toString() + ' %'; }

    function textoFiltro(d) {
        for (var i = 0; i < d.Filtros.length; i++) { if (d.Filtros[i].Clave === d.Filtro) { return d.Filtros[i].Texto; } }
        return '';
    }

    function celda(c, v) {
        if (v === null || v === undefined || v === '') { return '<span class="text-muted">—</span>'; }
        if (c.Tipo === 'estatus') {
            var n = parseFloat(v), clase = n >= 80 ? 'rt-pct-alto' : (n >= 50 ? 'rt-pct-medio' : 'rt-pct-bajo');
            return '<span class="rt-pct ' + clase + '">' + esc(v) + ' %</span>';
        }
        if (c.Tipo === 'sino' && (v === 'Sí' || v === 'No')) {
            return '<span class="rt-sino ' + (v === 'Sí' ? 'rt-si' : 'rt-no') + '">' + v + '</span>';
        }
        if (c.Tipo === 'racha') {
            var r = parseInt(v, 10);
            if (!r) { return '<span class="text-muted">—</span>'; }
            return r > 0 ? '<span class="rt-racha-buena" title="Días seguidos con capturas"><i class="bi bi-fire"></i> ' + r + '</span>'
                         : '<span class="rt-racha-mala" title="Días seguidos sin capturar"><i class="bi bi-hourglass-split"></i> ' + (-r) + '</span>';
        }
        if (c.Tipo === 'numero') {
            var num = parseFloat(String(v).replace(/,/g, ''));
            if (!isNaN(num) && /^-?[\d,]+(\.\d+)?$/.test(String(v))) { return num.toLocaleString('es-MX'); }
        }
        return esc(v);
    }

    window.RadarTablero = {
        iniciar: function ($vista) {
            if ($vista.data('rt')) { return; }
            $vista.data('rt', new Tablero($vista));
        }
    };
})(jQuery);
