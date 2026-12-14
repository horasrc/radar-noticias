using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Linq;
using System.Web.Mvc;
using Radar.Data;
using Radar.Models.Diseno;
using Radar.Models.Home;
using Radar.Render;
using Radar.Servicios;

namespace Radar.Controllers
{
    /// <summary>
    /// Página del usuario: /radar/home (Requisitos_Radar, capturas 1 a 9).
    ///
    ///   GET  Home              la página: encabezado y vistas de inicio de la persona
    ///   GET  Vista/{id}        HTML de una vista bajo demanda (se agrega al final de la página)
    ///   GET  Accion/{id}       qué hace el clic en la noticia {id} (lo usa ValidarLink)
    ///   GET  Tablero           datos de un tablero de encuesta (conteos, periodo, filtros, grid)
    ///   GET  Consulta          renglones de una sección CONSULTA (RADAR_TC_CONSULTA, script 16)
    ///
    /// Todo se pinta con el usuario efectivo (si emula, el de la persona emulada). Solo hay GET: no
    /// registra nada, así que funciona igual al emular (el filtro de solo lectura bloquea los POST).
    /// En el portal la ruta /radar/home se registra en RouteConfig (ver LEEME, "Página del usuario").
    /// </summary>
    public class RadarInicioController : RadarJsonController
    {
        private readonly HomeRepositorio _repo = new HomeRepositorio();
        private readonly DisenoRepositorio _noticias = new DisenoRepositorio();

        public ActionResult Home()
        {
            var ctx = new ServicioEmulacion().Contexto(HttpContext);
            ViewBag.Ctx = ctx;
            ViewBag.Title = "RADAR";
            var modelo = new HomeModelo { Ctx = ctx };
            var u = ctx.UsuarioEfectivo;
            if (u != null)
            {
                try
                {
                    modelo.Persona = _repo.Persona(Registro(u), u.IdEstructura);
                    var vistas = _repo.Estructura(u, null);
                    modelo.TotalVistas = vistas.Count;
                    modelo.Html = Render(u).Pintar(vistas);
                }
                catch (Exception ex)
                {
                    Trace.TraceError("RADAR home: " + ex);
                    modelo.Error = "No se pudo cargar tu página. Intenta de nuevo o avisa a soporte.";
                }
            }
            return View("~/Views/RadarInicio/Home.cshtml", modelo);
        }

        /// <summary>HTML de una vista bajo demanda.</summary>
        [HttpGet]
        public ActionResult Vista(int id)
        {
            return Responder(() =>
            {
                var u = UsuarioOError();
                var v = _repo.Estructura(u, id).FirstOrDefault();
                if (v == null) throw new DisenoException(50160, "La vista ya no está disponible.", null);
                return new { v.IdVista, v.Nombre, v.TipoVista, Html = Render(u).PintarVista(v) };
            }, true);
        }

        [HttpGet]
        public ActionResult Accion(long id)
        {
            return Responder(() =>
            {
                var a = _repo.Accion(UsuarioOError(), id);
                if (a == null) throw new DisenoException(50161, "Esta noticia ya no está disponible.", null);
                return a;
            }, true);
        }

        [HttpGet]
        public ActionResult Tablero(TableroPeticion peticion)
        {
            return Responder(() =>
            {
                var u = UsuarioOError();
                var v = _repo.Estructura(u, peticion.IdVista).FirstOrDefault();
                if (v == null || v.TipoVista != TipoVista.Tablero || !v.IdEncuesta.HasValue)
                    throw new DisenoException(50162, "El tablero ya no está disponible.", null);
                int registro = Registro(u);
                var persona = _repo.Persona(registro, u.IdEstructura);
                return new TableroServicio().Calcular(v, SeccionesTablero.De(v), persona, registro.ToString(), peticion, HttpContext);
            }, true);
        }

        /// <summary>
        /// Sección CONSULTA (script 16): renglones de la consulta de la noticia {idNoticia} (o, sin
        /// noticia, la del parámetro "consulta=N" de la sección) con la configuración de la lista.
        /// </summary>
        [HttpGet]
        public ActionResult Consulta(int idVista, int idSeccion, long? idNoticia)
        {
            return Responder(() =>
            {
                var u = UsuarioOError();
                var v = _repo.Estructura(u, idVista).FirstOrDefault();
                var s = v == null ? null : v.Secciones.FirstOrDefault(x => x.IdSeccion == idSeccion && x.TipoSeccion == TipoSeccion.Consulta);
                if (s == null) throw new DisenoException(50170, "Esta lista ya no está disponible.", null);

                var cfg = ConsultaConfig.Leer(s.Parametro);
                if (!idNoticia.HasValue && !cfg.IdConsulta.HasValue)
                    throw new DisenoException(50172, "Elige una opción para ver la lista.", null);

                var d = _repo.Consulta(u, idSeccion, idNoticia, idNoticia.HasValue ? null : cfg.IdConsulta);
                d.IdEncuesta = cfg.IdEncuesta;
                d.Llave = Columna(d, cfg.Llave);
                d.ColumnaTitulo = Columna(d, cfg.Titulo);
                d.ColumnaPestanas = Columna(d, cfg.Pestanas);
                foreach (var c in d.Columnas)
                {
                    c.Visible = !c.Clave.StartsWith("_") && !cfg.Ocultar.Any(o => o.Equals(c.Clave, StringComparison.OrdinalIgnoreCase));
                    c.Html = cfg.Html.Any(h => h.Equals(c.Clave, StringComparison.OrdinalIgnoreCase));
                }
                if (cfg.IdEncuesta.HasValue && !string.IsNullOrEmpty(cfg.Llave) && d.Llave == null && d.Columnas.Count > 0)
                    Trace.TraceWarning("RADAR home: la consulta #" + d.IdConsulta + " no regresa la columna llave '" + cfg.Llave +
                                       "' (sección " + idSeccion + ").");
                return d;
            }, true);
        }

        /// <summary>Nombre real de la columna (sin importar mayúsculas); null si la consulta no la regresa.</summary>
        private static string Columna(ConsultaDatos d, string nombre)
        {
            if (string.IsNullOrWhiteSpace(nombre)) return null;
            var c = d.Columnas.FirstOrDefault(x => x.Clave.Equals(nombre.Trim(), StringComparison.OrdinalIgnoreCase));
            return c == null ? null : c.Clave;
        }

        // ------------------------------------------------------------------

        private HomeRender Render(UsuarioEfectivo u)
        {
            return new HomeRender(idSeccion => NoticiasSeguras(u, idSeccion));
        }

        /// <summary>Si una sección falla, el resto de la página se pinta igual.</summary>
        private IList<NoticiaSeccion> NoticiasSeguras(UsuarioEfectivo u, int idSeccion)
        {
            try
            {
                return _noticias.NoticiasSeccion(u, idSeccion);
            }
            catch (Exception ex)
            {
                Trace.TraceError("RADAR home: no se pudieron leer las noticias de la sección " + idSeccion + ": " + ex);
                return new List<NoticiaSeccion>();
            }
        }

        private UsuarioEfectivo UsuarioOError()
        {
            var u = new ServicioEmulacion().Contexto(HttpContext).UsuarioEfectivo;
            if (u == null) throw new DisenoException(50163, "No estás en la plantilla vigente: no hay página para ti.", null);
            return u;
        }

        private static int Registro(UsuarioEfectivo u)
        {
            return u.RegistroEmulado ?? u.RegistroReal ?? 0;
        }
    }
}
