using System;
using System.Collections.Generic;
using System.Data;
using System.Data.SqlClient;
using System.Linq;
using Radar.Models.Noticias;

namespace Radar.Data
{
    /// <summary>
    /// P7 · Administrador de noticias. Toda la lógica de negocio (padres activos,
    /// nombres repetidos, ciclos padre / hija, usos en páginas) vive en los SP
    /// RADAR_SP_ADM_*; aquí solo se arman parámetros y se leen resultados.
    /// </summary>
    public class NoticiasRepositorio : RepositorioBase
    {
        public NoticiasRepositorio() { }

        public NoticiasRepositorio(string cadenaConexion) : base(cadenaConexion) { }

        /// <summary>P8: dentro de la transacción de una publicación.</summary>
        public NoticiasRepositorio(SesionBd sesion) : base(sesion) { }

        // ==============================================================
        // Lecturas
        // ==============================================================

        public AdmArbol Arbol()
        {
            var r = new AdmArbol { Vistas = new List<AdmVista>(), Secciones = new List<AdmSeccion>(), Grupos = new List<AdmGrupo>(), Paginas = new List<AdmOpcion>() };
            Ejecutar("PORTAL.RADAR_SP_ADM_ARBOL", null, dr =>
            {
                while (dr.Read())
                    r.Vistas.Add(Comunes(dr, new AdmVista
                    {
                        IdVista = Long(dr, "id_vista"), Nombre = Str(dr, "nombre_vista"),
                        Descripcion = Str(dr, "desc_vista"), Comentario = Str(dr, "comentario_vista")
                    }, true));
                dr.NextResult();
                while (dr.Read())
                    r.Secciones.Add(Comunes(dr, new AdmSeccion
                    {
                        IdSeccion = Long(dr, "id_seccion"), IdVista = Long(dr, "id_vista"), Nombre = Str(dr, "nombre_seccion"),
                        Descripcion = Str(dr, "desc_seccion"), Comentario = Str(dr, "comentario"),
                        ColorBorder = Str(dr, "color_border"), ColorBackground = Str(dr, "color_background")
                    }, true));
                dr.NextResult();
                while (dr.Read())
                    r.Grupos.Add(Comunes(dr, new AdmGrupo
                    {
                        IdGrupo = Long(dr, "id_gpo_noticia"), IdSeccion = Long(dr, "id_seccion"),
                        Nombre = Str(dr, "nombre_gpo_noticia"), Descripcion = Str(dr, "desc_gpo_noticia")
                    }, true));
                if (dr.NextResult())
                    while (dr.Read())
                        r.Paginas.Add(new AdmOpcion { Id = Long(dr, "id_pagina"), Nombre = Str(dr, "nombre_pagina"), Activo = Bool(dr, "publicada") });
            });
            return r;
        }

        public AdmCatalogos Catalogos()
        {
            var r = new AdmCatalogos
            {
                Plantillas = new List<AdmPlantilla>(), TiposObjeto = new List<AdmTipoObjeto>(), Objetos = new List<AdmObjeto>(),
                Iconos = new List<AdmIcono>(), Colores = new List<AdmColor>(), Origenes = new List<AdmOpcion>(), Consultas = new List<AdmOpcion>(),
                Encuestas = new List<AdmOpcion>()
            };
            Ejecutar("PORTAL.RADAR_SP_ADM_CATALOGOS", null, dr =>
            {
                while (dr.Read())
                    r.Plantillas.Add(Comunes(dr, new AdmPlantilla
                    {
                        IdPlantilla = Long(dr, "id_plantilla"), Nombre = Str(dr, "nombre_plantilla"),
                        Descripcion = Str(dr, "desc_plantilla"), Detalle = Str(dr, "detalle_plantilla")
                    }, false));
                dr.NextResult();
                while (dr.Read())
                    r.TiposObjeto.Add(Comunes(dr, new AdmTipoObjeto
                    {
                        IdTipoObjeto = Long(dr, "id_tipo_objeto"), Nombre = Str(dr, "nombre_tipo_objeto"),
                        Descripcion = Str(dr, "desc_tipo_objeto"), Clase = Str(dr, "clase_tipo_objeto"), Popup = Str(dr, "popup_tipo_objeto")
                    }, false, false));
                dr.NextResult();
                while (dr.Read())
                    r.Objetos.Add(Comunes(dr, new AdmObjeto
                    {
                        IdObjeto = Long(dr, "id_objeto"), IdTipoObjeto = Long(dr, "id_tipo_objeto"), Nombre = Str(dr, "nombre_objeto"),
                        Descripcion = Str(dr, "desc_objeto"), Comentario = Str(dr, "comentario_objeto"), Icono = Str(dr, "icono_objeto"),
                        ColorIcono = Str(dr, "color_icono_objeto"), Clase = Str(dr, "clase_objeto"), DataTarget = Str(dr, "data_target_objeto"),
                        Target = Str(dr, "target_objeto"), Vinculo = Str(dr, "vinculo_objeto"), Imagen = Str(dr, "imagenobjeto"),
                        Texto = Str(dr, "texto_objeto"), Parametro1 = Str(dr, "parametro1"), Parametro2 = Str(dr, "parametro2"),
                        Parametro3 = Str(dr, "parametro3")
                    }, false, false));
                dr.NextResult();
                while (dr.Read())
                    r.Iconos.Add(new AdmIcono
                    {
                        IdIcono = Int(dr, "id_icono"), Clave = Str(dr, "clave_ico"), Nombre = Str(dr, "nombre_ico"),
                        Descripcion = Str(dr, "desc_ico"), Version = Str(dr, "ver_fmw"), Activo = Bool(dr, "activo")
                    });
                dr.NextResult();
                while (dr.Read())
                    r.Colores.Add(new AdmColor
                    {
                        IdColor = Int(dr, "id_color"), Clave = Str(dr, "clave_clr"), Nombre = Str(dr, "nombre_clr"),
                        Descripcion = Str(dr, "desc_clr"), Activo = Bool(dr, "activo")
                    });
                dr.NextResult();
                while (dr.Read()) r.Origenes.Add(new AdmOpcion { Id = Long(dr, "id"), Nombre = Str(dr, "nombre"), Activo = Bool(dr, "activo") });
                dr.NextResult();
                while (dr.Read()) r.Consultas.Add(new AdmOpcion { Id = Long(dr, "id"), Nombre = Str(dr, "nombre"), Activo = Bool(dr, "activo") });
                if (dr.NextResult())
                    while (dr.Read()) r.Encuestas.Add(new AdmOpcion { Id = Long(dr, "id"), Nombre = Str(dr, "nombre"), Activo = Bool(dr, "activo") });
            });
            return r;
        }

        public AdmNoticiaLista Noticias(long? idGrupo, long? idSeccion, int? registro, string texto, bool soloActivas, int top)
        {
            var r = new AdmNoticiaLista { Filas = new List<AdmNoticiaFila>() };
            Ejecutar("PORTAL.RADAR_SP_ADM_NOTICIAS",
                p =>
                {
                    p.Add(Param("@idGrupo", SqlDbType.BigInt, idGrupo));
                    p.Add(Param("@idSeccion", SqlDbType.BigInt, idSeccion));
                    p.Add(Param("@registro", SqlDbType.Int, registro));
                    p.Add(Param("@texto", SqlDbType.NVarChar, texto, 100));
                    p.Add(Param("@soloActivas", SqlDbType.Bit, soloActivas));
                    p.Add(Param("@top", SqlDbType.Int, top));
                },
                dr =>
                {
                    while (dr.Read())
                        r.Filas.Add(new AdmNoticiaFila
                        {
                            IdNoticia = Long(dr, "id_noticia"), IdGrupo = Long(dr, "id_grupo_noticia"), NombreGrupo = Str(dr, "nombre_gpo_noticia"),
                            IdSeccion = LongN(dr, "id_seccion"), NombreSeccion = Str(dr, "nombre_seccion"),
                            IdVista = LongN(dr, "id_vista"), NombreVista = Str(dr, "nombre_vista"),
                            IdPlantilla = Long(dr, "id_plantilla"), NombrePlantilla = Str(dr, "nombre_plantilla"),
                            IdObjeto = Long(dr, "id_objeto"), NombreObjeto = Str(dr, "nombre_objeto"),
                            TipoObjeto = Str(dr, "nombre_tipo_objeto"), ClaseObjeto = Str(dr, "clase_tipo_objeto"),
                            Icono = Str(dr, "icono"), ColorIcono = Str(dr, "color_icono"),
                            Val1 = Str(dr, "val1"), Val2 = Str(dr, "val2"), Val3 = Str(dr, "val3"),
                            Registro = IntN(dr, "registro"), CvePuesto = IntN(dr, "cve_puesto"), Cencos = IntN(dr, "cencos"),
                            IdEstructura = LongN(dr, "id_estructura"),
                            IdNoticiaPadre = Long(dr, "id_noticia_padre"), Nivel = Int(dr, "nivel"), Hijas = Int(dr, "hijas"),
                            TieneJerarquia = Bool(dr, "tiene_jerarquia"), EsPrincipal = Bool(dr, "es_principal"), Posicion = Int(dr, "posicion"),
                            FecIni = FechaN(dr, "fec_ini"), FecFin = FechaN(dr, "fec_fin"), Activo = Bool(dr, "activo"),
                            FecAct = FechaN(dr, "fec_act"), UsrAct = Str(dr, "usr_act"),
                            IdVistaDestino = IntN(dr, "IdVistaDestino"), NombreVistaDestino = Str(dr, "nombre_vista_destino"),
                            IdSeccionDestino = IntN(dr, "IdSeccionDestino"), NombreSeccionDestino = Str(dr, "nombre_seccion_destino"),
                            IdGrupoNoticiaDestino = IntN(dr, "IdGrupoNoticiaDestino"), NombreGrupoDestino = Str(dr, "nombre_grupo_destino"),
                            IdEncuesta = IntN(dr, "IdEncuesta"), NombreEncuesta = Str(dr, "nombre_encuesta")
                        });
                    dr.NextResult();
                    if (dr.Read()) r.Total = Int(dr, "total");
                });
            return r;
        }

        public AdmNoticia Noticia(long id)
        {
            AdmNoticia n = null;
            Ejecutar("PORTAL.RADAR_SP_ADM_NOTICIA_GET",
                p => p.Add(Param("@id", SqlDbType.BigInt, id)),
                dr =>
                {
                    if (dr.Read())
                        n = new AdmNoticia
                        {
                            IdNoticia = Long(dr, "id_noticia"), IdGrupo = Long(dr, "id_grupo_noticia"), IdPlantilla = Long(dr, "id_plantilla"),
                            IdObjeto = Long(dr, "id_objeto"), IdOrigen = Long(dr, "id_origen"), IdConsulta = Long(dr, "id_consulta"),
                            Registro = IntN(dr, "registro"), CvePuesto = IntN(dr, "cve_puesto"), Cencos = IntN(dr, "cencos"),
                            IdEstructura = LongN(dr, "id_estructura"), Icono = Str(dr, "icono"),
                            Val1 = Str(dr, "val1"), Val2 = Str(dr, "val2"), Val3 = Str(dr, "val3"), Val4 = Str(dr, "val4"), Val5 = Str(dr, "val5"),
                            IconoMini1 = Str(dr, "icono_mini1"), IconoMini2 = Str(dr, "icono_mini2"), IconoMini3 = Str(dr, "icono_mini3"),
                            ColorIcono = Str(dr, "color_icono"), ColorVal1 = Str(dr, "color_val1"), ColorVal2 = Str(dr, "color_val2"),
                            ColorVal3 = Str(dr, "color_val3"), ColorVal4 = Str(dr, "color_val4"), ColorVal5 = Str(dr, "color_val5"),
                            ColorIconoMini1 = Str(dr, "color_icono_mini1"), ColorIconoMini2 = Str(dr, "color_icono_mini2"),
                            ColorIconoMini3 = Str(dr, "color_icono_mini3"), ColorBorder = Str(dr, "color_border"),
                            ColorBackground = Str(dr, "color_background"), AccionPersona = Str(dr, "accion_persona"),
                            EsPrincipal = Bool(dr, "es_principal"), Posicion = Int(dr, "posicion"),
                            FechaMetrica = FechaN(dr, "fecha_metrica"), FecIni = FechaN(dr, "fec_ini"), FecFin = FechaN(dr, "fec_fin"),
                            Activo = Bool(dr, "activo"), IdNoticiaPadre = Long(dr, "id_noticia_padre"), Hijas = new List<long>(),
                            IdVistaDestino = IntN(dr, "IdVistaDestino"), IdSeccionDestino = IntN(dr, "IdSeccionDestino"),
                            IdGrupoNoticiaDestino = IntN(dr, "IdGrupoNoticiaDestino"), IdEncuesta = IntN(dr, "IdEncuesta")
                        };
                    dr.NextResult();
                    while (dr.Read() && n != null) n.Hijas.Add(Long(dr, "id"));
                });
            return n;
        }

        // ==============================================================
        // Altas y cambios (regresan el id)
        // ==============================================================

        public long GuardarVista(AdmVista v, string usuario, bool soloValidar = false)
        {
            return Guardar("PORTAL.RADAR_SP_ADM_GUARDAR_VISTA", p =>
            {
                p.Add(Param("@id", SqlDbType.BigInt, v.IdVista));
                p.Add(Param("@nombre", SqlDbType.NVarChar, v.Nombre, 250));
                p.Add(Param("@descripcion", SqlDbType.NVarChar, v.Descripcion, 500));
                p.Add(Param("@comentario", SqlDbType.NVarChar, Vacio(v.Comentario), 500));
                Vigencia(p, v, usuario, true);
            }, soloValidar);
        }

        public long GuardarSeccion(AdmSeccion s, string usuario, bool soloValidar = false)
        {
            return Guardar("PORTAL.RADAR_SP_ADM_GUARDAR_SECCION", p =>
            {
                p.Add(Param("@id", SqlDbType.BigInt, s.IdSeccion));
                p.Add(Param("@idVista", SqlDbType.BigInt, s.IdVista));
                p.Add(Param("@nombre", SqlDbType.NVarChar, s.Nombre, 150));
                p.Add(Param("@descripcion", SqlDbType.NVarChar, Vacio(s.Descripcion), 150));
                p.Add(Param("@comentario", SqlDbType.NVarChar, Vacio(s.Comentario), 1024));
                p.Add(Param("@colorBorder", SqlDbType.NVarChar, Vacio(s.ColorBorder), 20));
                p.Add(Param("@colorBackground", SqlDbType.VarChar, Vacio(s.ColorBackground), 20));
                Vigencia(p, s, usuario, true);
            }, soloValidar);
        }

        public long GuardarGrupo(AdmGrupo g, string usuario, bool soloValidar = false)
        {
            return Guardar("PORTAL.RADAR_SP_ADM_GUARDAR_GRUPO", p =>
            {
                p.Add(Param("@id", SqlDbType.BigInt, g.IdGrupo));
                p.Add(Param("@idSeccion", SqlDbType.BigInt, g.IdSeccion));
                p.Add(Param("@nombre", SqlDbType.NVarChar, g.Nombre, 250));
                p.Add(Param("@descripcion", SqlDbType.NVarChar, Vacio(g.Descripcion), 150));
                Vigencia(p, g, usuario, true);
            }, soloValidar);
        }

        public long GuardarPlantilla(AdmPlantilla t, string usuario, bool soloValidar = false)
        {
            return Guardar("PORTAL.RADAR_SP_ADM_GUARDAR_PLANTILLA", p =>
            {
                p.Add(Param("@id", SqlDbType.BigInt, t.IdPlantilla));
                p.Add(Param("@nombre", SqlDbType.NVarChar, t.Nombre, 150));
                p.Add(Param("@descripcion", SqlDbType.NVarChar, Vacio(t.Descripcion), 255));
                p.Add(Param("@detalle", SqlDbType.NVarChar, t.Detalle, -1));
                Vigencia(p, t, usuario, true);
            }, soloValidar);
        }

        public long GuardarTipoObjeto(AdmTipoObjeto t, string usuario, bool soloValidar = false)
        {
            return Guardar("PORTAL.RADAR_SP_ADM_GUARDAR_TIPO_OBJETO", p =>
            {
                p.Add(Param("@id", SqlDbType.BigInt, t.IdTipoObjeto));
                p.Add(Param("@nombre", SqlDbType.NVarChar, t.Nombre, 250));
                p.Add(Param("@descripcion", SqlDbType.NVarChar, t.Descripcion, 250));
                p.Add(Param("@clase", SqlDbType.NVarChar, t.Clase, 150));
                p.Add(Param("@popup", SqlDbType.NVarChar, Vacio(t.Popup), 100));
                Vigencia(p, t, usuario, false);
            }, soloValidar);
        }

        public long GuardarObjeto(AdmObjeto o, string usuario, bool soloValidar = false)
        {
            return Guardar("PORTAL.RADAR_SP_ADM_GUARDAR_OBJETO", p =>
            {
                p.Add(Param("@id", SqlDbType.BigInt, o.IdObjeto));
                p.Add(Param("@idTipoObjeto", SqlDbType.BigInt, o.IdTipoObjeto));
                p.Add(Param("@nombre", SqlDbType.NVarChar, o.Nombre, 1024));
                p.Add(Param("@descripcion", SqlDbType.NVarChar, Vacio(o.Descripcion), 1024));
                p.Add(Param("@comentario", SqlDbType.VarChar, Vacio(o.Comentario), 150));
                p.Add(Param("@icono", SqlDbType.NVarChar, Vacio(o.Icono), 100));
                p.Add(Param("@colorIcono", SqlDbType.NVarChar, Vacio(o.ColorIcono), 20));
                p.Add(Param("@clase", SqlDbType.NVarChar, Vacio(o.Clase), 150));
                p.Add(Param("@dataTarget", SqlDbType.NVarChar, Vacio(o.DataTarget), 150));
                p.Add(Param("@target", SqlDbType.NVarChar, Vacio(o.Target), 150));
                p.Add(Param("@vinculo", SqlDbType.NVarChar, Vacio(o.Vinculo), 150));
                p.Add(Param("@imagen", SqlDbType.NVarChar, Vacio(o.Imagen), 150));
                p.Add(Param("@texto", SqlDbType.NVarChar, Vacio(o.Texto), -1));
                p.Add(Param("@parametro1", SqlDbType.NVarChar, Vacio(o.Parametro1), 350));
                p.Add(Param("@parametro2", SqlDbType.NVarChar, Vacio(o.Parametro2), 350));
                p.Add(Param("@parametro3", SqlDbType.NVarChar, Vacio(o.Parametro3), 350));
                Vigencia(p, o, usuario, false);
            }, soloValidar);
        }

        public long GuardarIcono(AdmIcono i, string usuario)
        {
            return Guardar("PORTAL.RADAR_SP_ADM_GUARDAR_ICONO", p =>
            {
                p.Add(Param("@id", SqlDbType.Int, i.IdIcono));
                p.Add(Param("@clave", SqlDbType.NVarChar, i.Clave, 50));
                p.Add(Param("@nombre", SqlDbType.VarChar, i.Nombre, 100));
                p.Add(Param("@descripcion", SqlDbType.VarChar, Vacio(i.Descripcion), 255));
                p.Add(Param("@version", SqlDbType.VarChar, Vacio(i.Version), 20));
                p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
            });
        }

        public long GuardarColor(AdmColor c, string usuario)
        {
            return Guardar("PORTAL.RADAR_SP_ADM_GUARDAR_COLOR", p =>
            {
                p.Add(Param("@id", SqlDbType.Int, c.IdColor));
                p.Add(Param("@clave", SqlDbType.NVarChar, c.Clave, 20));
                p.Add(Param("@nombre", SqlDbType.VarChar, c.Nombre, 50));
                p.Add(Param("@descripcion", SqlDbType.VarChar, c.Descripcion, 255));
                p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
            });
        }

        public long GuardarNoticia(AdmNoticia n, string usuario, bool soloValidar = false, bool activo = true)
        {
            return Guardar("PORTAL.RADAR_SP_ADM_GUARDAR_NOTICIA", p =>
            {
                p.Add(Param("@id", SqlDbType.BigInt, n.IdNoticia));
                p.Add(Param("@idGrupo", SqlDbType.BigInt, n.IdGrupo));
                p.Add(Param("@idPlantilla", SqlDbType.BigInt, n.IdPlantilla));
                p.Add(Param("@idObjeto", SqlDbType.BigInt, n.IdObjeto));
                p.Add(Param("@idOrigen", SqlDbType.BigInt, n.IdOrigen));
                p.Add(Param("@idConsulta", SqlDbType.BigInt, n.IdConsulta));
                p.Add(Param("@registro", SqlDbType.Int, n.Registro));
                p.Add(Param("@cvePuesto", SqlDbType.Int, n.CvePuesto));
                p.Add(Param("@cencos", SqlDbType.Int, n.Cencos));
                p.Add(Param("@idEstructura", SqlDbType.BigInt, n.IdEstructura));
                p.Add(Param("@icono", SqlDbType.NVarChar, Vacio(n.Icono), 50));
                p.Add(Param("@val1", SqlDbType.NVarChar, Vacio(n.Val1), 250));
                p.Add(Param("@val2", SqlDbType.NVarChar, Vacio(n.Val2), 250));
                p.Add(Param("@val3", SqlDbType.NVarChar, Vacio(n.Val3), 250));
                p.Add(Param("@val4", SqlDbType.NVarChar, Vacio(n.Val4), 250));
                p.Add(Param("@val5", SqlDbType.NVarChar, Vacio(n.Val5), 250));
                p.Add(Param("@iconoMini1", SqlDbType.NVarChar, Vacio(n.IconoMini1), 50));
                p.Add(Param("@iconoMini2", SqlDbType.NVarChar, Vacio(n.IconoMini2), 50));
                p.Add(Param("@iconoMini3", SqlDbType.NVarChar, Vacio(n.IconoMini3), 50));
                p.Add(Param("@colorIcono", SqlDbType.VarChar, Vacio(n.ColorIcono), 20));
                p.Add(Param("@colorVal1", SqlDbType.VarChar, Vacio(n.ColorVal1), 20));
                p.Add(Param("@colorVal2", SqlDbType.VarChar, Vacio(n.ColorVal2), 20));
                p.Add(Param("@colorVal3", SqlDbType.VarChar, Vacio(n.ColorVal3), 20));
                p.Add(Param("@colorVal4", SqlDbType.VarChar, Vacio(n.ColorVal4), 20));
                p.Add(Param("@colorVal5", SqlDbType.VarChar, Vacio(n.ColorVal5), 20));
                p.Add(Param("@colorIconoMini1", SqlDbType.VarChar, Vacio(n.ColorIconoMini1), 20));
                p.Add(Param("@colorIconoMini2", SqlDbType.VarChar, Vacio(n.ColorIconoMini2), 20));
                p.Add(Param("@colorIconoMini3", SqlDbType.VarChar, Vacio(n.ColorIconoMini3), 20));
                p.Add(Param("@colorBorder", SqlDbType.VarChar, Vacio(n.ColorBorder), 20));
                p.Add(Param("@colorBackground", SqlDbType.VarChar, Vacio(n.ColorBackground), 20));
                p.Add(Param("@accionPersona", SqlDbType.VarChar, Vacio(n.AccionPersona), 100));
                p.Add(Param("@esPrincipal", SqlDbType.Bit, n.EsPrincipal));
                p.Add(Param("@posicion", SqlDbType.Int, n.Posicion));
                p.Add(Param("@fechaMetrica", SqlDbType.DateTime2, n.FechaMetrica));
                p.Add(Param("@fecIni", SqlDbType.DateTime2, n.FecIni));
                p.Add(Param("@fecFin", SqlDbType.DateTime2, n.FecFin));
                p.Add(Param("@idPadre", SqlDbType.BigInt, n.IdNoticiaPadre));
                p.Add(Param("@hijas", SqlDbType.NVarChar, n.Hijas == null ? null : string.Join(",", n.Hijas), -1));
                p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
                if (!activo) p.Add(Param("@activo", SqlDbType.Bit, false));
                p.Add(Param("@idVistaDestino", SqlDbType.Int, n.IdVistaDestino));
                p.Add(Param("@idSeccionDestino", SqlDbType.Int, n.IdSeccionDestino));
                p.Add(Param("@idGrupoNoticiaDestino", SqlDbType.Int, n.IdGrupoNoticiaDestino));
                p.Add(Param("@idEncuesta", SqlDbType.Int, n.IdEncuesta));
            }, soloValidar);
        }

        public int AsignarAccion(AsignarAccionPeticion a, string usuario, bool soloValidar = false)
        {
            int n = 0;
            Ejecutar("PORTAL.RADAR_SP_ADM_NOTICIA_ACCION",
                p =>
                {
                    p.Add(Param("@ids", SqlDbType.NVarChar, a.Ids == null || a.Ids.Count == 0 ? null : string.Join(",", a.Ids), -1));
                    p.Add(Param("@idGrupo", SqlDbType.BigInt, a.IdGrupo));
                    p.Add(Param("@idObjeto", SqlDbType.BigInt, a.IdObjeto));
                    p.Add(Param("@accionPersona", SqlDbType.VarChar, Vacio(a.AccionPersona), 100));
                    p.Add(Param("@cambiarParametro", SqlDbType.Bit, a.CambiarParametro));
                    p.Add(Param("@idEncuesta", SqlDbType.Int, a.IdEncuesta));
                    p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
                    if (soloValidar) p.Add(Param("@soloValidar", SqlDbType.Bit, true));
                },
                dr => { if (dr.Read()) n = Int(dr, "actualizadas"); });
            return n;
        }

        /// <summary>tipo: vista | seccion | grupo | plantilla | tipo_objeto | objeto | icono | color | noticia</summary>
        public void Activar(string tipo, long id, bool activo, string usuario)
        {
            Ejecutar("PORTAL.RADAR_SP_ADM_ACTIVAR",
                p =>
                {
                    p.Add(Param("@tipo", SqlDbType.VarChar, tipo, 20));
                    p.Add(Param("@id", SqlDbType.BigInt, id));
                    p.Add(Param("@activo", SqlDbType.Bit, activo));
                    p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
                }, null);
        }

        // ==============================================================

        private long Guardar(string sp, Action<SqlParameterCollection> parametros, bool soloValidar = false)
        {
            long id = 0;
            Action<SqlParameterCollection> todos = p =>
            {
                parametros(p);
                if (soloValidar) p.Add(Param("@soloValidar", SqlDbType.Bit, true));   // P8: revisa sin escribir
            };
            Ejecutar(sp, todos, dr => { if (dr.Read()) id = Convert.ToInt64(dr["id"]); });
            return id;
        }

        private static void Vigencia(SqlParameterCollection p, AdmElemento e, string usuario, bool conPosicion)
        {
            if (conPosicion)
            {
                p.Add(Param("@esPrincipal", SqlDbType.Bit, e.EsPrincipal));
                p.Add(Param("@posicion", SqlDbType.Int, e.Posicion));
            }
            p.Add(Param("@fecIni", SqlDbType.DateTime2, e.FecIni));
            p.Add(Param("@fecFin", SqlDbType.DateTime2, e.FecFin));
            p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
        }

        private static string Vacio(string s)
        {
            return string.IsNullOrWhiteSpace(s) ? null : s.Trim();
        }

        private static T Comunes<T>(IDataRecord dr, T e, bool conHijos, bool conPosicion = true) where T : AdmElemento
        {
            if (conPosicion)
            {
                e.EsPrincipal = Bool(dr, "es_principal");
                e.Posicion = Int(dr, "posicion");
            }
            e.FecIni = FechaN(dr, "fec_ini");
            e.FecFin = FechaN(dr, "fec_fin");
            e.Activo = Bool(dr, "activo");
            e.FecAct = FechaN(dr, "fec_act");
            e.UsrAct = Str(dr, "usr_act");
            if (conHijos) e.HijosActivos = Int(dr, "hijos_activos");
            e.Usos = Int(dr, "usos");
            if (conHijos) e.Paginas = Str(dr, "paginas");
            return e;
        }
    }
}
