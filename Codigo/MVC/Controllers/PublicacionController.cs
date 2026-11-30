using System;
using System.Collections.Generic;
using System.Linq;
using System.Web.Mvc;
using Radar.Data;
using Radar.Filters;
using Radar.Models.Publicacion;
using Radar.Servicios;

namespace Radar.Controllers
{
    /// <summary>
    /// P8 · Publicación de contenido: cambios pendientes, resumen con población y
    /// conflictos (2e), publicar todo o nada (2c, 2d), descartar e historial.
    /// Todos los roles ven la lista; solo el Administrador RADAR publica.
    /// </summary>
    [AutorizaRadar(PerfilRadar.Admin, PerfilRadar.Staff, PerfilRadar.Gestor), PermitirEnEmulacion]
    public class PublicacionController : RadarJsonController
    {
        private readonly PublicacionRepositorio _pub;
        private readonly ServicioContenido _contenido;

        public PublicacionController() : this(new PublicacionRepositorio(), new ServicioContenido()) { }

        public PublicacionController(PublicacionRepositorio pub, ServicioContenido contenido)
        {
            _pub = pub;
            _contenido = contenido;
        }

        private PerfilRadar Perfil { get { return ServicioRoles.Perfil(HttpContext); } }

        [HttpGet]
        public ActionResult Index()
        {
            ViewBag.Perfil = Perfil;
            return View();
        }

        [HttpGet]
        public ActionResult Indicadores()
        {
            return Responder(() =>
            {
                var i = _pub.Indicadores();
                var p = Perfil;
                return new { Indicadores = i, Rol = p.NombreRol, Usuario = p.Usuario, PuedePublicar = p.PuedePublicar };
            }, true);
        }

        /// <summary>Cambios (pendientes, o los de una publicación) con páginas y personas afectadas.</summary>
        [HttpGet]
        public ActionResult Cambios(string estado = "pendiente", long? idPublicacion = null)
        {
            return Responder(() => _pub.Lista(estado, idPublicacion, null), true);
        }

        /// <summary>Resumen antes de publicar: los cambios elegidos, personas y conflictos.</summary>
        [HttpGet]
        public ActionResult Resumen(string ids)
        {
            return Responder(() => ArmarResumen(Ids(ids)), true);
        }

        [HttpPost, ValidaAntiforgeryJson, AutorizaRadar(PerfilRadar.Admin)]
        public ActionResult Publicar(List<long> ids, string comentario, bool confirmaPoblacion = false)
        {
            try
            {
                if (ids == null || ids.Count == 0) throw new DisenoException(50130, "Elige al menos un cambio para publicar.", null);
                if (string.IsNullOrWhiteSpace(comentario)) throw new DisenoException(50100, "Escribe un comentario de la publicación.", null);
                if (!confirmaPoblacion) throw new DisenoException(50131, "Confirma la población objetivo antes de publicar.", null);

                var resumen = ArmarResumen(ids);
                var errores = resumen.Conflictos.Where(c => c.Severidad == "error" && c.Nuevo).ToList();
                if (errores.Count > 0)
                    return JsonGrande(new Radar.Models.Diseno.RespuestaSimple
                    {
                        Ok = false, Codigo = 50132,
                        Mensaje = "No se publicó: los cambios dejarían " + errores.Count + " conflicto(s) en páginas publicadas.",
                        Datos = new ResultadoPublicacion { Ok = false, Conflictos = errores }
                    }, false);

                string detalle = ServicioContenido.Escribir(new { Cambios = ids, resumen.Personas, resumen.Paginas });
                var r = _contenido.Publicar(ids, comentario.Trim(), Usuario, null, resumen.Personas, detalle);
                return JsonGrande(new Radar.Models.Diseno.RespuestaSimple { Ok = r.Ok, Mensaje = r.Mensaje, Datos = r }, false);
            }
            catch (Exception ex)
            {
                return Error(ex);
            }
        }

        /// <summary>Descarta cambios pendientes. El gestor y el staff solo los suyos.</summary>
        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult Descartar(List<long> ids)
        {
            return Responder(() =>
            {
                if (ids == null || ids.Count == 0) throw new DisenoException(50130, "Elige al menos un cambio.", null);
                if (!Perfil.EsAdmin)
                {
                    var ajenos = _pub.Pendientes().Where(c => ids.Contains(c.IdCambio) && !string.Equals(c.UsrCrea, Usuario, StringComparison.OrdinalIgnoreCase)).ToList();
                    if (ajenos.Count > 0)
                        throw new DisenoException(403, "Solo puedes descartar tus propios cambios. Los de otras personas los descarta un Administrador RADAR.", null);
                }
                int n = _pub.Descartar(ids, Usuario);
                return new { Descartados = n };
            }, false, "Cambios descartados: ya no se publicarán.");
        }

        [HttpGet]
        public ActionResult Historial(int top = 50)
        {
            return Responder(() => _pub.Historial(Math.Max(1, Math.Min(top, 500))), true);
        }

        // ------------------------------------------------------------------

        private ResumenPublicacionContenido ArmarResumen(List<long> ids)
        {
            var lista = _pub.Lista("pendiente", null, null);
            var elegidos = ids == null || ids.Count == 0 ? lista.Cambios : lista.Cambios.Where(c => ids.Contains(c.IdCambio)).ToList();

            // Conflictos en las páginas publicadas: hoy y como quedarían con los pendientes
            var hoy = _pub.Conflictos(null, null, false);
            var despues = _pub.Conflictos(null, null, true);
            var llavesHoy = new HashSet<string>(hoy.Select(Llave));
            foreach (var c in despues) c.Nuevo = !llavesHoy.Contains(Llave(c));

            return new ResumenPublicacionContenido
            {
                Cambios = elegidos,
                // Distintas si son todos; con una parte se suma (puede contar a alguien dos veces)
                Personas = elegidos.Count == lista.Cambios.Count ? lista.Personas : elegidos.Sum(c => c.Personas),
                Paginas = elegidos.SelectMany(c => (c.Paginas ?? "").Split(new[] { " · " }, StringSplitOptions.RemoveEmptyEntries)).Distinct().Count(),
                Conflictos = despues,
                ConflictosHoy = hoy.Count
            };
        }

        private static string Llave(Conflicto c)
        {
            return c.Severidad + "|" + c.IdPagina + "|" + c.Tipo + "|" + c.IdElemento + "|" + c.Motivo;
        }

        private static List<long> Ids(string csv)
        {
            if (string.IsNullOrWhiteSpace(csv)) return null;
            return csv.Split(',').Select(s => { long n; return long.TryParse(s.Trim(), out n) ? n : 0; }).Where(n => n > 0).ToList();
        }
    }
}
