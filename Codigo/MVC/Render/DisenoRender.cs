using System;
using System.Collections.Generic;
using System.Linq;
using System.Text;
using System.Text.RegularExpressions;
using System.Web;
using Radar.Models.Diseno;

namespace Radar.Render
{
    /// <summary>
    /// Pinta el HTML de lo que hay DENTRO de un bloque con contenido de RADAR.
    /// El render arma la cuadrícula (filas y columnas de Bootstrap); el pintor
    /// decide cómo se acomodan las noticias de una sección o un grupo.
    ///
    /// Las plantillas actuales son "slides" de carrusel (indicators-carousel-slide,
    /// tools-carousel-slide…): el contenedor del carrusel lo pone hoy el portal.
    /// Si RadarController ya tiene esa lógica, se implementa esta interfaz con
    /// ella y se pasa al render; así el HTML de las noticias no cambia.
    /// </summary>
    public interface IPintorSeccion
    {
        /// <param name="bloque">Bloque de nivel Sección o Grupo.</param>
        /// <param name="noticias">Noticias del usuario efectivo (ya filtradas al grupo si el bloque es Grupo).</param>
        string PintarNoticias(BloqueFoto bloque, IList<NoticiaSeccion> noticias);

        /// <summary>Contenedor sin bloques internos (encabezado, espaciador, caja vacía).</summary>
        string PintarContenedor(BloqueFoto bloque);
    }

    /// <summary>
    /// Pintor por defecto: concatena detalle_plantilla tal como lo regresa el SP.
    ///   - Noticias de primer nivel (noticia_padre = 0) en orden de id_noticia,
    ///     el mismo orden con el que el SP numera {fila}.
    ///   - Noticias hijas (ej. pestañas que aparecen al accionar un KPI) dentro de
    ///     &lt;div class="radar-noticias-hijas" data-radar-noticia-padre="N" hidden&gt;,
    ///     para que el JavaScript del portal las muestre.
    /// </summary>
    public class PintorSeccionRadar : IPintorSeccion
    {
        public virtual string PintarNoticias(BloqueFoto bloque, IList<NoticiaSeccion> noticias)
        {
            var sb = new StringBuilder();
            sb.Append("<div class=\"radar-noticias\" data-radar-seccion=\"")
              .Append(bloque.IdSeccion.HasValue ? bloque.IdSeccion.Value.ToString() : (noticias.Count > 0 ? noticias[0].IdSeccion.ToString() : ""))
              .Append('"');
            if (bloque.IdGpoNoticia.HasValue) sb.Append(" data-radar-grupo=\"").Append(bloque.IdGpoNoticia.Value).Append('"');
            sb.Append('>');

            var ids = new HashSet<long>(noticias.Select(n => n.IdNoticia));
            var ordenadas = noticias.OrderBy(n => n.IdNoticia).ToList();

            // Primer nivel (o hijas cuyo padre no vino en el resultado)
            foreach (var n in ordenadas.Where(n => n.NoticiaPadre == 0 || !ids.Contains(n.NoticiaPadre)))
                sb.Append(n.DetallePlantilla);

            // Hijas agrupadas por su noticia padre
            foreach (var grupo in ordenadas.Where(n => n.NoticiaPadre != 0 && ids.Contains(n.NoticiaPadre))
                                            .GroupBy(n => n.NoticiaPadre))
            {
                sb.Append("<div class=\"radar-noticias-hijas\" data-radar-noticia-padre=\"").Append(grupo.Key).Append("\" hidden>");
                foreach (var n in grupo) sb.Append(n.DetallePlantilla);
                sb.Append("</div>");
            }

            sb.Append("</div>");
            return sb.ToString();
        }

        public virtual string PintarContenedor(BloqueFoto bloque)
        {
            switch (bloque.ClaveBloque)
            {
                case "CONT_ENCABEZADO":
                    // El encabezado real (logo, saludo, Ver como, notificaciones) lo pone el _Layout del portal.
                    return "<div class=\"radar-encabezado\" data-radar-encabezado></div>";
                case "CONT_ESPACIO":
                    return "<div class=\"radar-espacio\" aria-hidden=\"true\"></div>";
                default:
                    return string.Empty;
            }
        }
    }

    public class OpcionesRender
    {
        /// <summary>Si es true, los bloques con título lo muestran como encabezado (h2). Por defecto el título es solo una etiqueta del editor.</summary>
        public bool MostrarTitulos { get; set; }

        /// <summary>Ancho (en columnas de 12) de las zonas izquierda y derecha cuando tienen bloques.</summary>
        public int AnchoLateral { get; set; }

        public OpcionesRender()
        {
            AnchoLateral = 3;
        }
    }

    /// <summary>
    /// Convierte la foto JSON de una página en HTML con Bootstrap 5 (sección 7, "Render en la página final"):
    ///   zona arriba · [izquierda | centro | derecha] · zona abajo;
    ///   en cada zona una fila (row) por fila_inicio y una columna col-lg-N por bloque;
    ///   en pantallas chicas los bloques se apilan (col-12) y los marcados "oculto en celular" no se ven.
    /// Vistas y contenedores con bloques internos se pintan igual, de forma recursiva.
    /// </summary>
    public class DisenoRender
    {
        private static readonly Regex ColorValido = new Regex("^#([0-9a-fA-F]{3}|[0-9a-fA-F]{6})$", RegexOptions.Compiled);
        private static readonly string[] Zonas = { "arriba", "izquierda", "centro", "derecha", "abajo" };

        private readonly IPintorSeccion _pintor;
        private readonly Func<long, IList<NoticiaSeccion>> _noticiasDeSeccion;
        private readonly OpcionesRender _op;
        private Dictionary<long, List<BloqueFoto>> _hijos;
        private List<BloqueFoto> _raiz;

        /// <param name="noticiasDeSeccion">Regresa las noticias de una sección para el usuario efectivo (se llama una vez por sección).</param>
        public DisenoRender(Func<long, IList<NoticiaSeccion>> noticiasDeSeccion, IPintorSeccion pintor = null, OpcionesRender opciones = null)
        {
            if (noticiasDeSeccion == null) throw new ArgumentNullException("noticiasDeSeccion");
            var cache = new Dictionary<long, IList<NoticiaSeccion>>();
            _noticiasDeSeccion = id =>
            {
                IList<NoticiaSeccion> r;
                if (!cache.TryGetValue(id, out r))
                {
                    r = noticiasDeSeccion(id) ?? new List<NoticiaSeccion>();
                    cache[id] = r;
                }
                return r;
            };
            _pintor = pintor ?? new PintorSeccionRadar();
            _op = opciones ?? new OpcionesRender();
        }

        public string Pintar(DisenoFoto foto)
        {
            var bloques = foto.Bloques ?? new List<BloqueFoto>();
            _raiz = bloques.Where(b => !b.IdBloquePadre.HasValue).ToList();
            _hijos = bloques.Where(b => b.IdBloquePadre.HasValue)
                            .GroupBy(b => b.IdBloquePadre.Value)
                            .ToDictionary(g => g.Key, g => g.ToList());

            var sb = new StringBuilder();
            sb.Append("<div class=\"radar-pagina\" data-radar-pagina=\"").Append(foto.IdPagina).Append('"');
            if (foto.AnchoMaxPx.HasValue) sb.Append(" style=\"max-width:").Append(foto.AnchoMaxPx.Value).Append("px;margin:0 auto\"");
            sb.Append('>');
            PintarLienzo(sb, _raiz, null, 0);
            sb.Append("</div>");
            return sb.ToString();
        }

        // ------------------------------------------------------------------

        private void PintarLienzo(StringBuilder sb, List<BloqueFoto> bloques, long? seccionActual, int profundidad)
        {
            if (profundidad > 50) return;   // protección contra ciclos
            var porZona = Zonas.ToDictionary(z => z, z => bloques.Where(b => (b.Zona ?? "centro") == z).ToList());

            PintarZona(sb, porZona["arriba"], "arriba", null, seccionActual, profundidad);

            bool izq = porZona["izquierda"].Count > 0, cen = porZona["centro"].Count > 0, der = porZona["derecha"].Count > 0;
            if (izq || cen || der)
            {
                int lateral = Math.Max(1, Math.Min(5, _op.AnchoLateral));
                int anchoCentro = 12 - (izq ? lateral : 0) - (der ? lateral : 0);
                sb.Append("<div class=\"row g-3 radar-zonas-medio\">");
                if (izq) PintarZona(sb, porZona["izquierda"], "izquierda", "col-12 col-lg-" + lateral, seccionActual, profundidad);
                if (cen) PintarZona(sb, porZona["centro"], "centro", "col-12 col-lg-" + anchoCentro, seccionActual, profundidad);
                if (der) PintarZona(sb, porZona["derecha"], "derecha", "col-12 col-lg-" + lateral, seccionActual, profundidad);
                sb.Append("</div>");
            }

            PintarZona(sb, porZona["abajo"], "abajo", null, seccionActual, profundidad);
        }

        private void PintarZona(StringBuilder sb, List<BloqueFoto> bloques, string zona, string claseColumna, long? seccionActual, int profundidad)
        {
            if (bloques.Count == 0) return;
            sb.Append("<div class=\"").Append(claseColumna == null ? "" : claseColumna + " ")
              .Append("radar-zona radar-zona-").Append(zona).Append("\">");

            foreach (var fila in bloques.GroupBy(b => b.FilaInicio).OrderBy(g => g.Key))
            {
                sb.Append("<div class=\"row g-3 radar-fila\">");
                int finAnterior = 0;
                foreach (var b in fila.OrderBy(x => x.ColumnaInicio).ThenBy(x => x.Orden))
                {
                    int ancho = Math.Max(1, Math.Min(12, b.Ancho));
                    int desfase = Math.Max(0, b.ColumnaInicio - finAnterior - 1);
                    if (finAnterior + desfase + ancho > 12) desfase = Math.Max(0, 12 - finAnterior - ancho);
                    finAnterior = finAnterior + desfase + ancho;

                    sb.Append("<div class=\"col-12 col-lg-").Append(ancho);
                    if (desfase > 0) sb.Append(" offset-lg-").Append(desfase);
                    if (b.OcultoMovil) sb.Append(" d-none d-md-block");
                    sb.Append("\">");
                    PintarBloque(sb, b, seccionActual, profundidad);
                    sb.Append("</div>");
                }
                sb.Append("</div>");
            }
            sb.Append("</div>");
        }

        private void PintarBloque(StringBuilder sb, BloqueFoto b, long? seccionActual, int profundidad)
        {
            string nivel = b.Nivel ?? "contenedor";
            var estilo = new StringBuilder();
            bool marco = false;
            if (b.AltoPx.HasValue) estilo.Append("min-height:").Append(b.AltoPx.Value).Append("px;");
            if (!string.IsNullOrEmpty(b.ColorBorder) && ColorValido.IsMatch(b.ColorBorder))
            {
                estilo.Append("border:1px solid ").Append(b.ColorBorder).Append(';');
                marco = true;
            }
            if (!string.IsNullOrEmpty(b.ColorBackground) && ColorValido.IsMatch(b.ColorBackground))
            {
                estilo.Append("background-color:").Append(b.ColorBackground).Append(';');
                marco = true;
            }

            sb.Append("<div class=\"radar-bloque radar-bloque-").Append(Attr(nivel));
            if (marco) sb.Append(" radar-bloque-marco");
            sb.Append("\" data-radar-bloque=\"").Append(b.IdBloque).Append('"');
            if (!string.IsNullOrEmpty(b.ClaveBloque)) sb.Append(" data-radar-clave=\"").Append(Attr(b.ClaveBloque)).Append('"');
            if (estilo.Length > 0) sb.Append(" style=\"").Append(estilo).Append('"');
            sb.Append('>');

            if (_op.MostrarTitulos && !string.IsNullOrEmpty(b.Titulo))
                sb.Append("<h2 class=\"radar-bloque-titulo\">").Append(HttpUtility.HtmlEncode(b.Titulo)).Append("</h2>");

            List<BloqueFoto> hijos;
            bool tieneHijos = _hijos.TryGetValue(b.IdBloque, out hijos) && hijos.Count > 0;

            switch (nivel)
            {
                case "seccion":
                    if (!b.IdSeccion.HasValue) break;
                    if (tieneHijos)
                        PintarLienzo(sb, hijos, b.IdSeccion, profundidad + 1);   // grupos acomodados a mano
                    else
                        sb.Append(_pintor.PintarNoticias(b, _noticiasDeSeccion(b.IdSeccion.Value)));
                    break;

                case "grupo":
                    if (!b.IdGpoNoticia.HasValue || !seccionActual.HasValue)
                    {
                        sb.Append("<!-- grupo fuera de una sección -->");
                        break;
                    }
                    var delGrupo = _noticiasDeSeccion(seccionActual.Value)
                        .Where(n => n.IdGrupoNoticia == b.IdGpoNoticia.Value).ToList();
                    sb.Append(_pintor.PintarNoticias(b, delGrupo));
                    if (tieneHijos) PintarLienzo(sb, hijos, seccionActual, profundidad + 1);
                    break;

                case "vista":
                    if (tieneHijos) PintarLienzo(sb, hijos, seccionActual, profundidad + 1);
                    else sb.Append("<!-- vista sin secciones acomodadas -->");
                    break;

                default: // contenedor
                    if (tieneHijos) PintarLienzo(sb, hijos, seccionActual, profundidad + 1);
                    else sb.Append(_pintor.PintarContenedor(b));
                    break;
            }

            sb.Append("</div>");
        }

        private static string Attr(string s)
        {
            return HttpUtility.HtmlAttributeEncode(s ?? string.Empty);
        }
    }
}
