/* ==========================================================================
   RADAR · Editor visual de secciones
   08 - editor: arranque de la pantalla P2, barra de acciones, guardado,
   navegación entre lienzos (migas), publicar (flujo D) y versiones (P3).
   ========================================================================== */

(function (RE, $) {
    'use strict';

    var U = RE.util, T = RE.textos, E = RE.estado;
    var AUTOGUARDADO_MS = 60 * 1000;        // flujo A, paso 4
    var RENOVAR_CANDADO_MS = 5 * 60 * 1000; // el candado dura 30 min (RN-11)

    RE.editor = {
        ultimoGuardado: null,

        iniciar: function () {
            var self = this, $c = $('#reEditor');
            if (!$c.length) { return; }

            E.idPagina = U.entero($c.attr('data-id-pagina'), 0);
            E.soloLectura = $c.attr('data-solo-lectura') === 'true';
            RE.api.iniciar($c.attr('data-url-base'));

            RE.paleta.iniciar($('#rePaleta'));
            RE.lienzo.iniciar($('#reLienzo'));
            RE.conexiones.iniciar($('#reLienzo'));
            RE.propiedades.iniciar($('#rePropBody'));
            RE.propiedades.render();

            if (E.soloLectura) { this.pasarASoloLectura($c.attr('data-mensaje-bloqueo')); }

            $('#reBtnGuardar').on('click', function () { self.guardar({ silencioso: false }); });
            $('#reBtnPublicar').on('click', function () { self.abrirPublicar(); });
            $('#reBtnConfirmarPublicar').on('click', function () { self.publicar(); });
            $('#rePubConfirmo').on('change', function () { self.habilitarPublicar(); });
            $('#rePubIncluir').on('change', function () { if (self.resumen) { self.pintarResumen(); } });
            $('#reBtnVersiones').on('click', function () { self.abrirVersiones(); });
            $('#reBtnVistaPrevia').on('click', function () { self.vistaPrevia({ modo: 'borrador' }); });
            $('#reTablaVersiones').on('click', '.re-ver-version', function () {
                bootstrap.Modal.getOrCreateInstance($('#reModalVersiones')[0]).hide();
                self.vistaPrevia({ modo: 'version', numVersion: U.entero($(this).attr('data-version'), 0) });
            });
            $('#reMigas').on('click', 'a[data-padre]', function (e) {
                e.preventDefault();
                var v = $(this).attr('data-padre');
                self.irA(v === '' ? null : U.entero(v, null));
            });
            $('#reTablaVersiones').on('click', '.re-restaurar', function () {
                self.restaurar(U.entero($(this).attr('data-version'), 0));
            });

            // Ctrl+S guarda
            $(document).on('keydown.reEditor', function (e) {
                if ((e.ctrlKey || e.metaKey) && e.which === 83) {
                    e.preventDefault();
                    self.guardar({ silencioso: false });
                }
            });

            // Aviso al salir con cambios y liberación del candado
            window.onbeforeunload = function () {
                if (E.sucio && !E.soloLectura) { return T.salirSinGuardar; }
                return undefined;
            };
            $(window).on('pagehide', function () {
                if (!E.soloLectura) { RE.api.liberarAlSalir(E.idPagina); }
            });

            window.setInterval(function () { self.autoguardar(); }, AUTOGUARDADO_MS);
            window.setInterval(function () { self.renovarCandado(); }, RENOVAR_CANDADO_MS);

            this.cargarPaleta(function () { self.cargarLienzo(null); });
        },

        // ==================================================================
        // Redibujo
        // ==================================================================

        /** Se llama después de cualquier cambio al lienzo. */
        cambio: function (opciones) {
            var op = opciones || {};
            E.marcarSucio();
            RE.lienzo.render();
            if (!op.sinPropiedades) { RE.propiedades.render(); }
            RE.paleta.refrescar();
            this.actualizarBarra();
        },

        redibujarTodo: function () {
            RE.lienzo.render();
            RE.propiedades.render();
            RE.paleta.refrescar();
            this.renderMigas();
            this.actualizarBarra();
        },

        actualizarBarra: function () {
            var p = E.pagina, n = E.bloques.length, lleno = n >= RE.reglas.MAX_BLOQUES;
            $('#reContador').text(n + ' / ' + RE.reglas.MAX_BLOQUES + ' bloques')
                .toggleClass('text-bg-light border', !lleno).toggleClass('bg-radar text-white', lleno);

            if (p) {
                $('#reNombrePagina').text(p.NombrePagina);
                var publicada = p.Estado === 'Publicada';
                $('#reEstado').text(publicada ? T.publicada + ' · v' + p.NumVersionPublicada : T.borrador)
                    .toggleClass('text-bg-success', publicada).toggleClass('text-bg-secondary', !publicada);
            }

            var $ind = $('#reIndicador');
            if (E.ocupado) {
                $ind.text(T.guardando).removeClass('re-sucio');
            } else if (E.sucio) {
                $ind.text(T.cambiosPendientes).addClass('re-sucio');
            } else {
                $ind.text(this.ultimoGuardado ? U.formato(T.guardadoA, U.hora(this.ultimoGuardado)) : T.sinCambios).removeClass('re-sucio');
            }

            $('#reBtnGuardar').prop('disabled', E.soloLectura || E.ocupado || !E.sucio);
            $('#reBtnPublicar').prop('disabled', E.soloLectura || E.ocupado);
        },

        renderMigas: function () {
            var $ol = $('#reMigas').empty(), m = E.migas, i;
            var $inicio = $('<li class="breadcrumb-item"></li>');
            if (m.length) {
                $inicio.append($('<a href="#" data-padre=""></a>').text(T.inicio));
            } else {
                $inicio.addClass('active').attr('aria-current', 'page').text(T.inicio);
            }
            $ol.append($inicio);
            for (i = 0; i < m.length; i++) {
                var $li = $('<li class="breadcrumb-item"></li>');
                if (i < m.length - 1) {
                    $li.append($('<a href="#"></a>').attr('data-padre', m[i].IdBloque).text(m[i].Titulo));
                } else {
                    $li.addClass('active').attr('aria-current', 'page').text(m[i].Titulo);
                }
                $ol.append($li);
            }
        },

        // ==================================================================
        // Carga
        // ==================================================================

        cargarPaleta: function (alTerminar) {
            RE.api.paleta(E.idPagina, function (datos) {
                E.paleta = datos;
                RE.paleta.refrescar();
                if (alTerminar) { alTerminar(); }
            });
        },

        cargarLienzo: function (idPadre, alTerminar) {
            var self = this;
            E.ocupado = true;
            this.actualizarBarra();
            RE.api.cargarLienzo(E.idPagina, idPadre, function (datos) {
                E.ocupado = false;
                E.idPadre = idPadre;
                E.cargarLienzo(datos);
                self.redibujarTodo();
                if (alTerminar) { alTerminar(); }
            }, function (resp) {
                E.ocupado = false;
                self.actualizarBarra();
                U.toast(resp.Mensaje, 'error');
            });
        },

        // ==================================================================
        // Guardar (RN-09: guardar = borrador)
        // ==================================================================

        /** opciones.silencioso: sin toast de éxito (autoguardado y navegación). alTerminar(ok) */
        guardar: function (opciones, alTerminar) {
            var self = this, op = opciones || {};
            if (E.soloLectura || E.ocupado) { if (alTerminar) { alTerminar(false); } return; }
            if (!E.sucio) { if (alTerminar) { alTerminar(true); } return; }

            var marca = E.cambios;
            E.ocupado = true;
            this.actualizarBarra();

            RE.api.guardarLienzo(E.peticionGuardar(), function (datos) {
                E.ocupado = false;
                E.aplicarIds(datos.Ids);
                E.sucio = E.cambios !== marca;
                self.ultimoGuardado = new Date();
                if (E.pagina && datos.FecAct) { E.pagina.FecAct = datos.FecAct; }
                RE.lienzo.render();
                RE.propiedades.render();
                self.actualizarBarra();
                if (!op.silencioso) { U.toast(datos.Mensaje || T.guardado, 'ok'); }
                self.cargarPaleta();     // refresca qué está "en uso" (RN-06)
                if (alTerminar) { alTerminar(true); }
            }, function (resp) {
                E.ocupado = false;
                if (RE.api.esCandado(resp)) { self.pasarASoloLectura(resp.Mensaje); }
                self.actualizarBarra();
                U.toast(resp.Mensaje, 'error');
                if (alTerminar) { alTerminar(false); }
            });
        },

        guardarSiHaceFalta: function (alTerminar, alFallar) {
            if (E.sucio && !E.soloLectura) {
                this.guardar({ silencioso: true }, function (ok) {
                    if (ok) { alTerminar(); } else if (alFallar) { alFallar(); }
                });
            } else {
                alTerminar();
            }
        },

        autoguardar: function () {
            if (E.sucio && !E.ocupado && !E.soloLectura && !RE.lienzo.arr && !U.hayModalAbierto()) {
                this.guardar({ silencioso: true });
            }
        },

        renovarCandado: function () {
            var self = this;
            if (E.soloLectura || E.sucio) { return; }   // si hay cambios, el autoguardado ya lo renueva
            RE.api.renovar(E.idPagina, null, function (resp) {
                if (RE.api.esCandado(resp)) {
                    self.pasarASoloLectura(resp.Mensaje);
                    U.toast(resp.Mensaje, 'error');
                }
            });
        },

        pasarASoloLectura: function (mensaje) {
            E.soloLectura = true;
            $('#reBandaLectura').removeClass('d-none').find('.re-banda-texto').text(mensaje || T.soloLectura);
            RE.lienzo.render();
            RE.propiedades.render();
            RE.paleta.refrescar();
            this.actualizarBarra();
        },

        // ==================================================================
        // Flujo B · anidar (zoom)
        // ==================================================================

        abrirLienzo: function (idBloque) {
            var self = this, b = E.bloque(idBloque);
            if (!b || !E.puedeAbrirse(b)) { return; }
            // Si hay cambios se guardan primero; el servidor regresa el id real
            // y aplicarIds lo actualiza en el mismo objeto b.
            this.guardarSiHaceFalta(function () { self.cargarLienzo(b.IdBloque); });
        },

        irA: function (idPadre) {
            var self = this;
            this.guardarSiHaceFalta(function () { self.cargarLienzo(idPadre); });
        },

        // ==================================================================
        // Quitar (RN-08)
        // ==================================================================

        quitarBloque: function (id) {
            var b = E.bloque(id), self = this;
            if (!b || E.soloLectura) { return; }
            if (b.NumDescendientes > 0) {
                U.confirmar(T.quitarTitulo, U.formato(T.quitarConHijos, b.NumDescendientes), T.quitar, function () {
                    E.quitarBloque(id);
                    self.cambio();
                });
            } else {
                E.quitarBloque(id);
                this.cambio();
            }
        },

        // ==================================================================
        // Flujo D · publicar
        // ==================================================================

        abrirPublicar: function () {
            var self = this, $m = $('#reModalPublicar');
            $m.find('#reComentario').val('').removeClass('is-invalid');
            $m.find('#rePublicarErrores').addClass('d-none').find('ul').empty();
            $m.find('#rePubConfirmo').prop('checked', false);
            $('#rePubCargando').removeClass('d-none');
            $('#rePubContenido').addClass('d-none');
            $('#reBtnConfirmarPublicar').prop('disabled', true);
            bootstrap.Modal.getOrCreateInstance($m[0]).show();

            // 2e: el resumen se arma con el borrador guardado
            this.guardarSiHaceFalta(function () {
                RE.api.resumenPublicacion(E.idPagina, function (r) {
                    self.resumen = r;
                    self.pintarResumen();
                }, function (resp) {
                    $('#rePubCargando').html('').append($('<div class="alert alert-danger small mb-0"></div>').text(resp.Mensaje));
                });
            }, function () {
                bootstrap.Modal.getOrCreateInstance($m[0]).hide();
            });
        },

        /** P8 · 2b / 2e: cambios, contenido pendiente, población y conflictos. */
        pintarResumen: function () {
            var r = this.resumen, P = RE.pub;
            var incluir = $('#rePubIncluir').is(':checked') && r.CambiosContenido.length > 0;
            var conflictos = incluir ? r.ConflictosConContenido : r.Conflictos;
            var errores = 0, avisos = 0, i;
            for (i = 0; i < conflictos.length; i++) { if (conflictos[i].Severidad === 'error') { errores++; } else { avisos++; } }

            P.kpis($('#rePubKpis'), [
                { valor: r.CambiosDiseno.length, texto: 'Cambios de diseño' },
                { valor: incluir ? r.CambiosContenido.length : 0, texto: 'Cambios de contenido' },
                { valor: r.Poblacion ? r.Poblacion.Personas : 0, texto: 'Personas' },
                { valor: errores, texto: 'Conflictos', alerta: errores > 0 },
                { valor: avisos, texto: 'Avisos' }
            ]);
            $('#rePubVersion').text(r.VersionPublicada ? 'contra la versión publicada v' + r.VersionPublicada : 'primera publicación');
            P.cambiosDiseno($('#rePubDiseno'), r.CambiosDiseno,
                r.VersionPublicada ? 'Sin cambios en el diseño respecto a la v' + r.VersionPublicada + '.' : 'Primera publicación: se publica todo el diseño.');
            $('#rePubIncluirWrap').toggleClass('d-none', !r.CambiosContenido.length);
            P.cambiosContenido($('#rePubContenidoLista'), r.CambiosContenido, { vacio: 'No hay cambios de contenido pendientes en esta página.' });
            $('#rePubContenidoLista').toggleClass('ra-apagado', r.CambiosContenido.length > 0 && !incluir);
            P.conflictos($('#rePubConflictos'), conflictos);
            P.poblacion($('#rePubPoblacion'), r.Poblacion);
            var pob = r.Poblacion || { Personas: 0 };
            $('#rePubConfirmoTexto').text('Confirmo que esta versión la verán ' + pob.Personas + ' persona(s)' +
                (pob.Estructura ? ' (' + pob.Estructura + ' · ' + (pob.Puesto || '') + ')' : '') + '.');
            $('#rePubSinPermiso').toggleClass('d-none', r.PuedePublicar);
            $('#rePubPie').text(errores ? 'Resuelve los conflictos marcados en rojo para poder publicar.' :
                (incluir ? 'La página y sus ' + r.CambiosContenido.length + ' cambio(s) de contenido se publican juntos.' : ''));

            $('#rePubCargando').addClass('d-none');
            $('#rePubContenido').removeClass('d-none');
            this.habilitarPublicar();
        },

        habilitarPublicar: function () {
            var r = this.resumen;
            if (!r) { return; }
            var incluir = $('#rePubIncluir').is(':checked') && r.CambiosContenido.length > 0;
            var errores = RE.pub.hayErrores(incluir ? r.ConflictosConContenido : r.Conflictos);
            $('#reBtnConfirmarPublicar').prop('disabled',
                !r.PuedePublicar || errores || !$('#rePubConfirmo').is(':checked') || E.soloLectura);
        },

        publicar: function () {
            var self = this, $m = $('#reModalPublicar'), $c = $m.find('#reComentario');
            var comentario = $.trim($c.val());
            if (!comentario) {
                $c.addClass('is-invalid').trigger('focus');
                return;
            }
            $c.removeClass('is-invalid');
            var r = this.resumen, ids = [];
            if ($('#rePubIncluir').is(':checked')) {
                for (var i = 0; i < r.CambiosContenido.length; i++) { ids.push(r.CambiosContenido[i].IdCambio); }
            }
            var $btn = $('#reBtnConfirmarPublicar').prop('disabled', true);

            this.guardarSiHaceFalta(function () {
                RE.api.publicar(E.idPagina, comentario, function (datos, resp) {
                    $btn.prop('disabled', false);
                    bootstrap.Modal.getOrCreateInstance($m[0]).hide();
                    E.pagina.Estado = 'Publicada';
                    E.pagina.NumVersionPublicada = datos.NumVersion;
                    self.actualizarBarra();
                    U.toast(resp.Mensaje, 'ok');
                    if (ids.length) { self.cargarPaleta(function () { }); }
                }, function (resp) {
                    $btn.prop('disabled', false);
                    var d = resp.Datos || {};
                    var lista = d.Conflictos || [], errores = d.Errores || [];
                    var $err = $m.find('#rePublicarErrores').removeClass('d-none');
                    $err.find('.re-pub-msg').text(resp.Mensaje || '');
                    var $ul = $err.find('ul').empty();
                    for (var i = 0; i < lista.length; i++) { $ul.append($('<li></li>').text(lista[i].Elemento + ': ' + lista[i].Motivo)); }
                    for (var j = 0; j < errores.length; j++) { $ul.append($('<li></li>').text(errores[j].Titulo + ': ' + errores[j].Motivo)); }
                    if (d.CambioFallido) { $ul.append($('<li></li>').text((d.CambioFallido.Nombre || '') + ': ' + (d.CambioFallido.Detalle || ''))); }
                    if (RE.api.esCandado(resp)) { self.pasarASoloLectura(resp.Mensaje); }
                    $err[0].scrollIntoView({ block: 'nearest' });
                }, true, ids);
            }, function () {
                // El guardado previo falló (ya se mostró el mensaje): se reactiva el botón
                $btn.prop('disabled', false);
            });
        },
        // ==================================================================
        // P4 · vista previa: el borrador se guarda antes para ver lo último
        // ==================================================================

        vistaPrevia: function (opciones) {
            var op = $.extend({ idPagina: E.idPagina, nombrePagina: E.pagina ? E.pagina.NombrePagina : '' }, opciones);
            if (op.modo === 'borrador') {
                this.guardarSiHaceFalta(function () { RE.vistaPrevia.abrir(op); });
            } else {
                RE.vistaPrevia.abrir(op);
            }
        },

        // ==================================================================
        // P3 · versiones
        // ==================================================================

        abrirVersiones: function () {
            var $m = $('#reModalVersiones'), $tb = $('#reTablaVersiones tbody');
            $tb.html('<tr><td colspan="6" class="text-center text-secondary py-4"><span class="spinner-border spinner-border-sm"></span></td></tr>');
            bootstrap.Modal.getOrCreateInstance($m[0]).show();

            RE.api.versiones(E.idPagina, function (lista) {
                $tb.empty();
                if (!lista.length) {
                    $tb.append('<tr><td colspan="6" class="text-center text-secondary py-4">' + T.sinVersiones + '</td></tr>');
                    return;
                }
                for (var i = 0; i < lista.length; i++) {
                    var v = lista[i];
                    var $tr = $('<tr></tr>');
                    $tr.append($('<td class="fw-semibold"></td>').text('v' + v.NumVersion)
                        .append(v.EsPublicada ? ' <span class="badge text-bg-success">' + T.publicada + '</span>' : ''));
                    $tr.append($('<td class="text-nowrap"></td>').text(U.formatoFecha(v.FecCrea)));
                    $tr.append($('<td></td>').text(v.UsrCrea));
                    $tr.append($('<td></td>').text(v.Comentario));
                    $tr.append($('<td class="text-end"></td>').text(v.TotalBloques));
                    $tr.append($('<td class="text-end text-nowrap"></td>')
                        .append($('<button type="button" class="btn btn-sm btn-outline-secondary re-ver-version me-1"></button>')
                            .attr('data-version', v.NumVersion)
                            .html('<i class="bi bi-eye me-1"></i>Ver'))
                        .append($('<button type="button" class="btn btn-sm btn-outline-secondary re-restaurar"></button>')
                            .attr('data-version', v.NumVersion)
                            .prop('disabled', E.soloLectura)
                            .html('<i class="bi bi-arrow-counterclockwise me-1"></i>' + T.restaurar)));
                    $tb.append($tr);
                }
            }, function (resp) {
                $tb.html('<tr><td colspan="6" class="text-center text-radar py-4"></td></tr>').find('td').text(resp.Mensaje);
            });
        },

        restaurar: function (numVersion) {
            var self = this, $m = $('#reModalRestaurar');
            bootstrap.Modal.getOrCreateInstance($('#reModalVersiones')[0]).hide();
            $m.find('.re-res-pregunta').text(U.formato(E.sucio ? T.restaurarConCambios : T.restaurarPregunta, numVersion));
            $m.find('.re-res-cuerpo').html('<div class="text-center text-secondary py-4"><span class="spinner-border spinner-border-sm me-2"></span>Revisando que los elementos sigan activos y vigentes…</div>');
            var $ok = $m.find('.re-res-ok').prop('disabled', true);
            bootstrap.Modal.getOrCreateInstance($m[0]).show();

            RE.api.revisarVersion(E.idPagina, numVersion, function (rv) {
                var $c = $m.find('.re-res-cuerpo').empty();
                var errores = 0, k;
                for (k = 0; k < rv.Conflictos.length; k++) { if (rv.Conflictos[k].Severidad === 'error') { errores++; } }
                if (rv.Cambios.length) {
                    $c.append('<div class="ra-subtitulo">Cambió desde que se publicó la v' + numVersion + '</div>');
                    var $ul = $('<ul class="ra-lista-conflictos mb-3"></ul>').appendTo($c);
                    for (k = 0; k < rv.Cambios.length; k++) {
                        var cb = rv.Cambios[k];
                        $ul.append($('<li class="ra-aviso"><i class="bi bi-clock-history"></i><div><div class="fw-semibold"></div><div class="ra-detalle"></div></div></li>')
                            .find('.fw-semibold').text((RE.pub.TIPO[cb.Tipo] || cb.Tipo) + ' «' + (cb.NombreHoy || cb.NombreAntes) + '»').end()
                            .find('.ra-detalle').text(cb.Cambio).end());
                    }
                } else if (!rv.TieneFoto) {
                    $c.append('<p class="small text-secondary">Esta versión se publicó antes de guardar la foto del contenido: solo se revisa el estado actual.</p>');
                }
                $c.append('<div class="ra-subtitulo">Conflictos si se restaura</div>');
                var $ul2 = $('<ul class="ra-lista-conflictos"></ul>').appendTo($c);
                RE.pub.conflictos($ul2, rv.Conflictos);
                if (errores) {
                    $c.append('<div class="alert alert-warning small mt-3 mb-0"><i class="bi bi-info-circle me-1"></i>Se puede restaurar como borrador, pero no se podrá publicar hasta quitar o reemplazar los bloques marcados en rojo (o reactivar esos elementos).</div>');
                }
                $ok.prop('disabled', E.soloLectura);
            }, function (resp) {
                $m.find('.re-res-cuerpo').html('').append($('<div class="alert alert-danger small mb-0"></div>').text(resp.Mensaje));
                $ok.prop('disabled', E.soloLectura);
            });

            $ok.off('click').on('click', function () {
                $ok.prop('disabled', true);
                RE.api.restaurar(E.idPagina, numVersion, function (datos, resp) {
                    bootstrap.Modal.getOrCreateInstance($m[0]).hide();
                    E.sucio = false;
                    U.toast(resp.Mensaje, 'ok');
                    self.cargarPaleta(function () { self.cargarLienzo(null); });
                }, function (resp) {
                    $ok.prop('disabled', false);
                    if (RE.api.esCandado(resp)) { self.pasarASoloLectura(resp.Mensaje); }
                    U.toast(resp.Mensaje, 'error');
                });
            });
        }    };

    $(function () { RE.editor.iniciar(); });
})(RadarEditor, jQuery);
