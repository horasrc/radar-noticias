using System;
using System.Collections.Generic;

namespace Radar.Models.Publicacion
{
    // ======================================================================
    // P8 · Versionamiento, publicación y roles
    // ======================================================================

    /// <summary>Un cambio de contenido que espera publicarse (RADAR_TC_CAMBIO_CONTENIDO).</summary>
    public class CambioContenido
    {
        public long IdCambio { get; set; }
        /// <summary>vista, seccion, grupo, plantilla, tipo_objeto, objeto, noticia.</summary>
        public string Tipo { get; set; }
        public long? IdElemento { get; set; }
        /// <summary>nuevo, crear, modificar, activar, desactivar, accion.</summary>
        public string Operacion { get; set; }
        public string Nombre { get; set; }
        public string Detalle { get; set; }
        public string DatosJson { get; set; }
        public string Estado { get; set; }
        public long? IdPublicacion { get; set; }
        public DateTime FecCrea { get; set; }
        public string UsrCrea { get; set; }
        public DateTime? FecAct { get; set; }
        public string UsrAct { get; set; }
        /// <summary>Páginas publicadas en las que se notará el cambio.</summary>
        public string Paginas { get; set; }
        public int TotalPaginas { get; set; }
        /// <summary>Personas a las que les cambia lo que ven (destinatarios de las noticias tocadas).</summary>
        public int Personas { get; set; }
    }

    public class CambiosLista
    {
        public List<CambioContenido> Cambios { get; set; }
        public int Personas { get; set; }
        public int Paginas { get; set; }
    }

    public class Conflicto
    {
        /// <summary>error (impide publicar) o aviso.</summary>
        public string Severidad { get; set; }
        public long? IdPagina { get; set; }
        public string NombrePagina { get; set; }
        public string Tipo { get; set; }
        public long? IdElemento { get; set; }
        public string Elemento { get; set; }
        public string Motivo { get; set; }
        /// <summary>No existe hoy: lo provocarían los cambios que se van a publicar.</summary>
        public bool Nuevo { get; set; }
    }

    /// <summary>Quién verá una página al publicarla (2b).</summary>
    public class PoblacionPagina
    {
        public long IdPagina { get; set; }
        public string NombrePagina { get; set; }
        public bool Publicada { get; set; }
        public string Estructura { get; set; }
        public string Nivel { get; set; }
        public string Puesto { get; set; }
        public string Origen { get; set; }
        public int Personas { get; set; }
        public int YaLaVen { get; set; }
        public int SinPaginaHoy { get; set; }
        public List<PoblacionGrupo> PorPuesto { get; set; }
        public List<PoblacionGrupo> VienenDe { get; set; }
        public List<PoblacionPersona> Muestra { get; set; }
    }

    public class PoblacionGrupo
    {
        public string Nombre { get; set; }
        public string Detalle { get; set; }
        public int Personas { get; set; }
    }

    public class PoblacionPersona
    {
        public int Registro { get; set; }
        public string Nombre { get; set; }
        public string Estructura { get; set; }
        public string Puesto { get; set; }
    }

    /// <summary>Qué cambia en el layout de una página respecto a lo publicado.</summary>
    public class CambioDiseno
    {
        /// <summary>agregado, quitado, movido, modificado.</summary>
        public string Tipo { get; set; }
        public string Nombre { get; set; }
        public string Detalle { get; set; }
    }

    /// <summary>Resumen antes de publicar una página (2b, 2e).</summary>
    public class ResumenPublicacionPagina
    {
        public long IdPagina { get; set; }
        public int? VersionPublicada { get; set; }
        public int BloquesBorrador { get; set; }
        public List<CambioDiseno> CambiosDiseno { get; set; }
        public List<CambioContenido> CambiosContenido { get; set; }
        public PoblacionPagina Poblacion { get; set; }
        public List<Conflicto> Conflictos { get; set; }
        /// <summary>Los mismos si además se publican los cambios de contenido de la página.</summary>
        public List<Conflicto> ConflictosConContenido { get; set; }
        public bool PuedePublicar { get; set; }
    }

    /// <summary>Resumen antes de publicar cambios de contenido.</summary>
    public class ResumenPublicacionContenido
    {
        public List<CambioContenido> Cambios { get; set; }
        public int Personas { get; set; }
        public int Paginas { get; set; }
        /// <summary>Conflictos en las páginas publicadas si se aplican los cambios.</summary>
        public List<Conflicto> Conflictos { get; set; }
        /// <summary>Los mismos sin los cambios (lo que ya está roto hoy, para no culpar al cambio).</summary>
        public int ConflictosHoy { get; set; }
    }

    public class ResultadoPublicacion
    {
        public bool Ok { get; set; }
        public string Mensaje { get; set; }
        public long? IdPublicacion { get; set; }
        public int? NumVersion { get; set; }
        public int Aplicados { get; set; }
        /// <summary>El cambio que no se pudo aplicar (y por qué): no se publicó nada.</summary>
        public CambioContenido CambioFallido { get; set; }
        public List<Conflicto> Conflictos { get; set; }
    }

    public class PublicacionFila
    {
        /// <summary>contenido o pagina.</summary>
        public string Tipo { get; set; }
        public long Id { get; set; }
        public DateTime FecCrea { get; set; }
        public string UsrCrea { get; set; }
        public string Comentario { get; set; }
        public int Total { get; set; }
        public int? Personas { get; set; }
        public string NombrePagina { get; set; }
        public int? NumVersion { get; set; }
    }

    /// <summary>Al restaurar una versión: qué cambió desde entonces (2e).</summary>
    public class RevisionVersion
    {
        public int NumVersion { get; set; }
        public DateTime? FecPublicacion { get; set; }
        public bool TieneFoto { get; set; }
        public List<Conflicto> Conflictos { get; set; }
        public List<CambioDesdeVersion> Cambios { get; set; }
    }

    public class CambioDesdeVersion
    {
        public string Tipo { get; set; }
        public long Id { get; set; }
        public string NombreAntes { get; set; }
        public string NombreHoy { get; set; }
        public string Cambio { get; set; }
    }

    public class Indicadores
    {
        public int CambiosPendientes { get; set; }
        public int PaginasPublicadas { get; set; }
        public int Paginas { get; set; }
        public int NoticiasActivas { get; set; }
        public int GruposActivos { get; set; }
        public DateTime? UltimaPublicacion { get; set; }
    }

    // ---------------------------------------------------------------- Roles

    public class RolCatalogo
    {
        public int IdRol { get; set; }
        public string Clave { get; set; }
        public string Nombre { get; set; }
        public string Descripcion { get; set; }
    }

    public class GrupoOpcion
    {
        public long IdGrupo { get; set; }
        public string Nombre { get; set; }
        public string Seccion { get; set; }
        public string Vista { get; set; }
        public bool Activo { get; set; }
    }

    public class RolesCatalogos
    {
        public List<RolCatalogo> Roles { get; set; }
        public List<GrupoOpcion> Grupos { get; set; }
    }

    public class UsuarioRol
    {
        public long? IdUsuarioRol { get; set; }
        public string Usuario { get; set; }
        public string Nombre { get; set; }
        public string ClaveRol { get; set; }
        public string NombreRol { get; set; }
        public string Comentario { get; set; }
        public bool Activo { get; set; }
        public DateTime? FecIni { get; set; }
        public DateTime? FecFin { get; set; }
        public DateTime? FecAct { get; set; }
        public string UsrAct { get; set; }
        public string Grupos { get; set; }
        public List<long> IdsGrupos { get; set; }
    }
}
