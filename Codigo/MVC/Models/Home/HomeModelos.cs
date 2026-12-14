using System.Collections.Generic;

namespace Radar.Models.Home
{
    // =====================================================================
    //  Página del usuario (/radar/home): vista › sección › grupo › noticia
    //  Columnas nuevas en SQL\12_RADAR_home_tablero.sql
    // =====================================================================

    public static class TipoVista
    {
        public const string Noticias = "NOTICIAS";
        public const string Tablero = "TABLERO";     // resumen de una encuesta (Captura Dinámica)
    }

    /// <summary>Tipo de sección. NOTICIAS pinta sus grupos; los demás son las partes calculadas de un tablero.</summary>
    public static class TipoSeccion
    {
        public const string Noticias = "NOTICIAS";
        public const string Conteos = "CONTEOS";     // 1: total, mes, semana y hoy
        public const string Periodo = "PERIODO";     // 2: semana elegida, % de captura y racha
        public const string Filtros = "FILTROS";     // 3: filtros que salen del indicador elegido
        public const string Grid = "GRID";           // 4: capturas con las columnas configuradas en la encuesta
        public const string Detalle = "DETALLE";     // 5: captura (nueva o edición) del renglón elegido

        // Script 16: en cualquier vista (no solo tableros)
        public const string Consulta = "CONSULTA";   // lista que sale de una consulta de RADAR_TC_CONSULTA
        public const string Encuesta = "ENCUESTA";   // encuesta del renglón elegido en la lista

        public static bool EsTablero(string tipo)
        {
            return tipo == Conteos || tipo == Periodo || tipo == Filtros || tipo == Grid || tipo == Detalle;
        }

        public static bool EsConsulta(string tipo)
        {
            return tipo == Consulta || tipo == Encuesta;
        }
    }

    public class VistaHome
    {
        public int IdVista { get; set; }
        public string Nombre { get; set; }
        public string Descripcion { get; set; }
        public bool EnInicio { get; set; }
        public string TipoVista { get; set; }
        public int? IdEncuesta { get; set; }
        public int Posicion { get; set; }
        public List<SeccionHome> Secciones { get; set; }

        public VistaHome() { Secciones = new List<SeccionHome>(); }
    }

    public class SeccionHome
    {
        public int IdSeccion { get; set; }
        public int IdVista { get; set; }
        public string Nombre { get; set; }
        public string Descripcion { get; set; }
        public string ColorBorde { get; set; }
        public string ColorFondo { get; set; }
        public int? Fila { get; set; }
        public int? Columna { get; set; }
        public int? AnchoCol { get; set; }
        public int? AnchoColMd { get; set; }
        public string TipoSeccion { get; set; }
        public string Parametro { get; set; }
        public bool MostrarTitulo { get; set; }
        public int Posicion { get; set; }
        public List<GrupoHome> Grupos { get; set; }

        public SeccionHome() { Grupos = new List<GrupoHome>(); }
    }

    public class GrupoHome
    {
        public int IdGrupo { get; set; }
        public int IdSeccion { get; set; }
        public string Nombre { get; set; }
        public string Descripcion { get; set; }
        public int? AnchoCol { get; set; }
        public int? AnchoColMd { get; set; }
        public bool Carrusel { get; set; }
        public int? ElementosVisibles { get; set; }
        public int Posicion { get; set; }
    }

    /// <summary>Lo que hace el clic en una noticia (RADAR_SP_HOME_ACCION).</summary>
    public class AccionNoticia
    {
        public long IdNoticia { get; set; }
        public string Titulo { get; set; }
        public string Clase { get; set; }              // Modal | Modal_Popup | Vista | Link | Vacio
        public string TipoObjeto { get; set; }         // POPUP_HTML, ENCUESTA DINAMICA, VISTA_PARCIAL…
        public string Popup { get; set; }              // id del modal del portal (#promptsModalHTML)
        public string NombreObjeto { get; set; }
        public string Imagen { get; set; }             // HTML de la imagen (imagenobjeto)
        public string Texto { get; set; }              // HTML del texto (texto_objeto)
        public string Vinculo { get; set; }            // URL del hipervínculo
        public bool NuevaVentana { get; set; }
        public string UrlParcial { get; set; }         // Modal_Popup: accion_persona
        public int? IdVistaDestino { get; set; }
        public string NombreVistaDestino { get; set; }
        public int? IdSeccionDestino { get; set; }
        public int? IdGrupoDestino { get; set; }
        public int? IdEncuesta { get; set; }
        public bool EsEncuesta { get; set; }
    }

    public class PersonaHome
    {
        public int Registro { get; set; }
        public string Nombre { get; set; }
        public int ClavePuesto { get; set; }
        public string NombrePuesto { get; set; }
        public long IdEstructura { get; set; }
        public string NombreEstructura { get; set; }
        public string Sucursal { get; set; }
        public string Subdireccion { get; set; }
        public string Divisional { get; set; }
        public string Alcance { get; set; }
        public List<MiembroEquipo> Equipo { get; set; }

        public PersonaHome() { Equipo = new List<MiembroEquipo>(); }

        /// <summary>"Gerente de Plaza · Nuevo León" (o la subdirección / divisional si no tiene sucursal).</summary>
        public string Ubicacion
        {
            get
            {
                string lugar = Sucursal ?? Subdireccion ?? Divisional ?? NombreEstructura;
                return string.IsNullOrEmpty(lugar) ? NombrePuesto : NombrePuesto + " · " + lugar;
            }
        }

        public string Iniciales
        {
            get
            {
                if (string.IsNullOrWhiteSpace(Nombre)) return "?";
                var partes = Nombre.Trim().Split(new[] { ' ' }, System.StringSplitOptions.RemoveEmptyEntries);
                string i = partes[0].Substring(0, 1);
                if (partes.Length > 1) i += partes[1].Substring(0, 1);
                return i.ToUpperInvariant();
            }
        }
    }

    public class MiembroEquipo
    {
        public string Registro { get; set; }
        public string Nombre { get; set; }
        public string NombrePuesto { get; set; }
        public string ClavePromotor { get; set; }
        public string Sucursal { get; set; }
    }

    // =====================================================================
    //  Tablero de una encuesta (vista TABLERO)
    // =====================================================================

    /// <summary>Lo que eligió el usuario en el tablero. Cambiar el indicador limpia filtro, renglón y detalle.</summary>
    public class TableroPeticion
    {
        public int IdVista { get; set; }
        public string Semana { get; set; }       // lunes de la semana (yyyy-MM-dd); vacío = semana actual
        public string Kpi { get; set; }          // total | mes | semana | hoy
        public string Filtro { get; set; }       // "" | o|clave|opcion | n|clave|umbral
        public string Modo { get; set; }         // mios | equipo
        public string Ejecutivo { get; set; }    // registro de alguien del equipo (solo jefes)
    }

    public class TableroDatos
    {
        public int IdVista { get; set; }
        public int IdEncuesta { get; set; }
        public string NombreEncuesta { get; set; }
        public bool PuedeCapturar { get; set; }          // la encuesta está publicada y vigente
        public bool ConCampoLlave { get; set; }
        public string TextoCampoLlave { get; set; }
        public bool TieneEquipo { get; set; }
        public string Modo { get; set; }
        public string Kpi { get; set; }
        public string Filtro { get; set; }
        public string Ejecutivo { get; set; }
        public string NombreEjecutivo { get; set; }
        public List<TableroConteo> Conteos { get; set; }
        public TableroPeriodo Periodo { get; set; }
        public List<TableroFiltro> Filtros { get; set; }
        public List<MiembroEquipo> Equipo { get; set; }
        public TableroGrid Grid { get; set; }

        public TableroDatos()
        {
            Conteos = new List<TableroConteo>();
            Filtros = new List<TableroFiltro>();
            Equipo = new List<MiembroEquipo>();
        }
    }

    public class TableroConteo
    {
        public string Clave { get; set; }        // total | mes | semana | hoy
        public string Titulo { get; set; }
        public int Valor { get; set; }
        public string Suma { get; set; }         // suma de la primera columna numérica (ej. monto), formateada
        public string Icono { get; set; }
    }

    public class TableroPeriodo
    {
        public string Semana { get; set; }       // lunes (yyyy-MM-dd)
        public string Etiqueta { get; set; }     // "12 - 18 octubre 2026"
        public bool EsActual { get; set; }
        public List<TableroSemana> Semanas { get; set; }
        public int DiasConCaptura { get; set; }
        public int DiasHabiles { get; set; }
        public decimal PorcentajeCaptura { get; set; }
        public int Racha { get; set; }           // > 0 días seguidos con captura; < 0 días seguidos sin captura
        public string TextoRacha { get; set; }

        public TableroPeriodo() { Semanas = new List<TableroSemana>(); }
    }

    public class TableroSemana
    {
        public string Lunes { get; set; }
        public string Etiqueta { get; set; }
    }

    public class TableroFiltro
    {
        public string Clave { get; set; }        // valor para TableroPeticion.Filtro ("" = todas)
        public string Grupo { get; set; }        // texto de la pregunta (ej. "KPI")
        public string Texto { get; set; }
        public int Cantidad { get; set; }
    }

    public class TableroGrid
    {
        public string Tipo { get; set; }         // capturas | equipo
        public List<TableroColumna> Columnas { get; set; }
        public List<TableroFila> Filas { get; set; }
        public int Total { get; set; }           // filas antes del límite

        public TableroGrid()
        {
            Columnas = new List<TableroColumna>();
            Filas = new List<TableroFila>();
        }
    }

    public class TableroColumna
    {
        public string Clave { get; set; }
        public string Encabezado { get; set; }
        public string Tipo { get; set; }         // tipo de pregunta o fecha | texto | numero | estatus
    }

    public class TableroFila
    {
        public int IdRespuesta { get; set; }
        public string Registro { get; set; }     // quién capturó
        public string Llave { get; set; }        // valor del campo llave (para editar la captura)
        public bool Propia { get; set; }         // la capturó la persona (se puede editar)
        public Dictionary<string, string> Valores { get; set; }

        public TableroFila() { Valores = new Dictionary<string, string>(); }
    }

    // =====================================================================
    //  Sección CONSULTA (script 16): lista de RADAR_TC_CONSULTA + encuesta
    // =====================================================================

    /// <summary>
    /// Parámetro de la sección CONSULTA: "consulta=2; encuesta=4; llave=NoCliente; titulo=Cliente;
    /// pestanas=Tipo; html=Combinada,val1; ocultar=NoticiaID,Contenedor".
    /// </summary>
    public class ConsultaConfig
    {
        public long? IdConsulta { get; set; }
        public int? IdEncuesta { get; set; }
        public string Llave { get; set; }
        public string Titulo { get; set; }
        public string Pestanas { get; set; }
        public List<string> Html { get; set; }
        public List<string> Ocultar { get; set; }

        public ConsultaConfig()
        {
            Html = new List<string>();
            Ocultar = new List<string>();
        }

        public static ConsultaConfig Leer(string parametro)
        {
            var c = new ConsultaConfig();
            if (string.IsNullOrWhiteSpace(parametro)) return c;
            foreach (string parte in parametro.Split(';'))
            {
                int i = parte.IndexOf('=');
                if (i <= 0) continue;
                string k = parte.Substring(0, i).Trim().ToLowerInvariant();
                string v = parte.Substring(i + 1).Trim();
                if (v.Length == 0) continue;
                long l; int n;
                switch (k)
                {
                    case "consulta": if (long.TryParse(v, out l) && l > 0) c.IdConsulta = l; break;
                    case "encuesta": if (int.TryParse(v, out n) && n > 0) c.IdEncuesta = n; break;
                    case "llave": c.Llave = v; break;
                    case "titulo": c.Titulo = v; break;
                    case "pestanas":
                    case "pestañas": c.Pestanas = v; break;
                    case "html": c.Html = Lista(v); break;
                    case "ocultar": c.Ocultar = Lista(v); break;
                }
            }
            return c;
        }

        private static List<string> Lista(string v)
        {
            var l = new List<string>();
            foreach (string x in v.Split(','))
                if (x.Trim().Length > 0) l.Add(x.Trim());
            return l;
        }
    }

    /// <summary>Lo que regresa /RadarInicio/Consulta: la configuración de la sección y los renglones.</summary>
    public class ConsultaDatos
    {
        public int IdSeccion { get; set; }
        public long IdConsulta { get; set; }
        public string NombreConsulta { get; set; }
        public string Titulo { get; set; }               // val1 de la noticia (ej. "Clientes")
        public long? IdNoticia { get; set; }
        public int? IdEncuesta { get; set; }
        public string Llave { get; set; }                // columna del campo llave (ya con el nombre real de la columna)
        public string ColumnaTitulo { get; set; }
        public string ColumnaPestanas { get; set; }
        public List<ConsultaColumna> Columnas { get; set; }
        public List<Dictionary<string, string>> Filas { get; set; }
        public int Total { get; set; }                   // renglones que regresó la consulta
        public bool Recortada { get; set; }              // se mostraron solo los primeros

        public ConsultaDatos()
        {
            Columnas = new List<ConsultaColumna>();
            Filas = new List<Dictionary<string, string>>();
        }
    }

    public class ConsultaColumna
    {
        public string Clave { get; set; }                // nombre de la columna en la consulta
        public bool Visible { get; set; }
        public bool Html { get; set; }
        public bool Numero { get; set; }
    }
}

namespace Radar.Models.Home
{
    /// <summary>Modelo de la vista Home.cshtml.</summary>
    public class HomeModelo
    {
        public Radar.Servicios.ContextoRadar Ctx { get; set; }
        public PersonaHome Persona { get; set; }
        public string Html { get; set; }
        public int TotalVistas { get; set; }
        public string Error { get; set; }
    }
}
