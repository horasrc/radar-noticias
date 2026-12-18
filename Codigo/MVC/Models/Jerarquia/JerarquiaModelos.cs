using System.Collections.Generic;

namespace Radar.Models.Jerarquia
{
    // ------------------------------------------------------------------
    // Fase 4 · Pantalla de la jerarquía de las estructuras (scripts 17-20)
    // Las consultas regresan las filas tal como las da el SP (columna → valor):
    // la pantalla lee los mismos nombres de columna que el SQL.
    // ------------------------------------------------------------------

    /// <summary>Una fila de un resultado: nombre de columna → valor (null si es NULL).</summary>
    public class Fila : Dictionary<string, object> { }

    /// <summary>Datos que manda la pantalla en las acciones sobre una estructura, una carga o una ejecución.</summary>
    public class JerarquiaPeticion
    {
        public long? IdEstructura { get; set; }
        public bool Usa { get; set; }
        public string ClaveNodo { get; set; }
        public string ClaveNuevoPadre { get; set; }
        public long? IdCarga { get; set; }
        public long? IdEjecucion { get; set; }
        public string Motivo { get; set; }
    }

    /// <summary>Congelar (o simular) la población de una ejecución: RADAR_SP_EJECUCION_CONGELAR.</summary>
    public class CongelarPeticion
    {
        public string Tipo { get; set; }
        public long? IdVersion { get; set; }
        public long IdEstructura { get; set; }
        public int? RegistroRaiz { get; set; }
        public string ClaveNodoRaiz { get; set; }
        public int? ProfundidadMax { get; set; }
        public bool SoloOperativos { get; set; }
        public int? ClavePuesto { get; set; }
        public string Nombre { get; set; }
    }

    /// <summary>Un resultado con encabezado (una fila) y detalle (varias filas).</summary>
    public class ResultadoDetalle
    {
        public Fila Encabezado { get; set; }
        public List<Fila> Filas { get; set; }
    }
}
