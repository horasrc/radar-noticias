using System;
using System.Collections.Generic;
using System.Linq;
using System.Web.Mvc;
using Radar.Data;
using Radar.Filters;
using Radar.Models.Diseno;
using Radar.Models.Publicacion;
using Radar.Render;
using Radar.Servicios;

namespace Radar.Controllers
{
    /// <summary>
    /// Editor visual de secciones (sección 7 del diseño funcional).
    /// Todas las acciones de datos reciben y regresan JSON con la forma
    /// { Ok, Mensaje, Codigo, Datos }. Los errores de negocio de los SP
    /// (THROW 50001..50099) llegan como Ok = false con su mensaje.
    /// </summary>
    [AutorizaRadar(PerfilRadar.Admin, PerfilRadar.Staff), PermitirEnEmulacion]   // P8: el Staff edita; solo ADMIN publica
    public class DisenoController : RadarJsonController
    {
        private readonly DisenoRepositorio _repo;

        public DisenoController() : this(new DisenoRepositorio()) { }

        public DisenoController(DisenoRepositorio repo)
        {
            _repo = repo;
        }

        // ==============================================================
        // P1 · Lista de páginas
        // ==============================================================

        [HttpGet]
        public ActionResult Index()
        {
            return View(_repo.ListaPaginas(null));
        }

        [HttpGet]
        public ActionResult Paginas(long? idOrigen)
        {
            return Responder(() => _repo.ListaPaginas(idOrigen), true);
        }

        [HttpGet]
        public ActionResult Catalogos()
        {
            return Responder(() => _repo.Catalogos(), true);
        }

        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult GuardarPagina(PaginaDatos datos)
        {
            return Responder(() => _repo.GuardarPagina(datos, Usuario), false, "Página guardada.");
        }

        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult DuplicarPagina(long idPagina, PaginaDatos destino)
        {
            return Responder(() => _repo.DuplicarPagina(idPagina, destino, Usuario), false, "Página duplicada.");
        }

        // ==============================================================
        // P2 · Editor
        // ==============================================================

        /// <summary>Abre el editor y toma el candado (RN-11). Si otro lo tiene, abre en solo lectura.</summary>
        [HttpGet]
        public ActionResult Editor(long idPagina)
        {
            ResultadoBloqueo bloqueo;
            try
            {
                bloqueo = _repo.Bloqueo(idPagina, Usuario, true);
            }
            catch (DisenoException ex)
            {
                TempData["RadarEditorError"] = ex.Message;
                return RedirectToAction("Index");
            }

            ViewBag.IdPagina = idPagina;
            ViewBag.SoloLectura = !bloqueo.Ok;
            ViewBag.MensajeBloqueo = bloqueo.Ok ? null : bloqueo.Mensaje;
            return View();
        }

        [HttpGet]
        public ActionResult Paleta(long idPagina)
        {
            return Responder(() => _repo.Paleta(idPagina), true);
        }

        [HttpGet]
        public ActionResult CargarLienzo(long idPagina, long? idPadre)
        {
            return Responder(() => _repo.CargarLienzo(idPagina, idPadre), true);
        }

        /// <summary>
        /// Guarda el lienzo como borrador (RN-09). Regresa el mapa
        /// { "-1": 345 } de ids temporales a ids reales (ajuste P5).
        /// </summary>
        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult GuardarLienzo(GuardarLienzoPeticion peticion)
        {
            if (peticion == null)
                return Json(new RespuestaSimple { Ok = false, Mensaje = "No llegó el diseño." });

            return Responder(() => _repo.GuardarLienzo(peticion, Usuario), false, "Cambios guardados.");
        }

        /// <summary>Renueva el candado mientras el administrador sigue en el editor.</summary>
        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult Renovar(long idPagina)
        {
            return ResponderBloqueo(() => _repo.Bloqueo(idPagina, Usuario, true));
        }

        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult Liberar(long idPagina)
        {
            return ResponderBloqueo(() => _repo.Bloqueo(idPagina, Usuario, false));
        }

        // ==============================================================
        // Publicar · Versiones · Restaurar
        // ==============================================================

        /// <summary>
        /// P8 · 2b / 2e. Antes de publicar: qué cambia en el layout, qué cambios de contenido
        /// pendientes tocan la página, a quién le llega (población) y los conflictos.
        /// </summary>
        [HttpGet]
        public ActionResult ResumenPublicacion(long idPagina)
        {
            return Responder(() =>
            {
                var pub = new PublicacionRepositorio();
                var borrador = _repo.GetDiseno(idPagina, null);
                var publicado = _repo.GetPublicado(idPagina);
                return new ResumenPublicacionPagina
                {
                    IdPagina = idPagina,
                    VersionPublicada = publicado == null ? (int?)null : publicado.NumVersion,
                    CambiosDiseno = ServicioPublicacion.DiferenciasDiseno(publicado == null ? null : publicado.DisenoJson, borrador == null ? null : borrador.DisenoJson),
                    CambiosContenido = pub.Lista("pendiente", null, idPagina).Cambios,
                    Poblacion = pub.Poblacion(idPagina),
                    Conflictos = pub.Conflictos(idPagina, null, false),
                    ConflictosConContenido = pub.Conflictos(idPagina, null, true),
                    PuedePublicar = ServicioRoles.Perfil(HttpContext).PuedePublicar
                };
            }, true);
        }

        /// <summary>
        /// Publica el layout (versión N+1) y, si se pide, los cambios de contenido pendientes
        /// que tocan la página, todo en una transacción. Exige confirmar la población (2b).
        /// </summary>
        [HttpPost, ValidaAntiforgeryJson, AutorizaRadar(PerfilRadar.Admin)]
        public ActionResult Publicar(long idPagina, string comentario, bool confirmaPoblacion = false, List<long> idsCambios = null)
        {
            try
            {
                if (!confirmaPoblacion) throw new DisenoException(50131, "Confirma la población objetivo antes de publicar.", null);
                if (string.IsNullOrWhiteSpace(comentario)) throw new DisenoException(50001, "El comentario de la publicación es obligatorio.", null);

                var pub = new PublicacionRepositorio();
                bool conContenido = idsCambios != null && idsCambios.Count > 0;
                var errores = pub.Conflictos(idPagina, null, conContenido).Where(c => c.Severidad == "error").ToList();
                if (errores.Count > 0)
                    return JsonGrande(new RespuestaSimple
                    {
                        Ok = false, Codigo = 50132, Mensaje = "No se puede publicar: hay conflictos que dejarían bloques vacíos o noticias sin mostrarse.",
                        Datos = new { Conflictos = errores }
                    }, false);

                var borrador = _repo.GetDiseno(idPagina, null);
                var publicado = _repo.GetPublicado(idPagina);
                var cambios = ServicioPublicacion.DiferenciasDiseno(publicado == null ? null : publicado.DisenoJson, borrador == null ? null : borrador.DisenoJson);
                int personas = pub.Poblacion(idPagina).Personas;
                string resumen = ServicioContenido.Escribir(new { CambiosDiseno = cambios, CambiosContenido = idsCambios, Personas = personas });

                PublicarRespuesta r = null;
                long? idPublicacion = null;
                if (conContenido)
                {
                    var rc = new ServicioContenido().Publicar(idsCambios, comentario.Trim(), Usuario, idPagina, personas, resumen, s =>
                    {
                        r = new DisenoRepositorio(s).Publicar(idPagina, comentario, Usuario);
                        if (!r.Ok) throw new DisenoException(50132, r.Mensaje, null);
                        new PublicacionRepositorio(s).FotoVersion(idPagina, personas, resumen);
                    });
                    if (!rc.Ok) return JsonGrande(new RespuestaSimple { Ok = false, Mensaje = rc.Mensaje, Datos = rc }, false);
                    idPublicacion = rc.IdPublicacion;
                }
                else
                {
                    r = _repo.Publicar(idPagina, comentario, Usuario);
                    if (r.Ok) pub.FotoVersion(idPagina, personas, resumen);
                }

                if (r.Ok) RadarPaginaServicio.Invalidar();   // el usuario final ve la versión nueva
                string mensaje = r.Mensaje + (conContenido ? " Con " + idsCambios.Count + " cambio(s) de contenido." : "") +
                                 (r.Ok ? " Llega a " + personas + " persona(s)." : "");
                return JsonGrande(new RespuestaSimple
                {
                    Ok = r.Ok, Mensaje = mensaje,
                    Datos = new { r.NumVersion, r.Errores, IdPublicacion = idPublicacion, Personas = personas }
                }, false);
            }
            catch (Exception ex)
            {
                return Error(ex);
            }
        }

        /// <summary>P8 · 2e. Antes de restaurar: qué ya no existe, está inactivo o cambió desde esa versión.</summary>
        [HttpGet]
        public ActionResult RevisarVersion(long idPagina, int numVersion)
        {
            return Responder(() => new PublicacionRepositorio().RevisarVersion(idPagina, numVersion), true);
        }

        [HttpGet]
        public ActionResult Versiones(long idPagina)
        {
            return Responder(() => _repo.Versiones(idPagina), true);
        }

        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult Restaurar(long idPagina, int numVersion)
        {
            try
            {
                string mensaje = _repo.Restaurar(idPagina, numVersion, Usuario);
                return Json(new RespuestaSimple { Ok = true, Mensaje = mensaje });
            }
            catch (Exception ex)
            {
                return Error(ex);
            }
        }

        // ==============================================================
        // P4 · Vista previa ("Ver como")
        // ==============================================================

        /// <summary>Personas para "Ver como" (desde 3 caracteres, máximo 20; una fila por persona y estructura).</summary>
        [HttpGet]
        public ActionResult BuscarEmpleado(string texto)
        {
            return Responder(() => _repo.BuscarEmpleado(texto), true);
        }

        /// <summary>
        /// La página como la verá el usuario final, con los datos reales del empleado elegido.
        /// Se abre dentro de un iframe del modal P4. Usa el mismo render que la página final y
        /// el mismo mecanismo de emulación (RN-20): queda en la bitácora (RN-18).
        ///   numVersion = N      -> foto de la versión N ("Ver" en el historial)
        ///   publicada = true    -> versión publicada
        ///   (ninguno)           -> borrador actual
        /// </summary>
        [HttpGet]
        public ActionResult VistaPrevia(long idPagina, int? registro, long? idEstructura, int? numVersion, bool publicada = false)
        {
            var modelo = new VistaPreviaModelo();
            try
            {
                DisenoPublicado diseno;
                if (publicada)
                {
                    diseno = _repo.GetPublicado(idPagina);
                    modelo.Modo = diseno == null ? null : "Versión publicada (v" + diseno.NumVersion + ")";
                }
                else
                {
                    diseno = _repo.GetDiseno(idPagina, numVersion);
                    modelo.Modo = numVersion.HasValue ? "Versión " + numVersion.Value : "Borrador actual";
                }

                if (diseno == null || string.IsNullOrEmpty(diseno.DisenoJson))
                {
                    modelo.Error = publicada ? "Esta página aún no tiene una versión publicada." : "No hay diseño para mostrar.";
                    return View(modelo);
                }

                var foto = RadarPaginaServicio.Leer(diseno.DisenoJson);
                modelo.Titulo = foto.NombrePagina;

                if (!registro.HasValue)
                {
                    modelo.Error = "Elige a la persona con la que quieres ver la página.";
                    return View(modelo);
                }

                modelo.Empleado = _repo.GetEmpleado(registro.Value, idEstructura);
                if (modelo.Empleado == null)
                {
                    modelo.Error = "No se encontró al empleado " + registro.Value + ".";
                    return View(modelo);
                }

                // RN-18 / RN-20: la vista previa queda en bitácora como una emulación del administrador
                if (modelo.Empleado.IdEstructura.HasValue)
                {
                    var proveedor = ServicioEmulacion.ProveedorUsuario;
                    new PlantillaRepositorio().IniciarEmulacion(
                        proveedor.Registro(HttpContext), Usuario, true, modelo.Empleado.Registro, modelo.Empleado.IdEstructura,
                        "vista_previa", Request.UserHostAddress, "Editor · " + foto.NombrePagina);
                }

                var usuario = new UsuarioEfectivo
                {
                    RegistroReal = null,
                    RegistroEmulado = modelo.Empleado.Registro,
                    CvePuesto = modelo.Empleado.CvePuesto,
                    Cencos = modelo.Empleado.Cencos,
                    IdOrigen = foto.IdOrigen,
                    IdEstructura = modelo.Empleado.IdEstructura,
                    IdNivel = modelo.Empleado.IdNivel
                };

                var servicio = new RadarPaginaServicio(_repo, null, null);
                modelo.Html = servicio.PintarJson(diseno.DisenoJson, numVersion, usuario).Html;
                modelo.PaginaQueVe = servicio.NombrePaginaParaUsuario(usuario);
            }
            catch (DisenoException ex)
            {
                modelo.Error = ex.Message;
            }
            return View(modelo);
        }

        // ==============================================================
        // Auxiliares
        // ==============================================================

        private ActionResult ResponderBloqueo(Func<ResultadoBloqueo> accion)
        {
            try
            {
                ResultadoBloqueo r = accion();
                return Json(new RespuestaSimple { Ok = r.Ok, Mensaje = r.Mensaje, Codigo = r.Ok ? (int?)null : 50011, Datos = r });
            }
            catch (Exception ex)
            {
                return Error(ex);
            }
        }
    }
}
