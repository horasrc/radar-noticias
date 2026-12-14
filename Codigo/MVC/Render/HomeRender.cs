using System;
using System.Collections.Generic;
using System.Linq;
using System.Text;
using System.Web;
using Radar.Models.Diseno;
using Radar.Models.Home;

namespace Radar.Render
{
    /// <summary>
    /// Pinta las vistas de /radar/home: vista › filas › columnas › secciones › grupos › noticias.
    ///
    ///  - Secciones con la misma "fila" van lado a lado; con la misma "columna" se apilan en ella.
    ///    El ancho de la columna es el ancho_col (1 a 12) de su primera sección; si nadie lo dice,
    ///    las columnas se reparten la fila. En tableta se usa ancho_col_md (12 si no hay) y en
    ///    celular todo ocupa el ancho completo.
    ///  - Grupos de una sección: lado a lado con su ancho_col (12 si no hay).
    ///  - Grupo con carrusel: sus noticias se desplazan de izquierda a derecha con flechas;
    ///    elementos_visibles = cuántas se ven en pantalla grande.
    ///  - Noticias: el HTML de su plantilla (RADAR_SP_GET_NOTICIAS_SECCION) tal cual; las hijas
    ///    (noticia_padre) quedan ocultas debajo de su padre, como en la página del editor.
    ///  - Secciones de un tablero (CONTEOS, PERIODO, FILTROS, GRID, DETALLE): una zona vacía que
    ///    llena radar-home.js con los datos del tablero; además pintan las noticias de sus grupos
    ///    (por ejemplo los botones "Historial", "Rachas", "Citas" de la sección del periodo).
    ///  - Secciones CONSULTA y ENCUESTA (script 16, en cualquier vista): zona vacía que llena
    ///    radar-consulta.js con la lista de una consulta y la encuesta del renglón elegido.
    /// </summary>
    public class HomeRender
    {
        private readonly Func<int, IList<NoticiaSeccion>> _noticias;

        public HomeRender(Func<int, IList<NoticiaSeccion>> noticiasSeccion)
        {
            _noticias = noticiasSeccion;
        }

        public string Pintar(IEnumerable<VistaHome> vistas)
        {
            var sb = new StringBuilder();
            foreach (var v in vistas) PintarVista(sb, v);
            return sb.ToString();
        }

        public string PintarVista(VistaHome v)
        {
            var sb = new StringBuilder();
            PintarVista(sb, v);
            return sb.ToString();
        }

        private void PintarVista(StringBuilder sb, VistaHome v)
        {
            bool tablero = v.TipoVista == TipoVista.Tablero && v.IdEncuesta.HasValue;
            sb.Append("<section class=\"rh-vista").Append(tablero ? " rh-vista-tablero" : "").Append(v.EnInicio ? "" : " rh-vista-demanda")
              .Append("\" id=\"rh-vista-").Append(v.IdVista).Append("\" data-rh-vista=\"").Append(v.IdVista).Append('"');
            if (tablero) sb.Append(" data-rh-tablero=\"").Append(v.IdEncuesta.Value).Append('"');
            sb.Append(" aria-labelledby=\"rh-vista-titulo-").Append(v.IdVista).Append("\">");

            sb.Append("<header class=\"rh-vista-encabezado\"><div class=\"rh-vista-textos\">")
              .Append("<h2 class=\"rh-vista-titulo\" id=\"rh-vista-titulo-").Append(v.IdVista).Append("\">").Append(H(v.Nombre)).Append("</h2>");
            if (!string.IsNullOrWhiteSpace(v.Descripcion))
                sb.Append("<p class=\"rh-vista-desc\">").Append(H(v.Descripcion)).Append("</p>");
            sb.Append("</div>");
            if (!v.EnInicio)
                sb.Append("<button type=\"button\" class=\"btn btn-sm btn-light rh-vista-cerrar\" data-rh-cerrar-vista=\"")
                  .Append(v.IdVista).Append("\" title=\"Cerrar esta vista\" aria-label=\"Cerrar la vista ").Append(H(v.Nombre))
                  .Append("\"><i class=\"bi bi-x-lg\"></i></button>");
            sb.Append("</header>");

            // Noticias de cada sección (una consulta por sección). Una sección de noticias sin noticias
            // para la persona no se pinta (ni ocupa su columna); las calculadas del tablero siempre.
            var noticias = new Dictionary<int, IList<NoticiaSeccion>>();
            foreach (var s in v.Secciones)
                noticias[s.IdSeccion] = s.Grupos.Count > 0 ? (_noticias(s.IdSeccion) ?? new List<NoticiaSeccion>()) : new List<NoticiaSeccion>();
            var visibles = v.Secciones.Where(s => (tablero && TipoSeccion.EsTablero(s.TipoSeccion)) || TipoSeccion.EsConsulta(s.TipoSeccion)
                                                  || s.Grupos.Any(g => noticias[s.IdSeccion].Any(n => n.IdGrupoNoticia == g.IdGrupo))).ToList();
            if (visibles.Count == 0)
                sb.Append("<p class=\"rh-vacio\">Por ahora no tienes noticias en esta vista.</p>");

            // Filas: por "fila" (o la posición si no hay); dentro, columnas por "columna"
            int orden = 0;
            var filas = visibles
                .Select(s => new { S = s, Orden = orden++ })
                .GroupBy(x => x.S.Fila ?? (100000 + x.Orden))
                .OrderBy(g => g.Key);

            foreach (var fila in filas)
            {
                var columnas = fila.GroupBy(x => x.S.Columna ?? (100000 + x.Orden)).OrderBy(g => g.Key).ToList();
                int sinAncho = columnas.Count(c => !c.Any(x => x.S.AnchoCol.HasValue));
                int usado = columnas.Sum(c => c.Select(x => x.S.AnchoCol).FirstOrDefault(a => a.HasValue) ?? 0);
                int resto = sinAncho == 0 ? 0 : Math.Max(1, (12 - Math.Min(12, usado)) / sinAncho);

                sb.Append("<div class=\"row g-3 rh-fila\">");
                foreach (var col in columnas)
                {
                    int lg = Ancho(col.Select(x => x.S.AnchoCol).FirstOrDefault(a => a.HasValue) ?? (resto == 0 ? 12 : resto));
                    int md = Ancho(col.Select(x => x.S.AnchoColMd).FirstOrDefault(a => a.HasValue) ?? 12);
                    sb.Append("<div class=\"col-12 col-md-").Append(md).Append(" col-lg-").Append(lg).Append(" rh-columna\">");
                    foreach (var x in col) PintarSeccion(sb, x.S, tablero, noticias[x.S.IdSeccion]);
                    sb.Append("</div>");
                }
                sb.Append("</div>");
            }
            sb.Append("</section>");
        }

        private static void PintarSeccion(StringBuilder sb, SeccionHome s, bool enTablero, IList<NoticiaSeccion> noticias)
        {
            string tipo = string.IsNullOrEmpty(s.TipoSeccion) ? TipoSeccion.Noticias : s.TipoSeccion;
            bool calculada = (enTablero && TipoSeccion.EsTablero(tipo)) || TipoSeccion.EsConsulta(tipo);

            sb.Append("<div class=\"rh-seccion rh-seccion-").Append(tipo.ToLowerInvariant()).Append('"')
              .Append(" data-rh-seccion=\"").Append(s.IdSeccion).Append("\" data-rh-tipo=\"").Append(tipo).Append('"');
            if (!string.IsNullOrWhiteSpace(s.Parametro)) sb.Append(" data-rh-parametro=\"").Append(H(s.Parametro)).Append('"');
            string estilo = Estilo(s.ColorBorde, s.ColorFondo);
            if (estilo.Length > 0) sb.Append(" style=\"").Append(estilo).Append('"');
            sb.Append('>');

            if (s.MostrarTitulo && !string.IsNullOrWhiteSpace(s.Nombre))
            {
                sb.Append("<div class=\"rh-seccion-titulo\"><h3>").Append(H(s.Nombre)).Append("</h3>");
                if (!string.IsNullOrWhiteSpace(s.Descripcion)) sb.Append("<p>").Append(H(s.Descripcion)).Append("</p>");
                sb.Append("</div>");
            }

            if (calculada)
            {
                sb.Append("<div class=\"rh-zona\" data-rh-zona=\"").Append(tipo).Append("\">")
                  .Append("<div class=\"rh-cargando\"><span class=\"spinner-border spinner-border-sm me-2\" role=\"status\"></span>Cargando…</div>")
                  .Append("</div>");
            }

            if (s.Grupos.Count > 0)
            {
                var conNoticias = s.Grupos.Where(g => noticias.Any(n => n.IdGrupoNoticia == g.IdGrupo)).ToList();
                if (conNoticias.Count > 0)
                {
                    sb.Append("<div class=\"row g-2 rh-grupos\">");
                    foreach (var g in conNoticias)
                    {
                        int lg = Ancho(g.AnchoCol ?? 12);
                        int md = Ancho(g.AnchoColMd ?? 12);
                        sb.Append("<div class=\"col-12 col-md-").Append(md).Append(" col-lg-").Append(lg).Append("\">");
                        PintarGrupo(sb, g, noticias.Where(n => n.IdGrupoNoticia == g.IdGrupo).ToList());
                        sb.Append("</div>");
                    }
                    sb.Append("</div>");
                }
            }
            sb.Append("</div>");
        }

        private static void PintarGrupo(StringBuilder sb, GrupoHome g, List<NoticiaSeccion> noticias)
        {
            var raiz = noticias.Where(n => n.NoticiaPadre == 0).OrderBy(n => n.IdNoticia).ToList();
            int visibles = Math.Max(1, Math.Min(12, g.ElementosVisibles ?? 4));

            if (g.Carrusel)
            {
                sb.Append("<div class=\"rh-grupo rh-carrusel\" data-rh-grupo=\"").Append(g.IdGrupo)
                  .Append("\" style=\"--rh-visibles:").Append(visibles).Append(";--rh-visibles-md:").Append(Math.Max(1, (visibles + 1) / 2))
                  .Append("\" role=\"region\" aria-roledescription=\"carrusel\" aria-label=\"").Append(H(g.Nombre)).Append("\">")
                  .Append("<button type=\"button\" class=\"rh-car-flecha rh-car-anterior\" data-rh-car=\"-1\" aria-label=\"Anteriores\"><i class=\"bi bi-chevron-left\"></i></button>")
                  .Append("<div class=\"rh-car-pista\" tabindex=\"0\">");
                foreach (var n in raiz)
                {
                    sb.Append("<div class=\"rh-car-item\" data-rh-noticia=\"").Append(n.IdNoticia).Append("\">");
                    PintarNoticia(sb, n, noticias);
                    sb.Append("</div>");
                }
                sb.Append("</div>")
                  .Append("<button type=\"button\" class=\"rh-car-flecha rh-car-siguiente\" data-rh-car=\"1\" aria-label=\"Siguientes\"><i class=\"bi bi-chevron-right\"></i></button>")
                  .Append("</div>");
                return;
            }

            sb.Append("<div class=\"rh-grupo rh-noticias\" data-rh-grupo=\"").Append(g.IdGrupo).Append("\">");
            foreach (var n in raiz)
            {
                sb.Append("<div class=\"rh-noticia\" data-rh-noticia=\"").Append(n.IdNoticia).Append("\">");
                PintarNoticia(sb, n, noticias);
                sb.Append("</div>");
            }
            sb.Append("</div>");
        }

        private static void PintarNoticia(StringBuilder sb, NoticiaSeccion n, List<NoticiaSeccion> todas)
        {
            sb.Append(n.DetallePlantilla);
            var hijas = todas.Where(h => h.NoticiaPadre == n.IdNoticia).OrderBy(h => h.IdNoticia).ToList();
            if (hijas.Count == 0) return;
            sb.Append("<div class=\"radar-noticias-hijas\" data-radar-noticia-padre=\"").Append(n.IdNoticia).Append("\" hidden>");
            foreach (var h in hijas) sb.Append(h.DetallePlantilla);
            sb.Append("</div>");
        }

        private static int Ancho(int a) { return Math.Max(1, Math.Min(12, a)); }

        private static string Estilo(string borde, string fondo)
        {
            var sb = new StringBuilder();
            if (EsColor(borde)) sb.Append("--rh-borde:").Append(borde.Trim()).Append(';');
            if (EsColor(fondo)) sb.Append("--rh-fondo:").Append(fondo.Trim()).Append(';');
            return sb.ToString();
        }

        /// <summary>Solo colores #rgb / #rrggbb (no se copia texto libre a un atributo style).</summary>
        private static bool EsColor(string c)
        {
            if (string.IsNullOrWhiteSpace(c)) return false;
            c = c.Trim();
            if (c[0] != '#' || (c.Length != 4 && c.Length != 7)) return false;
            for (int i = 1; i < c.Length; i++) if (!Uri.IsHexDigit(c[i])) return false;
            return true;
        }

        private static string H(string s) { return HttpUtility.HtmlEncode(s ?? ""); }
    }
}
