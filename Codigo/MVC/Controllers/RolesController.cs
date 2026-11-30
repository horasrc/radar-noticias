using System.Web.Mvc;
using Radar.Data;
using Radar.Filters;
using Radar.Models.Publicacion;

namespace Radar.Controllers
{
    /// <summary>
    /// P8 · 3. Seguridad y administración: quién es Administrador RADAR, Staff de
    /// contenidos o Gestor de grupos (y de qué grupos). Solo el Administrador RADAR.
    /// </summary>
    [AutorizaEditor, PermitirEnEmulacion]
    public class RolesController : RadarJsonController
    {
        private readonly PublicacionRepositorio _repo;

        public RolesController() : this(new PublicacionRepositorio()) { }

        public RolesController(PublicacionRepositorio repo)
        {
            _repo = repo;
        }

        [HttpGet]
        public ActionResult Index()
        {
            return View();
        }

        [HttpGet]
        public ActionResult Catalogos()
        {
            return Responder(() => _repo.RolesCatalogos(), true);
        }

        [HttpGet]
        public ActionResult Lista(bool soloActivos = true)
        {
            return Responder(() => _repo.Roles(soloActivos), true);
        }

        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult Guardar(UsuarioRol datos)
        {
            return Responder(() =>
            {
                if (datos == null) throw new DisenoException(50120, "No llegaron datos.", null);
                return new { Id = _repo.GuardarRol(datos, Usuario) };
            }, false, "Rol guardado. Aplica desde la siguiente pantalla que abra esa persona.");
        }

        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult Activar(long id, bool activo)
        {
            return Responder(() => { _repo.ActivarRol(id, activo, Usuario); return true; }, false, activo ? "Rol activado." : "Rol desactivado.");
        }
    }
}
