/* =====================================================================
   MÓDULO CAPTURA DINÁMICA - Listado de encuestas (cd.listado.js)
   Controla la vista Administrador.cshtml (parcial _ListadoEncuestas).
   ===================================================================== */

(function (CD) {
    'use strict';

    var util = CD.util;
    var ui = CD.ui;
    var $ = jQuery;
    var encuestas = [];
    var filtro = { texto: '', estatus: '' };

    function init() {
        enlazarEventos();
        cargar();
    }

    function cargar() {
        ui.cargando($('#cdTablaEncuestas'), 'Cargando encuestas...');
        CD.api.listarEncuestas()
            .done(function (lista) {
                encuestas = lista || [];
                render();
            })
            .fail(function (msg) {
                $('#cdTablaEncuestas').html('<div class="p-3 text-cd-red">' + util.esc(msg) + '</div>');
            });
    }

    function urlEditor(id, hash) {
        return CD.config.urls.editor + '/' + id + (hash ? '#' + hash : '');
    }

    /** Atributos de un enlace al editor (href normal + datos para abrirlo por AJAX). */
    function enlaceEditor(id, pestana) {
        return 'href="' + urlEditor(id, pestana) + '" data-cd-abrir-editor="' + id + '"' +
            (pestana ? ' data-cd-pestana="' + pestana + '"' : '');
    }

    /**
     * Abre el constructor. Si el portal definió CD.config.abrirEditor(id, pestana)
     * (por ejemplo, para cargar /CapturasDinamicas/EditorParcial por AJAX) se usa esa
     * función; si no, se navega a la página /CapturasDinamicas/Editor/{id}.
     */
    function abrirEditor(id, pestana) {
        if (typeof CD.config.abrirEditor === 'function') {
            CD.config.abrirEditor(id, pestana || null);
        } else {
            window.location.href = urlEditor(id, pestana);
        }
    }

    /** Vigencia para la tabla: "dd/mm/aaaa – dd/mm/aaaa" o "Sin vigencia". */
    function textoVigencia(e) {
        if (!e.FechaInicio && !e.FechaCierre) {
            return '<span class="text-cd-muted"><i class="bi bi-infinity me-1"></i>Sin vigencia</span>';
        }
        return (e.FechaInicio ? util.fecha(e.FechaInicio) : '…') + ' – ' + (e.FechaCierre ? util.fecha(e.FechaCierre) : '…');
    }

    function render() {
        var filas = '';
        var visibles = 0;
        var conteo = { '': encuestas.length, Borrador: 0, Publicada: 0, Cerrada: 0, Archivada: 0 };

        for (var i = 0; i < encuestas.length; i++) {
            var e = encuestas[i];
            conteo[e.Estatus] = (conteo[e.Estatus] || 0) + 1;
            if (filtro.estatus && e.Estatus !== filtro.estatus) { continue; }
            // El buscador encuentra por nombre o por Id exacto
            if (filtro.texto && e.Nombre.toLowerCase().indexOf(filtro.texto) < 0 &&
                String(e.IdEncuesta) !== filtro.texto.replace(/^\s+|\s+$/g, '')) { continue; }
            visibles++;

            var version = 'v' + e.NumeroVersionVigente;
            if (e.NumeroVersionUltima !== e.NumeroVersionVigente) {
                version += ' <span class="cd-badge cd-badge-Borrador ms-1">v' + e.NumeroVersionUltima + ' ' + e.EstatusUltimaVersion.toLowerCase() + '</span>';
            }

            filas += '<tr>' +
                '<td class="cd-col-id">' + e.IdEncuesta + '</td>' +
                '<td><a class="cd-nombre" ' + enlaceEditor(e.IdEncuesta) + '>' + util.esc(e.Nombre) + '</a>' +
                (e.Descripcion ? '<div class="small text-cd-muted">' + util.esc(e.Descripcion) + '</div>' : '') + '</td>' +
                '<td>' + ui.badgeEstatus(e.Estatus) + '</td>' +
                '<td class="text-nowrap">' + version + '</td>' +
                '<td class="text-center">' + e.TotalPreguntas + '</td>' +
                '<td class="text-center">' + e.TotalRespuestas + '</td>' +
                '<td class="small text-nowrap">' + textoVigencia(e) + '</td>' +
                '<td class="small text-cd-muted">' + util.fecha(e.FechaModificacion) + '<br>' + util.esc(e.UsuarioModifica) + '</td>' +
                '<td class="text-end text-nowrap">' +
                '<a class="btn btn-sm btn-cd-borde me-1" ' + enlaceEditor(e.IdEncuesta) + ' title="Editar"><i class="bi bi-pencil"></i></a>' +
                '<a class="btn btn-sm btn-cd-borde me-1" ' + enlaceEditor(e.IdEncuesta, 'resultados') + ' title="Resultados"><i class="bi bi-bar-chart"></i></a>' +
                (CD.config.urls.configuracionGrid
                    ? '<a class="btn btn-sm btn-cd-borde me-1" href="' + CD.config.urls.configuracionGrid + '/' + e.IdEncuesta + '" data-cd-abrir-grid="' + e.IdEncuesta + '" title="Grid y datos sensibles"><i class="bi bi-table"></i></a>'
                    : '') +
                (e.TotalRespuestas > 0 && CD.config.urls.exportarExcel
                    ? '<button type="button" class="btn btn-sm btn-cd-borde me-1" data-cd-exportar="' + e.IdEncuesta + '" title="Exportar respuestas a Excel"><i class="bi bi-file-earmark-excel"></i></button>'
                    : '') +
                '<button type="button" class="btn btn-sm btn-cd-borde me-1" data-cd-sql-encuesta="' + e.IdEncuesta + '" title="Consulta SQL para obtener las respuestas en base de datos"><i class="bi bi-database"></i></button>' +
                (e.Estatus === 'Publicada' ? '<a class="btn btn-sm btn-cd-borde" href="' + CD.config.urls.captura + '/' + e.IdEncuesta + '" target="_blank" title="Abrir captura"><i class="bi bi-box-arrow-up-right"></i></a>' : '') +
                '</td></tr>';
        }

        $('[data-cd-filtro]').each(function () {
            var est = $(this).attr('data-cd-filtro');
            $(this).toggleClass('activo', est === filtro.estatus);
            $(this).find('.cd-contador').text(conteo[est] || 0);
        });

        if (!visibles) {
            $('#cdTablaEncuestas').html('<div class="cd-vacio"><i class="bi bi-inbox"></i>No hay encuestas que coincidan.</div>');
            return;
        }

        $('#cdTablaEncuestas').html('<div class="table-responsive"><table class="table cd-tabla-encuestas align-middle">' +
            '<thead><tr><th class="cd-col-id">Id</th><th>Encuesta</th><th>Estatus</th><th>Versión</th><th class="text-center">Preguntas</th><th class="text-center">Respuestas</th>' +
            '<th>Vigencia</th><th>Última modificación</th><th></th></tr></thead><tbody>' + filas + '</tbody></table></div>');
    }

    // ------------------------------------------------------------------
    // Consulta SQL de las respuestas (botón con ícono de base de datos)
    // ------------------------------------------------------------------
    var sqlActual = { id: 0, tipo: 'detalle' };

    /** FROM común: respuestas con el texto de la pregunta, opción, fila de matriz y sub-opción (de la versión contestada). */
    var SQL_FROM =
        '  FROM portal.capturadinamica_tp_encuesta e\n' +
        '  JOIN portal.capturadinamica_tp_encuestaversion v       ON v.IdEncuesta = e.IdEncuesta\n' +
        '  JOIN portal.capturadinamica_tp_respuestaencuesta r     ON r.IdVersion = v.IdVersion\n' +
        '  JOIN portal.capturadinamica_tp_respuestapregunta rp    ON rp.IdRespuesta = r.IdRespuesta\n' +
        '  LEFT JOIN portal.capturadinamica_tp_pregunta p         ON p.IdVersion = v.IdVersion AND p.Clave = rp.ClavePregunta\n' +
        '  LEFT JOIN portal.capturadinamica_tc_tipopregunta tp    ON tp.IdTipoPregunta = p.IdTipoPregunta\n' +
        '  LEFT JOIN portal.capturadinamica_tp_preguntaopcion o   ON o.IdPregunta = p.IdPregunta AND o.Clave = rp.ClaveOpcion\n' +
        '  LEFT JOIN portal.capturadinamica_tp_preguntaopcion fila ON fila.IdPregunta = p.IdPregunta AND fila.Clave = rp.ClaveFila\n' +
        '  LEFT JOIN portal.capturadinamica_tp_preguntaopcion det ON det.IdPregunta = p.IdPregunta AND det.Clave = rp.ClaveDetalle\n' +
        '  LEFT JOIN portal.capturadinamica_tp_opciondependiente od ON od.IdPregunta = p.IdPregunta AND od.Clave = rp.ClaveOpcion\n' +
        ' WHERE e.IdEncuesta = @idEncuesta\n' +
        '   -- AND r.NumEmpleado = \'99999999\'           -- solo una persona\n' +
        '   -- AND r.FechaRespuesta >= \'2026-12-01\'      -- desde una fecha\n';

    /** Texto legible de un valor contestado (opción, "Otro", texto, número o fecha). */
    var SQL_VALOR =
        'CONCAT_WS(N\' · \',\n' +
        '           fila.Texto,\n' +
        '           COALESCE(o.Texto, od.Texto, CASE rp.ClaveOpcion WHEN \'__otro\' THEN N\'Otro\' WHEN \'__comentario\' THEN N\'Comentario\' END),\n' +
        '           det.Texto,\n' +
        '           CONVERT(NVARCHAR(10), rp.ValorFecha, 23),\n' +
        '           rp.ValorTexto,                               -- en una fecha: la hora (HH:mm)\n' +
        '           CONVERT(NVARCHAR(40), rp.ValorNumero))';

    var SQL_TIPOS = {
        detalle: {
            ayuda: 'Una fila por cada valor guardado: la selección múltiple deja una fila por opción marcada; en una matriz, FilaMatriz es el renglón y Opcion la columna. IdInterno* es el Id que pusiste a la opción en el editor.',
            cuerpo: function () {
                return 'SELECT e.IdEncuesta, e.Nombre AS Encuesta, v.NumeroVersion AS Version,\n' +
                    '       r.IdRespuesta, r.NumEmpleado, r.NombreEmpleado, r.Puesto, r.Cencos, r.FechaRespuesta,\n' +
                    '       p.Orden, p.Clave AS ClavePregunta, p.Texto AS Pregunta, tp.Nombre AS TipoPregunta,\n' +
                    '       fila.IdInterno AS IdInternoFila, fila.Texto AS FilaMatriz,\n' +
                    '       o.IdInterno AS IdInternoOpcion,\n' +
                    '       COALESCE(o.Texto, od.Texto, CASE rp.ClaveOpcion WHEN \'__otro\' THEN N\'Otro\' WHEN \'__comentario\' THEN N\'Comentario\' END) AS Opcion,\n' +
                    '       det.IdInterno AS IdInternoDetalle, det.Texto AS Detalle,\n' +
                    '       rp.ValorTexto, rp.ValorNumero, rp.ValorFecha\n' +
                    SQL_FROM +
                    ' ORDER BY r.FechaRespuesta, r.IdRespuesta, p.Orden, fila.Orden, o.Orden;';
            }
        },
        persona: {
            ayuda: 'Una fila por persona y pregunta; si la pregunta tiene varios valores (selección múltiple, matriz) se juntan separados por " | ".',
            cuerpo: function () {
                return 'SELECT r.IdRespuesta, r.NumEmpleado, r.NombreEmpleado, r.Puesto, r.Cencos, r.FechaRespuesta,\n' +
                    '       v.NumeroVersion AS Version, p.Orden, p.Texto AS Pregunta,\n' +
                    '       STRING_AGG(' + SQL_VALOR + ', N\' | \')\n' +
                    '         WITHIN GROUP (ORDER BY fila.Orden, o.Orden) AS Respuesta,\n' +
                    '       STRING_AGG(NULLIF(CONCAT_WS(N\'·\', fila.IdInterno, o.IdInterno, det.IdInterno), N\'\'), N\' | \')\n' +
                    '         WITHIN GROUP (ORDER BY fila.Orden, o.Orden) AS IdInterno      -- Id interno de las opciones elegidas\n' +
                    SQL_FROM +
                    ' GROUP BY r.IdRespuesta, r.NumEmpleado, r.NombreEmpleado, r.Puesto, r.Cencos, r.FechaRespuesta,\n' +
                    '          v.NumeroVersion, p.Orden, p.Texto\n' +
                    ' ORDER BY r.FechaRespuesta, r.IdRespuesta, p.Orden;';
            }
        },
        ultima: {
            ayuda: 'La última respuesta de cada persona (o solo de @numEmpleado), una fila por pregunta: lo mismo que muestra la pantalla UltimaRespuesta/{id}. Con campo llave es la última captura de la persona, de cualquier valor de la llave.',
            cuerpo: function () {
                return 'DECLARE @numEmpleado VARCHAR(20) = NULL;      -- NULL = la última de cada persona; o \'99999999\' para una sola\n\n' +
                    'WITH ultima AS (\n' +
                    '    SELECT r.IdRespuesta,\n' +
                    '           ROW_NUMBER() OVER (PARTITION BY r.NumEmpleado ORDER BY r.FechaRespuesta DESC, r.IdRespuesta DESC) AS n\n' +
                    '      FROM portal.capturadinamica_tp_respuestaencuesta r\n' +
                    '      JOIN portal.capturadinamica_tp_encuestaversion v ON v.IdVersion = r.IdVersion\n' +
                    '     WHERE v.IdEncuesta = @idEncuesta\n' +
                    '       AND (@numEmpleado IS NULL OR r.NumEmpleado = @numEmpleado)\n' +
                    ')\n' +
                    'SELECT r.IdRespuesta, r.NumEmpleado, r.NombreEmpleado, r.Puesto, r.Cencos, r.FechaRespuesta,\n' +
                    '       v.NumeroVersion AS Version, p.Orden, p.Clave AS ClavePregunta, p.Texto AS Pregunta,\n' +
                    '       STRING_AGG(' + SQL_VALOR + ', N\' | \')\n' +
                    '         WITHIN GROUP (ORDER BY fila.Orden, o.Orden) AS Respuesta,\n' +
                    '       STRING_AGG(NULLIF(CONCAT_WS(N\'·\', fila.IdInterno, o.IdInterno, det.IdInterno), N\'\'), N\' | \')\n' +
                    '         WITHIN GROUP (ORDER BY fila.Orden, o.Orden) AS IdInterno      -- Id interno de las opciones elegidas\n' +
                    SQL_FROM +
                    '   AND r.IdRespuesta IN (SELECT u.IdRespuesta FROM ultima u WHERE u.n = 1)\n' +
                    ' GROUP BY r.IdRespuesta, r.NumEmpleado, r.NombreEmpleado, r.Puesto, r.Cencos, r.FechaRespuesta,\n' +
                    '          v.NumeroVersion, p.Orden, p.Clave, p.Texto\n' +
                    ' ORDER BY r.NumEmpleado, p.Orden;';
            }
        },
        resumen: {
            ayuda: 'Cuántas personas eligieron cada opción de las preguntas con opciones (no incluye texto libre, números ni fechas).',
            cuerpo: function () {
                return 'SELECT p.Orden, p.Texto AS Pregunta, fila.IdInterno AS IdInternoFila, fila.Texto AS FilaMatriz,\n' +
                    '       o.IdInterno AS IdInternoOpcion, o.Texto AS Opcion,\n' +
                    '       COUNT(DISTINCT r.IdRespuesta) AS Personas\n' +
                    SQL_FROM.replace('  LEFT JOIN portal.capturadinamica_tp_preguntaopcion o ', '  JOIN portal.capturadinamica_tp_preguntaopcion o      ') +
                    ' GROUP BY p.Orden, p.Texto, fila.Orden, fila.IdInterno, fila.Texto, o.Orden, o.IdInterno, o.Texto\n' +
                    ' ORDER BY p.Orden, fila.Orden, o.Orden;';
            }
        }
    };

    function textoSql(id, tipo) {
        var enc = null;
        for (var i = 0; i < encuestas.length; i++) { if (encuestas[i].IdEncuesta === id) { enc = encuestas[i]; break; } }
        return '-- Respuestas de la encuesta ' + id + (enc ? ': ' + enc.Nombre.replace(/[\r\n]+/g, ' ') : '') + '\n' +
            '-- Las preguntas se leen de la versión que contestó cada persona (p.IdVersion = v.IdVersion).\n' +
            'DECLARE @idEncuesta INT = ' + id + ';\n\n' +
            SQL_TIPOS[tipo].cuerpo();
    }

    function pintarSql() {
        $('[data-cd-sql]').each(function () { $(this).toggleClass('activo', $(this).attr('data-cd-sql') === sqlActual.tipo); });
        $('#cdConsultaSqlAyuda').text(SQL_TIPOS[sqlActual.tipo].ayuda);
        $('#cdConsultaSqlTexto').val(textoSql(sqlActual.id, sqlActual.tipo));
    }

    function abrirSql(id) {
        var enc = null;
        for (var i = 0; i < encuestas.length; i++) { if (encuestas[i].IdEncuesta === id) { enc = encuestas[i]; break; } }
        sqlActual.id = id;
        $('#cdConsultaSqlEncuesta').text('Encuesta ' + id + (enc ? ' · ' + enc.Nombre + ' · ' + enc.TotalRespuestas + ' respuesta(s)' : '') +
            '. Copia la consulta y ejecútala en SQL Server Management Studio sobre la base del portal.');
        pintarSql();
        ui.modal('cdModalConsultaSql', 'show');
    }

    function copiarSql() {
        var texto = $('#cdConsultaSqlTexto').val();
        var listo = function () { ui.toast('Consulta copiada al portapapeles.', 'exito'); };
        if (navigator.clipboard && window.isSecureContext) {
            navigator.clipboard.writeText(texto).then(listo, function () { copiarSqlAntiguo(listo); });
        } else {
            copiarSqlAntiguo(listo);
        }
    }

    /** Sin HTTPS (intranet) navigator.clipboard no existe: selecciona el texto y usa execCommand. */
    function copiarSqlAntiguo(listo) {
        var $t = $('#cdConsultaSqlTexto');
        $t.prop('readonly', false).trigger('focus').trigger('select');
        var ok = false;
        try { ok = document.execCommand('copy'); } catch (ex) { ok = false; }
        $t.prop('readonly', true);
        if (ok) { listo(); } else { ui.toast('No se pudo copiar: el texto quedó seleccionado, usa Ctrl+C.', 'info'); }
    }

    function crear() {
        var nombre = $.trim($('#cdNuevaNombre').val());
        if (!nombre) { ui.toast('Escribe el nombre de la encuesta.', 'error'); return; }
        $('#cdBtnCrearEncuesta').prop('disabled', true);
        CD.api.crearEncuesta(nombre, $.trim($('#cdNuevaDescripcion').val()))
            .done(function (e) {
                ui.modal('cdModalNuevaEncuesta', 'hide');
                // Espera a que termine la animación del modal antes de reemplazar el contenido
                setTimeout(function () {
                    $('.modal-backdrop').remove();
                    $('body').removeClass('modal-open').css({ overflow: '', paddingRight: '' });
                    abrirEditor(e.IdEncuesta);
                }, 400);
            })
            .fail(function (msg) { ui.toast(msg, 'error'); })
            .always(function () { $('#cdBtnCrearEncuesta').prop('disabled', false); });
    }

    /**
     * Eventos con namespace ".cdListado": se quitan antes de registrarse para que,
     * si la parcial _ListadoEncuestas se carga varias veces por AJAX, no se dupliquen
     * (por ejemplo, que "Crear" no cree dos encuestas).
     */
    function enlazarEventos() {
        var $d = $(document);
        $d.off('.cdListado');
        $d.on('input.cdListado', '#cdBuscarEncuesta', function () {
            filtro.texto = this.value.toLowerCase();
            render();
        });
        $d.on('click.cdListado', '[data-cd-filtro]', function () {
            filtro.estatus = $(this).attr('data-cd-filtro');
            render();
        });
        $d.on('click.cdListado', '#cdBtnNuevaEncuesta', function () {
            $('#cdNuevaNombre, #cdNuevaDescripcion').val('');
            ui.modal('cdModalNuevaEncuesta', 'show');
            setTimeout(function () { $('#cdNuevaNombre').trigger('focus'); }, 300);
        });
        $d.on('click.cdListado', '#cdBtnCrearEncuesta', crear);
        $d.on('click.cdListado', '[data-cd-exportar]', function () {
            ui.descargar(CD.urlExcel(parseInt($(this).attr('data-cd-exportar'), 10), null));
            ui.toast('Generando el archivo de Excel (última versión con respuestas)...', 'info');
        });
        // Abrir el editor: por AJAX si el portal definió CD.config.abrirEditor; si no, enlace normal
        $d.on('click.cdListado', '[data-cd-abrir-editor]', function (e) {
            if (typeof CD.config.abrirEditor !== 'function') { return; }   // deja que el enlace navegue
            if (e.ctrlKey || e.metaKey || e.shiftKey || e.which === 2) { return; }   // abrir en otra pestaña
            e.preventDefault();
            abrirEditor(parseInt($(this).attr('data-cd-abrir-editor'), 10), $(this).attr('data-cd-pestana'));
        });
        // Configuración de grid: por AJAX si el portal definió CD.config.abrirConfiguracionGrid(id)
        $d.on('click.cdListado', '[data-cd-abrir-grid]', function (e) {
            if (typeof CD.config.abrirConfiguracionGrid !== 'function') { return; }
            if (e.ctrlKey || e.metaKey || e.shiftKey || e.which === 2) { return; }
            e.preventDefault();
            CD.config.abrirConfiguracionGrid(parseInt($(this).attr('data-cd-abrir-grid'), 10));
        });
        $d.on('click.cdListado', '[data-cd-sql-encuesta]', function () {
            abrirSql(parseInt($(this).attr('data-cd-sql-encuesta'), 10));
        });
        $d.on('click.cdListado', '[data-cd-sql]', function () {
            sqlActual.tipo = $(this).attr('data-cd-sql');
            pintarSql();
        });
        $d.on('click.cdListado', '#cdBtnCopiarSql', copiarSql);
        $d.on('keydown.cdListado', '#cdNuevaNombre', function (e) { if (e.which === 13) { crear(); } });
    }

    CD.Listado = { init: init, recargar: cargar };

})(window.CD);
