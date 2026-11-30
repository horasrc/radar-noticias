using System;
using System.Linq;
using System.Web.Mvc;
using Radar.Data;
using Radar.Filters;
using Radar.Models.Diseno;
using Radar.Servicios;

namespace Radar.Controllers
{
    /// <summary>
    /// "Ver como" y cambio de estructura en el encabezado del portal (10.3, 10.4).
    /// Lo usa cualquier usuario autenticado; el servidor decide a quién puede emular (RN-14, RN-21).
    /// </summary>
    [Authorize]
    public class EmulacionController : RadarJsonController
    {
        private readonly ServicioEmulacion _servicio;
        private readonly PlantillaRepositorio _repo;

        public EmulacionController() : this(new ServicioEmulacion(), new PlantillaRepositorio()) { }

        public EmulacionController(ServicioEmulacion servicio, PlantillaRepositorio repo)
        {
            _servicio = servicio;
            _repo = repo;
        }

        /// <summary>RN-21: solo lista personas permitidas. Desde 3 caracteres, máximo 20.</summary>
        [HttpGet]
        public ActionResult Buscar(string texto, long? idEstructura, long? idNivel)
        {
            return Responder(() =>
            {
                var ctx = _servicio.Contexto(HttpContext);
                if (!ctx.PuedeEmular)
                    throw new DisenoException(50030, "No tienes permiso para ver como otra persona.", null);
                return _repo.BuscarEmulables(ctx.RegistroReal, ctx.EsAdministrador, texto, idEstructura, idNivel);
            }, true);
        }

        /// <summary>Estructuras y niveles para los filtros del selector "Ver como".</summary>
        [HttpGet]
        public ActionResult Catalogos()
        {
            return Responder(() =>
            {
                var c = _repo.Catalogos();
                return new { c.Estructuras, c.Niveles };
            }, true);
        }

        /// <summary>Inicia "Ver como" (RN-14, RN-18, RN-19, RN-22). Después el navegador recarga la página.</summary>
        [HttpPost, ValidaAntiforgeryJson, PermitirEnEmulacion]
        public ActionResult Iniciar(int registro, long? idEstructura)
        {
            return Responder(() =>
            {
                var em = _servicio.Iniciar(HttpContext, registro, idEstructura);
                return new { em.Registro, em.Nombre, em.NombreEstructura, em.NombrePuesto, em.Sucursal };
            }, false, "Ahora ves la página como otra persona.");
        }

        /// <summary>"Volver a mi vista" (RN-16).</summary>
        [HttpPost, ValidaAntiforgeryJson, PermitirEnEmulacion]
        public ActionResult Terminar()
        {
            return Responder(() => { _servicio.Terminar(HttpContext); return true; }, false, "Regresaste a tu vista.");
        }

        /// <summary>Dropdown "Estructura" para quien está en varias estructuras (10.3).</summary>
        [HttpPost, ValidaAntiforgeryJson, PermitirEnEmulacion]
        public ActionResult CambiarEstructura(long idEstructura)
        {
            return Responder(() => { _servicio.CambiarEstructura(HttpContext, idEstructura); return true; }, false);
        }

        /// <summary>Contexto actual (para depurar la integración o pintar el encabezado con JavaScript).</summary>
        [HttpGet]
        public ActionResult Contexto()
        {
            return Responder(() =>
            {
                var c = _servicio.Contexto(HttpContext);
                return new
                {
                    c.RegistroReal, c.EsAdministrador, c.PuedeEmular, c.Emulando, c.EsStaff, c.AbrirVerComo, c.Aviso,
                    Estructuras = c.Estructuras.Select(e => new { e.IdEstructura, e.NombreEstructura, e.NombrePuesto }),
                    EstructuraActual = c.EstructuraActual == null ? (long?)null : c.EstructuraActual.IdEstructura,
                    c.Emulacion, c.UsuarioEfectivo
                };
            }, true);
        }
    }
}
