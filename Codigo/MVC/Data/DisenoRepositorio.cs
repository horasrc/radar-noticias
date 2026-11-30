using System;
using System.Collections.Generic;
using System.Configuration;
using System.Data;
using System.Data.SqlClient;
using System.Web.Script.Serialization;
using Radar.Models.Diseno;

namespace Radar.Data
{

    /// <summary>
    /// Acceso a datos del editor visual. Toda la lógica vive en los SP
    /// PORTAL.RADAR_SP_DISENO_*; aquí solo se llaman y se mapean resultados.
    /// </summary>
    public class DisenoRepositorio : RepositorioBase
    {
        public DisenoRepositorio() { }

        public DisenoRepositorio(string cadenaConexion) : base(cadenaConexion) { }

        /// <summary>P8: publicar la página en la misma transacción que su contenido.</summary>
        public DisenoRepositorio(SesionBd sesion) : base(sesion) { }

        // ==============================================================
        // P1 · Páginas
        // ==============================================================

        public List<PaginaResumen> ListaPaginas(long? idOrigen)
        {
            var lista = new List<PaginaResumen>();
            Ejecutar("PORTAL.RADAR_SP_DISENO_LISTA_PAGINAS",
                p => p.Add(Param("@idOrigen", SqlDbType.BigInt, idOrigen)),
                dr =>
                {
                    while (dr.Read())
                    {
                        lista.Add(new PaginaResumen
                        {
                            IdPagina = Long(dr, "id_pagina"),
                            NombrePagina = Str(dr, "nombre_pagina"),
                            DescPagina = Str(dr, "desc_pagina"),
                            IdOrigen = Long(dr, "id_origen"),
                            NombreOrigen = Str(dr, "nombre_origen"),
                            IdEstructura = LongN(dr, "id_estructura"),
                            IdNivel = LongN(dr, "id_nivel"),
                            CvePuesto = Int(dr, "cve_puesto"),
                            NombrePuesto = Str(dr, "nombre_puesto"),
                            NombreEstructura = Str(dr, "nombre_estructura"),
                            NombreNivel = Str(dr, "nombre_nivel"),
                            Estado = Str(dr, "estado"),
                            NumVersionPublicada = IntN(dr, "num_version_publicada"),
                            FecPublicacion = FechaN(dr, "fec_publicacion"),
                            TieneCambios = Bool(dr, "tiene_cambios"),
                            FecAct = Fecha(dr, "fec_act"),
                            UsrAct = Str(dr, "usr_act"),
                            BloqueoUsr = Str(dr, "bloqueo_usr"),
                            BloqueoFec = FechaN(dr, "bloqueo_fec"),
                            TotalBloques = Int(dr, "total_bloques")
                        });
                    }
                });
            return lista;
        }

        public CatalogosRespuesta Catalogos()
        {
            var r = new CatalogosRespuesta
            {
                Origenes = new List<OpcionCatalogo>(), Puestos = new List<OpcionCatalogo>(),
                Estructuras = new List<OpcionCatalogo>(), Niveles = new List<OpcionCatalogo>(),
                PuestosEstructura = new List<PuestoEstructura>()
            };
            Ejecutar("PORTAL.RADAR_SP_DISENO_CATALOGOS", null,
                dr =>
                {
                    while (dr.Read())
                        r.Origenes.Add(new OpcionCatalogo { Id = Long(dr, "id_origen"), Nombre = Str(dr, "nombre_origen") });
                    dr.NextResult();
                    while (dr.Read())
                        r.Puestos.Add(new OpcionCatalogo { Id = Long(dr, "clave_puesto"), Nombre = Str(dr, "nombre_puesto") });
                    dr.NextResult();
                    while (dr.Read())
                        r.Estructuras.Add(new OpcionCatalogo { Id = Long(dr, "id_estructura"), Nombre = Str(dr, "nombre_estructura") });
                    dr.NextResult();
                    while (dr.Read())
                        r.Niveles.Add(new OpcionCatalogo { Id = Long(dr, "id_nivel"), Nombre = Str(dr, "nombre_nivel") });
                    dr.NextResult();
                    while (dr.Read())
                        r.PuestosEstructura.Add(new PuestoEstructura
                        {
                            IdEstructura = Long(dr, "id_estructura"),
                            ClavePuesto = Int(dr, "clave_puesto"),
                            NombrePuesto = Str(dr, "nombre_puesto"),
                            IdNivel = Long(dr, "id_nivel")
                        });
                });
            return r;
        }

        public PaginaDatos GuardarPagina(PaginaDatos d, string usuario)
        {
            PaginaDatos r = null;
            Ejecutar("PORTAL.RADAR_SP_DISENO_SET_PAGINA",
                p =>
                {
                    p.Add(Param("@idPagina", SqlDbType.BigInt, d.IdPagina));
                    p.Add(Param("@idOrigen", SqlDbType.BigInt, d.IdOrigen));
                    p.Add(Param("@idEstructura", SqlDbType.BigInt, d.IdEstructura));
                    p.Add(Param("@idNivel", SqlDbType.BigInt, d.IdNivel));
                    p.Add(Param("@cvePuesto", SqlDbType.Int, d.CvePuesto));
                    p.Add(Param("@nombre", SqlDbType.NVarChar, d.NombrePagina, 150));
                    p.Add(Param("@descripcion", SqlDbType.NVarChar, d.DescPagina, 500));
                    p.Add(Param("@anchoMaxPx", SqlDbType.Int, d.AnchoMaxPx));
                    p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
                },
                dr => { if (dr.Read()) r = LeerPaginaDatos(dr); });
            return r;
        }

        public PaginaDatos DuplicarPagina(long idPagina, PaginaDatos destino, string usuario)
        {
            PaginaDatos r = null;
            Ejecutar("PORTAL.RADAR_SP_DISENO_DUPLICAR_PAGINA",
                p =>
                {
                    p.Add(Param("@idPagina", SqlDbType.BigInt, idPagina));
                    p.Add(Param("@nombre", SqlDbType.NVarChar, destino.NombrePagina, 150));
                    p.Add(Param("@idEstructura", SqlDbType.BigInt, destino.IdEstructura));
                    p.Add(Param("@idNivel", SqlDbType.BigInt, destino.IdNivel));
                    p.Add(Param("@cvePuesto", SqlDbType.Int, destino.CvePuesto));
                    p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
                },
                dr => { if (dr.Read()) r = LeerPaginaDatos(dr); });
            return r;
        }

        // ==============================================================
        // RN-11 · Candado
        // ==============================================================

        public ResultadoBloqueo Bloqueo(long idPagina, string usuario, bool tomar)
        {
            var r = new ResultadoBloqueo();
            Ejecutar("PORTAL.RADAR_SP_DISENO_BLOQUEO",
                p =>
                {
                    p.Add(Param("@idPagina", SqlDbType.BigInt, idPagina));
                    p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
                    p.Add(Param("@accion", SqlDbType.VarChar, tomar ? "TOMAR" : "LIBERAR", 10));
                },
                dr =>
                {
                    if (dr.Read())
                    {
                        r.Ok = Bool(dr, "ok");
                        r.Mensaje = Str(dr, "mensaje");
                        r.BloqueoUsr = Str(dr, "bloqueo_usr");
                        r.BloqueoFec = FechaN(dr, "bloqueo_fec");
                    }
                });
            return r;
        }

        // ==============================================================
        // P2 · Editor
        // ==============================================================

        public PaletaRespuesta Paleta(long idPagina)
        {
            var r = new PaletaRespuesta { Tipos = new List<TipoBloque>(), Elementos = new List<ElementoPaleta>() };
            Ejecutar("PORTAL.RADAR_SP_DISENO_PALETA",
                p => p.Add(Param("@idPagina", SqlDbType.BigInt, idPagina)),
                dr =>
                {
                    while (dr.Read())
                    {
                        r.Tipos.Add(new TipoBloque
                        {
                            IdTipoBloque = Int(dr, "id_tipo_bloque"),
                            ClaveBloque = Str(dr, "clave_bloque"),
                            NombreBloque = Str(dr, "nombre_bloque"),
                            DescBloque = Str(dr, "desc_bloque"),
                            Nivel = Str(dr, "nivel"),
                            Icono = Str(dr, "icono"),
                            ZonaDefault = Str(dr, "zona_default"),
                            AnchoDefault = Int(dr, "ancho_default"),
                            AltoDefault = IntN(dr, "alto_default"),
                            EsLienzo = Bool(dr, "es_lienzo"),
                            Posicion = Int(dr, "posicion")
                        });
                    }
                    dr.NextResult();
                    while (dr.Read())
                    {
                        r.Elementos.Add(new ElementoPaleta
                        {
                            Nivel = Str(dr, "nivel"),
                            IdRef = Long(dr, "id_ref"),
                            IdRefPadre = LongN(dr, "id_ref_padre"),
                            Nombre = Str(dr, "nombre"),
                            Descripcion = Str(dr, "descripcion"),
                            NombrePadre = Str(dr, "nombre_padre"),
                            Posicion = Int(dr, "posicion"),
                            Vigente = Bool(dr, "vigente"),
                            IdBloqueUso = LongN(dr, "id_bloque_uso")
                        });
                    }
                });
            return r;
        }

        public LienzoRespuesta CargarLienzo(long idPagina, long? idPadre)
        {
            var r = new LienzoRespuesta { Bloques = new List<Bloque>(), Conexiones = new List<Conexion>(), Migas = new List<Miga>() };
            Ejecutar("PORTAL.RADAR_SP_DISENO_GET_LIENZO",
                p =>
                {
                    p.Add(Param("@idPagina", SqlDbType.BigInt, idPagina));
                    p.Add(Param("@idPadre", SqlDbType.BigInt, idPadre));
                },
                dr =>
                {
                    if (dr.Read())
                    {
                        r.Pagina = new PaginaEncabezado
                        {
                            IdPagina = Long(dr, "id_pagina"),
                            NombrePagina = Str(dr, "nombre_pagina"),
                            IdOrigen = Long(dr, "id_origen"),
                            IdEstructura = LongN(dr, "id_estructura"),
                            IdNivel = LongN(dr, "id_nivel"),
                            CvePuesto = Int(dr, "cve_puesto"),
                            Columnas = Int(dr, "columnas"),
                            AnchoMaxPx = IntN(dr, "ancho_max_px"),
                            Estado = Str(dr, "estado"),
                            NumVersionPublicada = IntN(dr, "num_version_publicada"),
                            BloqueoUsr = Str(dr, "bloqueo_usr"),
                            BloqueoFec = FechaN(dr, "bloqueo_fec"),
                            FecAct = Fecha(dr, "fec_act")
                        };
                    }
                    dr.NextResult();
                    while (dr.Read())
                    {
                        r.Bloques.Add(new Bloque
                        {
                            IdBloque = Long(dr, "id_bloque"),
                            IdBloquePadre = LongN(dr, "id_bloque_padre"),
                            IdTipoBloque = Int(dr, "id_tipo_bloque"),
                            ClaveBloque = Str(dr, "clave_bloque"),
                            Nivel = Str(dr, "nivel"),
                            Icono = Str(dr, "icono"),
                            IdVista = LongN(dr, "id_vista"),
                            IdSeccion = LongN(dr, "id_seccion"),
                            IdGpoNoticia = LongN(dr, "id_gpo_noticia"),
                            NombreReferencia = Str(dr, "nombre_referencia"),
                            Titulo = Str(dr, "titulo"),
                            Zona = Str(dr, "zona"),
                            ColumnaInicio = Int(dr, "columna_inicio"),
                            FilaInicio = Int(dr, "fila_inicio"),
                            Ancho = Int(dr, "ancho"),
                            AltoPx = IntN(dr, "alto_px"),
                            Orden = Int(dr, "orden"),
                            EsLienzo = Bool(dr, "es_lienzo"),
                            OcultoMovil = Bool(dr, "oculto_movil"),
                            ColorBorder = Str(dr, "color_border"),
                            ColorBackground = Str(dr, "color_background"),
                            NumDescendientes = Int(dr, "num_descendientes")
                        });
                    }
                    dr.NextResult();
                    while (dr.Read())
                    {
                        r.Conexiones.Add(new Conexion
                        {
                            IdConexion = Long(dr, "id_conexion"),
                            Origen = Long(dr, "id_bloque_origen"),
                            Destino = Long(dr, "id_bloque_destino"),
                            Etiqueta = Str(dr, "etiqueta"),
                            Orden = Int(dr, "orden")
                        });
                    }
                    dr.NextResult();
                    while (dr.Read())
                    {
                        r.Migas.Add(new Miga
                        {
                            IdBloque = Long(dr, "id_bloque"),
                            Titulo = Str(dr, "titulo"),
                            Nivel = Str(dr, "nivel"),
                            IdVista = LongN(dr, "id_vista"),
                            IdSeccion = LongN(dr, "id_seccion"),
                            IdGpoNoticia = LongN(dr, "id_gpo_noticia")
                        });
                    }
                });
            return r;
        }

        public GuardarLienzoRespuesta GuardarLienzo(GuardarLienzoPeticion pet, string usuario)
        {
            var r = new GuardarLienzoRespuesta { Ids = new Dictionary<string, long>() };
            string json = ArmarJsonLienzo(pet);

            Ejecutar("PORTAL.RADAR_SP_DISENO_SET_LIENZO",
                p =>
                {
                    p.Add(Param("@idPagina", SqlDbType.BigInt, pet.IdPagina));
                    p.Add(Param("@idPadre", SqlDbType.BigInt, pet.IdPadre));
                    p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
                    p.Add(Param("@json", SqlDbType.NVarChar, json, -1));
                },
                dr =>
                {
                    if (dr.Read())
                    {
                        r.Ok = Bool(dr, "ok");
                        r.Mensaje = Str(dr, "mensaje");
                        r.FecAct = FechaN(dr, "fec_act");
                        r.BloquesQuitados = Int(dr, "bloques_quitados");
                    }
                    dr.NextResult();
                    while (dr.Read())
                    {
                        r.Ids[Long(dr, "id_temporal").ToString()] = Long(dr, "id_real");
                    }
                });
            return r;
        }

        // ==============================================================
        // Publicar · Versiones · Restaurar
        // ==============================================================

        public PublicarRespuesta Publicar(long idPagina, string comentario, string usuario)
        {
            var r = new PublicarRespuesta { Errores = new List<ErrorPublicacion>() };
            Ejecutar("PORTAL.RADAR_SP_DISENO_PUBLICAR",
                p =>
                {
                    p.Add(Param("@idPagina", SqlDbType.BigInt, idPagina));
                    p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
                    p.Add(Param("@comentario", SqlDbType.NVarChar, comentario, 500));
                },
                dr =>
                {
                    if (dr.Read())
                    {
                        r.Ok = Bool(dr, "ok");
                        r.NumVersion = IntN(dr, "num_version");
                        r.Mensaje = Str(dr, "mensaje");
                    }
                    dr.NextResult();
                    while (dr.Read())
                    {
                        r.Errores.Add(new ErrorPublicacion
                        {
                            IdBloque = Long(dr, "id_bloque"),
                            Titulo = Str(dr, "titulo"),
                            Nivel = Str(dr, "nivel"),
                            Motivo = Str(dr, "motivo")
                        });
                    }
                });
            return r;
        }

        public List<VersionDiseno> Versiones(long idPagina)
        {
            var lista = new List<VersionDiseno>();
            Ejecutar("PORTAL.RADAR_SP_DISENO_GET_VERSIONES",
                p => p.Add(Param("@idPagina", SqlDbType.BigInt, idPagina)),
                dr =>
                {
                    while (dr.Read())
                    {
                        lista.Add(new VersionDiseno
                        {
                            IdVersion = Long(dr, "id_version"),
                            NumVersion = Int(dr, "num_version"),
                            FecCrea = Fecha(dr, "fec_crea"),
                            UsrCrea = Str(dr, "usr_crea"),
                            Comentario = Str(dr, "comentario"),
                            EsPublicada = Bool(dr, "es_publicada"),
                            TotalBloques = Int(dr, "total_bloques")
                        });
                    }
                });
            return lista;
        }

        public string Restaurar(long idPagina, int numVersion, string usuario)
        {
            string mensaje = null;
            Ejecutar("PORTAL.RADAR_SP_DISENO_RESTAURAR",
                p =>
                {
                    p.Add(Param("@idPagina", SqlDbType.BigInt, idPagina));
                    p.Add(Param("@numVersion", SqlDbType.Int, numVersion));
                    p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
                },
                dr => { if (dr.Read()) mensaje = Str(dr, "mensaje"); });
            return mensaje;
        }

        // ==============================================================
        // Render / vista previa
        // ==============================================================

        public DisenoPublicado GetPublicado(long idPagina)
        {
            DisenoPublicado r = null;
            Ejecutar("PORTAL.RADAR_SP_DISENO_GET_PUBLICADO",
                p => p.Add(Param("@idPagina", SqlDbType.BigInt, idPagina)),
                dr => { if (dr.Read()) r = LeerPublicado(dr); });
            return r;
        }

        /// <summary>Variante publicada más específica para el usuario efectivo (sección 10.3).</summary>
        public DisenoPublicado GetPaginaUsuario(long idOrigen, long? idEstructura, long? idNivel, int? cvePuesto)
        {
            DisenoPublicado r = null;
            Ejecutar("PORTAL.RADAR_SP_DISENO_GET_PAGINA_USUARIO",
                p =>
                {
                    p.Add(Param("@idOrigen", SqlDbType.BigInt, idOrigen));
                    p.Add(Param("@idEstructura", SqlDbType.BigInt, idEstructura));
                    p.Add(Param("@idNivel", SqlDbType.BigInt, idNivel));
                    p.Add(Param("@cvePuesto", SqlDbType.Int, cvePuesto));
                },
                dr => { if (dr.Read()) r = LeerPublicado(dr); });
            return r;
        }

        /// <summary>Borrador actual (numVersion null) o foto de una versión, para la vista previa.</summary>
        public DisenoPublicado GetDiseno(long idPagina, int? numVersion)
        {
            DisenoPublicado r = null;
            Ejecutar("PORTAL.RADAR_SP_DISENO_GET_DISENO",
                p =>
                {
                    p.Add(Param("@idPagina", SqlDbType.BigInt, idPagina));
                    p.Add(Param("@numVersion", SqlDbType.Int, numVersion));
                },
                dr =>
                {
                    if (dr.Read())
                    {
                        r = new DisenoPublicado
                        {
                            IdPagina = Long(dr, "id_pagina"),
                            IdVersion = LongN(dr, "id_version") ?? 0,
                            NumVersion = Int(dr, "num_version"),
                            DisenoJson = Str(dr, "diseno_json")
                        };
                    }
                });
            return r;
        }

        public List<EmpleadoPrueba> BuscarEmpleado(string texto)
        {
            return LeerEmpleados(texto, null, null);
        }

        /// <summary>La persona en una estructura (o en la de menor posición si idEstructura es null).</summary>
        public EmpleadoPrueba GetEmpleado(int registro, long? idEstructura)
        {
            var lista = LeerEmpleados(null, registro, idEstructura);
            return lista.Count > 0 ? lista[0] : null;
        }

        private List<EmpleadoPrueba> LeerEmpleados(string texto, int? registro, long? idEstructura)
        {
            var lista = new List<EmpleadoPrueba>();
            Ejecutar("PORTAL.RADAR_SP_DISENO_BUSCA_EMPLEADO",
                p =>
                {
                    p.Add(Param("@texto", SqlDbType.NVarChar, texto, 50));
                    p.Add(Param("@registro", SqlDbType.Int, registro));
                    p.Add(Param("@idEstructura", SqlDbType.BigInt, idEstructura));
                },
                dr =>
                {
                    while (dr.Read())
                    {
                        lista.Add(new EmpleadoPrueba
                        {
                            Registro = Int(dr, "registro"),
                            Nombre = Str(dr, "nombre"),
                            IdEstructura = LongN(dr, "id_estructura"),
                            NombreEstructura = Str(dr, "nombre_estructura"),
                            IdNivel = LongN(dr, "id_nivel"),
                            CvePuesto = Int(dr, "cve_puesto"),
                            NombrePuesto = Str(dr, "nombre_puesto"),
                            Cencos = Int(dr, "cencos"),
                            Sucursal = Str(dr, "sucursal")
                        });
                    }
                });
            return lista;
        }

        /// <summary>
        /// Noticias de una sección para el usuario efectivo, con el SP que ya usa
        /// el portal (RADAR_SP_GET_NOTICIAS_SECCION). El editor no lo modifica.
        /// </summary>
        public List<NoticiaSeccion> NoticiasSeccion(UsuarioEfectivo u, long idSeccion)
        {
            var lista = new List<NoticiaSeccion>();
            Ejecutar("PORTAL.RADAR_SP_GET_NOTICIAS_SECCION",
                p =>
                {
                    p.Add(Param("@numEmpleadoReal", SqlDbType.Int, u.RegistroReal));
                    p.Add(Param("@numEmpleadoEmulado", SqlDbType.Int, u.RegistroEmulado));
                    p.Add(Param("@cvePuesto", SqlDbType.Int, u.CvePuesto));
                    p.Add(Param("@cencos", SqlDbType.Int, u.Cencos));
                    p.Add(Param("@seccionID", SqlDbType.Int, (int)idSeccion));
                    p.Add(Param("@origenID", SqlDbType.Int, (int)u.IdOrigen));
                    // Sección 10 (script 06): noticias de la estructura en la que está la persona
                    p.Add(Param("@estructuraID", SqlDbType.BigInt, u.IdEstructura));
                },
                dr =>
                {
                    while (dr.Read())
                    {
                        lista.Add(new NoticiaSeccion
                        {
                            IdSeccion = Long(dr, "id_seccion"),
                            NombreSeccion = Str(dr, "nombre_seccion"),
                            DescSeccion = Str(dr, "desc_seccion"),
                            IdGrupoNoticia = Long(dr, "id_grupo_noticia"),
                            IdNoticia = Long(dr, "id_noticia"),
                            IdTipoObjeto = Long(dr, "id_tipo_objeto"),
                            DetallePlantilla = Str(dr, "detalle_plantilla"),
                            NoticiaPadre = LongN(dr, "noticia_padre") ?? 0,
                            BrdSeccion = Str(dr, "brd_seccion"),
                            BkgSeccion = Str(dr, "bkg_seccion")
                        });
                    }
                });
            return lista;
        }

        // ==============================================================
        // Auxiliares
        // ==============================================================

        /// <summary>
        /// Arma el JSON que recibe RADAR_SP_DISENO_SET_LIENZO (nombres camelCase
        /// que lee OPENJSON). Solo se mandan los campos editables.
        /// </summary>
        private static string ArmarJsonLienzo(GuardarLienzoPeticion pet)
        {
            var bloques = new List<Dictionary<string, object>>();
            if (pet.Bloques != null)
            {
                foreach (var b in pet.Bloques)
                {
                    bloques.Add(new Dictionary<string, object>
                    {
                        { "id", b.IdBloque },
                        { "idTipoBloque", b.IdTipoBloque },
                        { "idVista", b.IdVista },
                        { "idSeccion", b.IdSeccion },
                        { "idGpoNoticia", b.IdGpoNoticia },
                        { "titulo", b.Titulo },
                        { "zona", b.Zona },
                        { "columnaInicio", b.ColumnaInicio },
                        { "filaInicio", b.FilaInicio },
                        { "ancho", b.Ancho },
                        { "altoPx", b.AltoPx },
                        { "orden", b.Orden },
                        { "esLienzo", b.EsLienzo },
                        { "ocultoMovil", b.OcultoMovil },
                        { "colorBorder", b.ColorBorder },
                        { "colorBackground", b.ColorBackground }
                    });
                }
            }

            var conexiones = new List<Dictionary<string, object>>();
            if (pet.Conexiones != null)
            {
                foreach (var c in pet.Conexiones)
                {
                    conexiones.Add(new Dictionary<string, object>
                    {
                        { "origen", c.Origen },
                        { "destino", c.Destino },
                        { "etiqueta", c.Etiqueta },
                        { "orden", c.Orden }
                    });
                }
            }

            var ser = new JavaScriptSerializer { MaxJsonLength = int.MaxValue };
            return ser.Serialize(new Dictionary<string, object>
            {
                { "bloques", bloques },
                { "conexiones", conexiones }
            });
        }


        private static PaginaDatos LeerPaginaDatos(SqlDataReader dr)
        {
            return new PaginaDatos
            {
                IdPagina = Long(dr, "id_pagina"),
                IdOrigen = Long(dr, "id_origen"),
                IdEstructura = LongN(dr, "id_estructura"),
                IdNivel = LongN(dr, "id_nivel"),
                CvePuesto = Int(dr, "cve_puesto"),
                NombrePagina = Str(dr, "nombre_pagina"),
                DescPagina = Str(dr, "desc_pagina"),
                AnchoMaxPx = IntN(dr, "ancho_max_px")
            };
        }

        private static DisenoPublicado LeerPublicado(SqlDataReader dr)
        {
            return new DisenoPublicado
            {
                IdPagina = Long(dr, "id_pagina"),
                IdVersion = Long(dr, "id_version"),
                NumVersion = Int(dr, "num_version"),
                DisenoJson = Str(dr, "diseno_json")
            };
        }

    }
}
