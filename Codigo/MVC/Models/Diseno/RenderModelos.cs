using System.Collections.Generic;

namespace Radar.Models.Diseno
{
    // ------------------------------------------------------------------
    // Modelos del render de la página final (paso 9).
    // DisenoFoto es la forma del JSON que arma PORTAL.RADAR_FN_DISENO_JSON
    // (borrador) y que se guarda en RADAR_TC_DISENO_VERSION (publicada).
    // ------------------------------------------------------------------

    public class DisenoFoto
    {
        public long IdPagina { get; set; }
        public string NombrePagina { get; set; }
        public long IdOrigen { get; set; }
        public long? IdEstructura { get; set; }
        public long? IdNivel { get; set; }
        public int CvePuesto { get; set; }
        public int Columnas { get; set; }
        public int? AnchoMaxPx { get; set; }
        public List<BloqueFoto> Bloques { get; set; }
    }

    public class BloqueFoto
    {
        public long IdBloque { get; set; }
        public long? IdBloquePadre { get; set; }
        public int IdTipoBloque { get; set; }
        public string ClaveBloque { get; set; }
        public string Nivel { get; set; }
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
    }

    /// <summary>
    /// Usuario con el que se pinta (RN-15): el emulado si hay emulación, si no el real.
    /// Son los mismos datos que ya recibe RADAR_SP_GET_NOTICIAS_SECCION.
    /// </summary>
    public class UsuarioEfectivo
    {
        public int? RegistroReal { get; set; }
        public int? RegistroEmulado { get; set; }
        public int CvePuesto { get; set; }
        public int Cencos { get; set; }
        public long IdOrigen { get; set; }
        public long? IdEstructura { get; set; }   // sección 10
        public long? IdNivel { get; set; }        // sección 10
    }

    /// <summary>Fila de RADAR_SP_GET_NOTICIAS_SECCION.</summary>
    public class NoticiaSeccion
    {
        public long IdSeccion { get; set; }
        public string NombreSeccion { get; set; }
        public string DescSeccion { get; set; }
        public long IdGrupoNoticia { get; set; }
        public long IdNoticia { get; set; }
        public long IdTipoObjeto { get; set; }
        public string DetallePlantilla { get; set; }
        public long NoticiaPadre { get; set; }
        public string BrdSeccion { get; set; }
        public string BkgSeccion { get; set; }
    }

    /// <summary>Persona elegible en "Ver como" de la vista previa.</summary>
    public class EmpleadoPrueba
    {
        public int Registro { get; set; }
        public string Nombre { get; set; }
        public long? IdEstructura { get; set; }
        public string NombreEstructura { get; set; }
        public long? IdNivel { get; set; }
        public int CvePuesto { get; set; }
        public string NombrePuesto { get; set; }
        public int Cencos { get; set; }
        public string Sucursal { get; set; }
    }

    public class ResultadoRender
    {
        public long IdPagina { get; set; }
        public string NombrePagina { get; set; }
        public int? NumVersion { get; set; }
        public string Html { get; set; }
    }

    public class VistaPreviaModelo
    {
        public string Titulo { get; set; }
        public string Modo { get; set; }
        public EmpleadoPrueba Empleado { get; set; }
        public string PaginaQueVe { get; set; }
        public string Html { get; set; }
        public string Error { get; set; }
    }
}
