using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Text;

namespace Solution_Radar.Models.ModuloDinamico
{
    // =====================================================================
    //  EXPORTACIÓN A EXCEL (.xlsx) de las respuestas de una versión.
    //
    //  Se genera el archivo Office Open XML directamente (un .xlsx es un ZIP
    //  con archivos XML), sin paquetes NuGet. Solo requiere la referencia
    //  System.IO.Compression (incluida en .NET Framework 4.5+).
    //
    //  Hojas:
    //    Respuestas -> una fila por persona, una columna por pregunta
    //    Resumen    -> datos generales + conteo y porcentaje por opción
    // =====================================================================

    /// <summary>Lo necesario para exportar una versión.</summary>
    public class DatosExportacion
    {
        public EncuestaEditor Definicion { get; set; }
        public List<RespuestaEncuesta> Respuestas { get; set; }
        public ResultadosEncuesta Resultados { get; set; }
    }

    public static class CapturaDinamicaExcel
    {
        // Estilos (índices de cellXfs en styles.xml)
        private const int EstNormal = 0;
        private const int EstEncabezado = 1;
        private const int EstNegrita = 2;
        private const int EstPorcentaje = 3;
        private const int EstAjustado = 4;

        /// <summary>Nombre de archivo sugerido: Encuesta_1_Experiencia_con_campanas_v1_20261118.xlsx</summary>
        public static string NombreArchivo(DatosExportacion d)
        {
            var nombre = new StringBuilder();
            foreach (char ch in (d.Definicion.Nombre ?? "Encuesta").Normalize(NormalizationForm.FormD))
            {
                if (CharUnicodeInfo.GetUnicodeCategory(ch) == UnicodeCategory.NonSpacingMark) { continue; }
                nombre.Append(char.IsLetterOrDigit(ch) ? ch : '_');
            }
            string limpio = nombre.ToString().Trim('_');
            while (limpio.Contains("__")) { limpio = limpio.Replace("__", "_"); }
            if (limpio.Length > 40) { limpio = limpio.Substring(0, 40).Trim('_'); }
            return "Encuesta_" + d.Definicion.IdEncuesta + "_" + limpio + "_v" + d.Definicion.NumeroVersion + "_" +
                   DateTime.Now.ToString("yyyyMMdd", CultureInfo.InvariantCulture) + ".xlsx";
        }

        public static byte[] Generar(DatosExportacion d)
        {
            var hojas = new List<Hoja> { HojaRespuestas(d), HojaResumen(d) };
            return EscribirXlsx(hojas);
        }

        // ==================================================================
        //  HOJA "Respuestas"
        // ==================================================================
        private class Columna
        {
            public string Encabezado;
            public double Ancho;
            public Func<RespuestaEncuesta, Celda> Valor;
        }

        private static Hoja HojaRespuestas(DatosExportacion d)
        {
            var def = d.Definicion;
            bool anonima = def.Publicacion != null && def.Publicacion.Anonima;
            var llave = CampoLlave.Obtener(def);
            var columnas = new List<Columna>();

            columnas.Add(new Columna { Encabezado = "Id respuesta", Ancho = 12, Valor = r => Celda.N(r.IdRespuesta) });
            columnas.Add(new Columna { Encabezado = "Fecha de respuesta", Ancho = 18, Valor = r => Celda.T(FechaTexto(r.FechaRespuesta)) });
            if (!anonima)
            {
                columnas.Add(new Columna { Encabezado = "Núm. empleado", Ancho = 14, Valor = r => Celda.T(r.NumEmpleado) });
                columnas.Add(new Columna { Encabezado = "Nombre", Ancho = 28, Valor = r => Celda.T(r.NombreEmpleado) });
            }
            if (llave != null)
            {
                // La última captura de cada valor de la llave es la que cuenta en resultados
                var ultimas = new HashSet<int>(d.Respuestas
                    .Where(r => CampoLlave.Valor(r, llave.Clave) != null)
                    .GroupBy(r => CampoLlave.Valor(r, llave.Clave))
                    .Select(g => g.Max(r => r.IdRespuesta)));
                columnas.Add(new Columna { Encabezado = "Última captura del registro", Ancho = 14,
                    Valor = r => Celda.T(ultimas.Contains(r.IdRespuesta) ? "Sí" : "No") });
            }

            var ordenadas = def.Preguntas.OrderBy(x => x.Orden).ToList();
            var numeros = NumeracionCapturaDinamica.Calcular(ordenadas);
            foreach (var p in ordenadas)
            {
                if (p.Tipo == CatalogoCapturaDinamica.TipoSeccion) { continue; }   // la sección no tiene respuesta
                var preg = p;
                string titulo = "P" + numeros[p.Clave] + ". " + (p.Texto ?? "");
                switch (p.Tipo)
                {
                    case CatalogoCapturaDinamica.TipoMatriz:
                        foreach (var fila in p.Filas)
                        {
                            var f = fila;
                            columnas.Add(new Columna { Encabezado = titulo + " · " + f.Texto, Ancho = 18,
                                Valor = r => Celda.T(TextoOpcion(preg.Columnas, Filas(r, preg).Where(x => x.ClaveFila == f.Clave).Select(x => x.ClaveOpcion).FirstOrDefault())) });
                            // Id interno: fila · columna elegida
                            if (TieneIdInterno(p.Filas) || TieneIdInterno(p.Columnas))
                            {
                                columnas.Add(new Columna { Encabezado = titulo + " · " + f.Texto + " · Id interno", Ancho = 14,
                                    Valor = r => Celda.T(UnirIds(f.IdInterno, IdOpcion(preg.Columnas,
                                        Filas(r, preg).Where(x => x.ClaveFila == f.Clave).Select(x => x.ClaveOpcion).FirstOrDefault()))) });
                            }
                        }
                        break;

                    case CatalogoCapturaDinamica.TipoDependiente:
                        foreach (var nivel in p.Niveles.OrderBy(n => n.Nivel))
                        {
                            var nv = nivel;
                            columnas.Add(new Columna { Encabezado = titulo + " · " + nv.Nombre, Ancho = 24,
                                Valor = r => Celda.T(string.Join("; ", Filas(r, preg)
                                    .Select(x => preg.OpcionesDependientes.FirstOrDefault(o => o.Clave == x.ClaveOpcion))
                                    .Where(o => o != null && o.Nivel == nv.Nivel)
                                    .Select(o => o.Texto))) });
                        }
                        break;

                    default:
                        columnas.Add(new Columna { Encabezado = titulo, Ancho = AnchoPorTipo(p.Tipo), Valor = r => ValorPregunta(preg, Filas(r, preg)) });
                        // Id interno de las opciones elegidas (y de la sub-opción del dato adicional tipo lista)
                        if (TieneIdInterno(p.Opciones))
                        {
                            columnas.Add(new Columna { Encabezado = titulo + " · Id interno", Ancho = 16, Valor = r => IdsElegidos(preg, Filas(r, preg)) });
                        }
                        break;
                }
                if (p.PermitirComentario)
                {
                    columnas.Add(new Columna { Encabezado = titulo + " · Comentario", Ancho = 34,
                        Valor = r => Celda.T(Filas(r, preg).Where(x => x.ClaveOpcion == CatalogoCapturaDinamica.ClaveComentario)
                                                          .Select(x => x.ValorTexto).FirstOrDefault(), EstAjustado) });
                }
            }

            var hoja = new Hoja { Nombre = "Respuestas", CongelarEncabezado = true, Filtro = true };
            hoja.Anchos = columnas.Select(c => c.Ancho).ToList();
            hoja.Filas.Add(columnas.Select(c => Celda.T(c.Encabezado, EstEncabezado)).ToList());
            foreach (var r in d.Respuestas.OrderBy(x => x.IdRespuesta))
            {
                var resp = r;
                hoja.Filas.Add(columnas.Select(c => c.Valor(resp)).ToList());
            }
            return hoja;
        }

        private static IEnumerable<RespuestaPregunta> Filas(RespuestaEncuesta r, Pregunta p)
        {
            return (r.Respuestas ?? new List<RespuestaPregunta>()).Where(x => x.ClavePregunta == p.Clave);
        }

        private static Celda ValorPregunta(Pregunta p, IEnumerable<RespuestaPregunta> filas)
        {
            // El comentario libre va en su propia columna
            var lista = filas.Where(x => x.ClaveOpcion != CatalogoCapturaDinamica.ClaveComentario).ToList();
            if (lista.Count == 0) { return Celda.T(null); }
            switch (p.Tipo)
            {
                case CatalogoCapturaDinamica.TipoUnica:
                case CatalogoCapturaDinamica.TipoDesplegable:
                case CatalogoCapturaDinamica.TipoSiNo:
                case CatalogoCapturaDinamica.TipoMultiple:
                    // "Créditos sin garantía: Nómina; Revolvente: Oro"  /  "Correo electrónico: ana@correo.com"
                    return Celda.T(string.Join("; ", lista.Select(x => TextoConDetalle(p, x))));
                case CatalogoCapturaDinamica.TipoNumero:
                case CatalogoCapturaDinamica.TipoEscala:
                    return lista[0].ValorNumero.HasValue ? Celda.N(lista[0].ValorNumero.Value) : Celda.T(null);
                case CatalogoCapturaDinamica.TipoFecha:
                    return Celda.T(FechaTexto(lista[0].ValorFecha) + (string.IsNullOrEmpty(lista[0].ValorTexto) ? "" : " " + lista[0].ValorTexto));
                default:
                    return Celda.T(lista[0].ValorTexto, EstAjustado);
            }
        }

        private static double AnchoPorTipo(string tipo)
        {
            if (tipo == CatalogoCapturaDinamica.TipoTexto) { return 45; }
            if (tipo == CatalogoCapturaDinamica.TipoMultiple) { return 34; }
            if (tipo == CatalogoCapturaDinamica.TipoNumero || tipo == CatalogoCapturaDinamica.TipoEscala) { return 12; }
            return 22;
        }

        /// <summary>Texto de la opción elegida más su dato adicional (si tiene).</summary>
        internal static string TextoConDetalle(Pregunta p, RespuestaPregunta x)
        {
            if (x.ClaveOpcion == CatalogoCapturaDinamica.ClaveOtro) { return "Otro: " + x.ValorTexto; }
            var o = (p.Opciones ?? new List<OpcionPregunta>()).FirstOrDefault(op => op.Clave == x.ClaveOpcion);
            if (o == null) { return x.ClaveOpcion; }
            string detalle = null;
            if (o.Detalle == CatalogoCapturaDinamica.DetalleLista) { detalle = TextoOpcion(o.DetalleOpciones, x.ClaveDetalle); }
            else if (o.Detalle == CatalogoCapturaDinamica.DetalleTexto) { detalle = x.ValorTexto; }
            return string.IsNullOrEmpty(detalle) ? o.Texto : o.Texto + ": " + detalle;
        }

        // ---- Id interno de las opciones (lo define el administrador para otras aplicaciones) ----

        /// <summary>¿Alguna opción (o sub-opción del dato adicional) tiene Id interno?</summary>
        private static bool TieneIdInterno(List<OpcionPregunta> opciones)
        {
            return (opciones ?? new List<OpcionPregunta>()).Any(o => !string.IsNullOrWhiteSpace(o.IdInterno) ||
                (o.DetalleOpciones ?? new List<OpcionPregunta>()).Any(s => !string.IsNullOrWhiteSpace(s.IdInterno)));
        }

        private static string IdOpcion(List<OpcionPregunta> opciones, string clave)
        {
            if (string.IsNullOrEmpty(clave)) { return null; }
            var o = (opciones ?? new List<OpcionPregunta>()).FirstOrDefault(x => x.Clave == clave);
            return o == null ? null : o.IdInterno;
        }

        /// <summary>Une Id no vacíos con "·" (opción·sub-opción o fila·columna); null si no hay ninguno.</summary>
        private static string UnirIds(params string[] ids)
        {
            var v = ids.Where(s => !string.IsNullOrWhiteSpace(s)).ToList();
            return v.Count == 0 ? null : string.Join("·", v);
        }

        /// <summary>Id interno de las opciones elegidas en una pregunta con opciones, separados por "; ".</summary>
        private static Celda IdsElegidos(Pregunta p, IEnumerable<RespuestaPregunta> filas)
        {
            var ids = filas.Where(x => x.ClaveOpcion != CatalogoCapturaDinamica.ClaveComentario && x.ClaveOpcion != CatalogoCapturaDinamica.ClaveOtro)
                .Select(x =>
                {
                    var o = (p.Opciones ?? new List<OpcionPregunta>()).FirstOrDefault(op => op.Clave == x.ClaveOpcion);
                    return o == null ? null : UnirIds(o.IdInterno, IdOpcion(o.DetalleOpciones, x.ClaveDetalle));
                })
                .Where(s => s != null).ToList();
            return Celda.T(ids.Count == 0 ? null : string.Join("; ", ids));
        }

        internal static string TextoOpcion(List<OpcionPregunta> opciones, string clave)
        {
            if (string.IsNullOrEmpty(clave)) { return null; }
            var o = (opciones ?? new List<OpcionPregunta>()).FirstOrDefault(x => x.Clave == clave);
            return o != null ? o.Texto : clave;
        }

        // ==================================================================
        //  HOJA "Resumen"
        // ==================================================================
        private static Hoja HojaResumen(DatosExportacion d)
        {
            var res = d.Resultados;
            var pub = d.Definicion.Publicacion ?? new PublicacionConfig();
            var hoja = new Hoja { Nombre = "Resumen" };
            // Columna "Id interno" (al final) solo si alguna opción de la encuesta lo tiene
            var defPorClave = new Dictionary<string, Pregunta>();
            foreach (var dq in d.Definicion.Preguntas ?? new List<Pregunta>()) { if (dq.Clave != null) { defPorClave[dq.Clave] = dq; } }
            bool conIds = defPorClave.Values.Any(x => TieneIdInterno(x.Opciones) || TieneIdInterno(x.Filas) || TieneIdInterno(x.Columnas));
            hoja.Anchos = conIds ? new List<double> { 55, 40, 12, 12, 16 } : new List<double> { 55, 40, 12, 12 };

            Action<string, Celda> dato = (etiqueta, valor) => hoja.Filas.Add(new List<Celda> { Celda.T(etiqueta, EstNegrita), valor });

            dato("Encuesta", Celda.T(res.Nombre));
            dato("Versión", Celda.N(res.NumeroVersion));
            dato("Vigencia", Celda.T(string.IsNullOrEmpty(pub.FechaInicio) && string.IsNullOrEmpty(pub.FechaCierre)
                ? "Sin vigencia"
                : FechaTexto(pub.FechaInicio) + " – " + FechaTexto(pub.FechaCierre)));
            dato("Respuestas", Celda.N(res.TotalRespuestas));
            if (res.ConCampoLlave)
            {
                dato("Capturas totales", Celda.N(res.CapturasTotales));
                dato("Nota", Celda.T("Encuesta con campo llave (" + res.TextoCampoLlave + "): el resumen cuenta solo la última captura de cada valor."));
            }
            if (res.PoblacionObjetivo > 0)
            {
                dato("Población objetivo", Celda.N(res.PoblacionObjetivo));
                dato("Tasa de respuesta", Celda.P(res.TasaRespuesta / 100m));
            }
            dato("Anónima", Celda.T(pub.Anonima ? "Sí" : "No"));
            dato("Exportado", Celda.T(DateTime.Now.ToString("dd/MM/yyyy HH:mm", CultureInfo.InvariantCulture)));
            hoja.Filas.Add(new List<Celda>());

            var encabezados = new List<Celda> { Celda.T("Pregunta", EstEncabezado), Celda.T("Opción", EstEncabezado),
                                                Celda.T("Conteo", EstEncabezado), Celda.T("Porcentaje", EstEncabezado) };
            if (conIds) { encabezados.Add(Celda.T("Id interno", EstEncabezado)); }
            hoja.Filas.Add(encabezados);

            foreach (var p in res.Preguntas)
            {
                if (p.Tipo == CatalogoCapturaDinamica.TipoSeccion)
                {
                    hoja.Filas.Add(new List<Celda> { Celda.T("Sección " + p.Numero + ". " + p.Texto, EstNegrita) });
                    continue;
                }
                string titulo = "P" + p.Numero + ". " + p.Texto;
                bool primera = true;
                Pregunta dp;
                defPorClave.TryGetValue(p.Clave ?? "", out dp);
                string idActual = null;   // Id interno del renglón que se agrega (cada caso lo pone antes de llamar a fila)
                Action<string, Celda, Celda> fila = (opcion, conteo, pct) =>
                {
                    var celdas = new List<Celda> { primera ? Celda.T(titulo, EstNegrita) : Celda.T(null), Celda.T(opcion), conteo, pct };
                    if (conIds) { celdas.Add(Celda.T(idActual)); }
                    hoja.Filas.Add(celdas);
                    primera = false;
                    idActual = null;
                };

                switch (p.Tipo)
                {
                    case CatalogoCapturaDinamica.TipoTexto:
                        fila("Respuestas de texto (ver hoja Respuestas)", Celda.N(p.TotalRespondieron), Celda.T(null));
                        break;
                    case CatalogoCapturaDinamica.TipoMatriz:
                        for (int fi = 0; fi < p.Filas.Count; fi++)
                        {
                            var f = p.Filas[fi];
                            // Las filas del resultado van en el mismo orden que en la definición
                            string idFila = dp != null && dp.Filas != null && fi < dp.Filas.Count ? dp.Filas[fi].IdInterno : null;
                            foreach (var c in f.Celdas)
                            {
                                idActual = UnirIds(idFila, dp == null ? null : IdOpcion(dp.Columnas, c.Clave));
                                fila(f.Texto + " › " + c.Texto, Celda.N(c.Conteo), Celda.P(c.Porcentaje / 100m));
                            }
                        }
                        break;
                    case CatalogoCapturaDinamica.TipoDependiente:
                        foreach (var n in p.Niveles)
                        {
                            foreach (var o in n.Opciones) { fila(n.Nombre + ": " + o.Texto, Celda.N(o.Conteo), Celda.P(o.Porcentaje / 100m)); }
                        }
                        break;
                    default:
                        foreach (var o in p.Opciones)
                        {
                            var defOp = dp == null ? null : (dp.Opciones ?? new List<OpcionPregunta>()).FirstOrDefault(x => x.Clave == o.Clave);
                            idActual = defOp == null ? null : defOp.IdInterno;
                            fila(o.Texto, Celda.N(o.Conteo), Celda.P(o.Porcentaje / 100m));
                            // Dato adicional tipo lista: desglose (% sobre quienes eligieron la opción)
                            if (o.Detalles != null)
                            {
                                foreach (var dt in o.Detalles)
                                {
                                    idActual = defOp == null ? null : UnirIds(defOp.IdInterno, IdOpcion(defOp.DetalleOpciones, dt.Clave));
                                    fila("      › " + dt.Texto, Celda.N(dt.Conteo), Celda.P(dt.Porcentaje / 100m));
                                }
                            }
                        }
                        break;
                }
                if (p.Numerico != null)
                {
                    fila("Promedio", Celda.N(p.Numerico.Promedio), Celda.T(null));
                    fila("Mínimo", Celda.N(p.Numerico.Minimo), Celda.T(null));
                    fila("Máximo", Celda.N(p.Numerico.Maximo), Celda.T(null));
                }
                if (primera) { fila("Sin respuestas", Celda.N(0), Celda.T(null)); }
            }
            return hoja;
        }

        internal static string FechaTexto(string iso)
        {
            if (string.IsNullOrEmpty(iso)) { return ""; }
            DateTime f;
            string[] formatos = { "yyyy-MM-dd HH:mm", "yyyy-MM-dd" };
            if (DateTime.TryParseExact(iso, formatos, CultureInfo.InvariantCulture, DateTimeStyles.None, out f))
            {
                return iso.Length > 10 ? f.ToString("dd/MM/yyyy HH:mm", CultureInfo.InvariantCulture) : f.ToString("dd/MM/yyyy", CultureInfo.InvariantCulture);
            }
            return iso;
        }

        // ==================================================================
        //  ESCRITOR MÍNIMO DE .XLSX (Office Open XML)
        // ==================================================================
        private class Hoja
        {
            public string Nombre;
            public bool CongelarEncabezado;
            public bool Filtro;
            public List<double> Anchos = new List<double>();
            public List<List<Celda>> Filas = new List<List<Celda>>();
        }

        private class Celda
        {
            public string Texto;
            public decimal? Numero;
            public int Estilo;

            public static Celda T(string texto) { return new Celda { Texto = texto, Estilo = EstNormal }; }
            public static Celda T(string texto, int estilo) { return new Celda { Texto = texto, Estilo = estilo }; }
            public static Celda N(decimal numero) { return new Celda { Numero = numero, Estilo = EstNormal }; }
            public static Celda P(decimal fraccion) { return new Celda { Numero = fraccion, Estilo = EstPorcentaje }; }
        }

        private const string NsMain = "http://schemas.openxmlformats.org/spreadsheetml/2006/main";
        private const string NsRel = "http://schemas.openxmlformats.org/officeDocument/2006/relationships";
        private const string NsPkgRel = "http://schemas.openxmlformats.org/package/2006/relationships";

        private static byte[] EscribirXlsx(List<Hoja> hojas)
        {
            using (var ms = new MemoryStream())
            {
                using (var zip = new ZipArchive(ms, ZipArchiveMode.Create, true))
                {
                    var ct = new StringBuilder();
                    ct.Append("<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>");
                    ct.Append("<Types xmlns=\"http://schemas.openxmlformats.org/package/2006/content-types\">");
                    ct.Append("<Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/>");
                    ct.Append("<Default Extension=\"xml\" ContentType=\"application/xml\"/>");
                    ct.Append("<Override PartName=\"/xl/workbook.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml\"/>");
                    ct.Append("<Override PartName=\"/xl/styles.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml\"/>");
                    for (int i = 1; i <= hojas.Count; i++)
                    {
                        ct.Append("<Override PartName=\"/xl/worksheets/sheet" + i + ".xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml\"/>");
                    }
                    ct.Append("</Types>");
                    Agregar(zip, "[Content_Types].xml", ct.ToString());

                    Agregar(zip, "_rels/.rels",
                        "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>" +
                        "<Relationships xmlns=\"" + NsPkgRel + "\">" +
                        "<Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument\" Target=\"xl/workbook.xml\"/>" +
                        "</Relationships>");

                    var wb = new StringBuilder();
                    wb.Append("<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>");
                    wb.Append("<workbook xmlns=\"" + NsMain + "\" xmlns:r=\"" + NsRel + "\"><sheets>");
                    for (int i = 0; i < hojas.Count; i++)
                    {
                        wb.Append("<sheet name=\"" + Xml(NombreHoja(hojas[i].Nombre)) + "\" sheetId=\"" + (i + 1) + "\" r:id=\"rId" + (i + 1) + "\"/>");
                    }
                    wb.Append("</sheets>");
                    var filtros = new StringBuilder();
                    for (int i = 0; i < hojas.Count; i++)
                    {
                        if (!hojas[i].Filtro || hojas[i].Filas.Count == 0) { continue; }
                        filtros.Append("<definedName name=\"_xlnm._FilterDatabase\" localSheetId=\"" + i + "\" hidden=\"1\">'" +
                                       Xml(NombreHoja(hojas[i].Nombre)) + "'!$A$1:$" + LetraColumna(hojas[i].Filas[0].Count) + "$" + hojas[i].Filas.Count + "</definedName>");
                    }
                    if (filtros.Length > 0) { wb.Append("<definedNames>").Append(filtros).Append("</definedNames>"); }
                    wb.Append("</workbook>");
                    Agregar(zip, "xl/workbook.xml", wb.ToString());

                    var rels = new StringBuilder();
                    rels.Append("<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?><Relationships xmlns=\"" + NsPkgRel + "\">");
                    for (int i = 1; i <= hojas.Count; i++)
                    {
                        rels.Append("<Relationship Id=\"rId" + i + "\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet\" Target=\"worksheets/sheet" + i + ".xml\"/>");
                    }
                    rels.Append("<Relationship Id=\"rId" + (hojas.Count + 1) + "\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles\" Target=\"styles.xml\"/>");
                    rels.Append("</Relationships>");
                    Agregar(zip, "xl/_rels/workbook.xml.rels", rels.ToString());

                    Agregar(zip, "xl/styles.xml",
                        "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>" +
                        "<styleSheet xmlns=\"" + NsMain + "\">" +
                        "<fonts count=\"3\">" +
                        "<font><sz val=\"11\"/><name val=\"Calibri\"/><family val=\"2\"/></font>" +
                        "<font><b/><sz val=\"11\"/><color rgb=\"FFFFFFFF\"/><name val=\"Calibri\"/><family val=\"2\"/></font>" +
                        "<font><b/><sz val=\"11\"/><name val=\"Calibri\"/><family val=\"2\"/></font>" +
                        "</fonts>" +
                        "<fills count=\"3\">" +
                        "<fill><patternFill patternType=\"none\"/></fill>" +
                        "<fill><patternFill patternType=\"gray125\"/></fill>" +
                        "<fill><patternFill patternType=\"solid\"><fgColor rgb=\"FF1D1D1F\"/><bgColor indexed=\"64\"/></patternFill></fill>" +
                        "</fills>" +
                        "<borders count=\"1\"><border><left/><right/><top/><bottom/><diagonal/></border></borders>" +
                        "<cellStyleXfs count=\"1\"><xf numFmtId=\"0\" fontId=\"0\" fillId=\"0\" borderId=\"0\"/></cellStyleXfs>" +
                        "<cellXfs count=\"5\">" +
                        "<xf numFmtId=\"0\" fontId=\"0\" fillId=\"0\" borderId=\"0\" xfId=\"0\"/>" +
                        "<xf numFmtId=\"0\" fontId=\"1\" fillId=\"2\" borderId=\"0\" xfId=\"0\" applyFont=\"1\" applyFill=\"1\" applyAlignment=\"1\"><alignment vertical=\"center\" wrapText=\"1\"/></xf>" +
                        "<xf numFmtId=\"0\" fontId=\"2\" fillId=\"0\" borderId=\"0\" xfId=\"0\" applyFont=\"1\"/>" +
                        "<xf numFmtId=\"10\" fontId=\"0\" fillId=\"0\" borderId=\"0\" xfId=\"0\" applyNumberFormat=\"1\"/>" +
                        "<xf numFmtId=\"0\" fontId=\"0\" fillId=\"0\" borderId=\"0\" xfId=\"0\" applyAlignment=\"1\"><alignment vertical=\"top\" wrapText=\"1\"/></xf>" +
                        "</cellXfs>" +
                        "<cellStyles count=\"1\"><cellStyle name=\"Normal\" xfId=\"0\" builtinId=\"0\"/></cellStyles>" +
                        "</styleSheet>");

                    for (int i = 0; i < hojas.Count; i++)
                    {
                        Agregar(zip, "xl/worksheets/sheet" + (i + 1) + ".xml", XmlHoja(hojas[i]));
                    }
                }
                return ms.ToArray();
            }
        }

        private static string XmlHoja(Hoja h)
        {
            var sb = new StringBuilder();
            sb.Append("<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>");
            sb.Append("<worksheet xmlns=\"" + NsMain + "\" xmlns:r=\"" + NsRel + "\">");
            sb.Append("<sheetViews><sheetView workbookViewId=\"0\">");
            if (h.CongelarEncabezado && h.Filas.Count > 1)
            {
                sb.Append("<pane ySplit=\"1\" topLeftCell=\"A2\" activePane=\"bottomLeft\" state=\"frozen\"/><selection pane=\"bottomLeft\" activeCell=\"A2\" sqref=\"A2\"/>");
            }
            sb.Append("</sheetView></sheetViews>");
            sb.Append("<sheetFormatPr defaultRowHeight=\"15\"/>");
            if (h.Anchos.Count > 0)
            {
                sb.Append("<cols>");
                for (int i = 0; i < h.Anchos.Count; i++)
                {
                    sb.Append("<col min=\"" + (i + 1) + "\" max=\"" + (i + 1) + "\" width=\"" + h.Anchos[i].ToString(CultureInfo.InvariantCulture) + "\" customWidth=\"1\"/>");
                }
                sb.Append("</cols>");
            }
            sb.Append("<sheetData>");
            for (int f = 0; f < h.Filas.Count; f++)
            {
                var fila = h.Filas[f];
                sb.Append("<row r=\"" + (f + 1) + "\"" + (h.CongelarEncabezado && f == 0 ? " ht=\"32\" customHeight=\"1\"" : "") + ">");
                for (int c = 0; c < fila.Count; c++)
                {
                    var celda = fila[c];
                    string referencia = LetraColumna(c + 1) + (f + 1);
                    if (celda.Numero.HasValue)
                    {
                        sb.Append("<c r=\"" + referencia + "\" s=\"" + celda.Estilo + "\"><v>" + celda.Numero.Value.ToString(CultureInfo.InvariantCulture) + "</v></c>");
                    }
                    else if (!string.IsNullOrEmpty(celda.Texto))
                    {
                        string texto = celda.Texto.Length > 32000 ? celda.Texto.Substring(0, 32000) : celda.Texto;
                        sb.Append("<c r=\"" + referencia + "\" s=\"" + celda.Estilo + "\" t=\"inlineStr\"><is><t xml:space=\"preserve\">" + Xml(texto) + "</t></is></c>");
                    }
                    else if (celda.Estilo != EstNormal)
                    {
                        sb.Append("<c r=\"" + referencia + "\" s=\"" + celda.Estilo + "\"/>");
                    }
                }
                sb.Append("</row>");
            }
            sb.Append("</sheetData>");
            if (h.Filtro && h.Filas.Count > 0 && h.Filas[0].Count > 0)
            {
                sb.Append("<autoFilter ref=\"A1:" + LetraColumna(h.Filas[0].Count) + h.Filas.Count + "\"/>");
            }
            sb.Append("</worksheet>");
            return sb.ToString();
        }

        private static void Agregar(ZipArchive zip, string ruta, string contenido)
        {
            var entrada = zip.CreateEntry(ruta, CompressionLevel.Optimal);
            using (var w = new StreamWriter(entrada.Open(), new UTF8Encoding(false)))
            {
                w.Write(contenido);
            }
        }

        /// <summary>1 -> A, 27 -> AA</summary>
        private static string LetraColumna(int numero)
        {
            string letras = "";
            while (numero > 0)
            {
                int resto = (numero - 1) % 26;
                letras = (char)('A' + resto) + letras;
                numero = (numero - 1) / 26;
            }
            return letras;
        }

        /// <summary>Nombre de hoja válido en Excel: máximo 31 caracteres y sin : \ / ? * [ ]</summary>
        private static string NombreHoja(string nombre)
        {
            var sb = new StringBuilder();
            foreach (char ch in nombre ?? "Hoja") { sb.Append(":\\/?*[]".IndexOf(ch) >= 0 ? '_' : ch); }
            string s = sb.ToString();
            return s.Length > 31 ? s.Substring(0, 31) : s;
        }

        /// <summary>Escapa XML y quita caracteres de control que Excel no acepta.</summary>
        private static string Xml(string texto)
        {
            if (string.IsNullOrEmpty(texto)) { return ""; }
            var sb = new StringBuilder(texto.Length);
            foreach (char ch in texto)
            {
                if (ch < 0x20 && ch != '\t' && ch != '\n' && ch != '\r') { continue; }
                switch (ch)
                {
                    case '&': sb.Append("&amp;"); break;
                    case '<': sb.Append("&lt;"); break;
                    case '>': sb.Append("&gt;"); break;
                    case '"': sb.Append("&quot;"); break;
                    default: sb.Append(ch); break;
                }
            }
            return sb.ToString();
        }
    }
}
