using System.Web.Mvc;
using Radar.Render;
using Radar.Servicios;

namespace SitioPrueba
{
    /// <summary>Simula RadarController del portal (integración de los pasos 9 y 10).</summary>
    public class PortalController : Controller
    {
        public ActionResult Index()
        {
            var ctx = new ServicioEmulacion().Contexto(HttpContext);
            ViewBag.Ctx = ctx;
            ViewBag.PaginaRadar = ctx.UsuarioEfectivo == null ? null : new RadarPaginaServicio().PintarPaginaUsuario(ctx.UsuarioEfectivo);
            return View();
        }

        /// <summary>Una acción que registra algo (p. ej., gestionar una oportunidad). RN-17 la bloquea al emular.</summary>
        [HttpPost]
        public ActionResult Gestionar()
        {
            return Json(new { Ok = true, Mensaje = "Guardado" });
        }
    }
}
