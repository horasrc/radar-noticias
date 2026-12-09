using System;
using System.Security.Principal;
using System.Web;
using System.Web.Mvc;
using System.Web.Optimization;
using System.Web.Routing;

namespace SitioPrueba
{
    public class MvcApplication : HttpApplication
    {
        protected void Application_Start()
        {
            RouteTable.Routes.IgnoreRoute("{resource}.axd/{*pathInfo}");
            // Página del usuario (Requisitos_Radar): /radar/home
            RouteTable.Routes.MapRoute("RadarHome", "radar/home", new { controller = "RadarInicio", action = "Home" });
            RouteTable.Routes.MapRoute("Default", "{controller}/{action}/{id}",
                new { controller = "Diseno", action = "Index", id = UrlParameter.Optional });
            Radar.RadarEditorBundles.Registrar(BundleTable.Bundles);
            GlobalFilters.Filters.Add(new Radar.Filters.RadarSoloLecturaEnEmulacionAttribute());
            BundleTable.EnableOptimizations = true;   // minifica como en producción (WebGrease = ES5)
            SemillaTableros.Asegurar();               // solo prueba: encuestas de los tableros de /radar/home
        }

        /// <summary>Autenticación simulada: ?u=nombre cambia de administrador (cookie).</summary>
        protected void Application_PostAuthenticateRequest(object sender, EventArgs e)
        {
            string u = Request.QueryString["u"];
            if (!string.IsNullOrEmpty(u)) Response.Cookies.Add(new HttpCookie("usuarioPrueba", u));
            else if (Request.Cookies["usuarioPrueba"] != null) u = Request.Cookies["usuarioPrueba"].Value;
            if (string.IsNullOrEmpty(u)) u = "admin_prueba";
            string[] roles = u.IndexOf("admin", StringComparison.OrdinalIgnoreCase) >= 0 ? new[] { "Administrador RADAR" } : new string[0];
            Context.User = new GenericPrincipal(new GenericIdentity(u, "Prueba"), roles);
        }

        /// <summary>
        /// Solo sitio de prueba: en vez del "401 - No autorizado" de IIS, explica con qué usuario
        /// simulado estás y ofrece entrar como administrador (el usuario se queda en una cookie).
        /// </summary>
        protected void Application_EndRequest(object sender, EventArgs e)
        {
            if (Response.StatusCode != 401 || Request.HttpMethod != "GET" ||
                string.Equals(Request.Headers["X-Requested-With"], "XMLHttpRequest", StringComparison.OrdinalIgnoreCase))
                return;

            string usuario = HttpUtility.HtmlEncode(Context.User != null ? Context.User.Identity.Name : "");
            string destino = Request.Url.AbsolutePath;
            string qs = Request.Url.Query.TrimStart('?');
            string admin = destino + "?" + (qs.Length > 0 ? qs + "&" : "") + "u=admin_prueba";

            Response.ClearContent();
            Response.StatusCode = 403;
            Response.TrySkipIisCustomErrors = true;
            Response.ContentType = "text/html";
            Response.Charset = "utf-8";
            Response.Write("<!DOCTYPE html><html lang=\"es\"><head><meta charset=\"utf-8\"><title>Sitio de prueba RADAR</title>" +
                "<link rel=\"stylesheet\" href=\"https://cdn.jsdelivr.net/npm/bootstrap@5.2.3/dist/css/bootstrap.min.css\"></head>" +
                "<body class=\"bg-light\"><div class=\"container py-5\" style=\"max-width:640px\"><div class=\"card\"><div class=\"card-body\">" +
                "<h1 class=\"h4\">Esta pantalla es solo para el Administrador RADAR</h1>" +
                "<p>En el sitio de prueba estás entrando como <strong>" + usuario + "</strong>, que no es administrador. " +
                "El sitio recuerda el último usuario que elegiste.</p>" +
                "<a class=\"btn btn-danger\" href=\"" + HttpUtility.HtmlAttributeEncode(admin) + "\">Entrar como administrador</a> " +
                "<a class=\"btn btn-outline-secondary\" href=\"/Portal\">Ir al portal como " + usuario + "</a>" +
                "</div></div></div></body></html>");
        }
    }
}
