/* ==========================================================================
   RADAR · Página del usuario (/radar/home)
   - Carruseles de los grupos con carrusel = 1 (flechas, teclado y deslizar).
   - Acciones de las noticias: las plantillas llaman
         onclick="ValidarLink(this, tipo, vista, idNoticia, 'Clase', 'objeto', 'desc')"
     (lo arma RADAR_SP_GET_NOTICIAS_SECCION con PORTAL.fn_obtieneOnclic). Si el portal ya tiene su
     ValidarLink, se respeta; si no, aquí se resuelve con /RadarInicio/Accion/{idNoticia}:
         Modal        abre el modal del tipo (#promptsModalHTML…) con la imagen y el texto del objeto
         Modal_Popup  carga la vista parcial de la noticia (accion_persona) en el modal
         Vista        agrega al final la vista destino (IdVistaDestino); un segundo clic la enfoca
         Link / Vacio el vínculo de la plantilla hace lo suyo / no hace nada
     Cualquier acción con vista destino la agrega al final; si es una encuesta, al guardar la captura.
     GRID_DINAMICO (script 16): la consulta de la noticia se muestra en la sección CONSULTA de su
     vista destino o, si no tiene, de la vista donde está la noticia (radar-consulta.js).
   Requiere jQuery 3.7.1 y Bootstrap 5.2.3. JavaScript ES5.
   ========================================================================== */

(function ($) {
    'use strict';

    var MSJ_EMULANDO = 'Estás viendo como otra persona: no se pueden contestar encuestas.';

    var Home = {
        $pagina: null,
        urls: {},
        ultimaNoticia: null,          // noticia del último clic (para la vista destino de una encuesta)

        iniciar: function () {
            var self = this, $p = $('.rh-pagina').first();
            if (!$p.length) { return; }
            this.$pagina = $p;
            this.urls = {
                vista: $p.attr('data-rh-url-vista'),
                accion: $p.attr('data-rh-url-accion'),
                tablero: $p.attr('data-rh-url-tablero'),
                consulta: $p.attr('data-rh-url-consulta') || '/RadarInicio/Consulta',
                captura: ($p.attr('data-rh-url-captura') || '/CapturasDinamicas/CapturaParcial').replace(/\/+$/, '')
            };
            this.emulando = $p.attr('data-rh-emulando') === 'true';

            this.iniciarContenido($('#rhVistas'));

            // Cerrar una vista bajo demanda
            $(document).on('click', '[data-rh-cerrar-vista]', function () {
                var $v = $(this).closest('.rh-vista');
                $v.find('.rh-zona-detalle-captura').each(function () { self.liberarCaptura(); });
                $v.remove();
            });

            // La noticia del último clic se registra antes que el onclick de la plantilla (fase de captura).
            // Si la plantilla abre una encuesta (ENCUESTA DINAMICA → RadarEncuesta.abrir, que detiene el
            // clic), se pide la acción para saber si tiene vista destino y mostrarla al guardar.
            document.addEventListener('click', function (e) {
                var n = e.target && e.target.closest ? e.target.closest('[data-rh-noticia]') : null;
                if (!n) { return; }
                var id = parseInt(n.getAttribute('data-rh-noticia'), 10) || null;
                self.ultimaNoticia = id;
                var a = e.target.closest('[onclick]');
                if (id && a && /RadarEncuesta\.abrir/.test(a.getAttribute('onclick') || '')) {
                    self.encuestaPendiente = null;
                    self.liberarCaptura();
                    self.pedirAccion(id).done(function (acc) { self.encuestaPendiente = acc.IdVistaDestino ? acc : null; });
                }
            }, true);

            // Al guardar una captura del módulo de encuestas: si la noticia tiene vista destino, mostrarla
            $(document).on('cd:respuesta-guardada', function (e, info) {
                if (!self.encuestaPendiente || !info || info.IdEncuesta !== self.encuestaPendiente.IdEncuesta) { return; }
                var pendiente = self.encuestaPendiente;
                self.encuestaPendiente = null;
                setTimeout(function () {
                    $('.modal.show').each(function () { if (window.bootstrap) { bootstrap.Modal.getOrCreateInstance(this).hide(); } });
                    self.mostrarVista(pendiente.IdVistaDestino, true);
                }, 1400);
            });

            // Antes de abrir una captura en un modal se suelta la del tablero (el módulo usa ids fijos)
            $(document).on('show.bs.modal', '#radarEncuestaModal', function () { self.liberarCaptura(); });

            if (typeof window.ValidarLink !== 'function') {
                window.ValidarLink = function (el, tipo, vista, idNoticia) { return self.validarLink(el, idNoticia); };
            }
        },

        /** Carruseles y tableros dentro de un bloque recién pintado. */
        iniciarContenido: function ($raiz) {
            var self = this;
            $raiz.find('.rh-carrusel').addBack('.rh-carrusel').each(function () { self.carrusel($(this)); });
            if (window.RadarTablero) { $raiz.find('.rh-vista-tablero').addBack('.rh-vista-tablero').each(function () { window.RadarTablero.iniciar($(this)); }); }
            if (window.RadarConsulta) { $raiz.find('.rh-vista').addBack('.rh-vista').each(function () { window.RadarConsulta.iniciar($(this)); }); }
        },

        // ---------------- Carrusel ----------------

        carrusel: function ($c) {
            if ($c.data('rh-car')) { return; }
            $c.data('rh-car', true);
            var $pista = $c.find('.rh-car-pista'), pista = $pista[0];
            var actualizar = function () {
                var max = pista.scrollWidth - pista.clientWidth - 2;
                $c.toggleClass('rh-car-sin-desborde', max <= 0);
                $c.find('.rh-car-anterior').prop('disabled', pista.scrollLeft <= 2);
                $c.find('.rh-car-siguiente').prop('disabled', pista.scrollLeft >= max);
            };
            var mover = function (dir) {
                var paso = Math.max(pista.clientWidth * 0.9, 120);
                if (pista.scrollBy) { pista.scrollBy({ left: dir * paso, behavior: 'smooth' }); }
                else { pista.scrollLeft += dir * paso; }
            };
            $c.on('click', '[data-rh-car]', function () { mover(parseInt($(this).attr('data-rh-car'), 10)); });
            $pista.on('keydown', function (e) {
                if (e.which === 37) { e.preventDefault(); mover(-1); }
                if (e.which === 39) { e.preventDefault(); mover(1); }
            });
            $pista.on('scroll', function () { window.requestAnimationFrame(actualizar); });
            $(window).on('resize', actualizar);
            setTimeout(actualizar, 50);
            actualizar();
        },

        // ---------------- Acciones de las noticias ----------------

        pedirAccion: function (idNoticia) {
            var d = $.Deferred();
            $.ajax({ url: this.urls.accion, data: { id: idNoticia }, cache: false, dataType: 'json' })
                .done(function (r) { if (r && r.Ok) { d.resolve(r.Datos); } else { d.reject(r ? r.Mensaje : 'Sin respuesta.'); } })
                .fail(function (x) { d.reject(x.responseJSON && x.responseJSON.Mensaje ? x.responseJSON.Mensaje : 'No se pudo leer la noticia.'); });
            return d.promise();
        },

        validarLink: function (el, idNoticia) {
            var self = this, id = parseInt(idNoticia, 10) || this.ultimaNoticia;
            if (!id) { return true; }
            var $el = $(el);
            this.$origen = $el.closest('.rh-vista');
            var target = $el.attr('data-bs-target');
            var $modal = target ? $(target) : $();
            if ($modal.length) {
                // Bootstrap abre el modal en este mismo clic: se pone un "cargando" mientras llega la noticia
                $modal.find('.modal-title').text('Cargando…');
                $modal.find('.modal-body').html('<div class="text-center text-muted py-5"><span class="spinner-border spinner-border-sm me-2"></span>Cargando…</div>');
            }
            this.pedirAccion(id).done(function (acc) { self.ejecutar(acc, $modal); })
                .fail(function (msg) {
                    if ($modal.length) { $modal.find('.modal-body').html('<div class="alert alert-warning mb-0">' + esc(msg) + '</div>'); }
                    else { self.avisar(msg); }
                });
            return !$modal.length && !!$el.attr('href') && $el.attr('href') !== '#';
        },

        ejecutar: function (acc, $modal) {
            var clase = acc.Clase || '';
            var titulo = acc.Titulo || acc.NombreObjeto || 'Detalle';
            if (!$modal || !$modal.length) { $modal = acc.Popup ? $(acc.Popup) : $(); }

            if (esGridDinamico(acc) && window.RadarConsulta) {
                this.cerrarModal($modal);
                this.mostrarConsulta(acc);
                return;
            }

            if (acc.EsEncuesta && window.RadarEncuesta) {
                if ($modal.length && window.bootstrap) { bootstrap.Modal.getOrCreateInstance($modal[0]).hide(); }
                this.encuestaPendiente = acc.IdVistaDestino ? acc : null;
                this.liberarCaptura();
                window.RadarEncuesta.abrir(null, acc.IdEncuesta);
                return;
            }

            if (clase === 'Modal' && $modal.length) {
                var html = (acc.Imagen ? '<div class="rh-modal-imagen">' + acc.Imagen + '</div>' : '') +
                           (acc.Texto ? '<div class="rh-modal-texto">' + acc.Texto + '</div>' : '');
                $modal.find('.modal-title').text(titulo);
                $modal.find('.modal-body').html(html || '<p class="text-muted mb-0">Esta noticia no tiene contenido para mostrar.</p>');
                this.abrirModal($modal);
            } else if (clase === 'Modal_Popup') {
                if (!$modal.length) { $modal = $('#promptsModalHTML'); }
                this.cargarParcial($modal, titulo, acc.UrlParcial);
            }

            if (acc.IdVistaDestino) { this.mostrarVista(acc.IdVistaDestino, clase === 'Vista'); }
            else if (clase === 'Vista') { this.avisar('Esta noticia todavía no tiene una vista configurada.'); }
        },

        abrirModal: function ($m) {
            if (window.bootstrap && !$m.hasClass('show')) { bootstrap.Modal.getOrCreateInstance($m[0]).show(); }
        },

        /** Modal_Popup: la vista parcial de la noticia (p. ej. ../CapturasDinamicas/CapturaParcial/7) en el modal. */
        cargarParcial: function ($m, titulo, url) {
            var $cuerpo = $m.find('.modal-body');
            $m.find('.modal-title').text(titulo);
            if (!url) {
                $cuerpo.html('<p class="text-muted mb-0">Esta noticia no tiene una vista parcial configurada.</p>');
                this.abrirModal($m);
                return;
            }
            // Una página completa del módulo de encuestas se cambia por su parcial (sin layout)
            url = url.replace(/\/CapturasDinamicas\/Captura\//i, '/CapturasDinamicas/CapturaParcial/');
            if (/CapturasDinamicas\/CapturaParcial/i.test(url)) {
                if (this.emulando) { $cuerpo.html('<div class="alert alert-info mb-0">' + MSJ_EMULANDO + '</div>'); this.abrirModal($m); return; }
                this.liberarCaptura();
            }
            $cuerpo.html('<div class="text-center text-muted py-5"><span class="spinner-border spinner-border-sm me-2"></span>Cargando…</div>');
            this.abrirModal($m);
            $m.one('hidden.bs.modal', function () { $cuerpo.empty(); });
            $cuerpo.load(url, function (r, estado, xhr) {
                if (estado === 'error') {
                    $cuerpo.html('<div class="alert alert-warning mb-0"><i class="bi bi-exclamation-triangle me-2"></i>No se pudo abrir (' +
                        (xhr && xhr.status ? xhr.status : 'sin respuesta') + ').</div>');
                }
            });
        },

        // ---------------- Vistas bajo demanda ----------------

        /** Agrega la vista al final; si ya está, la enfoca. Regresa una promesa con la vista ($v). */
        mostrarVista: function (idVista, enfocar) {
            var self = this, d = $.Deferred(), $existe = $('#rh-vista-' + idVista);
            if ($existe.length) { this.enfocar($existe); return d.resolve($existe).promise(); }
            var $marca = $('<div class="rh-vista-cargando"><span class="spinner-border spinner-border-sm me-2"></span>Cargando vista…</div>');
            $('#rhVistas').append($marca);
            $.ajax({ url: this.urls.vista, data: { id: idVista }, cache: false, dataType: 'json' })
                .done(function (r) {
                    $marca.remove();
                    if (!r || !r.Ok) { self.avisar(r ? r.Mensaje : 'No se pudo cargar la vista.'); d.reject(); return; }
                    if ($('#rh-vista-' + idVista).length) { self.enfocar($('#rh-vista-' + idVista)); d.resolve($('#rh-vista-' + idVista)); return; }
                    var $v = $(r.Datos.Html);
                    $('#rhVistas').append($v);
                    self.iniciarContenido($v);
                    if (enfocar !== false) { self.enfocar($v); }
                    d.resolve($v);
                })
                .fail(function (x) {
                    $marca.remove();
                    self.avisar(x.responseJSON && x.responseJSON.Mensaje ? x.responseJSON.Mensaje : 'No se pudo cargar la vista.');
                    d.reject();
                });
            return d.promise();
        },

        // ---------------- Listas de consultas (GRID_DINAMICO, script 16) ----------------

        /**
         * La consulta de la noticia va a la sección CONSULTA de su vista destino (la abre si hace
         * falta) o, sin vista destino, a la de la vista donde está la noticia.
         */
        mostrarConsulta: function (acc) {
            var self = this;
            var sinLista = 'Esta opción muestra una lista, pero la vista no tiene una sección CONSULTA.';
            if (acc.IdVistaDestino) {
                this.mostrarVista(acc.IdVistaDestino, true).done(function ($v) {
                    if (!window.RadarConsulta.mostrar($v, acc.IdNoticia)) { self.avisar(sinLista); }
                });
                return;
            }
            var $v = this.$origen && this.$origen.length ? this.$origen : $('[data-rh-noticia="' + acc.IdNoticia + '"]').first().closest('.rh-vista');
            if (!$v.length || !window.RadarConsulta.mostrar($v, acc.IdNoticia)) { this.avisar(sinLista); return; }
            var $l = $v.find('.rh-seccion[data-rh-tipo="CONSULTA"]').first();
            var top = $l.offset().top;
            if (top > $(window).scrollTop() + $(window).height() - 120) { $('html, body').stop().animate({ scrollTop: top - 12 }, 350); }
        },

        /**
         * La plantilla de una noticia de clase Modal abre el modal del portal en el mismo clic
         * (data-bs-toggle). Si la acción no es un modal se cierra, aunque siga abriéndose.
         */
        cerrarModal: function ($m) {
            if (!$m || !$m.length || !window.bootstrap || !$m.is(':visible')) { return; }
            var inst = bootstrap.Modal.getOrCreateInstance($m[0]);
            var cerrar = function () { inst.hide(); };
            $m.one('shown.bs.modal', cerrar);
            setTimeout(function () { $m.off('shown.bs.modal', cerrar); }, 1000);
            inst.hide();
        },

        enfocar: function ($v) {
            var top = $v.offset().top - 12;
            $('html, body').stop().animate({ scrollTop: top }, 350);
            $v.removeClass('rh-vista-resaltada');
            setTimeout(function () { $v.addClass('rh-vista-resaltada'); }, 10);
            setTimeout(function () { $v.removeClass('rh-vista-resaltada'); }, 1800);
            var $t = $v.find('.rh-vista-titulo').first();
            $t.attr('tabindex', '-1');
            setTimeout(function () { $t[0].focus({ preventScroll: true }); }, 360);
        },

        /**
         * El módulo de encuestas usa ids fijos (#cdCapturaContenido): solo puede haber una captura
         * en la página. Antes de abrir otra, la del tablero se cambia por un botón para volver a abrirla.
         */
        liberarCaptura: function () {
            $(document).trigger('rh:liberar-captura');
        },

        avisar: function (texto) {
            var $t = $('#rhAviso');
            if (!$t.length) {
                $t = $('<div id="rhAviso" class="rh-aviso" role="status" aria-live="polite"></div>');
                $('body').append($t);
            }
            $t.text(texto).addClass('rh-aviso-visible');
            clearTimeout(this.temporizador);
            this.temporizador = setTimeout(function () { $t.removeClass('rh-aviso-visible'); }, 3500);
        }
    };

    function esc(s) {
        return String(s == null ? '' : s).replace(/[&<>"']/g, function (c) {
            return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c];
        });
    }

    /** Acción GRID_DINAMICO (también "GRID DINAMICO"): mostrar la consulta de la noticia en una lista. */
    function esGridDinamico(acc) {
        return (acc.TipoObjeto || '').replace(/[\s_]/g, '').toUpperCase() === 'GRIDDINAMICO';
    }

    Home.esc = esc;
    window.RadarHome = Home;
    $(function () { Home.iniciar(); });
})(jQuery);
