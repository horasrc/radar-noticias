using System;
using System.Linq;
using System.Web;
using System.Web.Mvc;
using Radar.Data;
using Radar.Filters;
using Radar.Render;
using Radar.Servicios;

namespace Radar.Controllers
{
    /// <summary>
    /// P6 · Carga de plantilla y cartera por CSV o Excel (sección 10.9).
    /// Sube a la misma tabla de paso que el ETL y usa los mismos SP de validación y aplicación.
    /// </summary>
    [AutorizaEditor, PermitirEnEmulacion]
    public class CargasController : RadarJsonController
    {
        private readonly PlantillaRepositorio _repo;

        public CargasController() : this(new PlantillaRepositorio()) { }

        public CargasController(PlantillaRepositorio repo)
        {
            _repo = repo;
        }

        [HttpGet]
        public ActionResult Index()
        {
            return View();
        }

        /// <summary>
        /// Recibe el archivo (multipart: tipo + archivo), lo copia a la tabla de paso y lo valida.
        /// Regresa errores y diferencias contra la plantilla vigente.
        /// </summary>
        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult Subir(string tipo, HttpPostedFileBase archivo)
        {
            return Responder(() =>
            {
                string tipoCarga = string.Equals(tipo, "CARTERA", StringComparison.OrdinalIgnoreCase) ? "CARTERA" : "PLANTILLA";
                if (archivo == null || archivo.ContentLength == 0)
                    throw new DisenoException(50064, "Elige un archivo.", null);
                if (archivo.ContentLength > LectorArchivoCarga.MaxBytes)
                    throw new DisenoException(50065, "El archivo pasa de 10 MB.", null);

                string nombre = System.IO.Path.GetFileName(archivo.FileName ?? "archivo");
                var leido = LectorArchivoCarga.Leer(archivo.InputStream, nombre, tipoCarga);

                long idCarga = _repo.CrearCarga(tipoCarga, leido.Origen, nombre, Usuario);
                try
                {
                    _repo.LlenarPaso(idCarga, tipoCarga, leido.Filas);
                }
                catch
                {
                    _repo.CancelarCarga(idCarga, Usuario);   // no deja una carga "en proceso" colgada (RN-24)
                    throw;
                }
                return _repo.ValidarCarga(idCarga, Usuario);
            }, false);
        }

        [HttpGet]
        public ActionResult Detalle(long idCarga)
        {
            return Responder(() => _repo.DetalleCarga(idCarga), true);
        }

        /// <summary>RN-25: con más de 10 % de bajas, confirmacion debe ser "CONFIRMAR".</summary>
        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult Aplicar(long idCarga, string confirmacion)
        {
            return Responder(() =>
            {
                var r = _repo.AplicarCarga(idCarga, Usuario, confirmacion);
                RadarPaginaServicio.Invalidar();   // RN-26: refresca la caché de páginas por estructura
                return r;
            }, false);
        }

        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult Cancelar(long idCarga)
        {
            return Responder(() => { _repo.CancelarCarga(idCarga, Usuario); return true; }, false, "Carga descartada.");
        }

        [HttpGet]
        public ActionResult Historial(string tipo)
        {
            return Responder(() => _repo.HistorialCargas(tipo), true);
        }

        /// <summary>Tabla de errores descargable (fila, columna, valor, mensaje).</summary>
        [HttpGet]
        public ActionResult Errores(long idCarga)
        {
            var errores = _repo.ErroresCarga(idCarga);
            byte[] csv = EscritorCsv.Crear(new[] { "fila", "columna", "valor", "mensaje" },
                errores.Select(e => new object[] { e.NumFila, e.Columna, e.Valor, e.Mensaje }));
            return File(csv, "text/csv", "errores_carga_" + idCarga + ".csv");
        }

        /// <summary>Layout de ejemplo para descargar (10.9).</summary>
        [HttpGet]
        public ActionResult Layout(string tipo)
        {
            bool cartera = string.Equals(tipo, "CARTERA", StringComparison.OrdinalIgnoreCase);
            byte[] csv = cartera
                ? EscritorCsv.Crear(LayoutCarga.Cartera, new[]
                  {
                      new object[] { "55555556", "Seguros BDM", "W1151" },
                      new object[] { "55555556", "Seguros BDM", "V0448" }
                  })
                : EscritorCsv.Crear(LayoutCarga.Plantilla, new[]
                  {
                      new object[] { "55555555", "Juan López", "200103", "Sucursales", "1", "Metro Sur", "2", "Centro Histórico", "3", "Nuevo León", "99", "W1151", "0" },
                      new object[] { "55555556", "Pedro Ramírez", "200132", "Seguros BDM", "1", "Metro Sur", "2", "Centro Histórico", "", "", "99", "", "0" },
                      new object[] { "44444444", "Sofía Staff", "999999", "Staff", "", "", "", "", "", "", "50", "", "1" }
                  });
            return File(csv, "text/csv", cartera ? "layout_cartera.csv" : "layout_plantilla.csv");
        }
    }
}
