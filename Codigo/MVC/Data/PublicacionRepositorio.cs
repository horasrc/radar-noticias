using System;
using System.Collections.Generic;
using System.Data;
using System.Data.SqlClient;
using System.Linq;
using Radar.Models.Publicacion;

namespace Radar.Data
{
    /// <summary>
    /// P8 · Cambios pendientes de contenido, publicación, población, conflictos y roles
    /// (SP RADAR_SP_CAMBIO_*, RADAR_SP_PUB_*, RADAR_SP_ROL_*).
    /// </summary>
    public class PublicacionRepositorio : RepositorioBase
    {
        public PublicacionRepositorio() { }

        public PublicacionRepositorio(string cadenaConexion) : base(cadenaConexion) { }

        public PublicacionRepositorio(SesionBd sesion) : base(sesion) { }

        // ==============================================================
        // Cambios pendientes
        // ==============================================================

        /// <summary>Todos los pendientes, sin impacto (rápido: para marcar el borrador).</summary>
        public List<CambioContenido> Pendientes()
        {
            var r = new List<CambioContenido>();
            Ejecutar("PORTAL.RADAR_SP_CAMBIO_PENDIENTES", null, dr =>
            {
                while (dr.Read())
                    r.Add(new CambioContenido
                    {
                        IdCambio = Long(dr, "id_cambio"), Tipo = Str(dr, "tipo"), IdElemento = LongN(dr, "id_elemento"),
                        Operacion = Str(dr, "operacion"), Nombre = Str(dr, "nombre"), DatosJson = Str(dr, "datos_json"),
                        UsrCrea = Str(dr, "usr_crea"), FecCrea = Fecha(dr, "fec_crea"), Estado = "pendiente"
                    });
            });
            return r;
        }

        /// <summary>Cambios con las páginas publicadas y personas a las que afectan.</summary>
        public CambiosLista Lista(string estado, long? idPublicacion, long? idPagina)
        {
            var r = new CambiosLista { Cambios = new List<CambioContenido>() };
            Ejecutar("PORTAL.RADAR_SP_CAMBIO_LISTA",
                p =>
                {
                    p.Add(Param("@estado", SqlDbType.VarChar, estado ?? "pendiente", 12));
                    p.Add(Param("@idPublicacion", SqlDbType.BigInt, idPublicacion));
                    p.Add(Param("@idPagina", SqlDbType.BigInt, idPagina));
                },
                dr =>
                {
                    while (dr.Read())
                        r.Cambios.Add(new CambioContenido
                        {
                            IdCambio = Long(dr, "id_cambio"), Tipo = Str(dr, "tipo"), IdElemento = LongN(dr, "id_elemento"),
                            Operacion = Str(dr, "operacion"), Nombre = Str(dr, "nombre"), Detalle = Str(dr, "detalle"),
                            DatosJson = Str(dr, "datos_json"), Estado = Str(dr, "estado"), IdPublicacion = LongN(dr, "id_publicacion"),
                            FecCrea = Fecha(dr, "fec_crea"), UsrCrea = Str(dr, "usr_crea"), FecAct = FechaN(dr, "fec_act"),
                            UsrAct = Str(dr, "usr_act"), Paginas = Str(dr, "paginas"), TotalPaginas = Int(dr, "total_paginas"),
                            Personas = Int(dr, "personas")
                        });
                    dr.NextResult();
                    if (dr.Read()) { r.Personas = Int(dr, "personas"); r.Paginas = Int(dr, "paginas"); }
                });
            return r;
        }

        public long Registrar(string tipo, long? idElemento, string operacion, string nombre, string detalle, string datosJson, string usuario)
        {
            long id = 0;
            Ejecutar("PORTAL.RADAR_SP_CAMBIO_REGISTRAR",
                p =>
                {
                    p.Add(Param("@tipo", SqlDbType.VarChar, tipo, 20));
                    p.Add(Param("@idElemento", SqlDbType.BigInt, idElemento));
                    p.Add(Param("@operacion", SqlDbType.VarChar, operacion, 12));
                    p.Add(Param("@nombre", SqlDbType.NVarChar, Cortar(nombre, 250), 250));
                    p.Add(Param("@detalle", SqlDbType.NVarChar, Cortar(detalle, 2000), 2000));
                    p.Add(Param("@datos", SqlDbType.NVarChar, datosJson, -1));
                    p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
                },
                dr => { if (dr.Read()) id = Long(dr, "id_cambio"); });
            return id;
        }

        public int Descartar(IEnumerable<long> ids, string usuario)
        {
            int n = 0;
            Ejecutar("PORTAL.RADAR_SP_CAMBIO_DESCARTAR",
                p =>
                {
                    p.Add(Param("@ids", SqlDbType.NVarChar, string.Join(",", ids), -1));
                    p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
                },
                dr => { if (dr.Read()) n = Int(dr, "descartados"); });
            return n;
        }

        /// <summary>Revisa activar / desactivar contra el borrador; lanza DisenoException si no se puede.</summary>
        public void ValidarActivar(string tipo, long id, bool activo)
        {
            Ejecutar("PORTAL.RADAR_SP_CAMBIO_VALIDAR_ACTIVAR",
                p =>
                {
                    p.Add(Param("@tipo", SqlDbType.VarChar, tipo, 20));
                    p.Add(Param("@id", SqlDbType.BigInt, id));
                    p.Add(Param("@activo", SqlDbType.Bit, activo));
                }, null);
        }

        // ==============================================================
        // Publicación
        // ==============================================================

        public long RegistrarPublicacion(string comentario, IEnumerable<long> ids, int? personas, long? idPagina, string resumen, string usuario)
        {
            long id = 0;
            Ejecutar("PORTAL.RADAR_SP_PUB_REGISTRAR",
                p =>
                {
                    p.Add(Param("@comentario", SqlDbType.NVarChar, comentario, 500));
                    p.Add(Param("@ids", SqlDbType.NVarChar, string.Join(",", ids), -1));
                    p.Add(Param("@personas", SqlDbType.Int, personas));
                    p.Add(Param("@idPagina", SqlDbType.BigInt, idPagina));
                    p.Add(Param("@resumen", SqlDbType.NVarChar, resumen, -1));
                    p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
                },
                dr => { if (dr.Read()) id = Long(dr, "id_publicacion"); });
            return id;
        }

        public List<Conflicto> Conflictos(long? idPagina, int? numVersion, bool conPendientes)
        {
            var r = new List<Conflicto>();
            Ejecutar("PORTAL.RADAR_SP_PUB_CONFLICTOS",
                p =>
                {
                    p.Add(Param("@idPagina", SqlDbType.BigInt, idPagina));
                    p.Add(Param("@numVersion", SqlDbType.Int, numVersion));
                    p.Add(Param("@conPendientes", SqlDbType.Bit, conPendientes));
                },
                dr =>
                {
                    while (dr.Read())
                        r.Add(new Conflicto
                        {
                            Severidad = Str(dr, "severidad"), IdPagina = LongN(dr, "id_pagina"), NombrePagina = Str(dr, "nombre_pagina"),
                            Tipo = Str(dr, "tipo"), IdElemento = LongN(dr, "id_elemento"), Elemento = Str(dr, "elemento"),
                            Motivo = Str(dr, "motivo")
                        });
                });
            return r;
        }

        public PoblacionPagina Poblacion(long idPagina)
        {
            var r = new PoblacionPagina { PorPuesto = new List<PoblacionGrupo>(), VienenDe = new List<PoblacionGrupo>(), Muestra = new List<PoblacionPersona>() };
            Ejecutar("PORTAL.RADAR_SP_PUB_POBLACION_PAGINA",
                p => p.Add(Param("@idPagina", SqlDbType.BigInt, idPagina)),
                dr =>
                {
                    if (dr.Read())
                    {
                        r.IdPagina = Long(dr, "id_pagina"); r.NombrePagina = Str(dr, "nombre_pagina");
                        r.Publicada = LongN(dr, "id_version_publicada").HasValue;
                        r.Estructura = Str(dr, "estructura"); r.Nivel = Str(dr, "nivel"); r.Puesto = Str(dr, "puesto");
                        r.Origen = Str(dr, "origen"); r.Personas = Int(dr, "personas"); r.YaLaVen = Int(dr, "ya_la_ven");
                        r.SinPaginaHoy = Int(dr, "sin_pagina_hoy");
                    }
                    dr.NextResult();
                    while (dr.Read()) r.PorPuesto.Add(new PoblacionGrupo { Nombre = Str(dr, "puesto"), Detalle = Str(dr, "estructura"), Personas = Int(dr, "personas") });
                    dr.NextResult();
                    while (dr.Read()) r.VienenDe.Add(new PoblacionGrupo { Nombre = Str(dr, "nombre_pagina"), Personas = Int(dr, "personas") });
                    dr.NextResult();
                    while (dr.Read())
                        r.Muestra.Add(new PoblacionPersona
                        {
                            Registro = Int(dr, "registro"), Nombre = Str(dr, "nombre"), Estructura = Str(dr, "estructura"), Puesto = Str(dr, "puesto")
                        });
                });
            return r;
        }

        public void FotoVersion(long idPagina, int? personas, string resumen)
        {
            Ejecutar("PORTAL.RADAR_SP_PUB_FOTO_VERSION",
                p =>
                {
                    p.Add(Param("@idPagina", SqlDbType.BigInt, idPagina));
                    p.Add(Param("@personas", SqlDbType.Int, personas));
                    p.Add(Param("@resumen", SqlDbType.NVarChar, resumen, -1));
                }, null);
        }

        public RevisionVersion RevisarVersion(long idPagina, int numVersion)
        {
            var r = new RevisionVersion { NumVersion = numVersion, Cambios = new List<CambioDesdeVersion>() };
            Ejecutar("PORTAL.RADAR_SP_PUB_REVISAR_VERSION",
                p =>
                {
                    p.Add(Param("@idPagina", SqlDbType.BigInt, idPagina));
                    p.Add(Param("@numVersion", SqlDbType.Int, numVersion));
                },
                dr =>
                {
                    if (dr.Read()) { r.FecPublicacion = FechaN(dr, "fec_publicacion"); r.TieneFoto = Bool(dr, "tiene_foto"); }
                    dr.NextResult();
                    while (dr.Read())
                        r.Cambios.Add(new CambioDesdeVersion
                        {
                            Tipo = Str(dr, "tipo"), Id = Long(dr, "id"), NombreAntes = Str(dr, "nombre_antes"),
                            NombreHoy = Str(dr, "nombre_hoy"), Cambio = Str(dr, "cambio")
                        });
                });
            r.Conflictos = Conflictos(idPagina, numVersion, false);
            return r;
        }

        public List<PublicacionFila> Historial(int top)
        {
            var r = new List<PublicacionFila>();
            Ejecutar("PORTAL.RADAR_SP_PUB_HISTORIAL",
                p => p.Add(Param("@top", SqlDbType.Int, top)),
                dr =>
                {
                    while (dr.Read())
                        r.Add(new PublicacionFila
                        {
                            Tipo = Str(dr, "tipo"), Id = Long(dr, "id"), FecCrea = Fecha(dr, "fec_crea"), UsrCrea = Str(dr, "usr_crea"),
                            Comentario = Str(dr, "comentario"), Total = Int(dr, "total_cambios"), Personas = IntN(dr, "personas"),
                            NombrePagina = Str(dr, "nombre_pagina"), NumVersion = IntN(dr, "num_version")
                        });
                });
            return r;
        }

        public Indicadores Indicadores()
        {
            var r = new Indicadores();
            Ejecutar("PORTAL.RADAR_SP_PUB_INDICADORES", null, dr =>
            {
                if (!dr.Read()) return;
                r.CambiosPendientes = Int(dr, "cambios_pendientes"); r.PaginasPublicadas = Int(dr, "paginas_publicadas");
                r.Paginas = Int(dr, "paginas"); r.NoticiasActivas = Int(dr, "noticias_activas");
                r.GruposActivos = Int(dr, "grupos_activos"); r.UltimaPublicacion = FechaN(dr, "ultima_publicacion");
            });
            return r;
        }

        // ==============================================================
        // Roles
        // ==============================================================

        /// <summary>Roles vigentes (claves) y grupos del gestor.</summary>
        public void Perfil(string usuario, List<string> roles, List<GrupoOpcion> grupos)
        {
            Ejecutar("PORTAL.RADAR_SP_ROL_PERFIL",
                p => p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50)),
                dr =>
                {
                    while (dr.Read()) roles.Add(Str(dr, "clave_rol"));
                    dr.NextResult();
                    while (dr.Read())
                        grupos.Add(new GrupoOpcion
                        {
                            IdGrupo = Long(dr, "id_gpo_noticia"), Nombre = Str(dr, "nombre_gpo_noticia"),
                            Seccion = Str(dr, "nombre_seccion"), Activo = true
                        });
                });
        }

        public RolesCatalogos RolesCatalogos()
        {
            var r = new RolesCatalogos { Roles = new List<RolCatalogo>(), Grupos = new List<GrupoOpcion>() };
            Ejecutar("PORTAL.RADAR_SP_ROL_CATALOGOS", null, dr =>
            {
                while (dr.Read())
                    r.Roles.Add(new RolCatalogo { IdRol = Int(dr, "id_rol"), Clave = Str(dr, "clave_rol"), Nombre = Str(dr, "nombre_rol"), Descripcion = Str(dr, "desc_rol") });
                dr.NextResult();
                while (dr.Read())
                    r.Grupos.Add(new GrupoOpcion
                    {
                        IdGrupo = Long(dr, "id_gpo_noticia"), Nombre = Str(dr, "nombre_gpo_noticia"), Seccion = Str(dr, "nombre_seccion"),
                        Vista = Str(dr, "nombre_vista"), Activo = Bool(dr, "activo")
                    });
            });
            return r;
        }

        public List<UsuarioRol> Roles(bool soloActivos)
        {
            var r = new List<UsuarioRol>();
            Ejecutar("PORTAL.RADAR_SP_ROL_LISTA",
                p => p.Add(Param("@soloActivos", SqlDbType.Bit, soloActivos)),
                dr =>
                {
                    while (dr.Read())
                    {
                        string ids = Str(dr, "ids_grupos");
                        r.Add(new UsuarioRol
                        {
                            IdUsuarioRol = Long(dr, "id_usuario_rol"), Usuario = Str(dr, "usuario"), Nombre = Str(dr, "nombre"),
                            ClaveRol = Str(dr, "clave_rol"), NombreRol = Str(dr, "nombre_rol"), Comentario = Str(dr, "comentario"),
                            Activo = Bool(dr, "activo"), FecIni = FechaN(dr, "fec_ini"), FecFin = FechaN(dr, "fec_fin"),
                            FecAct = FechaN(dr, "fec_act"), UsrAct = Str(dr, "usr_act"), Grupos = Str(dr, "grupos"),
                            IdsGrupos = string.IsNullOrEmpty(ids) ? new List<long>() : ids.Split(',').Select(long.Parse).ToList()
                        });
                    }
                });
            return r;
        }

        public long GuardarRol(UsuarioRol u, string usuario)
        {
            long id = 0;
            Ejecutar("PORTAL.RADAR_SP_ROL_GUARDAR",
                p =>
                {
                    p.Add(Param("@id", SqlDbType.BigInt, u.IdUsuarioRol));
                    p.Add(Param("@usuarioRol", SqlDbType.VarChar, u.Usuario, 50));
                    p.Add(Param("@nombre", SqlDbType.NVarChar, u.Nombre, 200));
                    p.Add(Param("@claveRol", SqlDbType.VarChar, u.ClaveRol, 20));
                    p.Add(Param("@grupos", SqlDbType.NVarChar, u.IdsGrupos == null ? null : string.Join(",", u.IdsGrupos), -1));
                    p.Add(Param("@comentario", SqlDbType.NVarChar, u.Comentario, 500));
                    p.Add(Param("@fecIni", SqlDbType.DateTime2, u.FecIni));
                    p.Add(Param("@fecFin", SqlDbType.DateTime2, u.FecFin));
                    p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
                },
                dr => { if (dr.Read()) id = Long(dr, "id"); });
            return id;
        }

        public void ActivarRol(long id, bool activo, string usuario)
        {
            Ejecutar("PORTAL.RADAR_SP_ROL_ACTIVAR",
                p =>
                {
                    p.Add(Param("@id", SqlDbType.BigInt, id));
                    p.Add(Param("@activo", SqlDbType.Bit, activo));
                    p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
                }, null);
        }

        private static string Cortar(string s, int max)
        {
            return s != null && s.Length > max ? s.Substring(0, max - 1) + "…" : s;
        }
    }
}
