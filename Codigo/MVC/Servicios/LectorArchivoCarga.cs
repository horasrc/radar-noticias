using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Text;
using System.Xml;
using Radar.Data;

namespace Radar.Servicios
{
    /// <summary>
    /// Lee el archivo de una carga manual (P6) y lo acomoda al layout de la tabla de paso.
    ///   - CSV en UTF-8 (con o sin BOM) o ANSI (Excel "CSV delimitado por comas"),
    ///     separado por coma, punto y coma o tabulador.
    ///   - Excel .xlsx: primera hoja. Se lee directo del paquete OpenXML (System.IO.Compression),
    ///     sin agregar librerías al proyecto.
    /// Los encabezados se reconocen sin importar mayúsculas, acentos ni espacios
    /// ("Clave Puesto" = "clave_puesto"). Columnas de más se ignoran.
    /// </summary>
    public static class LectorArchivoCarga
    {
        public const int MaxBytes = 10 * 1024 * 1024;   // 10.9: límite 10 MB

        public class Resultado
        {
            public string Origen { get; set; }            // CSV | XLSX
            public List<string[]> Filas { get; set; }      // en el orden de LayoutCarga
        }

        public static Resultado Leer(Stream contenido, string nombreArchivo, string tipoCarga)
        {
            string ext = (Path.GetExtension(nombreArchivo ?? "") ?? "").ToLowerInvariant();
            List<string[]> crudas;
            string origen;

            if (ext == ".xlsx")
            {
                crudas = LeerXlsx(contenido);
                origen = "XLSX";
            }
            else if (ext == ".csv" || ext == ".txt")
            {
                crudas = LeerCsv(contenido);
                origen = "CSV";
            }
            else
            {
                throw new DisenoException(50060, "Formato no soportado. Usa un archivo CSV o Excel (.xlsx).", null);
            }

            // Quita filas totalmente vacías
            crudas = crudas.Where(f => f.Any(c => !string.IsNullOrWhiteSpace(c))).ToList();
            if (crudas.Count == 0)
                throw new DisenoException(50061, "El archivo está vacío.", null);

            string[] layout = tipoCarga == "CARTERA" ? LayoutCarga.Cartera : LayoutCarga.Plantilla;
            string[] obligatorias = tipoCarga == "CARTERA" ? LayoutCarga.ObligatoriasCartera : LayoutCarga.ObligatoriasPlantilla;

            // Mapea encabezados -> posición en el layout
            string[] encabezados = crudas[0].Select(Normalizar).ToArray();
            var posicion = new int[layout.Length];
            for (int i = 0; i < layout.Length; i++)
                posicion[i] = Array.IndexOf(encabezados, layout[i]);

            var faltan = obligatorias.Where(o => posicion[Array.IndexOf(layout, o)] < 0).ToList();
            if (faltan.Count > 0)
                throw new DisenoException(50062, "Faltan columnas en el encabezado: " + string.Join(", ", faltan) +
                    ". Descarga el layout de ejemplo.", null);

            var filas = new List<string[]>(crudas.Count - 1);
            for (int r = 1; r < crudas.Count; r++)
            {
                var origenFila = crudas[r];
                var fila = new string[layout.Length];
                for (int i = 0; i < layout.Length; i++)
                {
                    int p = posicion[i];
                    string v = p >= 0 && p < origenFila.Length ? origenFila[p] : null;
                    fila[i] = v == null ? null : v.Trim();
                }
                filas.Add(fila);
            }
            return new Resultado { Origen = origen, Filas = filas };
        }

        /// <summary>"Clave Puesto" / "CLAVE_PUESTO" / "clave puesto " -> "clave_puesto"; "Subdirección" -> "subdireccion".</summary>
        public static string Normalizar(string s)
        {
            if (s == null) return string.Empty;
            string d = s.Trim().TrimStart('﻿').ToLowerInvariant().Normalize(NormalizationForm.FormD);
            var sb = new StringBuilder();
            foreach (char c in d)
            {
                if (CharUnicodeInfo.GetUnicodeCategory(c) == UnicodeCategory.NonSpacingMark) continue;
                sb.Append(char.IsLetterOrDigit(c) ? c : '_');
            }
            string r = sb.ToString();
            while (r.Contains("__")) r = r.Replace("__", "_");
            return r.Trim('_');
        }

        // ==================================================================
        // CSV
        // ==================================================================

        private static List<string[]> LeerCsv(Stream s)
        {
            byte[] bytes;
            using (var ms = new MemoryStream())
            {
                s.CopyTo(ms);
                bytes = ms.ToArray();
            }

            string texto;
            try
            {
                // UTF-8 estricto (con o sin BOM); si no es válido, se toma como ANSI (Windows-1252).
                texto = new UTF8Encoding(false, true).GetString(bytes);
            }
            catch (DecoderFallbackException)
            {
                texto = Encoding.GetEncoding(1252).GetString(bytes);
            }
            texto = texto.TrimStart('﻿');

            string primera = texto.Split('\n')[0];
            char sep = ',';
            int comas = primera.Count(c => c == ','), puntoComa = primera.Count(c => c == ';'), tabs = primera.Count(c => c == '\t');
            if (puntoComa > comas && puntoComa >= tabs) sep = ';';
            else if (tabs > comas && tabs > puntoComa) sep = '\t';

            var filas = new List<string[]>();
            var campo = new StringBuilder();
            var fila = new List<string>();
            bool comillas = false;

            for (int i = 0; i < texto.Length; i++)
            {
                char c = texto[i];
                if (comillas)
                {
                    if (c == '"')
                    {
                        if (i + 1 < texto.Length && texto[i + 1] == '"') { campo.Append('"'); i++; }
                        else comillas = false;
                    }
                    else campo.Append(c);
                }
                else if (c == '"') comillas = true;
                else if (c == sep) { fila.Add(campo.ToString()); campo.Clear(); }
                else if (c == '\r') { /* se ignora; el fin de línea es \n */ }
                else if (c == '\n')
                {
                    fila.Add(campo.ToString()); campo.Clear();
                    filas.Add(fila.ToArray()); fila = new List<string>();
                }
                else campo.Append(c);
            }
            if (campo.Length > 0 || fila.Count > 0)
            {
                fila.Add(campo.ToString());
                filas.Add(fila.ToArray());
            }
            return filas;
        }

        // ==================================================================
        // XLSX (OpenXML)
        // ==================================================================

        private const string NsMain = "http://schemas.openxmlformats.org/spreadsheetml/2006/main";
        private const string NsRel = "http://schemas.openxmlformats.org/officeDocument/2006/relationships";
        private const string NsPkgRel = "http://schemas.openxmlformats.org/package/2006/relationships";

        private static List<string[]> LeerXlsx(Stream s)
        {
            try
            {
                using (var ms = new MemoryStream())
                {
                    s.CopyTo(ms);
                    ms.Position = 0;
                    using (var zip = new ZipArchive(ms, ZipArchiveMode.Read))
                    {
                        string rutaHoja = PrimeraHoja(zip);
                        List<string> compartidas = TextosCompartidos(zip);
                        var entrada = zip.GetEntry(rutaHoja);
                        if (entrada == null) throw new InvalidDataException("No se encontró la hoja.");

                        var filas = new SortedDictionary<int, Dictionary<int, string>>();
                        int maxCol = 0;
                        using (var lector = XmlReader.Create(entrada.Open(), new XmlReaderSettings { DtdProcessing = DtdProcessing.Prohibit, XmlResolver = null }))
                        {
                            int filaActual = 0;
                            while (lector.Read())
                            {
                                if (lector.NodeType != XmlNodeType.Element || lector.NamespaceURI != NsMain) continue;
                                if (lector.LocalName == "row")
                                {
                                    int r;
                                    filaActual = int.TryParse(lector.GetAttribute("r"), out r) ? r : filaActual + 1;
                                }
                                else if (lector.LocalName == "c")
                                {
                                    string refCelda = lector.GetAttribute("r");
                                    string tipo = lector.GetAttribute("t");
                                    int col = ColumnaDe(refCelda);
                                    string valor = ValorCelda(lector, tipo, compartidas);
                                    if (valor == null) continue;
                                    Dictionary<int, string> f;
                                    if (!filas.TryGetValue(filaActual, out f)) { f = new Dictionary<int, string>(); filas[filaActual] = f; }
                                    f[col] = valor;
                                    if (col > maxCol) maxCol = col;
                                }
                            }
                        }

                        var resultado = new List<string[]>();
                        foreach (var par in filas)
                        {
                            var arr = new string[maxCol + 1];
                            foreach (var celda in par.Value) arr[celda.Key] = celda.Value;
                            resultado.Add(arr);
                        }
                        return resultado;
                    }
                }
            }
            catch (InvalidDataException)
            {
                throw new DisenoException(50063, "El archivo .xlsx no se pudo leer. Guárdalo de nuevo desde Excel o usa CSV.", null);
            }
        }

        private static string PrimeraHoja(ZipArchive zip)
        {
            var libro = new XmlDocument { XmlResolver = null };
            using (var st = zip.GetEntry("xl/workbook.xml").Open()) libro.Load(st);
            var ns = new XmlNamespaceManager(libro.NameTable);
            ns.AddNamespace("m", NsMain);
            ns.AddNamespace("r", NsRel);
            var hoja = (XmlElement)libro.SelectSingleNode("/m:workbook/m:sheets/m:sheet", ns);
            if (hoja == null) throw new InvalidDataException("Libro sin hojas.");
            string idRel = hoja.GetAttribute("id", NsRel);

            var rels = new XmlDocument { XmlResolver = null };
            using (var st = zip.GetEntry("xl/_rels/workbook.xml.rels").Open()) rels.Load(st);
            var nsr = new XmlNamespaceManager(rels.NameTable);
            nsr.AddNamespace("p", NsPkgRel);
            var rel = (XmlElement)rels.SelectSingleNode("/p:Relationships/p:Relationship[@Id='" + idRel + "']", nsr);
            if (rel == null) throw new InvalidDataException("Relación de hoja no encontrada.");
            string destino = rel.GetAttribute("Target").Replace('\\', '/');
            return destino.StartsWith("/") ? destino.TrimStart('/') : "xl/" + destino;
        }

        private static List<string> TextosCompartidos(ZipArchive zip)
        {
            var lista = new List<string>();
            var entrada = zip.GetEntry("xl/sharedStrings.xml");
            if (entrada == null) return lista;
            var doc = new XmlDocument { XmlResolver = null };
            using (var st = entrada.Open()) doc.Load(st);
            var ns = new XmlNamespaceManager(doc.NameTable);
            ns.AddNamespace("m", NsMain);
            foreach (XmlNode si in doc.SelectNodes("/m:sst/m:si", ns))
            {
                var sb = new StringBuilder();
                foreach (XmlNode t in si.SelectNodes(".//m:t", ns))
                {
                    // Excluye el texto fonético (rPh)
                    if (t.ParentNode != null && t.ParentNode.LocalName == "rPh") continue;
                    sb.Append(t.InnerText);
                }
                lista.Add(sb.ToString());
            }
            return lista;
        }

        private static string ValorCelda(XmlReader lector, string tipo, List<string> compartidas)
        {
            if (lector.IsEmptyElement) return null;
            string v = null, inline = null;
            using (var sub = lector.ReadSubtree())
            {
                sub.Read();   // <c>
                sub.Read();
                while (!sub.EOF)
                {
                    // ReadElementContentAsString ya avanza al siguiente nodo: no se llama Read() en ese caso
                    if (sub.NodeType == XmlNodeType.Element && sub.LocalName == "v")
                        v = sub.ReadElementContentAsString();
                    else if (sub.NodeType == XmlNodeType.Element && sub.LocalName == "t")
                        inline = (inline ?? "") + sub.ReadElementContentAsString();
                    else
                        sub.Read();
                }
            }

            if (tipo == "s")
            {
                int i;
                return int.TryParse(v, out i) && i >= 0 && i < compartidas.Count ? compartidas[i] : null;
            }
            if (tipo == "inlineStr") return inline;
            if (tipo == "b") return v == "1" ? "1" : "0";
            if (tipo == "str" || tipo == "e") return v;
            // Numérico: "5.5555555E7" -> "55555555"; los enteros sin ".0"
            double d;
            if (v != null && double.TryParse(v, NumberStyles.Float, CultureInfo.InvariantCulture, out d)
                && Math.Abs(d) < 1e15 && Math.Abs(d - Math.Round(d)) < 1e-9)
                return ((long)Math.Round(d)).ToString(CultureInfo.InvariantCulture);
            return v;
        }

        /// <summary>"B12" -> 1 (base 0).</summary>
        private static int ColumnaDe(string referencia)
        {
            if (string.IsNullOrEmpty(referencia)) return 0;
            int col = 0;
            foreach (char c in referencia)
            {
                if (c < 'A' || c > 'Z') break;
                col = col * 26 + (c - 'A' + 1);
            }
            return Math.Max(0, col - 1);
        }
    }

    /// <summary>CSV para descargar (layout de ejemplo, errores, bitácora). UTF-8 con BOM para que Excel respete acentos.</summary>
    public static class EscritorCsv
    {
        public static byte[] Crear(IEnumerable<string> encabezados, IEnumerable<IEnumerable<object>> filas)
        {
            var sb = new StringBuilder();
            sb.AppendLine(string.Join(",", encabezados.Select(Escapar)));
            foreach (var f in filas)
                sb.AppendLine(string.Join(",", f.Select(v => Escapar(Convert.ToString(v, CultureInfo.InvariantCulture)))));
            var enc = new UTF8Encoding(true);
            return enc.GetPreamble().Concat(enc.GetBytes(sb.ToString())).ToArray();
        }

        private static string Escapar(string v)
        {
            if (v == null) return string.Empty;
            // Evita que Excel interprete fórmulas (inyección CSV)
            if (v.Length > 0 && "=+-@".IndexOf(v[0]) >= 0) v = "'" + v;
            if (v.IndexOfAny(new[] { ',', '"', '\n', '\r' }) >= 0) v = "\"" + v.Replace("\"", "\"\"") + "\"";
            return v;
        }
    }
}
