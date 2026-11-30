using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Linq;
using System.Web;
using Radar.Data;
using Radar.Models.Publicacion;

namespace Radar.Servicios
{
    /// <summary>
    /// P8 · 3. Seguridad y administración. Qué puede hacer la persona en las pantallas de administración.
    ///   ADMIN  (Administrador RADAR): todo; es el único que publica. También lo es quien tenga el rol
    ///          de Windows / portal configurado en "RadarEditor:Roles" (compatibilidad).
    ///   STAFF  (Staff de contenidos): páginas y contenido como borrador; no publica ni administra.
    ///   GESTOR (Gestor de grupos):     solo noticias (y su acción) de los grupos asignados.
    /// </summary>
    public class PerfilRadar
    {
        public const string Admin = "ADMIN";
        public const string Staff = "STAFF";
        public const string Gestor = "GESTOR";

        public string Usuario { get; set; }
        public bool EsAdmin { get; set; }
        public bool EsStaff { get; set; }
        public bool EsGestor { get; set; }
        public List<GrupoOpcion> Grupos { get; set; }

        public List<long> IdsGrupos { get { return Grupos == null ? new List<long>() : Grupos.Select(g => g.IdGrupo).ToList(); } }

        public bool TieneAcceso { get { return EsAdmin || EsStaff || EsGestor; } }
        public bool PuedePublicar { get { return EsAdmin; } }
        public bool PuedeAdministrar { get { return EsAdmin; } }
        /// <summary>Páginas del editor, vistas, secciones, grupos, plantillas y acciones.</summary>
        public bool PuedeEditarContenido { get { return EsAdmin || EsStaff; } }
        /// <summary>El gestor solo ve y cambia las noticias de sus grupos.</summary>
        public bool SoloSusGrupos { get { return !EsAdmin && !EsStaff && EsGestor; } }

        public bool PuedeNoticiasDeGrupo(long idGrupo)
        {
            return EsAdmin || EsStaff || (EsGestor && IdsGrupos.Contains(idGrupo));
        }

        public bool Tiene(string clave)
        {
            switch (clave)
            {
                case Admin: return EsAdmin;
                case Staff: return EsStaff;
                case Gestor: return EsGestor;
                default: return false;
            }
        }

        public string NombreRol
        {
            get
            {
                if (EsAdmin) return "Administrador RADAR";
                if (EsStaff) return "Staff de contenidos";
                if (EsGestor) return "Gestor de grupos";
                return "Sin rol";
            }
        }
    }

    public static class ServicioRoles
    {
        private const string Clave = "RadarPerfil";

        /// <summary>Perfil de la persona en esta petición (se calcula una vez por petición).</summary>
        public static PerfilRadar Perfil(HttpContextBase http)
        {
            var p = http.Items[Clave] as PerfilRadar;
            if (p != null) return p;

            string usuario = ServicioEmulacion.ProveedorUsuario.Usuario(http);
            p = new PerfilRadar { Usuario = usuario, Grupos = new List<GrupoOpcion>() };
            var roles = new List<string>();
            try
            {
                new PublicacionRepositorio().Perfil(usuario, roles, p.Grupos);
            }
            catch (Exception ex)
            {
                // Sin el script 08 solo funciona el rol configurado en Web.config.
                Trace.TraceWarning("RADAR: no se pudieron leer los roles de " + usuario + ": " + ex.Message);
            }

            p.EsAdmin = roles.Contains(PerfilRadar.Admin) || ServicioEmulacion.ProveedorUsuario.EsAdministrador(http);
            p.EsStaff = roles.Contains(PerfilRadar.Staff);
            p.EsGestor = roles.Contains(PerfilRadar.Gestor) && p.Grupos.Count > 0;
            http.Items[Clave] = p;
            return p;
        }

        public static PerfilRadar Perfil(HttpContext http)
        {
            return Perfil(new HttpContextWrapper(http));
        }
    }
}
