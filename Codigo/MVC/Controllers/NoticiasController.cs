using System;
using System.Collections.Generic;
using System.Linq;
using System.Web.Mvc;
using Radar.Data;
using Radar.Filters;
using Radar.Models.Noticias;
using Radar.Servicios;

namespace Radar.Controllers
{
    /// <summary>
    /// P7 · Administrador de noticias. Alta y mantenimiento de Vistas, Secciones, Grupos,
    /// Noticias (con su jerarquía padre / hija), Plantillas HTML, Acciones (tipos de objeto y
    /// objetos), Iconos y Colores.
    ///
    /// P8 · Los cambios no tocan producción: quedan pendientes hasta publicarlos (ServicioContenido)
    /// y cada rol ve y cambia solo lo suyo (ServicioRoles):
    ///   ADMIN y STAFF: todo el contenido. GESTOR: solo noticias de sus grupos.
    /// </summary>
    [AutorizaRadar(PerfilRadar.Admin, PerfilRadar.Staff, PerfilRadar.Gestor), PermitirEnEmulacion]
    public class NoticiasController : RadarJsonController
    {
        private static readonly string[] TiposActivables =
            { "vista", "seccion", "grupo", "plantilla", "tipo_objeto", "objeto", "icono", "color", "noticia" };

        private readonly NoticiasRepositorio _repo;
        private readonly PlantillaRepositorio _plantilla;
        private readonly ServicioContenido _contenido;

        public NoticiasController() : this(new NoticiasRepositorio(), new PlantillaRepositorio(), new ServicioContenido()) { }

        public NoticiasController(NoticiasRepositorio repo, PlantillaRepositorio plantilla, ServicioContenido contenido)
        {
            _repo = repo;
            _plantilla = plantilla;
            _contenido = contenido;
        }

        private PerfilRadar Perfil { get { return ServicioRoles.Perfil(HttpContext); } }

        [HttpGet]
        public ActionResult Index()
        {
            ViewBag.Perfil = Perfil;
            return View();
        }

        // ---------------- Lecturas (producción + cambios pendientes) ----------------

        [HttpGet]
        public ActionResult Arbol()
        {
            return Responder(() =>
            {
                var a = _contenido.Arbol();
                var p = Perfil;
                if (p.SoloSusGrupos)
                {
                    // El gestor ve solo el camino Vista › Sección › Grupo de sus grupos
                    var ids = p.IdsGrupos;
                    a.Grupos = a.Grupos.Where(g => g.IdGrupo.HasValue && ids.Contains(g.IdGrupo.Value)).ToList();
                    var secciones = a.Grupos.Select(g => g.IdSeccion).Distinct().ToList();
                    a.Secciones = a.Secciones.Where(s => s.IdSeccion.HasValue && secciones.Contains(s.IdSeccion.Value)).ToList();
                    var vistas = a.Secciones.Select(s => s.IdVista).Distinct().ToList();
                    a.Vistas = a.Vistas.Where(v => v.IdVista.HasValue && vistas.Contains(v.IdVista.Value)).ToList();
                }
                return a;
            }, true);
        }

        [HttpGet]
        public ActionResult Catalogos()
        {
            return Responder(() => _contenido.Catalogos(), true);
        }

        [HttpGet]
        public ActionResult Lista(long? idGrupo, long? idSeccion, int? registro, string texto, bool soloActivas = true, int top = 200)
        {
            return Responder(() =>
            {
                if (idGrupo.HasValue) RevisarGrupo(idGrupo.Value);
                return _contenido.Noticias(idGrupo, idSeccion, registro, texto, soloActivas, Math.Max(1, Math.Min(top, 1000)), Perfil);
            }, true);
        }

        [HttpGet]
        public ActionResult Noticia(long id)
        {
            return Responder(() =>
            {
                var n = _contenido.Noticia(id);
                if (n == null) throw new DisenoException(50107, "La noticia ya no existe.", null);
                RevisarGrupo(n.IdGrupo);
                return n;
            }, true);
        }

        /// <summary>Personas de la plantilla vigente (destinatario de la noticia).</summary>
        [HttpGet]
        public ActionResult BuscarPersona(string texto)
        {
            return Responder(() => _plantilla.BuscarEmulables(null, true, texto, null, null), true);
        }

        /// <summary>Comodines que la plantilla usa y los que el portal no reconocería.</summary>
        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult RevisarPlantilla(string detalle)
        {
            return Responder(() => new
            {
                Desconocidos = ValidadorNoticias.ComodinesDesconocidos(detalle),
                Conocidos = ValidadorNoticias.Comodines
            }, false);
        }

        // ---------------- Altas y cambios (quedan pendientes) ----------------

        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult GuardarVista(AdmVista datos)
        {
            return Guardar(datos, ValidadorNoticias.Vista, d => _contenido.GuardarVista(d, Usuario));
        }

        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult GuardarSeccion(AdmSeccion datos)
        {
            return Guardar(datos, ValidadorNoticias.Seccion, d => _contenido.GuardarSeccion(d, Usuario));
        }

        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult GuardarGrupo(AdmGrupo datos)
        {
            return Guardar(datos, ValidadorNoticias.Grupo, d => _contenido.GuardarGrupo(d, Usuario));
        }

        [HttpPost, ValidaAntiforgeryJson, ValidateInput(false)]
        public ActionResult GuardarPlantilla(AdmPlantilla datos)
        {
            return Guardar(datos, ValidadorNoticias.Plantilla, d => _contenido.GuardarPlantilla(d, Usuario));
        }

        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult GuardarTipoObjeto(AdmTipoObjeto datos)
        {
            return Guardar(datos, ValidadorNoticias.TipoObjeto, d => _contenido.GuardarTipoObjeto(d, Usuario));
        }

        [HttpPost, ValidaAntiforgeryJson, ValidateInput(false)]
        public ActionResult GuardarObjeto(AdmObjeto datos)
        {
            return Guardar(datos, ValidadorNoticias.Objeto, d => _contenido.GuardarObjeto(d, Usuario));
        }

        /// <summary>Iconos y colores solo alimentan los selectores: se guardan directo.</summary>
        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult GuardarIcono(AdmIcono datos)
        {
            return Guardar(datos, ValidadorNoticias.Icono_, d => Directo(_repo.GuardarIcono(d, Usuario), "Icono guardado."));
        }

        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult GuardarColor(AdmColor datos)
        {
            return Guardar(datos, ValidadorNoticias.Color_, d => Directo(_repo.GuardarColor(d, Usuario), "Color guardado."));
        }

        [HttpPost, ValidaAntiforgeryJson, ValidateInput(false)]
        public ActionResult GuardarNoticia(AdmNoticia datos)
        {
            return Guardar(datos, ValidadorNoticias.Noticia, d =>
            {
                RevisarGrupo(d.IdGrupo);
                if (d.IdNoticia.HasValue)
                {
                    var actual = _repo.Noticia(d.IdNoticia.Value);
                    if (actual != null) RevisarGrupo(actual.IdGrupo);
                }
                return _contenido.GuardarNoticia(d, Usuario);
            }, true);
        }

        /// <summary>
        /// Requisito1 · punto 1: noticias con conexión de los grupos y secciones colocados en un
        /// lienzo del editor (ids separados por coma), para dibujar sus flechas.
        /// </summary>
        [HttpGet]
        public ActionResult Conexiones(string grupos, string secciones)
        {
            return Responder(() =>
            {
                var r = new List<ConexionNoticia>();
                var vistos = new HashSet<long>();
                Action<AdmNoticiaLista> agregar = l =>
                {
                    foreach (var f in l.Filas)
                    {
                        if (!f.IdVistaDestino.HasValue && !f.IdSeccionDestino.HasValue && !f.IdGrupoNoticiaDestino.HasValue) continue;
                        if (!vistos.Add(f.IdNoticia)) continue;
                        r.Add(new ConexionNoticia
                        {
                            IdNoticia = f.IdNoticia, Nombre = f.Val1 ?? f.Val2 ?? "(sin texto)", IdGrupo = f.IdGrupo, IdSeccion = f.IdSeccion,
                            IdVistaDestino = f.IdVistaDestino, IdSeccionDestino = f.IdSeccionDestino,
                            IdGrupoNoticiaDestino = f.IdGrupoNoticiaDestino, Pendiente = f.Pendiente
                        });
                    }
                };
                foreach (long g in Ids(grupos)) agregar(_contenido.Noticias(g, null, null, null, true, 1000, Perfil));
                foreach (long s in Ids(secciones)) agregar(_contenido.Noticias(null, s, null, null, true, 1000, Perfil));
                return r;
            }, true);
        }

        /// <summary>Requisito1 · punto 1: cambia solo la conexión de una noticia (queda pendiente de publicar).</summary>
        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult GuardarDestino(DestinoNoticiaPeticion datos)
        {
            return ResponderResultado(() =>
            {
                if (datos == null || datos.IdNoticia <= 0) throw new DisenoException(ValidadorNoticias.CodigoCampo, "Elige la noticia.", null);
                var n = _contenido.Noticia(datos.IdNoticia);
                if (n == null) throw new DisenoException(50107, "La noticia ya no existe.", null);
                RevisarGrupo(n.IdGrupo);
                n.IdVistaDestino = datos.IdVistaDestino;
                n.IdSeccionDestino = datos.IdSeccionDestino;
                n.IdGrupoNoticiaDestino = datos.IdGrupoNoticiaDestino;
                return _contenido.GuardarNoticia(n, Usuario);
            });
        }

        private static IEnumerable<long> Ids(string csv)
        {
            if (string.IsNullOrWhiteSpace(csv)) yield break;
            foreach (var s in csv.Split(','))
            {
                long n;
                if (long.TryParse(s.Trim(), out n) && n > 0) yield return n;
            }
        }

        /// <summary>Asigna una acción a varias noticias (también desde el editor de páginas).</summary>
        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult AsignarAccion(AsignarAccionPeticion datos)
        {
            return ResponderResultado(() =>
            {
                if (datos == null || datos.IdObjeto <= 0) throw new DisenoException(ValidadorNoticias.CodigoCampo, "Elige la acción.", null);
                if ((datos.Ids == null || datos.Ids.Count == 0) && !datos.IdGrupo.HasValue)
                    throw new DisenoException(ValidadorNoticias.CodigoCampo, "Elige al menos una noticia.", null);
                if (datos.AccionPersona != null && datos.AccionPersona.Length > 100)
                    throw new DisenoException(ValidadorNoticias.CodigoCampo, "El parámetro de la acción admite máximo 100 caracteres.", null);
                if (Perfil.SoloSusGrupos)
                {
                    if (datos.IdGrupo.HasValue) RevisarGrupo(datos.IdGrupo.Value);
                    foreach (long id in datos.Ids ?? new List<long>())
                    {
                        var n = _repo.Noticia(id);
                        if (n != null) RevisarGrupo(n.IdGrupo);
                    }
                }
                return _contenido.AsignarAccion(datos, Usuario);
            });
        }

        [HttpPost, ValidaAntiforgeryJson]
        public ActionResult Activar(string tipo, long id, bool activo)
        {
            return ResponderResultado(() =>
            {
                if (!TiposActivables.Contains(tipo ?? ""))
                    throw new DisenoException(ValidadorNoticias.CodigoCampo, "Tipo de elemento no reconocido.", null);
                if (tipo == "noticia")
                {
                    var n = _repo.Noticia(id);
                    if (n != null) RevisarGrupo(n.IdGrupo);
                }
                else if (!Perfil.PuedeEditarContenido) throw SinPermiso();
                return _contenido.Activar(tipo, id, activo, Usuario);
            });
        }

        // ------------------------------------------------------------------

        private ActionResult Guardar<T>(T datos, Action<T> validar, Func<T, ServicioContenido.Resultado> guardar, bool gestorPuede = false) where T : class
        {
            return ResponderResultado(() =>
            {
                if (!gestorPuede && !Perfil.PuedeEditarContenido) throw SinPermiso();
                if (datos == null) throw new DisenoException(ValidadorNoticias.CodigoCampo, "No llegaron datos.", null);
                validar(datos);
                return guardar(datos);
            });
        }

        private ActionResult ResponderResultado(Func<ServicioContenido.Resultado> accion)
        {
            try
            {
                var r = accion();
                return JsonGrande(new Radar.Models.Diseno.RespuestaSimple { Ok = true, Mensaje = r.Mensaje, Datos = r }, false);
            }
            catch (Exception ex)
            {
                return Error(ex);
            }
        }

        private static ServicioContenido.Resultado Directo(long id, string mensaje)
        {
            return new ServicioContenido.Resultado { Id = id, Estado = "directo", Mensaje = mensaje };
        }

        /// <summary>3b: el gestor solo toca las noticias de sus grupos.</summary>
        private void RevisarGrupo(long idGrupo)
        {
            if (!Perfil.PuedeNoticiasDeGrupo(idGrupo))
                throw new DisenoException(403, "Ese grupo de noticias no está entre los tuyos. Pide a un Administrador RADAR que te lo asigne.", null);
        }

        private static DisenoException SinPermiso()
        {
            return new DisenoException(403, "Tu rol solo permite cambiar noticias de tus grupos. Pide el cambio a un Administrador RADAR o al Staff de contenidos.", null);
        }
    }
}
