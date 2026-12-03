using System;
using System.Collections.Generic;

namespace Radar.Models.Plantilla
{
    // ------------------------------------------------------------------
    // Sección 10 · Plantilla, estructuras, staff y emulación
    // ------------------------------------------------------------------

    /// <summary>Una fila de la plantilla vigente: la persona en una estructura (10.3).</summary>
    [Serializable]
    public class PerfilEstructura
    {
        public int Registro { get; set; }
        public string Nombre { get; set; }
        public long IdEstructura { get; set; }
        public string ClaveEstructura { get; set; }
        public string NombreEstructura { get; set; }
        public int Posicion { get; set; }
        public bool EsStaff { get; set; }
        public int ClavePuesto { get; set; }
        public string NombrePuesto { get; set; }
        public long? IdNivel { get; set; }
        public string NombreNivel { get; set; }
        public string ClaveDivisional { get; set; }
        public string Divisional { get; set; }
        public string ClaveSubdireccion { get; set; }
        public string Subdireccion { get; set; }
        public string ClaveSucursal { get; set; }
        public string Sucursal { get; set; }
        public int? Cencos { get; set; }
        public string ClavePromotor { get; set; }
    }

    [Serializable]
    public class PerfilPersona
    {
        public List<PerfilEstructura> Estructuras { get; set; }
        public bool PuedeEmular { get; set; }
    }

    /// <summary>Resultado del selector "Ver como" (RN-21).</summary>
    public class PersonaEmulable
    {
        public int Registro { get; set; }
        public string Nombre { get; set; }
        public long IdEstructura { get; set; }
        public string NombreEstructura { get; set; }
        public int ClavePuesto { get; set; }
        public string NombrePuesto { get; set; }
        public long? IdNivel { get; set; }
        public string NombreNivel { get; set; }
        public string ClaveSucursal { get; set; }
        public string Sucursal { get; set; }
        public int? Cencos { get; set; }
        public string ClavePromotor { get; set; }
    }

    public class ValidacionEmulacion
    {
        public bool Permitido { get; set; }
        public long? IdPermiso { get; set; }
        public long? IdEstructura { get; set; }
        public string Mensaje { get; set; }
    }

    /// <summary>Emulación en curso (se guarda en la sesión).</summary>
    [Serializable]
    public class EmulacionActiva
    {
        public long IdBitacora { get; set; }
        public long? IdPermiso { get; set; }
        public int Registro { get; set; }
        public string Nombre { get; set; }
        public long IdEstructura { get; set; }
        public string NombreEstructura { get; set; }
        public int ClavePuesto { get; set; }
        public string NombrePuesto { get; set; }
        public long? IdNivel { get; set; }
        public string ClaveSucursal { get; set; }
        public string Sucursal { get; set; }
        public int? Cencos { get; set; }
        public DateTime Inicio { get; set; }
    }

    // ---------------- P5 · Permisos ----------------

    public class PermisoEmulacion
    {
        public long IdPermiso { get; set; }
        public string QuienTipo { get; set; }
        public string QuienValor { get; set; }
        public string QuienDescripcion { get; set; }
        public long? ObjIdEstructura { get; set; }
        public string ObjEstructura { get; set; }
        public long? ObjIdNivel { get; set; }
        public string ObjNivel { get; set; }
        public int? ObjClavePuesto { get; set; }
        public string ObjClaveDivisional { get; set; }
        public string ObjClaveSubdireccion { get; set; }
        public string ObjClaveSucursal { get; set; }
        public int? ObjRegistro { get; set; }
        public string ObjNombre { get; set; }
        public bool SoloSuLinea { get; set; }
        public string ObjDescripcion { get; set; }
        public string Motivo { get; set; }
        public string AutorizadoPor { get; set; }
        public DateTime FecIni { get; set; }
        public DateTime? FecFin { get; set; }
        public bool Activo { get; set; }
        public string Estado { get; set; }
        public DateTime FecCrea { get; set; }
    }

    /// <summary>Regla nueva (modal de 3 pasos: Quién → A quién → Vigencia y motivo).</summary>
    public class PermisoNuevo
    {
        public string QuienTipo { get; set; }
        public string QuienValor { get; set; }
        public long? ObjIdEstructura { get; set; }
        public long? ObjIdNivel { get; set; }
        public int? ObjClavePuesto { get; set; }
        public string ObjClaveDivisional { get; set; }
        public string ObjClaveSubdireccion { get; set; }
        public string ObjClaveSucursal { get; set; }
        public int? ObjRegistro { get; set; }
        public bool SoloSuLinea { get; set; }
        public DateTime? FecIni { get; set; }
        public DateTime? FecFin { get; set; }
        public string Motivo { get; set; }
    }

    public class ReglaQuePermite
    {
        public long IdPermiso { get; set; }
        public string NombreEstructura { get; set; }
        public string Motivo { get; set; }
        public DateTime? FecFin { get; set; }
    }

    public class ProbarPermisoRespuesta
    {
        public bool Permitido { get; set; }
        public string Mensaje { get; set; }
        public List<ReglaQuePermite> Reglas { get; set; }
    }

    public class BitacoraFila
    {
        public long IdBitacora { get; set; }
        public DateTime FecInicio { get; set; }
        public DateTime? FecFin { get; set; }
        public string MotivoFin { get; set; }
        public int Segundos { get; set; }
        public int? RegistroReal { get; set; }
        public string UsuarioReal { get; set; }
        public string NombreReal { get; set; }
        public int RegistroEmulado { get; set; }
        public string NombreEmulado { get; set; }
        public string NombreEstructura { get; set; }
        public long? IdPermiso { get; set; }
        public bool EsAdministrador { get; set; }
        public string Origen { get; set; }
        public string Ip { get; set; }
        public string Pagina { get; set; }
    }

    public class CatalogoEstructura
    {
        public long IdEstructura { get; set; }
        public string ClaveEstructura { get; set; }
        public string NombreEstructura { get; set; }
        public bool EsStaff { get; set; }
    }

    public class CatalogoNivel
    {
        public long IdNivel { get; set; }
        public string NombreNivel { get; set; }
        public int Orden { get; set; }
    }

    public class CatalogoPuesto
    {
        public long IdEstructura { get; set; }
        public int ClavePuesto { get; set; }
        public string NombrePuesto { get; set; }
        public long IdNivel { get; set; }
    }

    public class CatalogosPlantilla
    {
        public List<CatalogoEstructura> Estructuras { get; set; }
        public List<CatalogoNivel> Niveles { get; set; }
        public List<CatalogoPuesto> Puestos { get; set; }
    }

    // ---------------- P6 · Cargas ----------------

    public class CargaResumen
    {
        public long IdCarga { get; set; }
        public string TipoCarga { get; set; }
        public string Origen { get; set; }
        public string NombreArchivo { get; set; }
        public string Estado { get; set; }
        public int TotalFilas { get; set; }
        public int Altas { get; set; }
        public int Bajas { get; set; }
        public int Cambios { get; set; }
        public int Errores { get; set; }
        public int VigentesAntes { get; set; }
        public decimal PctBajas { get; set; }
        public bool RequiereConfirmacion { get; set; }
        public string UsrCrea { get; set; }
        public DateTime FecCrea { get; set; }
        public DateTime? FecAplicacion { get; set; }
        public string UsrAplicacion { get; set; }
    }

    public class CargaError
    {
        public int NumFila { get; set; }
        public string Columna { get; set; }
        public string Valor { get; set; }
        public string Mensaje { get; set; }
    }

    public class CargaDiferencia
    {
        public string Tipo { get; set; }       // alta | baja | cambio
        public int Registro { get; set; }
        public string Nombre { get; set; }
        public string Estructura { get; set; }
        public string Detalle { get; set; }
    }

    public class CargaDetalle
    {
        public CargaResumen Resumen { get; set; }
        public List<CargaError> Errores { get; set; }
        public List<CargaDiferencia> Diferencias { get; set; }
    }

    public class CargaAplicada
    {
        public int Altas { get; set; }
        public int Bajas { get; set; }
        public int Cambios { get; set; }
        public int EmulacionesCerradas { get; set; }
        public string Mensaje { get; set; }
    }

    // ------------------------------------------------------------------
    // Administración de estructuras y puestos (alcance / tramo de control)
    // ------------------------------------------------------------------

    public class EstructuraAdm
    {
        public long? IdEstructura { get; set; }
        public string ClaveEstructura { get; set; }
        public string NombreEstructura { get; set; }
        public int Posicion { get; set; }
        public bool EsStaff { get; set; }
        public bool Activo { get; set; }
        public int Puestos { get; set; }
        public int Empleados { get; set; }
        public DateTime? FecAct { get; set; }
        public string UsrAct { get; set; }
    }

    public class PuestoAdm
    {
        public long? IdEstructuraPuesto { get; set; }
        public long IdEstructura { get; set; }
        public int? ClavePuesto { get; set; }
        public string NombrePuesto { get; set; }
        public long? IdNivel { get; set; }
        public string ClaveNivel { get; set; }
        public string NombreNivel { get; set; }
        public int Posicion { get; set; }
        /// <summary>ESTRUCTURA, DIVISIONAL, SUBDIRECCION, SUCURSAL o PROPIO.</summary>
        public string Alcance { get; set; }
        public bool Activo { get; set; }
        public int Empleados { get; set; }
        public DateTime? FecAct { get; set; }
        public string UsrAct { get; set; }
    }

    public class NivelAdm
    {
        public long IdNivel { get; set; }
        public string ClaveNivel { get; set; }
        public string NombreNivel { get; set; }
        public int Orden { get; set; }
    }

    public class EstructurasAdm
    {
        public List<EstructuraAdm> Estructuras { get; set; }
        public List<PuestoAdm> Puestos { get; set; }
        public List<NivelAdm> Niveles { get; set; }
    }
}
