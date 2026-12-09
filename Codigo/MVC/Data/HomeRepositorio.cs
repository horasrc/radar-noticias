using System;
using System.Collections.Generic;
using System.Data;
using System.Linq;
using Radar.Models.Diseno;
using Radar.Models.Home;

namespace Radar.Data
{
    /// <summary>
    /// Página del usuario (/radar/home): vistas, secciones y grupos con su acomodo, la acción de
    /// cada noticia y la persona con su equipo. SP en SQL\12_RADAR_home_tablero.sql.
    /// Las noticias de cada sección siguen saliendo de RADAR_SP_GET_NOTICIAS_SECCION (DisenoRepositorio).
    /// </summary>
    public class HomeRepositorio : RepositorioBase
    {
        public HomeRepositorio() { }

        public HomeRepositorio(string cadenaConexion) : base(cadenaConexion) { }

        /// <summary>Vistas de inicio de la persona (idVista = null) o una vista bajo demanda.</summary>
        public List<VistaHome> Estructura(UsuarioEfectivo u, int? idVista)
        {
            var vistas = new List<VistaHome>();
            var secciones = new Dictionary<int, SeccionHome>();
            Ejecutar("PORTAL.RADAR_SP_HOME_ESTRUCTURA",
                p =>
                {
                    p.Add(Param("@idVista", SqlDbType.Int, idVista));
                    ParamsUsuario(p, u);
                },
                dr =>
                {
                    while (dr.Read())
                    {
                        vistas.Add(new VistaHome
                        {
                            IdVista = Int(dr, "id_vista"),
                            Nombre = Str(dr, "nombre_vista"),
                            Descripcion = Str(dr, "desc_vista"),
                            EnInicio = Bool(dr, "en_inicio"),
                            TipoVista = Str(dr, "tipo_vista"),
                            IdEncuesta = IntN(dr, "IdEncuesta"),
                            Posicion = Int(dr, "posicion")
                        });
                    }
                    dr.NextResult();
                    while (dr.Read())
                    {
                        var s = new SeccionHome
                        {
                            IdSeccion = Int(dr, "id_seccion"),
                            IdVista = Int(dr, "id_vista"),
                            Nombre = Str(dr, "nombre_seccion"),
                            Descripcion = Str(dr, "desc_seccion"),
                            ColorBorde = Str(dr, "color_border"),
                            ColorFondo = Str(dr, "color_background"),
                            Fila = IntN(dr, "fila"),
                            Columna = IntN(dr, "columna"),
                            AnchoCol = IntN(dr, "ancho_col"),
                            AnchoColMd = IntN(dr, "ancho_col_md"),
                            TipoSeccion = Str(dr, "tipo_seccion"),
                            Parametro = Str(dr, "parametro_seccion"),
                            MostrarTitulo = Bool(dr, "mostrar_titulo"),
                            Posicion = Int(dr, "posicion")
                        };
                        var v = vistas.FirstOrDefault(x => x.IdVista == s.IdVista);
                        if (v != null) { v.Secciones.Add(s); secciones[s.IdSeccion] = s; }
                    }
                    dr.NextResult();
                    while (dr.Read())
                    {
                        var g = new GrupoHome
                        {
                            IdGrupo = Int(dr, "id_gpo_noticia"),
                            IdSeccion = Int(dr, "id_seccion"),
                            Nombre = Str(dr, "nombre_gpo_noticia"),
                            Descripcion = Str(dr, "desc_gpo_noticia"),
                            AnchoCol = IntN(dr, "ancho_col"),
                            AnchoColMd = IntN(dr, "ancho_col_md"),
                            Carrusel = Bool(dr, "carrusel"),
                            ElementosVisibles = IntN(dr, "elementos_visibles"),
                            Posicion = Int(dr, "posicion")
                        };
                        SeccionHome s;
                        if (secciones.TryGetValue(g.IdSeccion, out s)) s.Grupos.Add(g);
                    }
                });
            return vistas;
        }

        /// <summary>Acción de una noticia de la persona; null si la noticia no es suya o no existe.</summary>
        public AccionNoticia Accion(UsuarioEfectivo u, long idNoticia)
        {
            AccionNoticia a = null;
            Ejecutar("PORTAL.RADAR_SP_HOME_ACCION",
                p =>
                {
                    p.Add(Param("@idNoticia", SqlDbType.BigInt, idNoticia));
                    ParamsUsuario(p, u);
                },
                dr =>
                {
                    if (!dr.Read()) return;
                    string tipo = Str(dr, "nombre_tipo_objeto") ?? "";
                    a = new AccionNoticia
                    {
                        IdNoticia = Long(dr, "id_noticia"),
                        Titulo = Str(dr, "titulo"),
                        Clase = Str(dr, "clase_tipo_objeto"),
                        TipoObjeto = tipo,
                        Popup = Str(dr, "popup_tipo_objeto"),
                        NombreObjeto = Str(dr, "nombre_objeto"),
                        Imagen = Str(dr, "imagenobjeto"),
                        Texto = Str(dr, "texto_objeto"),
                        Vinculo = Atributo(Str(dr, "vinculo_objeto"), "href"),
                        NuevaVentana = (Str(dr, "target_objeto") ?? "").IndexOf("_blank", StringComparison.OrdinalIgnoreCase) >= 0,
                        UrlParcial = Str(dr, "accion_persona"),
                        IdVistaDestino = IntN(dr, "IdVistaDestino"),
                        NombreVistaDestino = Str(dr, "nombre_vista_destino"),
                        IdSeccionDestino = IntN(dr, "IdSeccionDestino"),
                        IdGrupoDestino = IntN(dr, "IdGrupoNoticiaDestino"),
                        IdEncuesta = IntN(dr, "IdEncuesta")
                    };
                    a.EsEncuesta = a.IdEncuesta.HasValue &&
                        tipo.Replace('_', ' ').Trim().Equals("ENCUESTA DINAMICA", StringComparison.OrdinalIgnoreCase);
                });
            return a;
        }

        /// <summary>Persona (encabezado) y su equipo según el alcance de su puesto. null si no está en la plantilla.</summary>
        public PersonaHome Persona(int registro, long? idEstructura)
        {
            PersonaHome p = null;
            Ejecutar("PORTAL.RADAR_SP_HOME_PERSONA",
                c =>
                {
                    c.Add(Param("@registro", SqlDbType.Int, registro));
                    c.Add(Param("@estructuraID", SqlDbType.BigInt, idEstructura));
                },
                dr =>
                {
                    if (dr.Read())
                    {
                        p = new PersonaHome
                        {
                            Registro = Int(dr, "registro"),
                            Nombre = Str(dr, "nombre"),
                            ClavePuesto = Int(dr, "clave_puesto"),
                            NombrePuesto = Str(dr, "nombre_puesto"),
                            IdEstructura = Long(dr, "id_estructura"),
                            NombreEstructura = Str(dr, "nombre_estructura"),
                            Sucursal = Str(dr, "sucursal"),
                            Subdireccion = Str(dr, "subdireccion"),
                            Divisional = Str(dr, "divisional"),
                            Alcance = Str(dr, "alcance")
                        };
                    }
                    dr.NextResult();
                    while (dr.Read())
                    {
                        if (p == null) continue;
                        p.Equipo.Add(new MiembroEquipo
                        {
                            Registro = Convert.ToString(dr["registro"]),
                            Nombre = Str(dr, "nombre"),
                            NombrePuesto = Str(dr, "nombre_puesto"),
                            ClavePromotor = Str(dr, "clave_promotor"),
                            Sucursal = Str(dr, "sucursal")
                        });
                    }
                });
            return p;
        }

        private static void ParamsUsuario(System.Data.SqlClient.SqlParameterCollection p, UsuarioEfectivo u)
        {
            p.Add(Param("@numEmpleadoReal", SqlDbType.Int, u.RegistroReal));
            p.Add(Param("@numEmpleadoEmulado", SqlDbType.Int, u.RegistroEmulado));
            p.Add(Param("@cvePuesto", SqlDbType.Int, u.CvePuesto));
            p.Add(Param("@cencos", SqlDbType.Int, u.Cencos));
            p.Add(Param("@origenID", SqlDbType.Int, (int)u.IdOrigen));
            p.Add(Param("@estructuraID", SqlDbType.BigInt, u.IdEstructura));
        }

        /// <summary>vinculo_objeto viene como atributo (href="http://…"); regresa solo el valor. "#" = sin vínculo.</summary>
        private static string Atributo(string texto, string nombre)
        {
            if (string.IsNullOrWhiteSpace(texto)) return null;
            string t = texto.Trim();
            int i = t.IndexOf(nombre, StringComparison.OrdinalIgnoreCase);
            if (i >= 0)
            {
                int ig = t.IndexOf('=', i);
                if (ig > 0) t = t.Substring(ig + 1).Trim();
            }
            t = t.Trim().Trim('"', '\'').Trim();
            return t.Length == 0 || t == "#" ? null : t;
        }
    }
}
