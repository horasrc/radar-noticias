using System.Web.Mvc;
using Radar.Data;
using Radar.Filters;
using Radar.Models.Jerarquia;

namespace Radar.Controllers
{
    /// <summary>
    /// Fase 4 · Jerarquía de las estructuras: estado de cada estructura, árbol publicado (con
    /// superiores / dependientes y "mover a"), historial de cargas y poblaciones congeladas de
    /// noticias y encuestas con su avance. Solo el Administrador RADAR.
    /// </summary>
    [AutorizaEditor, PermitirEnEmulacion]
    public class JerarquiaController : RadarJsonController
    {
        private readonly JerarquiaRepositorio _repo;

        public JerarquiaController() : this(new JerarquiaRepositorio()) { }

        public JerarquiaController(JerarquiaRepositorio repo)
        {
            _repo = repo;
        }

        [HttpGet]
        public ActionResult Index()
        {
            return View();
        }

        // ---------------- Estructuras, árbol y cargas ----------------

        [HttpGet]
        public ActionResult Resumen()
        {
            return Responder(() => _repo.Resumen(), true);
        }

        [HttpGet]
        public ActionResult Arbol(long idEstructura, int? cveMes)
        {
            return Responder(() => _repo.Arbol(idEstructura, cveMes), true);
        }

        [HttpGet]
        public ActionResult Consulta(long idEstructura, long registro, string modo)
        {
            return Responder(() => _repo.Consulta(idEstructura, registro, modo), true);
        }

        [HttpGet]
        public ActionResult Cargas(long? idEstructura)
        {
            return Responder(() => _repo.Cargas(idEstructura), true);
        }

        [HttpGet]
        public ActionResult DetalleCarga(long id)
        {
            return Responder(() => _repo.DetalleCarga(id), true);
        }

        /// <summary>Genera la jerarquía desde su fuente; sin IdEstructura, todas.</summary>
        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult Generar(JerarquiaPeticion datos)
        {
            return Responder(() =>
            {
                _repo.Generar(datos == null ? null : datos.IdEstructura, Usuario);
                return _repo.Resumen();
            }, false, "Jerarquía generada.");
        }

        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult Regenerar(JerarquiaPeticion datos)
        {
            return Responder(() =>
            {
                _repo.Regenerar(Requerido(datos == null ? null : datos.IdEstructura));
                return _repo.Resumen();
            }, false, "Cierre regenerado.");
        }

        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult Usar(JerarquiaPeticion datos)
        {
            return Responder(() =>
            {
                _repo.Usar(Requerido(datos == null ? null : datos.IdEstructura), datos.Usa, Usuario);
                return _repo.Resumen();
            }, false, datos != null && datos.Usa ? "El portal usará la jerarquía." : "El portal usará la plantilla.");
        }

        /// <summary>Crea y valida la carga que mueve el nodo; regresa la carga y sus diferencias.</summary>
        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult Mover(JerarquiaPeticion datos)
        {
            return Responder(() =>
            {
                if (datos == null) throw new DisenoException(50211, "No llegaron datos.", null);
                long id = _repo.Mover(Requerido(datos.IdEstructura), datos.ClaveNodo, datos.ClaveNuevoPadre, Usuario);
                return _repo.DetalleCarga(id);
            }, false);
        }

        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult PublicarCarga(JerarquiaPeticion datos)
        {
            return Responder(() =>
            {
                long id = Requerido(datos == null ? null : datos.IdCarga);
                _repo.PublicarCarga(id, Usuario);
                return _repo.DetalleCarga(id);
            }, false, "Cambio publicado.");
        }

        // ---------------- Poblaciones congeladas ----------------

        [HttpGet]
        public ActionResult Ejecuciones(string estado)
        {
            return Responder(() => _repo.Ejecuciones(estado), true);
        }

        [HttpGet]
        public ActionResult Encuestas()
        {
            return Responder(() => _repo.Encuestas(), true);
        }

        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult Simular(CongelarPeticion datos)
        {
            return Responder(() =>
            {
                if (datos == null) throw new DisenoException(50200, "No llegaron datos.", null);
                return _repo.Simular(datos, Usuario);
            }, false);
        }

        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult Congelar(CongelarPeticion datos)
        {
            return Responder(() =>
            {
                if (datos == null) throw new DisenoException(50200, "No llegaron datos.", null);
                return new { Id = _repo.Congelar(datos, Usuario) };
            }, false, "Población congelada.");
        }

        [HttpGet]
        public ActionResult Ejecucion(long id)
        {
            return Responder(() => _repo.Ejecucion(id), true);
        }

        [HttpGet]
        public ActionResult Avance(long id)
        {
            return Responder(() => _repo.Avance(id), true);
        }

        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult Cancelar(JerarquiaPeticion datos)
        {
            return Responder(() =>
            {
                _repo.Cancelar(Requerido(datos == null ? null : datos.IdEjecucion), datos.Motivo, Usuario);
                return null;
            }, false, "Ejecución cancelada.");
        }

        private static long Requerido(long? id)
        {
            if (!id.HasValue) throw new DisenoException(50214, "Falta indicar el elemento.", null);
            return id.Value;
        }
    }
}
