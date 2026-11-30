/* ==========================================================================
   RADAR · Editor visual de secciones
   02 - api: llamadas al DisenoController con $.ajax (success / error).

   Todas las respuestas tienen la forma { Ok, Mensaje, Codigo, Datos }.
   alExito(datos, respuesta) se llama solo si Ok = true.
   alError(respuesta) recibe { Ok:false, Mensaje, Codigo }; si no se pasa,
   se muestra un toast con el mensaje.
   ========================================================================== */

(function (RE, $) {
    'use strict';

    var CODIGO_CANDADO = 50011;

    RE.api = {
        base: '',
        token: '',

        iniciar: function (urlBase) {
            this.base = urlBase.charAt(urlBase.length - 1) === '/' ? urlBase : urlBase + '/';
            this.token = $('input[name="__RequestVerificationToken"]').first().val() || '';
        },

        esCandado: function (resp) {
            return resp && resp.Codigo === CODIGO_CANDADO;
        },

        llamar: function (accion, verbo, datos, alExito, alError) {
            return this.llamarUrl(this.base + accion, verbo, datos, alExito, alError);
        },

        /** Igual que llamar, pero a otro controlador (p. ej. /Noticias/ desde el editor). */
        llamarUrl: function (url, verbo, datos, alExito, alError) {
            var opciones = {
                url: url,
                type: verbo,
                dataType: 'json',
                cache: false,
                success: function (resp) {
                    if (resp && resp.Ok) {
                        if (alExito) { alExito(resp.Datos, resp); }
                    } else {
                        RE.api.fallo(resp || { Ok: false, Mensaje: RE.textos.errorInesperado }, alError);
                    }
                },
                error: function (xhr) {
                    var resp = xhr.responseJSON;
                    if (!resp) {
                        resp = { Ok: false, Codigo: xhr.status,
                            Mensaje: xhr.status === 403 ? RE.textos.sinPermiso : RE.textos.errorInesperado };
                    }
                    RE.api.fallo(resp, alError);
                }
            };
            if (verbo === 'POST') {
                opciones.contentType = 'application/json; charset=utf-8';
                opciones.data = JSON.stringify(datos || {});
                opciones.headers = { 'RequestVerificationToken': this.token };
            } else {
                opciones.data = datos || {};
            }
            return $.ajax(opciones);
        },

        fallo: function (resp, alError) {
            if (alError) {
                alError(resp);
            } else {
                RE.util.toast(resp.Mensaje || RE.textos.errorInesperado, 'error');
            }
        },

        // ---------------- P1 ----------------
        catalogos: function (ok, error) { return this.llamar('Catalogos', 'GET', null, ok, error); },
        guardarPagina: function (datos, ok, error) { return this.llamar('GuardarPagina', 'POST', datos, ok, error); },
        duplicarPagina: function (idPagina, destino, ok, error) {
            return this.llamar('DuplicarPagina', 'POST', { idPagina: idPagina, destino: destino }, ok, error);
        },

        // ---------------- P2 ----------------
        paleta: function (idPagina, ok, error) {
            return this.llamar('Paleta', 'GET', { idPagina: idPagina }, ok, error);
        },
        cargarLienzo: function (idPagina, idPadre, ok, error) {
            var d = { idPagina: idPagina };
            if (idPadre !== null && idPadre !== undefined) { d.idPadre = idPadre; }
            return this.llamar('CargarLienzo', 'GET', d, ok, error);
        },
        guardarLienzo: function (peticion, ok, error) {
            return this.llamar('GuardarLienzo', 'POST', peticion, ok, error);
        },
        renovar: function (idPagina, ok, error) {
            return this.llamar('Renovar', 'POST', { idPagina: idPagina }, ok, error);
        },

        /** Suelta el candado al cerrar la pestaña (sendBeacon no espera respuesta). */
        liberarAlSalir: function (idPagina) {
            if (!navigator.sendBeacon || !window.FormData) { return; }
            var fd = new FormData();
            fd.append('idPagina', idPagina);
            fd.append('__RequestVerificationToken', this.token);
            navigator.sendBeacon(this.base + 'Liberar', fd);
        },

        // ---------------- Publicar / versiones ----------------
        publicar: function (idPagina, comentario, ok, error, confirmaPoblacion, idsCambios) {
            return this.llamar('Publicar', 'POST', {
                idPagina: idPagina, comentario: comentario,
                confirmaPoblacion: confirmaPoblacion === true, idsCambios: idsCambios || []
            }, ok, error);
        },
        resumenPublicacion: function (idPagina, ok, error) {
            return this.llamar('ResumenPublicacion', 'GET', { idPagina: idPagina }, ok, error);
        },
        revisarVersion: function (idPagina, numVersion, ok, error) {
            return this.llamar('RevisarVersion', 'GET', { idPagina: idPagina, numVersion: numVersion }, ok, error);
        },
        versiones: function (idPagina, ok, error) {
            return this.llamar('Versiones', 'GET', { idPagina: idPagina }, ok, error);
        },
        restaurar: function (idPagina, numVersion, ok, error) {
            return this.llamar('Restaurar', 'POST', { idPagina: idPagina, numVersion: numVersion }, ok, error);
        },

        // ---------------- P4 · vista previa ----------------
        buscarEmpleado: function (texto, ok, error) {
            return this.llamar('BuscarEmpleado', 'GET', { texto: texto }, ok, error);
        }
    };
})(RadarEditor, jQuery);
