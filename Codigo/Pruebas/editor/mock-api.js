/* Servidor simulado: reemplaza RE.api.llamar con la lógica mínima de los SP. */
(function (RE, $) {
    var tipos = [
        { IdTipoBloque: 1, ClaveBloque: 'VISTA', NombreBloque: 'Vista', DescBloque: 'Apunta a una Vista', Nivel: 'vista', Icono: 'bi-window-stack', ZonaDefault: 'centro', AnchoDefault: 12, AltoDefault: null, EsLienzo: true, Posicion: 10 },
        { IdTipoBloque: 2, ClaveBloque: 'SECCION', NombreBloque: 'Sección', DescBloque: 'Apunta a una Sección', Nivel: 'seccion', Icono: 'bi-layout-text-window', ZonaDefault: 'centro', AnchoDefault: 12, AltoDefault: null, EsLienzo: true, Posicion: 20 },
        { IdTipoBloque: 3, ClaveBloque: 'GRUPO', NombreBloque: 'Grupo de noticias', DescBloque: 'Grupo', Nivel: 'grupo', Icono: 'bi-collection', ZonaDefault: 'centro', AnchoDefault: 6, AltoDefault: null, EsLienzo: false, Posicion: 30 },
        { IdTipoBloque: 4, ClaveBloque: 'CONT_FILA', NombreBloque: 'Contenedor', DescBloque: 'Caja libre', Nivel: 'contenedor', Icono: 'bi-bounding-box', ZonaDefault: 'centro', AnchoDefault: 12, AltoDefault: null, EsLienzo: true, Posicion: 40 },
        { IdTipoBloque: 5, ClaveBloque: 'CONT_ENCABEZADO', NombreBloque: 'Encabezado', DescBloque: 'Encabezado fijo', Nivel: 'contenedor', Icono: 'bi-window-desktop', ZonaDefault: 'arriba', AnchoDefault: 12, AltoDefault: 64, EsLienzo: false, Posicion: 50 },
        { IdTipoBloque: 6, ClaveBloque: 'CONT_ESPACIO', NombreBloque: 'Espaciador', DescBloque: 'Espacio', Nivel: 'contenedor', Icono: 'bi-arrows-expand', ZonaDefault: 'centro', AnchoDefault: 12, AltoDefault: 24, EsLienzo: false, Posicion: 60 }
    ];
    var vistas = [[1, 'Sucursales'], [2, 'Indicadores'], [3, 'Menus Generales'], [4, 'Vista Mis Oportunidades'], [5, 'Vista Tarjeta']];
    var secciones = [[1, 1, 'Sección General'], [2, 2, 'Indicadores'], [3, 3, 'Centro de Herramientas'], [4, 3, 'Accesos Rápidos'],
        [5, 4, 'Ops - KPIs Botonera'], [6, 4, 'Ops - Tabs Kpis'], [7, 4, 'Ops - Tabla Dinamica'], [8, 4, 'Ops - Periodo y Botonera'],
        [9, 5, 'Ops - Tabs Tarjeta'], [10, 5, 'Ops - IA Tarjeta'], [11, 5, 'Ops - Ofertas Tarjeta'], [12, 5, 'Ops - Adicional Tarjeta']];
    var grupos = [[1, 1, 'Grupo General'], [2, 2, 'KPIs Sucursal'], [5, 5, 'Ops - KPIs Botonera'], [6, 6, 'Ops - Tabs Kpi Btn1']];

    var db = { bloques: [], conexiones: [], versiones: [], sigId: 100, pagina: { IdPagina: 7, NombrePagina: 'Portal Sucursal · Gerente de Plaza', IdOrigen: 1, CvePuesto: 200103, Columnas: 12, Estado: 'Borrador', NumVersionPublicada: null, FecAct: '/Date(' + (new Date()).getTime() + ')/' } };
    window.MOCK_DB = db;
    window.MOCK_LLAMADAS = [];

    function nombreVista(id) { for (var i = 0; i < vistas.length; i++) { if (vistas[i][0] === id) { return vistas[i][1]; } } return null; }
    function seccion(id) { for (var i = 0; i < secciones.length; i++) { if (secciones[i][0] === id) { return secciones[i]; } } return null; }
    function grupo(id) { for (var i = 0; i < grupos.length; i++) { if (grupos[i][0] === id) { return grupos[i]; } } return null; }
    function tipo(id) { for (var i = 0; i < tipos.length; i++) { if (tipos[i].IdTipoBloque === id) { return tipos[i]; } } return null; }
    function bloque(id) { for (var i = 0; i < db.bloques.length; i++) { if (db.bloques[i].IdBloque === id) { return db.bloques[i]; } } return null; }
    function uso(campo, id) { for (var i = 0; i < db.bloques.length; i++) { if (db.bloques[i][campo] === id) { return db.bloques[i].IdBloque; } } return null; }
    function descendientes(id) {
        var n = 0;
        for (var i = 0; i < db.bloques.length; i++) { if (db.bloques[i].IdBloquePadre === id) { n += 1 + descendientes(db.bloques[i].IdBloque); } }
        return n;
    }
    function nombreRef(b) {
        if (b.IdVista) { return nombreVista(b.IdVista); }
        if (b.IdSeccion) { return seccion(b.IdSeccion)[2]; }
        if (b.IdGpoNoticia) { return grupo(b.IdGpoNoticia)[2]; }
        return tipo(b.IdTipoBloque).NombreBloque;
    }
    function quitarRecursivo(id) {
        for (var i = db.bloques.length - 1; i >= 0; i--) {
            if (db.bloques[i] && db.bloques[i].IdBloquePadre === id) { quitarRecursivo(db.bloques[i].IdBloque); }
        }
        for (var j = db.bloques.length - 1; j >= 0; j--) { if (db.bloques[j].IdBloque === id) { db.bloques.splice(j, 1); } }
        for (var k = db.conexiones.length - 1; k >= 0; k--) {
            if (db.conexiones[k].Origen === id || db.conexiones[k].Destino === id) { db.conexiones.splice(k, 1); }
        }
    }

    var servidor = {
        Paleta: function () {
            var el = [], i;
            for (i = 0; i < vistas.length; i++) { el.push({ Nivel: 'vista', IdRef: vistas[i][0], IdRefPadre: null, Nombre: vistas[i][1], Descripcion: null, NombrePadre: null, Posicion: 0, Vigente: true, IdBloqueUso: uso('IdVista', vistas[i][0]) }); }
            for (i = 0; i < secciones.length; i++) { el.push({ Nivel: 'seccion', IdRef: secciones[i][0], IdRefPadre: secciones[i][1], Nombre: secciones[i][2], Descripcion: null, NombrePadre: nombreVista(secciones[i][1]), Posicion: 0, Vigente: secciones[i][0] !== 12, IdBloqueUso: uso('IdSeccion', secciones[i][0]) }); }
            for (i = 0; i < grupos.length; i++) { el.push({ Nivel: 'grupo', IdRef: grupos[i][0], IdRefPadre: grupos[i][1], Nombre: grupos[i][2], Descripcion: null, NombrePadre: seccion(grupos[i][1])[2], Posicion: 0, Vigente: true, IdBloqueUso: uso('IdGpoNoticia', grupos[i][0]) }); }
            return { Ok: true, Datos: { Tipos: tipos, Elementos: el } };
        },
        CargarLienzo: function (d) {
            var padre = d.idPadre === undefined ? null : d.idPadre, bl = [], ids = {}, i, b;
            for (i = 0; i < db.bloques.length; i++) {
                b = db.bloques[i];
                if (b.IdBloquePadre === padre) {
                    var c = $.extend({}, b);
                    var t = tipo(b.IdTipoBloque);
                    c.Nivel = t.Nivel; c.ClaveBloque = t.ClaveBloque; c.Icono = t.Icono;
                    c.NombreReferencia = nombreRef(b); c.NumDescendientes = descendientes(b.IdBloque);
                    bl.push(c); ids[b.IdBloque] = true;
                }
            }
            var con = [];
            for (i = 0; i < db.conexiones.length; i++) {
                if (ids[db.conexiones[i].Origen] && ids[db.conexiones[i].Destino]) { con.push($.extend({}, db.conexiones[i])); }
            }
            var migas = [], p = padre;
            while (p !== null) {
                b = bloque(p);
                migas.unshift({ IdBloque: b.IdBloque, Titulo: b.Titulo || nombreRef(b), Nivel: tipo(b.IdTipoBloque).Nivel, IdVista: b.IdVista, IdSeccion: b.IdSeccion, IdGpoNoticia: b.IdGpoNoticia });
                p = b.IdBloquePadre;
            }
            return { Ok: true, Datos: { Pagina: $.extend({}, db.pagina), Bloques: bl, Conexiones: con, Migas: migas } };
        },
        GuardarLienzo: function (d) {
            if (d.Bloques.length > 20) { return { Ok: false, Codigo: 50010, Mensaje: 'Este lienzo ya tiene 20 bloques.' }; }
            var padre = d.IdPadre === undefined ? null : d.IdPadre, vienen = {}, mapa = {}, i, b, quitados = 0;
            for (i = 0; i < d.Bloques.length; i++) { vienen[d.Bloques[i].IdBloque] = true; }
            for (i = db.bloques.length - 1; i >= 0; i--) {
                b = db.bloques[i];
                if (b && b.IdBloquePadre === padre && !vienen[b.IdBloque]) { quitados += 1 + descendientes(b.IdBloque); quitarRecursivo(b.IdBloque); }
            }
            for (i = 0; i < d.Bloques.length; i++) {
                var n = d.Bloques[i];
                var reg = { IdBloquePadre: padre, IdTipoBloque: n.IdTipoBloque, IdVista: n.IdVista, IdSeccion: n.IdSeccion, IdGpoNoticia: n.IdGpoNoticia,
                    Titulo: n.Titulo, Zona: n.Zona, ColumnaInicio: n.ColumnaInicio, FilaInicio: n.FilaInicio, Ancho: n.Ancho, AltoPx: n.AltoPx,
                    Orden: n.Orden, EsLienzo: n.EsLienzo, OcultoMovil: n.OcultoMovil, ColorBorder: n.ColorBorder, ColorBackground: n.ColorBackground };
                if (n.IdBloque > 0) { $.extend(bloque(n.IdBloque), reg); }
                else { reg.IdBloque = db.sigId++; mapa[String(n.IdBloque)] = reg.IdBloque; db.bloques.push(reg); }
            }
            function real(id) { return id > 0 ? id : mapa[String(id)]; }
            var enLienzo = {};
            for (i = 0; i < d.Bloques.length; i++) { enLienzo[real(d.Bloques[i].IdBloque)] = true; }
            for (i = db.conexiones.length - 1; i >= 0; i--) {
                if (enLienzo[db.conexiones[i].Origen] || enLienzo[db.conexiones[i].Destino]) { db.conexiones.splice(i, 1); }
            }
            for (i = 0; i < d.Conexiones.length; i++) {
                db.conexiones.push({ IdConexion: db.sigId++, Origen: real(d.Conexiones[i].Origen), Destino: real(d.Conexiones[i].Destino), Etiqueta: d.Conexiones[i].Etiqueta, Orden: i + 1 });
            }
            return { Ok: true, Mensaje: 'Cambios guardados.', Datos: { Ok: true, Mensaje: 'Cambios guardados.', FecAct: '/Date(' + (new Date()).getTime() + ')/', BloquesQuitados: quitados, Ids: mapa } };
        },
        Renovar: function () { return { Ok: true, Mensaje: 'ok', Datos: {} }; },
        Publicar: function (d) {
            if (d.comentario === 'vencida') {
                return { Ok: false, Mensaje: 'No se puede publicar: hay bloques con referencia vencida o inactiva.',
                    Datos: { Ok: false, Errores: [{ IdBloque: 1, Titulo: 'Ops - Adicional Tarjeta', Nivel: 'seccion', Motivo: 'La referencia está fuera de vigencia.' }] } };
            }
            var n = db.versiones.length + 1;
            for (var i = 0; i < db.versiones.length; i++) { db.versiones[i].EsPublicada = false; }
            db.versiones.unshift({ IdVersion: n, NumVersion: n, FecCrea: '/Date(' + (new Date()).getTime() + ')/', UsrCrea: 'admin', Comentario: d.comentario, EsPublicada: true, TotalBloques: db.bloques.length });
            db.pagina.Estado = 'Publicada'; db.pagina.NumVersionPublicada = n;
            return { Ok: true, Mensaje: 'Diseño publicado (versión ' + n + ').', Datos: { Ok: true, NumVersion: n, Mensaje: 'Diseño publicado (versión ' + n + ').', Errores: [] } };
        },
        // P8 · resumen antes de publicar (población, cambios y conflictos)
        ResumenPublicacion: function () {
            return { Ok: true, Datos: {
                IdPagina: 7, VersionPublicada: db.pagina.NumVersionPublicada || null, PuedePublicar: true,
                CambiosDiseno: [{ Tipo: 'agregado', Nombre: 'Sección «Ops - Adicional Tarjeta»', Detalle: 'centro, fila 1, columna 1, ancho 12' }],
                CambiosContenido: [], Conflictos: [], ConflictosConContenido: [],
                Poblacion: { IdPagina: 7, NombrePagina: 'Portal Sucursal', Estructura: 'Sucursales', Puesto: 'Gerente', Origen: 'RADAR',
                    Personas: 2, YaLaVen: 0, SinPaginaHoy: 0, PorPuesto: [{ Nombre: 'Gerente', Detalle: 'Sucursales', Personas: 2 }],
                    VienenDe: [{ Nombre: 'Página general', Personas: 2 }], Muestra: [{ Registro: 55555555, Nombre: 'Juan López' }] }
            } };
        },
        RevisarVersion: function (d) { return { Ok: true, Datos: { NumVersion: d.numVersion, TieneFoto: true, Conflictos: [], Cambios: [] } }; },        Versiones: function () { return { Ok: true, Datos: db.versiones }; },
        Restaurar: function (d) { return { Ok: true, Mensaje: 'Versión ' + d.numVersion + ' cargada como borrador.' }; }
    };

    RE.api.llamar = function (accion, verbo, datos, alExito, alError) {
        window.MOCK_LLAMADAS.push(accion);
        // ida y vuelta por JSON, como en el servidor real
        var entrada = datos ? JSON.parse(JSON.stringify(datos)) : {};
        window.setTimeout(function () {
            var resp = servidor[accion] ? servidor[accion](entrada) : { Ok: false, Mensaje: 'Acción no simulada: ' + accion };
            resp = JSON.parse(JSON.stringify(resp));
            if (resp.Ok) { if (alExito) { alExito(resp.Datos, resp); } }
            else { RE.api.fallo(resp, alError); }
        }, 5);
    };
    RE.api.liberarAlSalir = function () { };
})(RadarEditor, jQuery);
