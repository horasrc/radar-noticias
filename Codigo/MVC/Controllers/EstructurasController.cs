using System.Web.Mvc;
using Radar.Data;
using Radar.Filters;
using Radar.Models.Plantilla;

namespace Radar.Controllers
{
    /// <summary>
    /// Estructuras y puestos: alta y cambio de estructuras y de sus puestos, con el nivel
    /// y el alcance (tramo de control) que define qué ve cada puesto en indicadores y
    /// oportunidades. Solo el Administrador RADAR.
    /// </summary>
    [AutorizaEditor, PermitirEnEmulacion]
    public class EstructurasController : RadarJsonController
    {
        private readonly PlantillaRepositorio _repo;

        public EstructurasController() : this(new PlantillaRepositorio()) { }

        public EstructurasController(PlantillaRepositorio repo)
        {
            _repo = repo;
        }

        [HttpGet]
        public ActionResult Index()
        {
            return View();
        }

        /// <summary>Nueva estructura (sin id) o editar la estructura indicada.</summary>
        [HttpGet]
        public ActionResult Estructura(long? id)
        {
            ViewBag.Id = id;
            return View();
        }

        /// <summary>Nuevo puesto (con la estructura preseleccionada) o editar el puesto indicado.</summary>
        [HttpGet]
        public ActionResult Puesto(long? id, long? estructura)
        {
            ViewBag.Id = id;
            ViewBag.IdEstructura = estructura;
            return View();
        }

        [HttpGet]
        public ActionResult Lista()
        {
            return Responder(() => _repo.EstructurasAdm(), true);
        }

        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult GuardarEstructura(EstructuraAdm datos)
        {
            return Responder(() =>
            {
                if (datos == null) throw new DisenoException(50150, "No llegaron datos.", null);
                return new { Id = _repo.GuardarEstructura(datos, Usuario) };
            }, false, "Estructura guardada.");
        }

        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult GuardarPuesto(PuestoAdm datos)
        {
            return Responder(() =>
            {
                if (datos == null) throw new DisenoException(50155, "No llegaron datos.", null);
                return new { Id = _repo.GuardarPuesto(datos, Usuario) };
            }, false, "Puesto guardado.");
        }
    }
}
