/* ==========================================================================
   RADAR · Editor visual de secciones
   03 - estado: datos del lienzo abierto y reglas de negocio en pantalla.

   Las reglas se validan aquí para avisar de inmediato; el SP
   RADAR_SP_DISENO_SET_LIENZO las vuelve a validar al guardar (sección 5).
   ========================================================================== */

(function (RE, $) {
    'use strict';

    var U = RE.util;

    RE.estado = {
        idPagina: null,
        idPadre: null,          // null = lienzo raíz
        soloLectura: false,
        pagina: null,           // PaginaEncabezado
        bloques: [],            // Bloque[] del lienzo abierto
        conexiones: [],         // { Origen, Destino, Etiqueta, Orden }
        migas: [],              // Miga[] de la raíz al lienzo actual
        paleta: { Tipos: [], Elementos: [] },
        originales: {},         // ids de bloques que el lienzo tenía al cargarse
        seleccion: null,        // { tipo: 'bloque', id } | { tipo: 'conexion', origen, destino }
        sucio: false,
        cambios: 0,             // sube con cada cambio; sirve para saber si hubo cambios durante un guardado
        ocupado: false,
        sigTemp: -1,

        cargarLienzo: function (datos) {
            this.pagina = datos.Pagina;
            this.bloques = datos.Bloques || [];
            this.conexiones = datos.Conexiones || [];
            this.migas = datos.Migas || [];
            this.originales = {};
            for (var i = 0; i < this.bloques.length; i++) {
                this.originales[this.bloques[i].IdBloque] = true;
            }
            this.seleccion = null;
            this.sucio = false;
        },

        marcarSucio: function () {
            if (this.soloLectura) { return; }
            this.sucio = true;
            this.cambios = this.cambios + 1;
        },

        nuevoId: function () {
            var id = this.sigTemp;
            this.sigTemp = this.sigTemp - 1;
            return id;
        },

        bloque: function (id) {
            return U.buscar(this.bloques, function (b) { return b.IdBloque === id; });
        },

        tipo: function (idTipo) {
            return U.buscar(this.paleta.Tipos, function (t) { return t.IdTipoBloque === idTipo; });
        },

        /** Primer tipo de bloque de un nivel (vista / seccion / grupo). */
        tipoDeNivel: function (nivel) {
            return U.buscar(this.paleta.Tipos, function (t) { return t.Nivel === nivel; });
        },

        elemento: function (nivel, idRef) {
            return U.buscar(this.paleta.Elementos, function (e) { return e.Nivel === nivel && e.IdRef === idRef; });
        },

        idRef: function (b) {
            if (b.IdVista) { return b.IdVista; }
            if (b.IdSeccion) { return b.IdSeccion; }
            if (b.IdGpoNoticia) { return b.IdGpoNoticia; }
            return null;
        },

        nombre: function (b) {
            return b.Titulo || b.NombreReferencia || '';
        },

        puedeAbrirse: function (b) {
            var t = this.tipo(b.IdTipoBloque);
            return !!(t && t.EsLienzo);
        },

        conexionesDe: function (id) {
            var r = [];
            for (var i = 0; i < this.conexiones.length; i++) {
                var c = this.conexiones[i];
                if (c.Origen === id || c.Destino === id) { r.push(c); }
            }
            return r;
        },

        quitarBloque: function (id) {
            var i = U.indiceDe(this.bloques, function (b) { return b.IdBloque === id; });
            if (i < 0) { return; }
            this.bloques.splice(i, 1);
            for (var j = this.conexiones.length - 1; j >= 0; j--) {
                if (this.conexiones[j].Origen === id || this.conexiones[j].Destino === id) {
                    this.conexiones.splice(j, 1);
                }
            }
            if (this.seleccion && this.seleccion.tipo === 'bloque' && this.seleccion.id === id) {
                this.seleccion = null;
            }
            this.marcarSucio();
        },

        /** RN-07: mismo lienzo, sin lazos y sin repetir origen-destino. Regresa true si se agregó. */
        agregarConexion: function (origen, destino) {
            if (origen === destino || !this.bloque(origen) || !this.bloque(destino)) { return false; }
            var existe = U.buscar(this.conexiones, function (c) { return c.Origen === origen && c.Destino === destino; });
            if (existe) { return false; }
            this.conexiones.push({ Origen: origen, Destino: destino, Etiqueta: null, Orden: this.conexiones.length + 1 });
            this.marcarSucio();
            return true;
        },

        quitarConexion: function (origen, destino) {
            var i = U.indiceDe(this.conexiones, function (c) { return c.Origen === origen && c.Destino === destino; });
            if (i >= 0) {
                this.conexiones.splice(i, 1);
                this.marcarSucio();
            }
            if (this.seleccion && this.seleccion.tipo === 'conexion') { this.seleccion = null; }
        },

        /** Aplica el mapa { "-1": 345 } que regresa GuardarLienzo (ajuste P5). */
        aplicarIds: function (ids) {
            var mapa = ids || {};
            function real(id) {
                var r = mapa[String(id)];
                return r === undefined ? id : r;
            }
            var i;
            for (i = 0; i < this.bloques.length; i++) {
                this.bloques[i].IdBloque = real(this.bloques[i].IdBloque);
            }
            for (i = 0; i < this.conexiones.length; i++) {
                this.conexiones[i].Origen = real(this.conexiones[i].Origen);
                this.conexiones[i].Destino = real(this.conexiones[i].Destino);
            }
            if (this.seleccion) {
                if (this.seleccion.tipo === 'bloque') { this.seleccion.id = real(this.seleccion.id); }
                else { this.seleccion.origen = real(this.seleccion.origen); this.seleccion.destino = real(this.seleccion.destino); }
            }
            this.originales = {};
            for (i = 0; i < this.bloques.length; i++) { this.originales[this.bloques[i].IdBloque] = true; }
        },

        /** Petición para GuardarLienzo (solo campos editables). */
        peticionGuardar: function () {
            var bloques = [], conexiones = [], i, b;
            for (i = 0; i < this.bloques.length; i++) {
                b = this.bloques[i];
                bloques.push({
                    IdBloque: b.IdBloque, IdTipoBloque: b.IdTipoBloque,
                    IdVista: b.IdVista, IdSeccion: b.IdSeccion, IdGpoNoticia: b.IdGpoNoticia,
                    Titulo: b.Titulo, Zona: b.Zona, ColumnaInicio: b.ColumnaInicio, FilaInicio: b.FilaInicio,
                    Ancho: b.Ancho, AltoPx: b.AltoPx, Orden: i + 1, EsLienzo: b.EsLienzo, OcultoMovil: b.OcultoMovil,
                    ColorBorder: b.ColorBorder, ColorBackground: b.ColorBackground
                });
            }
            for (i = 0; i < this.conexiones.length; i++) {
                conexiones.push({
                    Origen: this.conexiones[i].Origen, Destino: this.conexiones[i].Destino,
                    Etiqueta: this.conexiones[i].Etiqueta, Orden: i + 1
                });
            }
            return { IdPagina: this.idPagina, IdPadre: this.idPadre, Bloques: bloques, Conexiones: conexiones };
        }
    };

    // ----------------------------------------------------------------------
    // Reglas en pantalla
    // ----------------------------------------------------------------------
    RE.reglas = {
        MAX_BLOQUES: 20,
        ZONAS: ['arriba', 'izquierda', 'centro', 'derecha', 'abajo'],

        /** RN-01 */
        lienzoLleno: function () {
            return RE.estado.bloques.length >= this.MAX_BLOQUES;
        },

        /** Ancestro más cercano que no es contenedor (o la raíz). */
        padreEfectivo: function () {
            var m = RE.estado.migas;
            for (var i = m.length - 1; i >= 0; i--) {
                if (m[i].Nivel !== 'contenedor') {
                    return { nivel: m[i].Nivel, idRef: m[i].IdVista || m[i].IdSeccion || m[i].IdGpoNoticia };
                }
            }
            return { nivel: 'raiz', idRef: null };
        },

        /**
         * RN-05 (mismas reglas que el SP):
         *   raíz    -> vista, seccion
         *   vista V -> vista, seccion de V
         *   seccion S -> grupo de S
         *   contenedor -> en cualquier nivel
         * elemento = ElementoPaleta (null para contenedores).
         */
        permitido: function (nivel, elemento) {
            if (nivel === 'contenedor') { return true; }
            var p = this.padreEfectivo();
            if (p.nivel === 'raiz') { return nivel === 'vista' || nivel === 'seccion'; }
            if (p.nivel === 'vista') {
                if (nivel === 'vista') { return true; }
                return nivel === 'seccion' && !!elemento && elemento.IdRefPadre === p.idRef;
            }
            if (p.nivel === 'seccion') {
                return nivel === 'grupo' && !!elemento && elemento.IdRefPadre === p.idRef;
            }
            return false;
        },

        /** RN-06: ¿la Vista/Sección/Grupo ya está en la página? */
        enUso: function (elemento) {
            var e = RE.estado, i, b;
            for (i = 0; i < e.bloques.length; i++) {
                b = e.bloques[i];
                if (e.tipo(b.IdTipoBloque) && e.tipo(b.IdTipoBloque).Nivel === elemento.Nivel && e.idRef(b) === elemento.IdRef) {
                    return true;
                }
            }
            // Está en otro lienzo (si estaba en este y se quitó, ya quedó libre)
            return elemento.IdBloqueUso !== null && elemento.IdBloqueUso !== undefined && !e.originales[elemento.IdBloqueUso];
        },

        /** RN-03: acomoda ancho y columna dentro de las 12 columnas. Regresa true si tuvo que corregir. */
        ajustarCuadricula: function (b) {
            var antes = b.ColumnaInicio + '|' + b.Ancho;
            b.Ancho = U.limitar(U.entero(b.Ancho, 12), 1, 12);
            b.ColumnaInicio = U.limitar(U.entero(b.ColumnaInicio, 1), 1, 12);
            if (b.ColumnaInicio + b.Ancho - 1 > 12) { b.ColumnaInicio = 13 - b.Ancho; }
            b.FilaInicio = Math.max(1, U.entero(b.FilaInicio, 1));
            return antes !== b.ColumnaInicio + '|' + b.Ancho;
        },

        /** RN-04: misma zona, misma fila y columnas cruzadas. */
        seEncima: function (a, b) {
            if (a === b || a.Zona !== b.Zona || a.FilaInicio !== b.FilaInicio) { return false; }
            var aFin = a.ColumnaInicio + a.Ancho - 1, bFin = b.ColumnaInicio + b.Ancho - 1;
            return a.ColumnaInicio <= bFin && b.ColumnaInicio <= aFin;
        },

        hayEncime: function (b) {
            var lista = RE.estado.bloques;
            for (var i = 0; i < lista.length; i++) {
                if (lista[i] !== b && lista[i].IdBloque !== b.IdBloque && this.seEncima(b, lista[i])) { return true; }
            }
            return false;
        },

        /** RN-04: recorre el bloque a la siguiente fila libre. Regresa true si se movió. */
        acomodarFila: function (b) {
            var inicial = b.FilaInicio;
            while (this.hayEncime(b)) { b.FilaInicio = b.FilaInicio + 1; }
            return b.FilaInicio !== inicial;
        }
    };
})(RadarEditor, jQuery);
