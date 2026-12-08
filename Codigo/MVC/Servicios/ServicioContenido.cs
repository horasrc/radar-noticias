using System;
using System.Collections;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Reflection;
using System.Web.Script.Serialization;
using Radar.Data;
using Radar.Models.Noticias;
using Radar.Models.Publicacion;
using Radar.Render;

namespace Radar.Servicios
{
    /// <summary>
    /// P8 · 2c / 2d. Borrador de contenido.
    ///
    /// Lo que se cambia en el administrador de noticias NO se escribe en las tablas que
    /// lee el portal: se revisa con las mismas reglas (los SP con @soloValidar = 1) y se
    /// guarda como cambio pendiente (RADAR_TC_CAMBIO_CONTENIDO). El administrador muestra
    /// producción + pendientes ("borrador"). Al publicar, los pendientes se aplican con los
    /// SP de siempre dentro de UNA transacción: o se publica todo o nada.
    ///
    /// Excepciones (no afectan lo que ve nadie):
    ///  - Alta de vista, sección, grupo, plantilla, tipo de acción o acción: se crea directo
    ///    (nada publicado la usa todavía) y queda un aviso "nuevo" en la lista de cambios.
    ///    Mientras no se use (Usos = 0) se puede modificar o desactivar directo.
    ///  - Alta de noticia: se crea INACTIVA y queda pendiente "crear": se activa al publicar.
    ///  - Iconos y colores: son solo catálogos de los selectores, se guardan directo.
    /// </summary>
    public class ServicioContenido
    {
        private readonly NoticiasRepositorio _repo;
        private readonly PublicacionRepositorio _pub;

        private static readonly JavaScriptSerializer Json = new JavaScriptSerializer { MaxJsonLength = int.MaxValue };

        public ServicioContenido() : this(new NoticiasRepositorio(), new PublicacionRepositorio()) { }

        public ServicioContenido(NoticiasRepositorio repo, PublicacionRepositorio pub)
        {
            _repo = repo;
            _pub = pub;
        }

        // ==================================================================
        // Lecturas: producción + cambios pendientes
        // ==================================================================

        public AdmArbol Arbol()
        {
            var a = _repo.Arbol();
            var pend = _pub.Pendientes();
            Encima(a.Vistas, "vista", v => v.IdVista, pend);
            Encima(a.Secciones, "seccion", s => s.IdSeccion, pend);
            Encima(a.Grupos, "grupo", g => g.IdGrupo, pend);
            return a;
        }

        public AdmCatalogos Catalogos()
        {
            var c = _repo.Catalogos();
            var pend = _pub.Pendientes();
            Encima(c.Plantillas, "plantilla", p => p.IdPlantilla, pend);
            Encima(c.TiposObjeto, "tipo_objeto", t => t.IdTipoObjeto, pend);
            Encima(c.Objetos, "objeto", o => o.IdObjeto, pend);
            return c;
        }

        public AdmNoticia Noticia(long id)
        {
            var vivo = _repo.Noticia(id);
            if (vivo == null) return null;
            var pend = _pub.Pendientes().Where(c => c.Tipo == "noticia").ToList();
            var g = pend.LastOrDefault(c => c.IdElemento == id && (c.Operacion == "crear" || c.Operacion == "modificar"));
            AdmNoticia n = vivo;
            if (g != null)
            {
                n = Leer<AdmNoticia>(g.DatosJson);
                n.IdNoticia = id;
                if (n.Hijas == null) n.Hijas = vivo.Hijas;
                n.Activo = vivo.Activo;
            }
            foreach (var acc in pend.Where(c => c.Operacion == "accion"))
            {
                var a = Leer<AsignarAccionPeticion>(acc.DatosJson);
                if ((a.Ids != null && a.Ids.Contains(id)) || ((a.Ids == null || a.Ids.Count == 0) && a.IdGrupo == n.IdGrupo))
                {
                    n.IdObjeto = a.IdObjeto;
                    n.IdEncuesta = a.IdEncuesta;
                    if (a.CambiarParametro) n.AccionPersona = a.AccionPersona;
                }
            }
            bool? act = ActivoPendiente(pend, "noticia", id);
            if (act.HasValue) n.Activo = act.Value;
            n.Pendiente = Marca(pend, "noticia", id);
            return n;
        }

        public AdmNoticiaLista Noticias(long? idGrupo, long? idSeccion, int? registro, string texto, bool soloActivas, int top, PerfilRadar perfil)
        {
            // Se piden también las inactivas: una noticia nueva o reactivada aún está inactiva en producción.
            var r = _repo.Noticias(idGrupo, idSeccion, registro, texto, false, top);
            var pend = _pub.Pendientes().Where(c => c.Tipo == "noticia").ToList();
            AdmCatalogos cat = null;
            AdmArbol arbol = null;
            foreach (var f in r.Filas)
            {
                var g = pend.LastOrDefault(c => c.IdElemento == f.IdNoticia && (c.Operacion == "crear" || c.Operacion == "modificar"));
                if (g != null)
                {
                    var n = Leer<AdmNoticia>(g.DatosJson);
                    if (cat == null) cat = Catalogos();
                    f.IdPlantilla = n.IdPlantilla; f.IdObjeto = n.IdObjeto; f.Icono = n.Icono; f.ColorIcono = n.ColorIcono;
                    f.Val1 = n.Val1; f.Val2 = n.Val2; f.Val3 = n.Val3; f.Registro = n.Registro; f.CvePuesto = n.CvePuesto;
                    f.Cencos = n.Cencos; f.IdEstructura = n.IdEstructura; f.IdNoticiaPadre = n.IdNoticiaPadre;
                    f.EsPrincipal = n.EsPrincipal; f.Posicion = n.Posicion; f.FecIni = n.FecIni; f.FecFin = n.FecFin;
                    f.IdVistaDestino = n.IdVistaDestino; f.IdSeccionDestino = n.IdSeccionDestino;
                    f.IdGrupoNoticiaDestino = n.IdGrupoNoticiaDestino; f.IdEncuesta = n.IdEncuesta;
                    if (arbol == null) arbol = _repo.Arbol();
                    var vd = arbol.Vistas.FirstOrDefault(x => x.IdVista == n.IdVistaDestino);
                    var sd = arbol.Secciones.FirstOrDefault(x => x.IdSeccion == n.IdSeccionDestino);
                    var gd = arbol.Grupos.FirstOrDefault(x => x.IdGrupo == n.IdGrupoNoticiaDestino);
                    var en = (cat.Encuestas ?? new List<AdmOpcion>()).FirstOrDefault(x => x.Id == n.IdEncuesta);
                    f.NombreVistaDestino = vd == null ? null : vd.Nombre;
                    f.NombreSeccionDestino = sd == null ? null : sd.Nombre;
                    f.NombreGrupoDestino = gd == null ? null : gd.Nombre;
                    f.NombreEncuesta = en == null ? null : en.Nombre;
                    var pl = cat.Plantillas.FirstOrDefault(x => x.IdPlantilla == n.IdPlantilla);
                    if (pl != null) f.NombrePlantilla = pl.Nombre;
                }
                foreach (var acc in pend.Where(c => c.Operacion == "accion"))
                {
                    var a = Leer<AsignarAccionPeticion>(acc.DatosJson);
                    if ((a.Ids != null && a.Ids.Contains(f.IdNoticia)) || ((a.Ids == null || a.Ids.Count == 0) && a.IdGrupo == f.IdGrupo))
                    {
                        f.IdObjeto = a.IdObjeto;
                        f.IdEncuesta = a.IdEncuesta;
                        if (cat == null) cat = Catalogos();
                        var ea = (cat.Encuestas ?? new List<AdmOpcion>()).FirstOrDefault(x => x.Id == a.IdEncuesta);
                        f.NombreEncuesta = ea == null ? null : ea.Nombre;
                    }
                }
                if (g != null || pend.Any(c => c.Operacion == "accion"))
                {
                    if (cat == null) cat = Catalogos();
                    var o = cat.Objetos.FirstOrDefault(x => x.IdObjeto == f.IdObjeto);
                    if (o != null)
                    {
                        f.NombreObjeto = o.Nombre;
                        var t = cat.TiposObjeto.FirstOrDefault(x => x.IdTipoObjeto == o.IdTipoObjeto);
                        if (t != null) { f.TipoObjeto = t.Nombre; f.ClaseObjeto = t.Clase; }
                    }
                }
                bool? act = ActivoPendiente(pend, "noticia", f.IdNoticia);
                if (act.HasValue) f.Activo = act.Value;
                f.Pendiente = Marca(pend, "noticia", f.IdNoticia);
            }
            int antes = r.Filas.Count;
            if (soloActivas) r.Filas = r.Filas.Where(f => f.Activo).ToList();
            if (perfil != null && perfil.SoloSusGrupos) r.Filas = r.Filas.Where(f => perfil.PuedeNoticiasDeGrupo(f.IdGrupo)).ToList();
            r.Total = Math.Max(r.Filas.Count, r.Total - (antes - r.Filas.Count));
            return r;
        }

        // ==================================================================
        // Altas y cambios
        // ==================================================================

        public class Resultado
        {
            public long Id { get; set; }
            /// <summary>directo, pendiente, sin_cambios, cancelado.</summary>
            public string Estado { get; set; }
            public long IdCambio { get; set; }
            public string Mensaje { get; set; }
        }

        public Resultado GuardarVista(AdmVista d, string usuario)
        {
            return GuardarEstructura("vista", d, d.IdVista, (x, v) => _repo.GuardarVista(x, usuario, v), d.Nombre, usuario,
                id => _repo.Arbol().Vistas.FirstOrDefault(x => x.IdVista == id));
        }

        public Resultado GuardarSeccion(AdmSeccion d, string usuario)
        {
            return GuardarEstructura("seccion", d, d.IdSeccion, (x, v) => _repo.GuardarSeccion(x, usuario, v), d.Nombre, usuario,
                id => _repo.Arbol().Secciones.FirstOrDefault(x => x.IdSeccion == id));
        }

        public Resultado GuardarGrupo(AdmGrupo d, string usuario)
        {
            return GuardarEstructura("grupo", d, d.IdGrupo, (x, v) => _repo.GuardarGrupo(x, usuario, v), d.Nombre, usuario,
                id => _repo.Arbol().Grupos.FirstOrDefault(x => x.IdGrupo == id));
        }

        public Resultado GuardarPlantilla(AdmPlantilla d, string usuario)
        {
            return GuardarEstructura("plantilla", d, d.IdPlantilla, (x, v) => _repo.GuardarPlantilla(x, usuario, v), d.Nombre, usuario,
                id => _repo.Catalogos().Plantillas.FirstOrDefault(x => x.IdPlantilla == id));
        }

        public Resultado GuardarTipoObjeto(AdmTipoObjeto d, string usuario)
        {
            return GuardarEstructura("tipo_objeto", d, d.IdTipoObjeto, (x, v) => _repo.GuardarTipoObjeto(x, usuario, v), d.Nombre, usuario,
                id => _repo.Catalogos().TiposObjeto.FirstOrDefault(x => x.IdTipoObjeto == id));
        }

        public Resultado GuardarObjeto(AdmObjeto d, string usuario)
        {
            return GuardarEstructura("objeto", d, d.IdObjeto, (x, v) => _repo.GuardarObjeto(x, usuario, v), d.Nombre, usuario,
                id => _repo.Catalogos().Objetos.FirstOrDefault(x => x.IdObjeto == id));
        }

        private Resultado GuardarEstructura<T>(string tipo, T d, long? id, Func<T, bool, long> guardar, string nombre, string usuario,
                                              Func<long, T> actual) where T : AdmElemento
        {
            if (!id.HasValue)
            {
                long nuevo = guardar(d, false);
                _pub.Registrar(tipo, nuevo, "nuevo", nombre, "Alta. Todavía no lo ve nadie: se verá cuando se use en una página o noticia publicada.", null, usuario);
                return new Resultado { Id = nuevo, Estado = "directo", Mensaje = Etiqueta(tipo) + ": alta guardada. Ya se puede usar en el editor; nadie la ve hasta que se publique donde se use." };
            }

            T vivo = actual(id.Value);
            if (vivo == null) throw new DisenoException(50107, "El elemento ya no existe.", null);
            var pend = _pub.Pendientes();

            // Recién creado y sin usar: el cambio no se nota en producción, se aplica directo.
            if (pend.Any(c => c.Tipo == tipo && c.IdElemento == id && c.Operacion == "nuevo") && vivo.Usos == 0 && vivo.HijosActivos == 0
                && !pend.Any(c => c.Tipo == tipo && c.IdElemento == id && c.Operacion == "modificar"))
            {
                guardar(d, false);
                return new Resultado { Id = id.Value, Estado = "directo", Mensaje = "Guardado (todavía no se usa en nada publicado)." };
            }

            guardar(d, true);   // mismas reglas que al publicar, sin escribir
            string detalle = Diferencias(vivo, d);
            if (detalle.Length == 0)
            {
                // Volvió a como está publicado: se quita el pendiente (si había)
                var previo = pend.Where(c => c.Tipo == tipo && c.IdElemento == id && c.Operacion == "modificar").Select(c => c.IdCambio).ToList();
                if (previo.Count > 0) _pub.Descartar(previo, usuario);
                return new Resultado { Id = id.Value, Estado = "sin_cambios", Mensaje = "No hay diferencias con lo publicado." };
            }
            long idCambio = _pub.Registrar(tipo, id, "modificar", nombre, detalle, Escribir(d), usuario);
            return new Resultado { Id = id.Value, Estado = "pendiente", IdCambio = idCambio, Mensaje = "Cambio guardado como pendiente: se verá al publicar." };
        }

        public Resultado GuardarNoticia(AdmNoticia d, string usuario)
        {
            var pend = _pub.Pendientes();
            var nuevas = new HashSet<long>(pend.Where(c => c.Tipo == "noticia" && c.Operacion == "crear" && c.IdElemento.HasValue).Select(c => c.IdElemento.Value));

            // Revisión con las reglas del SP. Una noticia padre / hija que también es nueva todavía
            // está inactiva en producción: se revisa sin ella (se valida otra vez al publicar).
            var revision = Copia(d);
            if (nuevas.Contains(revision.IdNoticiaPadre)) revision.IdNoticiaPadre = 0;
            if (revision.Hijas != null) revision.Hijas = revision.Hijas.Where(h => !nuevas.Contains(h)).ToList();
            _repo.GuardarNoticia(revision, usuario, true);

            string nombre = NombreNoticia(d);
            if (!d.IdNoticia.HasValue)
            {
                // Nace inactiva, sin padre ni hijas (no toca a otras noticias publicadas)
                var esqueleto = Copia(d);
                esqueleto.IdNoticiaPadre = 0;
                esqueleto.Hijas = null;
                long id = _repo.GuardarNoticia(esqueleto, usuario, false, false);
                d.IdNoticia = id;
                d.Activo = true;
                long idCambio = _pub.Registrar("noticia", id, "crear", "#" + id + " · " + nombre,
                    "Noticia nueva para el registro " + d.Registro + ". Se activa al publicar.", Escribir(d), usuario);
                return new Resultado { Id = id, Estado = "pendiente", IdCambio = idCambio, Mensaje = "Noticia creada como pendiente: se verá al publicar." };
            }

            long idN = d.IdNoticia.Value;
            if (nuevas.Contains(idN))
            {
                long c = _pub.Registrar("noticia", idN, "modificar", "#" + idN + " · " + nombre, null, Escribir(d), usuario);
                return new Resultado { Id = idN, Estado = "pendiente", IdCambio = c, Mensaje = "Noticia nueva actualizada (sigue pendiente de publicar)." };
            }

            var vivo = _repo.Noticia(idN);
            if (vivo == null) throw new DisenoException(50107, "La noticia ya no existe.", null);
            string detalle = Diferencias(vivo, d);
            if (d.Hijas != null && vivo.Hijas != null && !new HashSet<long>(d.Hijas).SetEquals(vivo.Hijas))
                detalle = Unir(detalle, "Hijas: " + Lista(vivo.Hijas) + " → " + Lista(d.Hijas));
            if (detalle.Length == 0)
            {
                var previo = pend.Where(c => c.Tipo == "noticia" && c.IdElemento == idN && c.Operacion == "modificar").Select(c => c.IdCambio).ToList();
                if (previo.Count > 0) _pub.Descartar(previo, usuario);
                return new Resultado { Id = idN, Estado = "sin_cambios", Mensaje = "No hay diferencias con lo publicado." };
            }
            long idC = _pub.Registrar("noticia", idN, "modificar", "#" + idN + " · " + nombre, detalle, Escribir(d), usuario);
            return new Resultado { Id = idN, Estado = "pendiente", IdCambio = idC, Mensaje = "Cambio guardado como pendiente: se verá al publicar." };
        }

        public Resultado AsignarAccion(AsignarAccionPeticion a, string usuario)
        {
            int n = _repo.AsignarAccion(a, usuario, true);
            var obj = _repo.Catalogos().Objetos.FirstOrDefault(o => o.IdObjeto == a.IdObjeto);
            string nombre = "Acción «" + (obj != null ? obj.Nombre : "#" + a.IdObjeto) + "» a " + n + " noticia(s)";
            string detalle = a.Ids != null && a.Ids.Count > 0 ? "Noticias " + Lista(a.Ids) : "Todas las noticias activas del grupo " + a.IdGrupo;
            if (a.CambiarParametro) detalle += " · parámetro: " + (string.IsNullOrEmpty(a.AccionPersona) ? "(vacío)" : a.AccionPersona);
            long id = _pub.Registrar("noticia", null, "accion", nombre, detalle, Escribir(a), usuario);
            return new Resultado { Id = n, Estado = "pendiente", IdCambio = id, Mensaje = "Cambio de acción pendiente para " + n + " noticia(s): se verá al publicar." };
        }

        public Resultado Activar(string tipo, long id, bool activo, string usuario)
        {
            if (tipo == "icono" || tipo == "color")
            {
                _repo.Activar(tipo, id, activo, usuario);
                return new Resultado { Id = id, Estado = "directo", Mensaje = activo ? "Activado." : "Desactivado." };
            }

            var pend = _pub.Pendientes();
            if (tipo != "noticia" && pend.Any(c => c.Tipo == tipo && c.IdElemento == id && c.Operacion == "nuevo")
                && Usos(tipo, id) == 0 && !pend.Any(c => c.Tipo == tipo && c.IdElemento == id && c.Operacion != "nuevo"))
            {
                _repo.Activar(tipo, id, activo, usuario);
                return new Resultado { Id = id, Estado = "directo", Mensaje = activo ? "Activado." : "Desactivado (no se usaba en nada publicado)." };
            }

            _pub.ValidarActivar(tipo, id, activo);
            string nombre = NombreElemento(tipo, id, pend);
            long idCambio = _pub.Registrar(tipo, id, activo ? "activar" : "desactivar", nombre,
                activo ? "Se activa." : "Se desactiva (deja de mostrarse).", null, usuario);
            if (idCambio == 0)
                return new Resultado { Id = id, Estado = "cancelado", Mensaje = "Quedó como está publicado: se quitó el cambio pendiente." };
            return new Resultado { Id = id, Estado = "pendiente", IdCambio = idCambio,
                Mensaje = (activo ? "Activación" : "Desactivación") + " pendiente: se aplicará al publicar." };
        }

        // ==================================================================
        // Publicar (todo o nada)
        // ==================================================================

        private static readonly string[] OrdenActivar = { "tipo_objeto", "objeto", "plantilla", "vista", "seccion", "grupo", "noticia" };
        private static readonly string[] OrdenDesactivar = { "noticia", "grupo", "seccion", "vista", "objeto", "tipo_objeto", "plantilla" };

        public ResultadoPublicacion Publicar(IList<long> ids, string comentario, string usuario, long? idPagina, int? personas, string resumen,
                                             Action<SesionBd> tambien = null)
        {
            var pend = _pub.Pendientes().Where(c => ids == null || ids.Contains(c.IdCambio)).ToList();
            if (ids != null && pend.Count != ids.Count)
                throw new DisenoException(50133, "Alguno de los cambios ya no está pendiente (alguien más lo publicó o descartó). Recarga la lista.", null);
            if (pend.Count == 0 && tambien == null)
                throw new DisenoException(50130, "No hay cambios pendientes para publicar.", null);

            var activar = pend.Where(c => c.Operacion == "activar" || (c.Operacion == "crear"))
                              .OrderBy(c => Array.IndexOf(OrdenActivar, c.Tipo)).ThenBy(c => c.IdCambio).ToList();
            var guardar = pend.Where(c => c.Operacion == "modificar" || c.Operacion == "crear" || c.Operacion == "accion")
                              .OrderBy(c => c.IdCambio).ToList();
            var desactivar = pend.Where(c => c.Operacion == "desactivar")
                                 .OrderBy(c => Array.IndexOf(OrdenDesactivar, c.Tipo)).ThenBy(c => c.IdCambio).ToList();

            var r = new ResultadoPublicacion();
            CambioContenido actual = null;
            try
            {
                using (var s = _repo.IniciarSesion())
                {
                    var repo = new NoticiasRepositorio(s);
                    var pub = new PublicacionRepositorio(s);

                    foreach (var c in activar) { actual = c; repo.Activar(c.Tipo, c.IdElemento.Value, true, c.UsrCrea); }
                    foreach (var c in guardar) { actual = c; Aplicar(repo, c); }
                    foreach (var c in desactivar) { actual = c; repo.Activar(c.Tipo, c.IdElemento.Value, false, c.UsrCrea); }
                    actual = null;

                    if (pend.Count > 0)
                        r.IdPublicacion = pub.RegistrarPublicacion(comentario, pend.Select(c => c.IdCambio), personas, idPagina, resumen, usuario);
                    if (tambien != null) tambien(s);
                    s.Confirmar();
                }
            }
            catch (DisenoException ex)
            {
                if (actual == null) throw;
                actual.Detalle = ex.Message;
                r.Ok = false;
                r.CambioFallido = actual;
                r.Mensaje = "No se publicó nada: el cambio «" + (actual.Nombre ?? actual.Tipo) + "» ya no se puede aplicar. " + ex.Message;
                return r;
            }

            RadarPaginaServicio.Invalidar();
            r.Ok = true;
            r.Aplicados = pend.Count;
            r.Mensaje = pend.Count == 1 ? "Se publicó 1 cambio." : "Se publicaron " + pend.Count + " cambios.";
            return r;
        }

        private static void Aplicar(NoticiasRepositorio repo, CambioContenido c)
        {
            string u = c.UsrCrea;
            if (c.Operacion == "accion") { repo.AsignarAccion(Leer<AsignarAccionPeticion>(c.DatosJson), u); return; }
            switch (c.Tipo)
            {
                case "vista": repo.GuardarVista(Leer<AdmVista>(c.DatosJson), u); break;
                case "seccion": repo.GuardarSeccion(Leer<AdmSeccion>(c.DatosJson), u); break;
                case "grupo": repo.GuardarGrupo(Leer<AdmGrupo>(c.DatosJson), u); break;
                case "plantilla": repo.GuardarPlantilla(Leer<AdmPlantilla>(c.DatosJson), u); break;
                case "tipo_objeto": repo.GuardarTipoObjeto(Leer<AdmTipoObjeto>(c.DatosJson), u); break;
                case "objeto": repo.GuardarObjeto(Leer<AdmObjeto>(c.DatosJson), u); break;
                case "noticia":
                    var n = Leer<AdmNoticia>(c.DatosJson);
                    n.IdNoticia = c.IdElemento;
                    repo.GuardarNoticia(n, u);
                    break;
            }
        }

        // ==================================================================
        // Apoyo
        // ==================================================================

        /// <summary>Pone encima de cada elemento su cambio pendiente (datos y activo) y lo marca.</summary>
        private static void Encima<T>(List<T> lista, string tipo, Func<T, long?> id, List<CambioContenido> pend) where T : AdmElemento
        {
            var delTipo = pend.Where(c => c.Tipo == tipo).ToList();
            if (delTipo.Count == 0) return;
            foreach (var e in lista)
            {
                long? i = id(e);
                if (!i.HasValue) continue;
                var g = delTipo.LastOrDefault(c => c.IdElemento == i && c.Operacion == "modificar");
                if (g != null) CopiarDatos(Leer<T>(g.DatosJson), e);
                bool? act = ActivoPendiente(delTipo, tipo, i.Value);
                if (act.HasValue) e.Activo = act.Value;
                e.Pendiente = Marca(delTipo, tipo, i.Value);
            }
        }

        private static bool? ActivoPendiente(List<CambioContenido> pend, string tipo, long id)
        {
            var c = pend.LastOrDefault(x => x.Tipo == tipo && x.IdElemento == id
                                        && (x.Operacion == "activar" || x.Operacion == "desactivar" || x.Operacion == "crear"));
            if (c == null) return null;
            return c.Operacion != "desactivar";
        }

        /// <summary>"nuevo", "crear", "modificar", "activar", "desactivar" (separados por coma) o null.</summary>
        private static string Marca(List<CambioContenido> pend, string tipo, long id)
        {
            var ops = pend.Where(c => c.Tipo == tipo && c.IdElemento == id).Select(c => c.Operacion).Distinct().ToList();
            return ops.Count == 0 ? null : string.Join(",", ops);
        }

        private static readonly HashSet<string> NoCopiar = new HashSet<string>
            { "HijosActivos", "Usos", "Activo", "FecAct", "UsrAct", "Pendiente", "Paginas" };

        private static void CopiarDatos<T>(T origen, T destino)
        {
            foreach (var p in typeof(T).GetProperties(BindingFlags.Public | BindingFlags.Instance))
                if (p.CanRead && p.CanWrite && !NoCopiar.Contains(p.Name)) p.SetValue(destino, p.GetValue(origen));
        }

        private static readonly Dictionary<string, string> Etiquetas = new Dictionary<string, string>
        {
            { "Nombre", "Nombre" }, { "Descripcion", "Descripción" }, { "Comentario", "Comentario" }, { "EsPrincipal", "Principal" },
            { "Posicion", "Posición" }, { "FecIni", "Vigente desde" }, { "FecFin", "Vigente hasta" }, { "IdVista", "Vista" },
            { "IdSeccion", "Sección" }, { "IdGrupo", "Grupo" }, { "ColorBorder", "Color de borde" }, { "ColorBackground", "Color de fondo" },
            { "Detalle", "HTML" }, { "Clase", "Clase" }, { "Popup", "Modal destino" }, { "IdTipoObjeto", "Tipo de acción" },
            { "Icono", "Icono" }, { "ColorIcono", "Color del icono" }, { "DataTarget", "Atributo del modal" }, { "Target", "Destino" },
            { "Vinculo", "Liga" }, { "Imagen", "Imagen" }, { "Texto", "Texto" }, { "Parametro1", "Parámetro 1" },
            { "Parametro2", "Parámetro 2" }, { "Parametro3", "Parámetro 3" }, { "IdPlantilla", "Plantilla" }, { "IdObjeto", "Acción" },
            { "IdOrigen", "Origen" }, { "IdConsulta", "Consulta" }, { "Registro", "Registro" }, { "CvePuesto", "Puesto" },
            { "Cencos", "Centro de costos" }, { "IdEstructura", "Estructura" }, { "Val1", "Texto 1" }, { "Val2", "Texto 2" },
            { "Val3", "Texto 3" }, { "Val4", "Texto 4" }, { "Val5", "Texto 5" }, { "IconoMini1", "Icono mini 1" },
            { "IconoMini2", "Icono mini 2" }, { "IconoMini3", "Icono mini 3" }, { "ColorVal1", "Color texto 1" },
            { "ColorVal2", "Color texto 2" }, { "ColorVal3", "Color texto 3" }, { "ColorVal4", "Color texto 4" },
            { "ColorVal5", "Color texto 5" }, { "ColorIconoMini1", "Color mini 1" }, { "ColorIconoMini2", "Color mini 2" },
            { "ColorIconoMini3", "Color mini 3" }, { "AccionPersona", "Parámetro de la acción" }, { "IdNoticiaPadre", "Noticia padre" },
            { "IdVistaDestino", "Vista destino" }, { "IdSeccionDestino", "Sección destino" },
            { "IdGrupoNoticiaDestino", "Grupo destino" }, { "IdEncuesta", "Encuesta" }
        };

        private static readonly HashSet<string> SoloAviso = new HashSet<string> { "Detalle", "Texto" };

        /// <summary>"Nombre: «A» → «B» · Posición: 1 → 2" con los campos que cambian.</summary>
        public static string Diferencias(object antes, object despues)
        {
            var partes = new List<string>();
            foreach (var p in despues.GetType().GetProperties(BindingFlags.Public | BindingFlags.Instance))
            {
                string etiqueta;
                if (!Etiquetas.TryGetValue(p.Name, out etiqueta)) continue;
                var pa = antes.GetType().GetProperty(p.Name);
                if (pa == null) continue;
                object a = pa.GetValue(antes), b = p.GetValue(despues);
                if (Igual(a, b)) continue;
                if (SoloAviso.Contains(p.Name)) { partes.Add(etiqueta + ": cambió"); continue; }
                partes.Add(etiqueta + ": " + Texto(a) + " → " + Texto(b));
            }
            return string.Join(" · ", partes);
        }

        private static bool Igual(object a, object b)
        {
            if (a is DateTime || b is DateTime)
            {
                DateTime? da = a as DateTime?, db = b as DateTime?;
                // Vacío en la fecha fin = 31/12/2999; en la de inicio = la que ya tenía
                if (!db.HasValue) return true;
                return da.HasValue && da.Value.Date == db.Value.Date;
            }
            string sa = a == null ? "" : Convert.ToString(a, CultureInfo.InvariantCulture).Trim();
            string sb = b == null ? "" : Convert.ToString(b, CultureInfo.InvariantCulture).Trim();
            return sa == sb;
        }

        private static string Texto(object v)
        {
            if (v == null) return "(vacío)";
            if (v is DateTime) return ((DateTime)v).ToString("dd/MM/yyyy");
            if (v is bool) return (bool)v ? "sí" : "no";
            string s = Convert.ToString(v, CultureInfo.InvariantCulture).Trim();
            if (s.Length == 0) return "(vacío)";
            if (v is string) return "«" + (s.Length > 40 ? s.Substring(0, 39) + "…" : s) + "»";
            return s;
        }

        private static string Unir(string a, string b)
        {
            return string.IsNullOrEmpty(a) ? b : a + " · " + b;
        }

        private static string Lista(IEnumerable<long> ids)
        {
            var l = ids == null ? new List<long>() : ids.ToList();
            return l.Count == 0 ? "(ninguna)" : string.Join(", ", l.Select(i => "#" + i));
        }

        private int Usos(string tipo, long id)
        {
            if (tipo == "vista" || tipo == "seccion" || tipo == "grupo")
            {
                var a = _repo.Arbol();
                AdmElemento e = tipo == "vista" ? (AdmElemento)a.Vistas.FirstOrDefault(x => x.IdVista == id)
                              : tipo == "seccion" ? (AdmElemento)a.Secciones.FirstOrDefault(x => x.IdSeccion == id)
                              : a.Grupos.FirstOrDefault(x => x.IdGrupo == id);
                return e == null ? 0 : e.Usos + e.HijosActivos;
            }
            var c = _repo.Catalogos();
            AdmElemento x2 = tipo == "plantilla" ? (AdmElemento)c.Plantillas.FirstOrDefault(x => x.IdPlantilla == id)
                           : tipo == "tipo_objeto" ? (AdmElemento)c.TiposObjeto.FirstOrDefault(x => x.IdTipoObjeto == id)
                           : c.Objetos.FirstOrDefault(x => x.IdObjeto == id);
            return x2 == null ? 0 : x2.Usos;
        }

        private string NombreElemento(string tipo, long id, List<CambioContenido> pend)
        {
            var previo = pend.LastOrDefault(c => c.Tipo == tipo && c.IdElemento == id && !string.IsNullOrEmpty(c.Nombre));
            if (previo != null) return previo.Nombre;
            switch (tipo)
            {
                case "vista": { var x = _repo.Arbol().Vistas.FirstOrDefault(v => v.IdVista == id); return x == null ? null : x.Nombre; }
                case "seccion": { var x = _repo.Arbol().Secciones.FirstOrDefault(v => v.IdSeccion == id); return x == null ? null : x.Nombre; }
                case "grupo": { var x = _repo.Arbol().Grupos.FirstOrDefault(v => v.IdGrupo == id); return x == null ? null : x.Nombre; }
                case "plantilla": { var x = _repo.Catalogos().Plantillas.FirstOrDefault(v => v.IdPlantilla == id); return x == null ? null : x.Nombre; }
                case "tipo_objeto": { var x = _repo.Catalogos().TiposObjeto.FirstOrDefault(v => v.IdTipoObjeto == id); return x == null ? null : x.Nombre; }
                case "objeto": { var x = _repo.Catalogos().Objetos.FirstOrDefault(v => v.IdObjeto == id); return x == null ? null : x.Nombre; }
                case "noticia": { var x = _repo.Noticia(id); return x == null ? null : "#" + id + " · " + NombreNoticia(x); }
            }
            return null;
        }

        private static string NombreNoticia(AdmNoticia n)
        {
            string t = !string.IsNullOrWhiteSpace(n.Val1) ? n.Val1.Trim() : "(sin texto)";
            if (t.Length > 60) t = t.Substring(0, 59) + "…";
            return t + " · reg. " + n.Registro;
        }

        private static string Etiqueta(string tipo)
        {
            switch (tipo)
            {
                case "vista": return "Vista";
                case "seccion": return "Sección";
                case "grupo": return "Grupo";
                case "plantilla": return "Plantilla";
                case "tipo_objeto": return "Tipo de acción";
                case "objeto": return "Acción";
                default: return "Elemento";
            }
        }

        private static AdmNoticia Copia(AdmNoticia n)
        {
            var c = Leer<AdmNoticia>(Escribir(n));
            if (n.Hijas != null) c.Hijas = new List<long>(n.Hijas);
            return c;
        }

        public static string Escribir(object o)
        {
            return Json.Serialize(o);
        }

        /// <summary>JavaScriptSerializer regresa las fechas en UTC: se pasan a hora local otra vez.</summary>
        public static T Leer<T>(string json)
        {
            T o = Json.Deserialize<T>(json);
            foreach (var p in typeof(T).GetProperties(BindingFlags.Public | BindingFlags.Instance))
            {
                if (!p.CanWrite) continue;
                if (p.PropertyType == typeof(DateTime))
                {
                    var d = (DateTime)p.GetValue(o);
                    if (d.Kind == DateTimeKind.Utc) p.SetValue(o, d.ToLocalTime());
                }
                else if (p.PropertyType == typeof(DateTime?))
                {
                    var d = (DateTime?)p.GetValue(o);
                    if (d.HasValue && d.Value.Kind == DateTimeKind.Utc) p.SetValue(o, (DateTime?)d.Value.ToLocalTime());
                }
            }
            return o;
        }
    }
}
