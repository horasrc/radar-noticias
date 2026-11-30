using System;
using System.Linq;
using System.Web.Mvc;
using Radar.Data;
using Radar.Filters;
using Radar.Models.Plantilla;
using Radar.Servicios;

namespace Radar.Controllers
{
    /// <summary>
    /// P5 · Permisos de emulación (solo rol Administrador RADAR, sección 10.8).
    /// Reglas "quién puede emular a quién", probar permiso y bitácora.
    /// </summary>
    [AutorizaEditor, PermitirEnEmulacion]
    public class PermisosController : RadarJsonController
    {
        private readonly PlantillaRepositorio _repo;

        public PermisosController() : this(new PlantillaRepositorio()) { }

        public PermisosController(PlantillaRepositorio repo)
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
            return Responder(() => _repo.Catalogos(), true);
        }

        /// <summary>estado: vigentes | vencidas | todas.</summary>
        [HttpGet]
        public ActionResult Lista(string estado, string quienTipo, long? idEstructura)
        {
            return Responder(() => _repo.Permisos(estado, quienTipo, idEstructura), true);
        }

        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult Guardar(PermisoNuevo regla)
        {
            return Responder(() => _repo.GuardarPermiso(regla ?? new PermisoNuevo(), Usuario), false, "Regla creada.");
        }

        /// <summary>Borrado lógico; quien emule con esta regla regresa a su vista en la siguiente petición (RN-23).</summary>
        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult Desactivar(long idPermiso)
        {
            return Responder(() => { _repo.DesactivarPermiso(idPermiso, Usuario); return true; }, false, "Regla desactivada.");
        }

        /// <summary>Probar permiso: responde lo mismo que el comportamiento real (10.10).</summary>
        [HttpGet]
        public ActionResult Probar(int registroReal, int registroEmulado)
        {
            return Responder(() => _repo.ProbarPermiso(registroReal, registroEmulado), true);
        }

        /// <summary>Personas de la plantilla vigente (para elegir "quién" o "a quién").</summary>
        [HttpGet]
        public ActionResult BuscarPersona(string texto)
        {
            return Responder(() => _repo.BuscarEmulables(null, true, texto, null, null), true);
        }

        [HttpGet]
        public ActionResult Bitacora(DateTime? desde, DateTime? hasta, string real, int? registroEmulado)
        {
            return Responder(() => _repo.Bitacora(desde, hasta, real, registroEmulado), true);
        }

        /// <summary>Bitácora exportable a CSV.</summary>
        [HttpGet]
        public ActionResult BitacoraCsv(DateTime? desde, DateTime? hasta, string real, int? registroEmulado)
        {
            var filas = _repo.Bitacora(desde, hasta, real, registroEmulado);
            byte[] csv = EscritorCsv.Crear(
                new[] { "inicio", "fin", "motivo_fin", "segundos", "usuario_real", "registro_real", "nombre_real",
                        "registro_emulado", "nombre_emulado", "estructura", "id_permiso", "administrador", "origen", "ip", "pagina" },
                filas.Select(f => new object[]
                {
                    f.FecInicio.ToString("yyyy-MM-dd HH:mm:ss"), f.FecFin.HasValue ? f.FecFin.Value.ToString("yyyy-MM-dd HH:mm:ss") : "",
                    f.MotivoFin, f.Segundos, f.UsuarioReal, f.RegistroReal, f.NombreReal, f.RegistroEmulado, f.NombreEmulado,
                    f.NombreEstructura, f.IdPermiso, f.EsAdministrador ? "si" : "no", f.Origen, f.Ip, f.Pagina
                }));
            return File(csv, "text/csv", "bitacora_emulacion_" + DateTime.Now.ToString("yyyyMMdd_HHmm") + ".csv");
        }
    }
}
