using System;
using System.Web.Mvc;
using Radar.Models.Plantilla;

namespace Radar.Filters
{
    /// <summary>
    /// RN-17: emular es de solo lectura. Mientras la sesión emula a alguien,
    /// el servidor rechaza cualquier POST / PUT / DELETE / PATCH, salvo las acciones
    /// marcadas con [PermitirEnEmulacion] (terminar la emulación, cambiar de estructura).
    ///
    /// Registrar una vez para todo el portal, en App_Start/FilterConfig.cs:
    ///     filters.Add(new RadarSoloLecturaEnEmulacionAttribute());
    /// </summary>
    public class RadarSoloLecturaEnEmulacionAttribute : ActionFilterAttribute
    {
        public const string Mensaje = "Estás viendo como otra persona: no se pueden guardar cambios. Vuelve a tu vista para hacerlo.";

        public override void OnActionExecuting(ActionExecutingContext filterContext)
        {
            var http = filterContext.HttpContext;
            string verbo = http.Request.HttpMethod;
            if (string.Equals(verbo, "GET", StringComparison.OrdinalIgnoreCase) ||
                string.Equals(verbo, "HEAD", StringComparison.OrdinalIgnoreCase) ||
                string.Equals(verbo, "OPTIONS", StringComparison.OrdinalIgnoreCase))
                return;

            if (http.Session == null || !(http.Session["Radar.Emulacion"] is EmulacionActiva))
                return;

            if (filterContext.ActionDescriptor.IsDefined(typeof(PermitirEnEmulacionAttribute), true) ||
                filterContext.ActionDescriptor.ControllerDescriptor.IsDefined(typeof(PermitirEnEmulacionAttribute), true))
                return;

            http.Response.StatusCode = 403;
            http.Response.TrySkipIisCustomErrors = true;
            if (http.Request.IsAjaxRequest())
            {
                filterContext.Result = new JsonResult
                {
                    Data = new { Ok = false, Mensaje = Mensaje, Codigo = 403 },
                    JsonRequestBehavior = JsonRequestBehavior.AllowGet
                };
            }
            else
            {
                filterContext.Result = new ContentResult { Content = Mensaje, ContentType = "text/plain" };
            }
        }
    }

    /// <summary>
    /// Excepciones a RN-17: acciones que sí se permiten mientras se emula. También se
    /// aplica a los controladores de administración (editor, permisos, cargas): lo que
    /// ahí se guarda queda a nombre del administrador real, no de la persona emulada.
    /// </summary>
    [AttributeUsage(AttributeTargets.Method | AttributeTargets.Class, Inherited = true)]
    public class PermitirEnEmulacionAttribute : Attribute
    {
    }
}
