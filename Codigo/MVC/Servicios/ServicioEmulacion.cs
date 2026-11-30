using System;
using System.Collections.Generic;
using System.Configuration;
using System.Linq;
using System.Text.RegularExpressions;
using System.Web;
using Radar.Data;
using Radar.Models.Diseno;
using Radar.Models.Plantilla;

namespace Radar.Servicios
{
    /// <summary>
    /// Quién es el usuario real del portal. El portal decide cómo lo sabe
    /// (login, sesión, encabezado del SSO…). Se cambia con
    ///   ServicioEmulacion.ProveedorUsuario = new MiProveedor();   // en Application_Start
    /// </summary>
    public interface IUsuarioPortal
    {
        /// <summary>Registro (número de empleado) del usuario real; null si no se conoce.</summary>
        int? Registro(HttpContextBase http);

        /// <summary>Usuario de red / login para la bitácora (máx. 50).</summary>
        string Usuario(HttpContextBase http);

        /// <summary>Rol Administrador RADAR: emula a cualquiera sin regla (D12).</summary>
        bool EsAdministrador(HttpContextBase http);
    }

    /// <summary>
    /// Proveedor por defecto:
    ///   registro = Session["RadarRegistro"] (int) si el portal lo pone al iniciar sesión;
    ///              si no, el número que traiga User.Identity.Name ("DOMINIO\\55555558" -> 55555558).
    ///   administrador = User.IsInRole de los roles en "RadarEditor:Roles".
    /// </summary>
    public class UsuarioPortalPredeterminado : IUsuarioPortal
    {
        public virtual int? Registro(HttpContextBase http)
        {
            if (http.Session != null && http.Session["RadarRegistro"] != null)
            {
                int r;
                if (int.TryParse(Convert.ToString(http.Session["RadarRegistro"]), out r)) return r;
            }
            string nombre = http.User != null && http.User.Identity != null ? http.User.Identity.Name : null;
            if (string.IsNullOrEmpty(nombre)) return null;
            var m = Regex.Match(nombre, @"(\d{5,9})\s*$");
            int n;
            return m.Success && int.TryParse(m.Groups[1].Value, out n) ? n : (int?)null;
        }

        public virtual string Usuario(HttpContextBase http)
        {
            string u = http.User != null && http.User.Identity != null ? http.User.Identity.Name : null;
            if (string.IsNullOrEmpty(u)) u = "anonimo";
            return u.Length > 50 ? u.Substring(0, 50) : u;
        }

        public virtual bool EsAdministrador(HttpContextBase http)
        {
            if (http.User == null) return false;
            string roles = ConfigurationManager.AppSettings["RadarEditor:Roles"] ?? "Administrador RADAR";
            return roles.Split(',').Any(r => r.Trim().Length > 0 && http.User.IsInRole(r.Trim()));
        }
    }

    /// <summary>Todo lo que el portal necesita saber del usuario en esta petición.</summary>
    public class ContextoRadar
    {
        public int? RegistroReal { get; set; }
        public string UsuarioReal { get; set; }
        public bool EsAdministrador { get; set; }

        /// <summary>Estructuras del usuario real (10.3), ordenadas por posición.</summary>
        public List<PerfilEstructura> Estructuras { get; set; }

        /// <summary>Estructura en la que está navegando el usuario real.</summary>
        public PerfilEstructura EstructuraActual { get; set; }

        public bool EsStaff { get { return EstructuraActual != null && EstructuraActual.EsStaff; } }

        /// <summary>Puede usar "Ver como" (RN-14 / D12).</summary>
        public bool PuedeEmular { get; set; }

        /// <summary>Emulación en curso (null si no emula).</summary>
        public EmulacionActiva Emulacion { get; set; }

        public bool Emulando { get { return Emulacion != null; } }

        /// <summary>D8: el staff entra con el selector "Ver como" abierto.</summary>
        public bool AbrirVerComo { get { return EsStaff && PuedeEmular && !Emulando; } }

        /// <summary>Aviso para el usuario (p. ej., RN-23: se terminó la emulación porque venció el permiso).</summary>
        public string Aviso { get; set; }

        /// <summary>Datos con los que se pinta todo (RN-15). null si la persona no está en la plantilla.</summary>
        public UsuarioEfectivo UsuarioEfectivo { get; set; }
    }

    /// <summary>
    /// Emulación "Ver como" del portal (sección 10.4).
    ///   - Contexto(http): una vez por petición (lo cachea en HttpContext.Items).
    ///     Revalida la emulación en cada petición (RN-23).
    ///   - Iniciar / Terminar / CambiarEstructura: desde EmulacionController.
    /// La emulación siempre parte del usuario real (RN-19): no hay emulación en cadena.
    /// </summary>
    public class ServicioEmulacion
    {
        public static IUsuarioPortal ProveedorUsuario = new UsuarioPortalPredeterminado();

        private const string ClaveEmulacion = "Radar.Emulacion";
        private const string ClaveEstructura = "Radar.IdEstructura";
        private const string ClavePerfil = "Radar.Perfil";
        private const string ClavePerfilFecha = "Radar.PerfilFecha";
        private const string ClaveAviso = "Radar.Aviso";
        private const string ClaveItems = "Radar.Contexto";
        /// <summary>
        /// El perfil (estructuras y si puede emular) se relee cada 10 min. Si en ese lapso se quita
        /// una regla, el selector puede seguir visible, pero el servidor ya rechaza la búsqueda y la
        /// emulación (RN-21, RN-14) porque esas siempre consultan las reglas vigentes.
        /// </summary>
        private static readonly TimeSpan VidaPerfil = TimeSpan.FromMinutes(10);

        private readonly PlantillaRepositorio _repo;

        public ServicioEmulacion() : this(new PlantillaRepositorio()) { }

        public ServicioEmulacion(PlantillaRepositorio repo)
        {
            _repo = repo;
        }

        public ContextoRadar Contexto(HttpContextBase http)
        {
            var guardado = http.Items[ClaveItems] as ContextoRadar;
            if (guardado != null) return guardado;

            var ctx = new ContextoRadar
            {
                RegistroReal = ProveedorUsuario.Registro(http),
                UsuarioReal = ProveedorUsuario.Usuario(http),
                EsAdministrador = ProveedorUsuario.EsAdministrador(http),
                Estructuras = new List<PerfilEstructura>()
            };

            var perfil = PerfilEnSesion(http, ctx.RegistroReal);
            if (perfil != null)
            {
                ctx.Estructuras = perfil.Estructuras;
                ctx.PuedeEmular = perfil.PuedeEmular;
            }
            ctx.PuedeEmular = ctx.PuedeEmular || ctx.EsAdministrador;

            long? idEst = http.Session != null ? http.Session[ClaveEstructura] as long? : null;
            ctx.EstructuraActual = ctx.Estructuras.FirstOrDefault(e => e.IdEstructura == idEst) ?? ctx.Estructuras.FirstOrDefault();

            // RN-23: la emulación se revalida en cada petición
            var em = http.Session != null ? http.Session[ClaveEmulacion] as EmulacionActiva : null;
            if (em != null)
            {
                var v = _repo.ValidarEmulacion(ctx.RegistroReal, ctx.EsAdministrador, em.Registro, em.IdEstructura);
                if (v.Permitido)
                {
                    ctx.Emulacion = em;
                }
                else
                {
                    _repo.TerminarEmulacion(em.IdBitacora, "permiso");
                    http.Session.Remove(ClaveEmulacion);
                    http.Session[ClaveAviso] = "Se terminó la vista como " + (em.Nombre ?? em.Registro.ToString()) + ": " + v.Mensaje;

                    // El permiso cambió: se vuelve a leer el perfil para que el selector "Ver como"
                    // desaparezca si ya no tiene ninguna regla (RN-14).
                    http.Session.Remove(ClavePerfil);
                    perfil = PerfilEnSesion(http, ctx.RegistroReal);
                    ctx.Estructuras = perfil != null ? perfil.Estructuras : new List<PerfilEstructura>();
                    ctx.PuedeEmular = ctx.EsAdministrador || (perfil != null && perfil.PuedeEmular);
                }
            }

            if (http.Session != null && http.Session[ClaveAviso] != null)
            {
                ctx.Aviso = Convert.ToString(http.Session[ClaveAviso]);
                http.Session.Remove(ClaveAviso);
            }

            ctx.UsuarioEfectivo = ArmarUsuarioEfectivo(ctx);
            http.Items[ClaveItems] = ctx;
            return ctx;
        }

        public EmulacionActiva Iniciar(HttpContextBase http, int registroEmulado, long? idEstructura)
        {
            var ctx = Contexto(http);
            if (!ctx.PuedeEmular)
                throw new DisenoException(50030, "No tienes permiso para ver como otra persona.", null);

            var em = _repo.IniciarEmulacion(ctx.RegistroReal, ctx.UsuarioReal, ctx.EsAdministrador, registroEmulado, idEstructura,
                                            "portal", Ip(http), http.Request.UrlReferrer != null ? http.Request.UrlReferrer.PathAndQuery : null);
            if (em == null)
                throw new DisenoException(50030, "La persona no está en la plantilla vigente.", null);

            http.Session[ClaveEmulacion] = em;
            http.Items.Remove(ClaveItems);
            return em;
        }

        public void Terminar(HttpContextBase http)
        {
            var em = http.Session != null ? http.Session[ClaveEmulacion] as EmulacionActiva : null;
            if (em != null)
            {
                _repo.TerminarEmulacion(em.IdBitacora, "usuario");
                http.Session.Remove(ClaveEmulacion);
            }
            http.Items.Remove(ClaveItems);
        }

        /// <summary>
        /// Cambia de estructura (dropdown del encabezado, 10.3). Si está emulando,
        /// cambia la estructura de la persona emulada (y se revalida el permiso).
        /// </summary>
        public void CambiarEstructura(HttpContextBase http, long idEstructura)
        {
            var ctx = Contexto(http);
            if (ctx.Emulando)
            {
                Iniciar(http, ctx.Emulacion.Registro, idEstructura);
                return;
            }
            if (!ctx.Estructuras.Any(e => e.IdEstructura == idEstructura))
                throw new DisenoException(50031, "No perteneces a esa estructura.", null);
            http.Session[ClaveEstructura] = idEstructura;
            http.Items.Remove(ClaveItems);
        }

        // ------------------------------------------------------------------

        private PerfilPersona PerfilEnSesion(HttpContextBase http, int? registro)
        {
            if (!registro.HasValue) return null;
            var s = http.Session;
            if (s != null && s[ClavePerfil] is PerfilPersona && s[ClavePerfilFecha] is DateTime
                && DateTime.Now - (DateTime)s[ClavePerfilFecha] < VidaPerfil
                && ((PerfilPersona)s[ClavePerfil]).Estructuras.All(e => e.Registro == registro.Value))
                return (PerfilPersona)s[ClavePerfil];

            var p = _repo.Perfil(registro.Value);
            if (s != null)
            {
                s[ClavePerfil] = p;
                s[ClavePerfilFecha] = DateTime.Now;
            }
            return p;
        }

        /// <summary>RN-15: al emular, todo usa puesto, estructura, sucursal y cencos del emulado.</summary>
        private static UsuarioEfectivo ArmarUsuarioEfectivo(ContextoRadar ctx)
        {
            if (ctx.Emulando)
            {
                var em = ctx.Emulacion;
                return new UsuarioEfectivo
                {
                    RegistroReal = ctx.RegistroReal,
                    RegistroEmulado = em.Registro,
                    CvePuesto = em.ClavePuesto,
                    Cencos = em.Cencos ?? 0,
                    IdOrigen = 1,
                    IdEstructura = em.IdEstructura,
                    IdNivel = em.IdNivel
                };
            }
            var e = ctx.EstructuraActual;
            if (e == null || !ctx.RegistroReal.HasValue) return null;
            return new UsuarioEfectivo
            {
                RegistroReal = ctx.RegistroReal,
                RegistroEmulado = null,
                CvePuesto = e.ClavePuesto,
                Cencos = e.Cencos ?? 0,
                IdOrigen = 1,
                IdEstructura = e.IdEstructura,
                IdNivel = e.IdNivel
            };
        }

        private static string Ip(HttpContextBase http)
        {
            string ip = http.Request.UserHostAddress;
            return ip != null && ip.Length > 45 ? ip.Substring(0, 45) : ip;
        }
    }
}
