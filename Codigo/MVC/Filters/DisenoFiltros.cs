using System;
using System.Configuration;
using System.Linq;
using System.Web;
using System.Web.Helpers;
using System.Web.Mvc;

namespace Radar.Filters
{
    /// <summary>
    /// Solo deja pasar al rol que edita y publica (D4: "Administrador RADAR").
    /// Los roles se configuran en Web.config:
    ///   &lt;add key="RadarEditor:Roles" value="Administrador RADAR" /&gt;
    /// (varios separados por coma). Usa User.IsInRole del proveedor que ya
    /// tenga el portal.
    /// </summary>
    public class AutorizaEditorAttribute : AutorizaRadarAttribute
    {
        // P8: "Administrador RADAR" = rol ADMIN de RADAR_TC_USUARIO_ROL o el rol de Web.config.
        public AutorizaEditorAttribute() : base(Radar.Servicios.PerfilRadar.Admin) { }
    }

    /// <summary>
    /// P8 · Deja pasar a quien tenga alguno de los roles RADAR indicados:
    /// ADMIN, STAFF o GESTOR (ver ServicioRoles). Ej.: [AutorizaRadar("ADMIN", "STAFF")].
    /// Se puede poner en el controlador y, más restrictivo, en una acción.
    /// </summary>
    [AttributeUsage(AttributeTargets.Class | AttributeTargets.Method, AllowMultiple = true)]
    public class AutorizaRadarAttribute : AuthorizeAttribute
    {
        private readonly string[] _roles;

        public AutorizaRadarAttribute(params string[] roles)
        {
            _roles = roles ?? new string[0];
        }

        protected override bool AuthorizeCore(HttpContextBase httpContext)
        {
            if (httpContext.User == null || !httpContext.User.Identity.IsAuthenticated) return false;
            var perfil = Radar.Servicios.ServicioRoles.Perfil(httpContext);
            return _roles.Any(perfil.Tiene);
        }

        protected override void HandleUnauthorizedRequest(AuthorizationContext filterContext)
        {
            // Para las llamadas $.ajax regresa JSON en lugar de redirigir al login.
            if (filterContext.HttpContext.Request.IsAjaxRequest())
            {
                filterContext.HttpContext.Response.StatusCode = 403;
                filterContext.HttpContext.Response.TrySkipIisCustomErrors = true;
                filterContext.Result = new JsonResult
                {
                    Data = new { Ok = false, Mensaje = "Tu rol no permite hacer esto. Pídeselo a un Administrador RADAR.", Codigo = 403 },
                    JsonRequestBehavior = JsonRequestBehavior.AllowGet
                };
                return;
            }
            base.HandleUnauthorizedRequest(filterContext);
        }
    }

    /// <summary>
    /// Valida el token antifalsificación en peticiones $.ajax con cuerpo JSON.
    /// El navegador manda el token del formulario en el encabezado
    /// "RequestVerificationToken" (ver Scripts/radar-editor/api.js) y la cookie
    /// viaja sola. [ValidateAntiForgeryToken] normal solo lee campos de formulario.
    /// </summary>
    [AttributeUsage(AttributeTargets.Method | AttributeTargets.Class)]
    public class ValidaAntiforgeryJsonAttribute : FilterAttribute, IAuthorizationFilter
    {
        public const string Encabezado = "RequestVerificationToken";

        public void OnAuthorization(AuthorizationContext filterContext)
        {
            var req = filterContext.HttpContext.Request;
            if (!string.Equals(req.HttpMethod, "POST", StringComparison.OrdinalIgnoreCase))
                return;

            var cookie = req.Cookies[AntiForgeryConfig.CookieName];
            string tokenCookie = cookie != null ? cookie.Value : null;
            // Encabezado ($.ajax) o campo de formulario (navigator.sendBeacon al cerrar la pestaña).
            string tokenForm = req.Headers[Encabezado];
            if (string.IsNullOrEmpty(tokenForm))
                tokenForm = req.Form["__RequestVerificationToken"];

            try
            {
                AntiForgery.Validate(tokenCookie, tokenForm);
            }
            catch (HttpAntiForgeryException)
            {
                filterContext.HttpContext.Response.StatusCode = 403;
                filterContext.HttpContext.Response.TrySkipIisCustomErrors = true;
                filterContext.Result = new JsonResult
                {
                    Data = new { Ok = false, Mensaje = "La sesión expiró. Recarga la página.", Codigo = 403 }
                };
            }
        }
    }
}
