using System;
using System.Collections;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Web.Script.Serialization;
using Radar.Models.Publicacion;

namespace Radar.Servicios
{
    /// <summary>
    /// P8 · 2e. Qué cambia en el layout de una página entre la versión publicada y el borrador
    /// (los dos son la foto JSON de RADAR_FN_DISENO_JSON).
    /// </summary>
    public static class ServicioPublicacion
    {
        private static readonly JavaScriptSerializer Json = new JavaScriptSerializer { MaxJsonLength = int.MaxValue };

        private static readonly string[] Zonas = { "arriba", "izquierda", "centro", "derecha", "abajo" };

        public static List<CambioDiseno> DiferenciasDiseno(string publicadoJson, string borradorJson)
        {
            var r = new List<CambioDiseno>();
            var antes = Bloques(publicadoJson);
            var ahora = Bloques(borradorJson);
            var usados = new HashSet<Dictionary<string, object>>();

            foreach (var b in ahora)
            {
                // Primero el mismo bloque (id); si se restauró una versión los ids cambian: misma referencia
                var a = antes.FirstOrDefault(x => !usados.Contains(x) && Num(x, "idBloque") == Num(b, "idBloque"))
                     ?? antes.FirstOrDefault(x => !usados.Contains(x) && Firma(x) == Firma(b));
                if (a == null)
                {
                    r.Add(new CambioDiseno { Tipo = "agregado", Nombre = Nombre(b), Detalle = Lugar(b) });
                    continue;
                }
                usados.Add(a);
                if (Lugar(a) != Lugar(b))
                    r.Add(new CambioDiseno { Tipo = "movido", Nombre = Nombre(b), Detalle = Lugar(a) + " → " + Lugar(b) });
                var cambios = new List<string>();
                Comparar(a, b, "titulo", "título", cambios);
                Comparar(a, b, "colorBorder", "color de borde", cambios);
                Comparar(a, b, "colorBackground", "color de fondo", cambios);
                Comparar(a, b, "altoPx", "alto", cambios);
                Comparar(a, b, "ocultoMovil", "oculto en celular", cambios);
                if (cambios.Count > 0)
                    r.Add(new CambioDiseno { Tipo = "modificado", Nombre = Nombre(b), Detalle = string.Join(" · ", cambios) });
            }
            foreach (var a in antes.Where(x => !usados.Contains(x)))
                r.Add(new CambioDiseno { Tipo = "quitado", Nombre = Nombre(a), Detalle = Lugar(a) });

            int ca = Conexiones(publicadoJson), cb = Conexiones(borradorJson);
            if (ca != cb)
                r.Add(new CambioDiseno { Tipo = "modificado", Nombre = "Conexiones entre bloques", Detalle = ca + " → " + cb });
            return r;
        }

        private static List<Dictionary<string, object>> Bloques(string json)
        {
            if (string.IsNullOrEmpty(json)) return new List<Dictionary<string, object>>();
            var d = Json.Deserialize<Dictionary<string, object>>(json);
            object b;
            if (d == null || !d.TryGetValue("bloques", out b) || !(b is ArrayList)) return new List<Dictionary<string, object>>();
            return ((ArrayList)b).OfType<Dictionary<string, object>>().ToList();
        }

        private static int Conexiones(string json)
        {
            if (string.IsNullOrEmpty(json)) return 0;
            var d = Json.Deserialize<Dictionary<string, object>>(json);
            object c;
            return d != null && d.TryGetValue("conexiones", out c) && c is ArrayList ? ((ArrayList)c).Count : 0;
        }

        private static string Val(Dictionary<string, object> b, string k)
        {
            object v;
            return b.TryGetValue(k, out v) && v != null ? Convert.ToString(v, CultureInfo.InvariantCulture) : "";
        }

        private static long Num(Dictionary<string, object> b, string k)
        {
            long n;
            return long.TryParse(Val(b, k), out n) ? n : -1;
        }

        private static string Firma(Dictionary<string, object> b)
        {
            return Val(b, "claveBloque") + "|" + Val(b, "idVista") + "|" + Val(b, "idSeccion") + "|" + Val(b, "idGpoNoticia") + "|" + Val(b, "titulo");
        }

        private static string Nombre(Dictionary<string, object> b)
        {
            string n = Val(b, "titulo");
            if (n.Length == 0) n = Val(b, "nombreReferencia");
            string nivel = Val(b, "nivel");
            string tipo = nivel == "vista" ? "Vista" : nivel == "seccion" ? "Sección" : nivel == "grupo" ? "Grupo" : "Bloque";
            return tipo + " «" + (n.Length == 0 ? Val(b, "claveBloque") : n) + "»";
        }

        private static string Lugar(Dictionary<string, object> b)
        {
            string padre = Val(b, "idBloquePadre").Length > 0 ? "dentro de otro bloque, " : "";
            return padre + Val(b, "zona") + ", fila " + Val(b, "filaInicio") + ", columna " + Val(b, "columnaInicio") + ", ancho " + Val(b, "ancho");
        }

        private static void Comparar(Dictionary<string, object> a, Dictionary<string, object> b, string k, string etiqueta, List<string> salida)
        {
            string va = Val(a, k), vb = Val(b, k);
            if (va == vb) return;
            salida.Add(etiqueta + ": " + (va.Length == 0 ? "(vacío)" : va) + " → " + (vb.Length == 0 ? "(vacío)" : vb));
        }
    }
}
