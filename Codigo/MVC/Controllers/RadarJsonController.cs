using System;
using System.Diagnostics;
using System.Web.Mvc;
using Radar.Data;
using Radar.Models.Diseno;

namespace Radar.Controllers
{
    /// <summary>
    /// Base de los controladores RADAR que responden { Ok, Mensaje, Codigo, Datos }.
    /// Los errores de negocio (DisenoException) llegan como Ok = false con su mensaje;
    /// los inesperados se registran con Trace y se responden con un mensaje genérico.
    /// </summary>
    public abstract class RadarJsonController : Controller
    {
        /// <summary>Usuario que queda en usr_act / bitácora (máx. 50).</summary>
        protected string Usuario
        {
            get
            {
                string u = User != null && User.Identity != null ? User.Identity.Name : null;
                if (string.IsNullOrEmpty(u)) u = "desconocido";
                return u.Length > 50 ? u.Substring(0, 50) : u;
            }
        }

        protected ActionResult Responder(Func<object> accion, bool esGet, string mensajeOk = null)
        {
            try
            {
                object datos = accion();
                return JsonGrande(new RespuestaSimple { Ok = true, Mensaje = mensajeOk, Datos = datos }, esGet);
            }
            catch (Exception ex)
            {
                return Error(ex, esGet);
            }
        }

        protected ActionResult Error(Exception ex, bool esGet = false)
        {
            var negocio = ex as DisenoException;
            if (negocio != null)
                return JsonGrande(new RespuestaSimple { Ok = false, Mensaje = negocio.Message, Codigo = negocio.Codigo }, esGet);

            Trace.TraceError("RADAR: " + ex);
            Response.StatusCode = 500;
            Response.TrySkipIisCustomErrors = true;
            return JsonGrande(new RespuestaSimple { Ok = false, Mensaje = "Ocurrió un error inesperado. Intenta de nuevo o avisa a soporte.", Codigo = 500 }, esGet);
        }

        protected JsonResult JsonGrande(object datos, bool esGet)
        {
            return new JsonResult
            {
                Data = datos,
                JsonRequestBehavior = esGet ? JsonRequestBehavior.AllowGet : JsonRequestBehavior.DenyGet,
                MaxJsonLength = int.MaxValue
            };
        }
    }
}
