using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.RegularExpressions;
using Radar.Data;
using Radar.Models.Noticias;

namespace Radar.Servicios
{
    /// <summary>
    /// P7 · Reglas de campo del administrador de noticias (obligatorios, longitudes
    /// y formatos), tomadas de las columnas de las tablas del modelo v16.
    /// Las reglas entre tablas (padre activo, nombres repetidos, ciclos, usos)
    /// las valida el SP. El navegador repite estas mismas reglas para avisar antes
    /// (Scripts/radar-editor/12-noticias.js, objeto RN.reglas).
    /// Todas lanzan DisenoException 50100 con un mensaje listo para mostrarse.
    /// </summary>
    public static class ValidadorNoticias
    {
        public const int CodigoCampo = 50100;

        private static readonly Regex Color = new Regex("^#([0-9a-fA-F]{3}|[0-9a-fA-F]{6})$");
        private static readonly Regex Icono = new Regex("^bi bi-[a-z0-9-]+$");
        private static readonly Regex Comodin = new Regex("\\{([a-zA-Z0-9_\\-]+)\\}");

        /// <summary>Comodines que reemplaza RADAR_SP_GET_NOTICIAS_SECCION.</summary>
        public static readonly string[] Comodines =
        {
            "noticia_nom", "fila", "target_objeto", "href-target", "clases", "onClic", "elementoModal",
            "ico", "ico_mini1", "ico_mini2", "ico_mini3", "txt1", "txt2", "txt3", "txt4", "txt5",
            "clr_ico", "clr_ico_mini1", "clr_ico_mini2", "clr_ico_mini3",
            "clr_txt1", "clr_txt2", "clr_txt3", "clr_txt4", "clr_txt5", "clr_brd", "clr_bkg",
            // Requisito1
            "id_vista_destino", "id_seccion_destino", "id_grupo_destino", "id_encuesta"
        };

        public static readonly string[] ClasesTipoObjeto = { "Modal", "Modal_Popup", "Vista", "Link", "Vacio" };

        // --------------------------------------------------------------

        public static void Vista(AdmVista v)
        {
            Texto(v.Nombre, "el nombre de la vista", 250, true);
            Texto(v.Descripcion, "la descripción de la vista", 500, true);
            Texto(v.Comentario, "el comentario", 500, false);
            Fechas(v.FecIni, v.FecFin);
        }

        public static void Seccion(AdmSeccion s)
        {
            if (s.IdVista <= 0) Falla("Elige la vista a la que pertenece la sección.");
            Texto(s.Nombre, "el nombre de la sección", 150, true);
            Texto(s.Descripcion, "la descripción", 150, false);
            Texto(s.Comentario, "el comentario", 1024, false);
            ColorOpcional(s.ColorBorder, "Color de borde");
            ColorOpcional(s.ColorBackground, "Color de fondo");
            Fechas(s.FecIni, s.FecFin);
        }

        public static void Grupo(AdmGrupo g)
        {
            if (g.IdSeccion <= 0) Falla("Elige la sección a la que pertenece el grupo.");
            Texto(g.Nombre, "el nombre del grupo", 250, true);
            Texto(g.Descripcion, "la descripción", 150, false);
            Fechas(g.FecIni, g.FecFin);
        }

        public static void Plantilla(AdmPlantilla p)
        {
            Texto(p.Nombre, "el nombre de la plantilla", 150, true);
            // {noticia_nom} pone el nombre dentro de clases CSS: sin espacios ni símbolos.
            if (!Regex.IsMatch(p.Nombre.Trim(), "^[A-Za-z0-9_-]+$"))
                Falla("El nombre de la plantilla solo puede llevar letras, números, guion y guion bajo (se usa en las clases CSS).");
            Texto(p.Descripcion, "la descripción", 255, false);
            if (string.IsNullOrWhiteSpace(p.Detalle)) Falla("Escribe el HTML de la plantilla.");
            // La plantilla se inserta tal cual en el portal: sin código ejecutable.
            if (Regex.IsMatch(p.Detalle, "<\\s*script", RegexOptions.IgnoreCase))
                Falla("La plantilla no puede llevar <script>. Las acciones se asignan con los objetos ({onClic}).");
            if (Regex.IsMatch(p.Detalle, "\\son[a-z]+\\s*=", RegexOptions.IgnoreCase))
                Falla("La plantilla no puede llevar eventos como onclick=\"...\": usa el comodín {onClic}.");
            if (Regex.IsMatch(p.Detalle, "javascript\\s*:", RegexOptions.IgnoreCase))
                Falla("La plantilla no puede llevar ligas javascript:.");
            Fechas(p.FecIni, p.FecFin);
        }

        /// <summary>Comodines {xxx} de la plantilla que el SP no reconoce (se verían tal cual en el portal).</summary>
        public static List<string> ComodinesDesconocidos(string html)
        {
            var r = new List<string>();
            if (string.IsNullOrEmpty(html)) return r;
            // Las llaves de CSS ("a { color: red }") no coinciden porque llevan espacios.
            foreach (Match m in Comodin.Matches(html))
            {
                string c = m.Groups[1].Value;
                if (!Comodines.Contains(c) && !r.Contains(c)) r.Add(c);
            }
            return r;
        }

        public static void TipoObjeto(AdmTipoObjeto t)
        {
            Texto(t.Nombre, "el nombre del tipo de acción", 250, true);
            Texto(t.Descripcion, "la descripción del tipo de acción", 250, true);
            if (!ClasesTipoObjeto.Contains(t.Clase ?? ""))
                Falla("Elige la clase del tipo de acción: Modal, Modal_Popup, Vista, Link o Vacio.");
            Texto(t.Popup, "el modal destino", 100, false);
            if (!string.IsNullOrWhiteSpace(t.Popup) && !t.Popup.Trim().StartsWith("#"))
                Falla("El modal destino es el id del modal con # (por ejemplo #promptsModalHTML).");
            Fechas(t.FecIni, t.FecFin);
        }

        public static void Objeto(AdmObjeto o)
        {
            if (o.IdTipoObjeto <= 0) Falla("Elige el tipo de acción.");
            Texto(o.Nombre, "el nombre de la acción", 1024, true);
            Texto(o.Descripcion, "la descripción", 1024, false);
            Texto(o.Comentario, "el comentario", 150, false);
            IconoOpcional(o.Icono, "El icono", 100);
            ColorOpcional(o.ColorIcono, "Color del icono");
            Texto(o.Clase, "las clases CSS", 150, false);
            Texto(o.DataTarget, "el atributo del modal", 150, false);
            Texto(o.Target, "el destino (target)", 150, false);
            Texto(o.Vinculo, "la liga", 150, false);
            Texto(o.Imagen, "la imagen", 150, false);
            Texto(o.Parametro1, "el parámetro 1", 350, false);
            Texto(o.Parametro2, "el parámetro 2", 350, false);
            Texto(o.Parametro3, "el parámetro 3", 350, false);
            if (!string.IsNullOrEmpty(o.Vinculo) && Regex.IsMatch(o.Vinculo, "javascript\\s*:", RegexOptions.IgnoreCase))
                Falla("La liga no puede ser javascript:.");
            Fechas(o.FecIni, o.FecFin);
        }

        public static void Icono_(AdmIcono i)
        {
            if (string.IsNullOrWhiteSpace(i.Clave) || !Icono.IsMatch(i.Clave.Trim()))
                Falla("La clave del icono es la clase de Bootstrap Icons en minúsculas, por ejemplo: bi bi-star-fill.");
            Texto(i.Clave, "la clave del icono", 50, true);
            Texto(i.Nombre, "el nombre del icono", 100, true);
            Texto(i.Descripcion, "la descripción", 255, false);
        }

        public static void Color_(AdmColor c)
        {
            if (string.IsNullOrWhiteSpace(c.Clave) || !Color.IsMatch(c.Clave.Trim()))
                Falla("El color debe tener el formato #rgb o #rrggbb.");
            Texto(c.Nombre, "el nombre del color", 50, true);
            Texto(c.Descripcion, "para qué se usa el color", 255, true);
        }

        public static void Noticia(AdmNoticia n)
        {
            if (n.IdGrupo <= 0) Falla("Elige el grupo de noticias al que pertenece la noticia.");
            if (n.IdPlantilla <= 0) Falla("Elige la plantilla (el diseño) de la noticia.");
            if (n.IdObjeto <= 0) Falla("Elige la acción de la noticia (si no debe hacer nada, una de tipo Vacio).");
            if (n.IdOrigen <= 0) Falla("Elige el origen.");
            if (n.IdConsulta <= 0) Falla("Elige la consulta.");
            if (!n.Registro.HasValue || !n.CvePuesto.HasValue || !n.Cencos.HasValue)
                Falla("Elige para quién es la noticia (registro, puesto y centro de costos).");

            IconoOpcional(n.Icono, "El icono principal", 50);
            IconoOpcional(n.IconoMini1, "El icono chico 1", 50);
            IconoOpcional(n.IconoMini2, "El icono chico 2", 50);
            IconoOpcional(n.IconoMini3, "El icono chico 3", 50);
            Texto(n.Val1, "el texto 1", 250, false);
            Texto(n.Val2, "el texto 2", 250, false);
            Texto(n.Val3, "el texto 3", 250, false);
            Texto(n.Val4, "el texto 4", 250, false);
            Texto(n.Val5, "el texto 5", 250, false);
            Texto(n.AccionPersona, "el parámetro de la acción", 100, false);
            ColorOpcional(n.ColorIcono, "Color del icono");
            ColorOpcional(n.ColorVal1, "Color del texto 1");
            ColorOpcional(n.ColorVal2, "Color del texto 2");
            ColorOpcional(n.ColorVal3, "Color del texto 3");
            ColorOpcional(n.ColorVal4, "Color del texto 4");
            ColorOpcional(n.ColorVal5, "Color del texto 5");
            ColorOpcional(n.ColorIconoMini1, "Color del icono chico 1");
            ColorOpcional(n.ColorIconoMini2, "Color del icono chico 2");
            ColorOpcional(n.ColorIconoMini3, "Color del icono chico 3");
            ColorOpcional(n.ColorBorder, "Color de borde");
            ColorOpcional(n.ColorBackground, "Color de fondo");
            if (n.IdNoticiaPadre < 0) Falla("Noticia padre inválida.");
            if (n.IdNoticia.HasValue && n.IdNoticiaPadre == n.IdNoticia.Value) Falla("Una noticia no puede ser hija de sí misma.");
            if (n.Hijas != null && n.Hijas.Count > 100) Falla("Una noticia puede tener como máximo 100 hijas.");
            Fechas(n.FecIni, n.FecFin);
        }

        // --------------------------------------------------------------

        private static void Texto(string valor, string nombre, int max, bool requerido)
        {
            if (requerido && string.IsNullOrWhiteSpace(valor)) Falla("Escribe " + nombre + ".");
            if (valor != null && valor.Trim().Length > max)
                Falla(char.ToUpper(nombre[0]) + nombre.Substring(1) + " admite máximo " + max + " caracteres.");
        }

        private static void ColorOpcional(string valor, string nombre)
        {
            if (!string.IsNullOrWhiteSpace(valor) && !Color.IsMatch(valor.Trim()))
                Falla(nombre + ": usa un color como #c6c6c6 o déjalo vacío.");
        }

        private static void IconoOpcional(string valor, string nombre, int max)
        {
            if (string.IsNullOrWhiteSpace(valor)) return;
            if (!Icono.IsMatch(valor.Trim())) Falla(nombre + " debe ser una clase de Bootstrap Icons, por ejemplo: bi bi-star.");
            if (valor.Trim().Length > max) Falla(nombre + " admite máximo " + max + " caracteres.");
        }

        private static void Fechas(DateTime? ini, DateTime? fin)
        {
            if (ini.HasValue && fin.HasValue && fin.Value < ini.Value)
                Falla("La fecha fin no puede ser anterior a la fecha inicio.");
        }

        private static void Falla(string mensaje)
        {
            throw new DisenoException(CodigoCampo, mensaje, null);
        }
    }
}
