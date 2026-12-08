using System;
using System.Collections.Generic;

namespace Radar.Models.Noticias
{
    // ======================================================================
    // P7 · Administrador de noticias
    // Vistas -> Secciones -> Grupos -> Noticias, Plantillas, Acciones
    // (tipos de objeto y objetos), Iconos y Colores.
    // ======================================================================

    /// <summary>Campos comunes de vigencia y auditoría.</summary>
    public abstract class AdmElemento
    {
        public bool EsPrincipal { get; set; }
        public int Posicion { get; set; }
        public DateTime? FecIni { get; set; }
        public DateTime? FecFin { get; set; }
        public bool Activo { get; set; }
        public DateTime? FecAct { get; set; }
        public string UsrAct { get; set; }
        /// <summary>Hijos activos (secciones de la vista, grupos de la sección, noticias del grupo...).</summary>
        public int HijosActivos { get; set; }
        /// <summary>Bloques de páginas del editor que apuntan a él, o noticias que lo usan.</summary>
        public int Usos { get; set; }
        /// <summary>Páginas del editor donde se ve (ids separados por coma); vacío = en ninguna.</summary>
        public string Paginas { get; set; }
        /// <summary>P8: cambios sin publicar (nuevo, modificar, activar, desactivar), separados por coma.</summary>
        public string Pendiente { get; set; }
    }

    public class AdmVista : AdmElemento
    {
        public long? IdVista { get; set; }
        public string Nombre { get; set; }
        public string Descripcion { get; set; }
        public string Comentario { get; set; }
    }

    public class AdmSeccion : AdmElemento
    {
        public long? IdSeccion { get; set; }
        public long IdVista { get; set; }
        public string Nombre { get; set; }
        public string Descripcion { get; set; }
        public string Comentario { get; set; }
        public string ColorBorder { get; set; }
        public string ColorBackground { get; set; }
    }

    public class AdmGrupo : AdmElemento
    {
        public long? IdGrupo { get; set; }
        public long IdSeccion { get; set; }
        public string Nombre { get; set; }
        public string Descripcion { get; set; }
    }

    public class AdmArbol
    {
        public List<AdmVista> Vistas { get; set; }
        public List<AdmSeccion> Secciones { get; set; }
        public List<AdmGrupo> Grupos { get; set; }
        /// <summary>Páginas activas del editor (Activo = publicada), para filtrar el árbol por uso.</summary>
        public List<AdmOpcion> Paginas { get; set; }
    }

    public class AdmPlantilla : AdmElemento
    {
        public long? IdPlantilla { get; set; }
        public string Nombre { get; set; }
        public string Descripcion { get; set; }
        /// <summary>HTML con comodines {txt1}, {ico}, {clr_brd}...</summary>
        public string Detalle { get; set; }
    }

    public class AdmTipoObjeto : AdmElemento
    {
        public long? IdTipoObjeto { get; set; }
        public string Nombre { get; set; }
        public string Descripcion { get; set; }
        /// <summary>Modal | Modal_Popup | Vista | Link | Vacio</summary>
        public string Clase { get; set; }
        /// <summary>Id del modal destino (#promptsModalHTML).</summary>
        public string Popup { get; set; }
    }

    public class AdmObjeto : AdmElemento
    {
        public long? IdObjeto { get; set; }
        public long IdTipoObjeto { get; set; }
        public string Nombre { get; set; }
        public string Descripcion { get; set; }
        public string Comentario { get; set; }
        public string Icono { get; set; }
        public string ColorIcono { get; set; }
        public string Clase { get; set; }
        public string DataTarget { get; set; }
        public string Target { get; set; }
        public string Vinculo { get; set; }
        public string Imagen { get; set; }
        public string Texto { get; set; }
        public string Parametro1 { get; set; }
        public string Parametro2 { get; set; }
        public string Parametro3 { get; set; }
    }

    public class AdmIcono
    {
        public int? IdIcono { get; set; }
        public string Clave { get; set; }
        public string Nombre { get; set; }
        public string Descripcion { get; set; }
        public string Version { get; set; }
        public bool Activo { get; set; }
    }

    public class AdmColor
    {
        public int? IdColor { get; set; }
        public string Clave { get; set; }
        public string Nombre { get; set; }
        public string Descripcion { get; set; }
        public bool Activo { get; set; }
    }

    public class AdmOpcion
    {
        public long Id { get; set; }
        public string Nombre { get; set; }
        public bool Activo { get; set; }
    }

    public class AdmCatalogos
    {
        public List<AdmPlantilla> Plantillas { get; set; }
        public List<AdmTipoObjeto> TiposObjeto { get; set; }
        public List<AdmObjeto> Objetos { get; set; }
        public List<AdmIcono> Iconos { get; set; }
        public List<AdmColor> Colores { get; set; }
        public List<AdmOpcion> Origenes { get; set; }
        public List<AdmOpcion> Consultas { get; set; }
        /// <summary>Requisito1 · punto 2: encuestas para las acciones ENCUESTA DINAMICA.</summary>
        public List<AdmOpcion> Encuestas { get; set; }
    }

    /// <summary>Renglón de la lista de noticias.</summary>
    public class AdmNoticiaFila
    {
        public long IdNoticia { get; set; }
        public long IdGrupo { get; set; }
        public string NombreGrupo { get; set; }
        public long? IdSeccion { get; set; }
        public string NombreSeccion { get; set; }
        public long? IdVista { get; set; }
        public string NombreVista { get; set; }
        public long IdPlantilla { get; set; }
        public string NombrePlantilla { get; set; }
        public long IdObjeto { get; set; }
        public string NombreObjeto { get; set; }
        public string TipoObjeto { get; set; }
        public string ClaseObjeto { get; set; }
        public string Icono { get; set; }
        public string ColorIcono { get; set; }
        public string Val1 { get; set; }
        public string Val2 { get; set; }
        public string Val3 { get; set; }
        public int? Registro { get; set; }
        public int? CvePuesto { get; set; }
        public int? Cencos { get; set; }
        public long? IdEstructura { get; set; }
        public long IdNoticiaPadre { get; set; }
        public int Nivel { get; set; }
        public int Hijas { get; set; }
        public bool TieneJerarquia { get; set; }
        public bool EsPrincipal { get; set; }
        public int Posicion { get; set; }
        public DateTime? FecIni { get; set; }
        public DateTime? FecFin { get; set; }
        public bool Activo { get; set; }
        public DateTime? FecAct { get; set; }
        public string UsrAct { get; set; }
        public string Pendiente { get; set; }
        // Requisito1: conexión con otros elementos y encuesta
        public int? IdVistaDestino { get; set; }
        public string NombreVistaDestino { get; set; }
        public int? IdSeccionDestino { get; set; }
        public string NombreSeccionDestino { get; set; }
        public int? IdGrupoNoticiaDestino { get; set; }
        public string NombreGrupoDestino { get; set; }
        public int? IdEncuesta { get; set; }
        public string NombreEncuesta { get; set; }
    }

    public class AdmNoticiaLista
    {
        public List<AdmNoticiaFila> Filas { get; set; }
        public int Total { get; set; }
    }

    /// <summary>Noticia completa (alta / cambio).</summary>
    public class AdmNoticia
    {
        public long? IdNoticia { get; set; }
        public long IdGrupo { get; set; }
        public long IdPlantilla { get; set; }
        public long IdObjeto { get; set; }
        public long IdOrigen { get; set; }
        public long IdConsulta { get; set; }
        public int? Registro { get; set; }
        public int? CvePuesto { get; set; }
        public int? Cencos { get; set; }
        public long? IdEstructura { get; set; }
        public string Icono { get; set; }
        public string Val1 { get; set; }
        public string Val2 { get; set; }
        public string Val3 { get; set; }
        public string Val4 { get; set; }
        public string Val5 { get; set; }
        public string IconoMini1 { get; set; }
        public string IconoMini2 { get; set; }
        public string IconoMini3 { get; set; }
        public string ColorIcono { get; set; }
        public string ColorVal1 { get; set; }
        public string ColorVal2 { get; set; }
        public string ColorVal3 { get; set; }
        public string ColorVal4 { get; set; }
        public string ColorVal5 { get; set; }
        public string ColorIconoMini1 { get; set; }
        public string ColorIconoMini2 { get; set; }
        public string ColorIconoMini3 { get; set; }
        public string ColorBorder { get; set; }
        public string ColorBackground { get; set; }
        public string AccionPersona { get; set; }
        public bool EsPrincipal { get; set; }
        public int Posicion { get; set; }
        public DateTime? FechaMetrica { get; set; }
        public DateTime? FecIni { get; set; }
        public DateTime? FecFin { get; set; }
        public bool Activo { get; set; }
        /// <summary>0 = noticia principal (primer nivel).</summary>
        public long IdNoticiaPadre { get; set; }
        /// <summary>Noticias que quedan como hijas de esta. null = no cambiar las hijas.</summary>
        public List<long> Hijas { get; set; }
        /// <summary>P8: cambios sin publicar (crear, modificar, activar, desactivar).</summary>
        public string Pendiente { get; set; }
        /// <summary>Requisito1 · punto 1: vista, sección y grupo con los que se conecta (cualquiera, opcionales).</summary>
        public int? IdVistaDestino { get; set; }
        public int? IdSeccionDestino { get; set; }
        public int? IdGrupoNoticiaDestino { get; set; }
        /// <summary>Requisito1 · punto 2: encuesta (solo con acciones ENCUESTA DINAMICA).</summary>
        public int? IdEncuesta { get; set; }
    }

    /// <summary>Requisito1 · cambiar solo la conexión de una noticia (desde el editor de páginas).</summary>
    public class DestinoNoticiaPeticion
    {
        public long IdNoticia { get; set; }
        public int? IdVistaDestino { get; set; }
        public int? IdSeccionDestino { get; set; }
        public int? IdGrupoNoticiaDestino { get; set; }
    }

    /// <summary>Noticia con conexión, para dibujarla en el lienzo del editor.</summary>
    public class ConexionNoticia
    {
        public long IdNoticia { get; set; }
        public string Nombre { get; set; }
        public long IdGrupo { get; set; }
        public long? IdSeccion { get; set; }
        public int? IdVistaDestino { get; set; }
        public int? IdSeccionDestino { get; set; }
        public int? IdGrupoNoticiaDestino { get; set; }
        public string Pendiente { get; set; }
    }

    public class AsignarAccionPeticion
    {
        public List<long> Ids { get; set; }
        /// <summary>Si no vienen Ids: todas las noticias activas de este grupo.</summary>
        public long? IdGrupo { get; set; }
        public long IdObjeto { get; set; }
        public string AccionPersona { get; set; }
        public bool CambiarParametro { get; set; }
        /// <summary>Requisito1: encuesta de la acción ENCUESTA DINAMICA (con otra acción se borra).</summary>
        public int? IdEncuesta { get; set; }
    }
}
