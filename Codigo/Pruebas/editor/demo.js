/* Modo demo: precarga la distribución del mock para tomar capturas. */
(function () {
    var q = window.location.search;
    if (q.indexOf('demo') < 0) { return; }
    var db = window.MOCK_DB;
    function b(id, padre, tipo, ref, zona, col, fila, ancho, extra) {
        var o = { IdBloque: id, IdBloquePadre: padre, IdTipoBloque: tipo, IdVista: null, IdSeccion: null, IdGpoNoticia: null, Titulo: null,
            Zona: zona, ColumnaInicio: col, FilaInicio: fila, Ancho: ancho, AltoPx: null, Orden: id, EsLienzo: tipo === 1, OcultoMovil: false, ColorBorder: null, ColorBackground: null };
        if (tipo === 1) { o.IdVista = ref; }
        if (tipo === 2) { o.IdSeccion = ref; }
        for (var k in extra) { if (extra.hasOwnProperty(k)) { o[k] = extra[k]; } }
        db.bloques.push(o);
    }
    b(1, null, 5, null, 'arriba', 1, 1, 12, { Titulo: 'Encabezado', AltoPx: 64 });
    b(2, null, 2, 2, 'arriba', 1, 2, 12, { Titulo: 'Franja de KPIs' });
    b(3, null, 2, 3, 'centro', 1, 1, 12);
    b(4, null, 2, 4, 'centro', 1, 2, 12);
    b(5, null, 1, 4, 'centro', 1, 3, 12, { Titulo: 'Mis oportunidades' });
    b(6, 5, 2, 5, 'centro', 1, 1, 7, { Titulo: 'KPIs semana' });
    b(7, 5, 2, 8, 'centro', 8, 1, 5);
    b(8, 5, 2, 6, 'centro', 1, 2, 7);
    b(9, 5, 2, 7, 'centro', 1, 3, 7);
    b(10, 5, 1, 5, 'centro', 8, 2, 5, { AltoPx: 170 });
    db.conexiones.push({ IdConexion: 1, Origen: 6, Destino: 8, Etiqueta: 'botón KPI → tabs', Orden: 1 });
    db.pagina.Estado = 'Publicada';
    db.pagina.NumVersionPublicada = 3;

    if (q.indexOf('demo-hijo') >= 0) {
        jQuery(function () {
            window.setTimeout(function () {
                RadarEditor.editor.abrirLienzo(5);
                window.setTimeout(function () {
                    RadarEditor.lienzo.seleccionar({ tipo: 'bloque', id: 6 });
                }, 300);
            }, 500);
        });
    }
})();
