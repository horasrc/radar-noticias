using System;
using System.Collections.Generic;

namespace Radar.Models.Diseno
{
    // ------------------------------------------------------------------
    // Modelos del editor visual de secciones.
    // Los nombres de propiedad viajan tal cual (PascalCase) en el JSON
    // que regresa el controlador; el JavaScript los lee con ese nombre.
    // ------------------------------------------------------------------

    /// <summary>Fila de la lista de páginas (P1).</summary>
    public class PaginaResumen
    {
        public long IdPagina { get; set; }
        public string NombrePagina { get; set; }
        public string DescPagina { get; set; }
        public long IdOrigen { get; set; }
        public string NombreOrigen { get; set; }
        public long? IdEstructura { get; set; }
        public long? IdNivel { get; set; }
        public int CvePuesto { get; set; }
        public string NombrePuesto { get; set; }
        public string NombreEstructura { get; set; }
        public string NombreNivel { get; set; }
        public string Estado { get; set; }
        public int? NumVersionPublicada { get; set; }
        public DateTime? FecPublicacion { get; set; }
        public bool TieneCambios { get; set; }
        public DateTime FecAct { get; set; }
        public string UsrAct { get; set; }
        public string BloqueoUsr { get; set; }
        public DateTime? BloqueoFec { get; set; }
        public int TotalBloques { get; set; }
    }

    /// <summary>Datos generales de una página (nueva / editar / duplicar).</summary>
    public class PaginaDatos
    {
        public long? IdPagina { get; set; }
        public long IdOrigen { get; set; }
        public long? IdEstructura { get; set; }
        public long? IdNivel { get; set; }
        public int CvePuesto { get; set; }
        public string NombrePagina { get; set; }
        public string DescPagina { get; set; }
        public int? AnchoMaxPx { get; set; }
    }

    /// <summary>Encabezado de la página que se está editando.</summary>
    public class PaginaEncabezado
    {
        public long IdPagina { get; set; }
        public string NombrePagina { get; set; }
        public long IdOrigen { get; set; }
        public long? IdEstructura { get; set; }
        public long? IdNivel { get; set; }
        public int CvePuesto { get; set; }
        public int Columnas { get; set; }
        public int? AnchoMaxPx { get; set; }
        public string Estado { get; set; }
        public int? NumVersionPublicada { get; set; }
        public string BloqueoUsr { get; set; }
        public DateTime? BloqueoFec { get; set; }
        public DateTime FecAct { get; set; }
    }

    /// <summary>Tipo de bloque de la paleta (RADAR_TC_TIPO_BLOQUE).</summary>
    public class TipoBloque
    {
        public int IdTipoBloque { get; set; }
        public string ClaveBloque { get; set; }
        public string NombreBloque { get; set; }
        public string DescBloque { get; set; }
        public string Nivel { get; set; }
        public string Icono { get; set; }
        public string ZonaDefault { get; set; }
        public int AnchoDefault { get; set; }
        public int? AltoDefault { get; set; }
        public bool EsLienzo { get; set; }
        public int Posicion { get; set; }
    }

    /// <summary>Vista, Sección o Grupo existente que se puede colocar.</summary>
    public class ElementoPaleta
    {
        public string Nivel { get; set; }          // vista | seccion | grupo
        public long IdRef { get; set; }
        public long? IdRefPadre { get; set; }
        public string Nombre { get; set; }
        public string Descripcion { get; set; }
        public string NombrePadre { get; set; }
        public int Posicion { get; set; }
        public bool Vigente { get; set; }
        public long? IdBloqueUso { get; set; }      // no nulo = ya está en la página (RN-06)
    }

    public class PaletaRespuesta
    {
        public List<TipoBloque> Tipos { get; set; }
        public List<ElementoPaleta> Elementos { get; set; }
    }

    /// <summary>
    /// Bloque del lienzo. Se usa de ida y de vuelta.
    /// IdBloque &lt;= 0 = bloque nuevo (id temporal del navegador).
    /// </summary>
    public class Bloque
    {
        public long IdBloque { get; set; }
        public long? IdBloquePadre { get; set; }
        public int IdTipoBloque { get; set; }
        public string ClaveBloque { get; set; }
        public string Nivel { get; set; }
        public string Icono { get; set; }
        public long? IdVista { get; set; }
        public long? IdSeccion { get; set; }
        public long? IdGpoNoticia { get; set; }
        public string NombreReferencia { get; set; }
        public string Titulo { get; set; }
        public string Zona { get; set; }
        public int ColumnaInicio { get; set; }
        public int FilaInicio { get; set; }
        public int Ancho { get; set; }
        public int? AltoPx { get; set; }
        public int Orden { get; set; }
        public bool EsLienzo { get; set; }
        public bool OcultoMovil { get; set; }
        public string ColorBorder { get; set; }
        public string ColorBackground { get; set; }
        public int NumDescendientes { get; set; }
    }

    public class Conexion
    {
        public long? IdConexion { get; set; }
        public long Origen { get; set; }
        public long Destino { get; set; }
        public string Etiqueta { get; set; }
        public int Orden { get; set; }
    }

    public class Miga
    {
        public long IdBloque { get; set; }
        public string Titulo { get; set; }
        public string Nivel { get; set; }
        public long? IdVista { get; set; }
        public long? IdSeccion { get; set; }
        public long? IdGpoNoticia { get; set; }
    }

    public class OpcionCatalogo
    {
        public long Id { get; set; }
        public string Nombre { get; set; }
    }

    public class PuestoEstructura
    {
        public long IdEstructura { get; set; }
        public int ClavePuesto { get; set; }
        public string NombrePuesto { get; set; }
        public long IdNivel { get; set; }
    }

    public class CatalogosRespuesta
    {
        public List<OpcionCatalogo> Origenes { get; set; }
        public List<OpcionCatalogo> Puestos { get; set; }
        public List<OpcionCatalogo> Estructuras { get; set; }
        public List<OpcionCatalogo> Niveles { get; set; }
        public List<PuestoEstructura> PuestosEstructura { get; set; }
    }

    public class LienzoRespuesta
    {
        public PaginaEncabezado Pagina { get; set; }
        public List<Bloque> Bloques { get; set; }
        public List<Conexion> Conexiones { get; set; }
        public List<Miga> Migas { get; set; }
    }

    public class GuardarLienzoPeticion
    {
        public long IdPagina { get; set; }
        public long? IdPadre { get; set; }
        public List<Bloque> Bloques { get; set; }
        public List<Conexion> Conexiones { get; set; }
    }

    public class GuardarLienzoRespuesta
    {
        public bool Ok { get; set; }
        public string Mensaje { get; set; }
        public DateTime? FecAct { get; set; }
        public int BloquesQuitados { get; set; }
        /// <summary>Mapa idTemporal -> idReal; la llave va como texto ("-1").</summary>
        public Dictionary<string, long> Ids { get; set; }
    }

    public class ErrorPublicacion
    {
        public long IdBloque { get; set; }
        public string Titulo { get; set; }
        public string Nivel { get; set; }
        public string Motivo { get; set; }
    }

    public class PublicarRespuesta
    {
        public bool Ok { get; set; }
        public int? NumVersion { get; set; }
        public string Mensaje { get; set; }
        public List<ErrorPublicacion> Errores { get; set; }
    }

    public class VersionDiseno
    {
        public long IdVersion { get; set; }
        public int NumVersion { get; set; }
        public DateTime FecCrea { get; set; }
        public string UsrCrea { get; set; }
        public string Comentario { get; set; }
        public bool EsPublicada { get; set; }
        public int TotalBloques { get; set; }
    }

    public class ResultadoBloqueo
    {
        public bool Ok { get; set; }
        public string Mensaje { get; set; }
        public string BloqueoUsr { get; set; }
        public DateTime? BloqueoFec { get; set; }
    }

    public class DisenoPublicado
    {
        public long IdPagina { get; set; }
        public long IdVersion { get; set; }
        public int NumVersion { get; set; }
        public string DisenoJson { get; set; }
    }

    /// <summary>Respuesta genérica { Ok, Mensaje } para las acciones POST.</summary>
    public class RespuestaSimple
    {
        public bool Ok { get; set; }
        public string Mensaje { get; set; }
        public int? Codigo { get; set; }
        public object Datos { get; set; }
    }
}
