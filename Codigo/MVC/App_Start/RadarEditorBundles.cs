using System.Web.Optimization;

namespace Radar
{
    /// <summary>
    /// Bundles del editor visual. Llamar desde BundleConfig.RegisterBundles:
    ///     RadarEditorBundles.Registrar(bundles);
    /// El minificador de MVC (WebGrease) solo entiende ES5, igual que el código del editor.
    /// </summary>
    public static class RadarEditorBundles
    {
        public static void Registrar(BundleCollection bundles)
        {
            bundles.Add(new ScriptBundle("~/bundles/radar-editor").Include(
                "~/Scripts/radar-portal/radar-menu.js",       // menús sin el data-API de Bootstrap (el portal lo carga dos veces)
                "~/Scripts/radar-editor/01-nucleo.js",
                "~/Scripts/radar-editor/02-api.js",
                "~/Scripts/radar-editor/03-estado.js",
                "~/Scripts/radar-editor/04-paleta.js",
                "~/Scripts/radar-editor/05-lienzo.js",
                "~/Scripts/radar-editor/06-conexiones.js",
                "~/Scripts/radar-editor/07-propiedades.js",
                "~/Scripts/radar-editor/08-editor.js",
                "~/Scripts/radar-editor/09-vista-previa.js",
                "~/Scripts/radar-editor/12-noticias-comun.js",
                "~/Scripts/radar-editor/13-noticias-editor.js",
                "~/Scripts/radar-editor/17-publicacion-comun.js"));

            // P7 · Administrador de noticias
            bundles.Add(new ScriptBundle("~/bundles/radar-noticias").Include(
                "~/Scripts/radar-portal/radar-menu.js",       // menús sin el data-API de Bootstrap (el portal lo carga dos veces)
                "~/Scripts/radar-editor/01-nucleo.js",
                "~/Scripts/radar-editor/02-api.js",
                "~/Scripts/radar-editor/12-noticias-comun.js",
                "~/Scripts/radar-editor/14-noticias-admin.js",
                "~/Scripts/radar-editor/15-noticias-asistente.js",
                "~/Scripts/radar-editor/16-noticias-catalogos.js",
                "~/Scripts/radar-editor/19-shell.js"));

            // P8 · Publicación de contenido y roles
            bundles.Add(new ScriptBundle("~/bundles/radar-publicacion").Include(
                "~/Scripts/radar-portal/radar-menu.js",       // menús sin el data-API de Bootstrap (el portal lo carga dos veces)
                "~/Scripts/radar-editor/01-nucleo.js",
                "~/Scripts/radar-editor/02-api.js",
                "~/Scripts/radar-editor/17-publicacion-comun.js",
                "~/Scripts/radar-editor/18-publicacion.js",
                "~/Scripts/radar-editor/19-shell.js"));

            bundles.Add(new ScriptBundle("~/bundles/radar-roles").Include(
                "~/Scripts/radar-portal/radar-menu.js",       // menús sin el data-API de Bootstrap (el portal lo carga dos veces)
                "~/Scripts/radar-editor/01-nucleo.js",
                "~/Scripts/radar-editor/02-api.js",
                "~/Scripts/radar-editor/19-shell.js",
                "~/Scripts/radar-editor/20-roles.js"));

            bundles.Add(new ScriptBundle("~/bundles/radar-estructuras").Include(
                "~/Scripts/radar-portal/radar-menu.js",       // menús sin el data-API de Bootstrap (el portal lo carga dos veces)
                "~/Scripts/radar-editor/01-nucleo.js",
                "~/Scripts/radar-editor/02-api.js",
                "~/Scripts/radar-editor/19-shell.js",
                "~/Scripts/radar-editor/21-estructuras.js"));

            // Jerarquía de las estructuras (fase 4, scripts 17-20)
            bundles.Add(new ScriptBundle("~/bundles/radar-jerarquia").Include(
                "~/Scripts/radar-portal/radar-menu.js",       // menús sin el data-API de Bootstrap (el portal lo carga dos veces)
                "~/Scripts/radar-editor/01-nucleo.js",
                "~/Scripts/radar-editor/02-api.js",
                "~/Scripts/radar-editor/19-shell.js",
                "~/Scripts/radar-editor/22-jerarquia.js"));

            bundles.Add(new ScriptBundle("~/bundles/radar-paginas").Include(
                "~/Scripts/radar-portal/radar-menu.js",       // menús sin el data-API de Bootstrap (el portal lo carga dos veces)
                "~/Scripts/radar-editor/01-nucleo.js",
                "~/Scripts/radar-editor/02-api.js",
                "~/Scripts/radar-editor/09-vista-previa.js",
                "~/Scripts/radar-editor/paginas.js",
                "~/Scripts/radar-editor/19-shell.js"));

            // Sección 10: P5 (permisos de emulación) y P6 (carga de plantilla)
            bundles.Add(new ScriptBundle("~/bundles/radar-permisos").Include(
                "~/Scripts/radar-portal/radar-menu.js",       // menús sin el data-API de Bootstrap (el portal lo carga dos veces)
                "~/Scripts/radar-editor/01-nucleo.js",
                "~/Scripts/radar-editor/02-api.js",
                "~/Scripts/radar-editor/10-permisos.js",
                "~/Scripts/radar-editor/19-shell.js"));

            bundles.Add(new ScriptBundle("~/bundles/radar-cargas").Include(
                "~/Scripts/radar-portal/radar-menu.js",       // menús sin el data-API de Bootstrap (el portal lo carga dos veces)
                "~/Scripts/radar-editor/01-nucleo.js",
                "~/Scripts/radar-editor/02-api.js",
                "~/Scripts/radar-editor/11-cargas.js",
                "~/Scripts/radar-editor/19-shell.js"));

            // Encabezado del portal: Estructura, "Ver como" y franja de emulación (10.3, 10.4)
            bundles.Add(new ScriptBundle("~/bundles/radar-portal").Include(
                "~/Scripts/radar-portal/radar-menu.js",
                "~/Scripts/radar-portal/radar-portal.js",
                "~/Scripts/radar-portal/radar-encuesta.js"));   // encuestas del módulo Captura Dinámica en la página final
            bundles.Add(new StyleBundle("~/Content/radar-portal").Include(
                "~/Content/radar-portal.css"));

            bundles.Add(new StyleBundle("~/Content/radar-editor").Include(
                "~/Content/radar-editor.css"));

            // Página final (RadarController) y contenido de la vista previa
            bundles.Add(new StyleBundle("~/Content/radar-pagina").Include(
                "~/Content/radar-pagina.css"));

            // Página del usuario /radar/home: vistas, carruseles, acciones de las noticias y tableros de encuestas
            bundles.Add(new ScriptBundle("~/bundles/radar-home").Include(
                "~/Scripts/radar-portal/radar-home.js",
                "~/Scripts/radar-portal/radar-tablero.js",
                "~/Scripts/radar-portal/radar-consulta.js"));   // secciones CONSULTA y ENCUESTA (script 16)
            bundles.Add(new StyleBundle("~/Content/radar-home").Include(
                "~/Content/radar-home.css"));
        }
    }
}
