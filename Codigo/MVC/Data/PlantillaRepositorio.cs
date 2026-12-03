using System.Collections.Generic;
using System.Data;
using System.Data.SqlClient;
using Radar.Models.Plantilla;

namespace Radar.Data
{
    /// <summary>
    /// Sección 10: plantilla, estructuras, emulación, permisos y cargas.
    /// Toda la lógica vive en los SP RADAR_SP_PLANTILLA_*, _EMULACION_*, _PERMISO_*, _CARGA_*.
    /// </summary>
    public class PlantillaRepositorio : RepositorioBase
    {
        public PlantillaRepositorio() { }

        public PlantillaRepositorio(string cadenaConexion) : base(cadenaConexion) { }

        // ==============================================================
        // Catálogos y perfil
        // ==============================================================

        public CatalogosPlantilla Catalogos()
        {
            var r = new CatalogosPlantilla
            {
                Estructuras = new List<CatalogoEstructura>(), Niveles = new List<CatalogoNivel>(), Puestos = new List<CatalogoPuesto>()
            };
            Ejecutar("PORTAL.RADAR_SP_PLANTILLA_CATALOGOS", null, dr =>
            {
                while (dr.Read())
                    r.Estructuras.Add(new CatalogoEstructura
                    {
                        IdEstructura = Long(dr, "id_estructura"), ClaveEstructura = Str(dr, "clave_estructura"),
                        NombreEstructura = Str(dr, "nombre_estructura"), EsStaff = Bool(dr, "es_staff")
                    });
                dr.NextResult();
                while (dr.Read())
                    r.Niveles.Add(new CatalogoNivel { IdNivel = Long(dr, "id_nivel"), NombreNivel = Str(dr, "nombre_nivel"), Orden = Int(dr, "orden") });
                dr.NextResult();
                while (dr.Read())
                    r.Puestos.Add(new CatalogoPuesto
                    {
                        IdEstructura = Long(dr, "id_estructura"), ClavePuesto = Int(dr, "clave_puesto"),
                        NombrePuesto = Str(dr, "nombre_puesto"), IdNivel = Long(dr, "id_nivel")
                    });
            });
            return r;
        }

        public PerfilPersona Perfil(int registro)
        {
            var r = new PerfilPersona { Estructuras = new List<PerfilEstructura>() };
            Ejecutar("PORTAL.RADAR_SP_PLANTILLA_PERFIL",
                p => p.Add(Param("@registro", SqlDbType.Int, registro)),
                dr =>
                {
                    while (dr.Read())
                    {
                        r.Estructuras.Add(new PerfilEstructura
                        {
                            Registro = Int(dr, "registro"),
                            Nombre = Str(dr, "nombre"),
                            IdEstructura = Long(dr, "id_estructura"),
                            ClaveEstructura = Str(dr, "clave_estructura"),
                            NombreEstructura = Str(dr, "nombre_estructura"),
                            Posicion = Int(dr, "posicion"),
                            EsStaff = Bool(dr, "es_staff"),
                            ClavePuesto = Int(dr, "clave_puesto"),
                            NombrePuesto = Str(dr, "nombre_puesto"),
                            IdNivel = LongN(dr, "id_nivel"),
                            NombreNivel = Str(dr, "nombre_nivel"),
                            ClaveDivisional = Str(dr, "clave_divisional"),
                            Divisional = Str(dr, "divisional"),
                            ClaveSubdireccion = Str(dr, "clave_subdireccion"),
                            Subdireccion = Str(dr, "subdireccion"),
                            ClaveSucursal = Str(dr, "clave_sucursal"),
                            Sucursal = Str(dr, "sucursal"),
                            Cencos = IntN(dr, "cencos"),
                            ClavePromotor = Str(dr, "clave_promotor")
                        });
                    }
                    dr.NextResult();
                    if (dr.Read()) r.PuedeEmular = Bool(dr, "puede_emular");
                });
            return r;
        }

        // ==============================================================
        // Emulación
        // ==============================================================

        public List<PersonaEmulable> BuscarEmulables(int? registroReal, bool esAdmin, string texto, long? idEstructura, long? idNivel)
        {
            var lista = new List<PersonaEmulable>();
            Ejecutar("PORTAL.RADAR_SP_EMULACION_BUSCAR",
                p =>
                {
                    p.Add(Param("@registroReal", SqlDbType.Int, registroReal));
                    p.Add(Param("@esAdmin", SqlDbType.Bit, esAdmin));
                    p.Add(Param("@texto", SqlDbType.NVarChar, texto, 100));
                    p.Add(Param("@idEstructura", SqlDbType.BigInt, idEstructura));
                    p.Add(Param("@idNivel", SqlDbType.BigInt, idNivel));
                },
                dr =>
                {
                    while (dr.Read())
                    {
                        lista.Add(new PersonaEmulable
                        {
                            Registro = Int(dr, "registro"),
                            Nombre = Str(dr, "nombre"),
                            IdEstructura = Long(dr, "id_estructura"),
                            NombreEstructura = Str(dr, "nombre_estructura"),
                            ClavePuesto = Int(dr, "clave_puesto"),
                            NombrePuesto = Str(dr, "nombre_puesto"),
                            IdNivel = LongN(dr, "id_nivel"),
                            NombreNivel = Str(dr, "nombre_nivel"),
                            ClaveSucursal = Str(dr, "clave_sucursal"),
                            Sucursal = Str(dr, "sucursal"),
                            Cencos = IntN(dr, "cencos"),
                            ClavePromotor = Str(dr, "clave_promotor")
                        });
                    }
                });
            return lista;
        }

        public ValidacionEmulacion ValidarEmulacion(int? registroReal, bool esAdmin, int registroEmulado, long? idEstructura)
        {
            var r = new ValidacionEmulacion();
            Ejecutar("PORTAL.RADAR_SP_EMULACION_VALIDAR",
                p =>
                {
                    p.Add(Param("@registroReal", SqlDbType.Int, registroReal));
                    p.Add(Param("@esAdmin", SqlDbType.Bit, esAdmin));
                    p.Add(Param("@registroEmulado", SqlDbType.Int, registroEmulado));
                    p.Add(Param("@idEstructura", SqlDbType.BigInt, idEstructura));
                },
                dr =>
                {
                    if (dr.Read())
                    {
                        r.Permitido = Bool(dr, "permitido");
                        r.IdPermiso = LongN(dr, "id_permiso");
                        r.IdEstructura = LongN(dr, "id_estructura");
                        r.Mensaje = Str(dr, "mensaje");
                    }
                });
            return r;
        }

        /// <summary>Valida y abre la bitácora. origen: "portal" o "vista_previa".</summary>
        public EmulacionActiva IniciarEmulacion(int? registroReal, string usuarioReal, bool esAdmin, int registroEmulado,
                                                long? idEstructura, string origen, string ip, string pagina)
        {
            EmulacionActiva r = null;
            Ejecutar("PORTAL.RADAR_SP_EMULACION_INICIAR",
                p =>
                {
                    p.Add(Param("@registroReal", SqlDbType.Int, registroReal));
                    p.Add(Param("@usuarioReal", SqlDbType.VarChar, usuarioReal, 50));
                    p.Add(Param("@esAdmin", SqlDbType.Bit, esAdmin));
                    p.Add(Param("@registroEmulado", SqlDbType.Int, registroEmulado));
                    p.Add(Param("@idEstructura", SqlDbType.BigInt, idEstructura));
                    p.Add(Param("@origen", SqlDbType.VarChar, origen, 15));
                    p.Add(Param("@ip", SqlDbType.VarChar, ip, 45));
                    p.Add(Param("@pagina", SqlDbType.NVarChar, Recortar(pagina, 300), 300));
                },
                dr =>
                {
                    if (dr.Read())
                    {
                        r = new EmulacionActiva
                        {
                            IdBitacora = Long(dr, "id_bitacora"),
                            IdPermiso = LongN(dr, "id_permiso"),
                            Registro = Int(dr, "registro"),
                            Nombre = Str(dr, "nombre"),
                            IdEstructura = Long(dr, "id_estructura"),
                            NombreEstructura = Str(dr, "nombre_estructura"),
                            ClavePuesto = Int(dr, "clave_puesto"),
                            NombrePuesto = Str(dr, "nombre_puesto"),
                            IdNivel = LongN(dr, "id_nivel"),
                            ClaveSucursal = Str(dr, "clave_sucursal"),
                            Sucursal = Str(dr, "sucursal"),
                            Cencos = IntN(dr, "cencos"),
                            Inicio = System.DateTime.Now
                        };
                    }
                });
            return r;
        }

        public void TerminarEmulacion(long idBitacora, string motivo)
        {
            Ejecutar("PORTAL.RADAR_SP_EMULACION_TERMINAR",
                p =>
                {
                    p.Add(Param("@idBitacora", SqlDbType.BigInt, idBitacora));
                    p.Add(Param("@motivo", SqlDbType.VarChar, motivo, 15));
                }, null);
        }

        public List<BitacoraFila> Bitacora(System.DateTime? desde, System.DateTime? hasta, string real, int? registroEmulado)
        {
            var lista = new List<BitacoraFila>();
            Ejecutar("PORTAL.RADAR_SP_BITACORA_CONSULTA",
                p =>
                {
                    p.Add(Param("@desde", SqlDbType.Date, desde));
                    p.Add(Param("@hasta", SqlDbType.Date, hasta));
                    p.Add(Param("@real", SqlDbType.NVarChar, real, 50));
                    p.Add(Param("@registroEmulado", SqlDbType.Int, registroEmulado));
                },
                dr =>
                {
                    while (dr.Read())
                    {
                        lista.Add(new BitacoraFila
                        {
                            IdBitacora = Long(dr, "id_bitacora"),
                            FecInicio = Fecha(dr, "fec_inicio"),
                            FecFin = FechaN(dr, "fec_fin"),
                            MotivoFin = Str(dr, "motivo_fin"),
                            Segundos = Int(dr, "segundos"),
                            RegistroReal = IntN(dr, "registro_real"),
                            UsuarioReal = Str(dr, "usuario_real"),
                            NombreReal = Str(dr, "nombre_real"),
                            RegistroEmulado = Int(dr, "registro_emulado"),
                            NombreEmulado = Str(dr, "nombre_emulado"),
                            NombreEstructura = Str(dr, "nombre_estructura"),
                            IdPermiso = LongN(dr, "id_permiso"),
                            EsAdministrador = Bool(dr, "es_administrador"),
                            Origen = Str(dr, "origen"),
                            Ip = Str(dr, "ip"),
                            Pagina = Str(dr, "pagina")
                        });
                    }
                });
            return lista;
        }

        // ==============================================================
        // P5 · Permisos
        // ==============================================================

        public List<PermisoEmulacion> Permisos(string estado, string quienTipo, long? idEstructura)
        {
            var lista = new List<PermisoEmulacion>();
            Ejecutar("PORTAL.RADAR_SP_PERMISO_LISTA",
                p =>
                {
                    p.Add(Param("@estado", SqlDbType.VarChar, string.IsNullOrEmpty(estado) ? null : estado, 10));
                    p.Add(Param("@quienTipo", SqlDbType.VarChar, string.IsNullOrEmpty(quienTipo) ? null : quienTipo, 15));
                    p.Add(Param("@idEstructura", SqlDbType.BigInt, idEstructura));
                },
                dr =>
                {
                    while (dr.Read())
                    {
                        lista.Add(new PermisoEmulacion
                        {
                            IdPermiso = Long(dr, "id_permiso"),
                            QuienTipo = Str(dr, "quien_tipo"),
                            QuienValor = Str(dr, "quien_valor"),
                            QuienDescripcion = Str(dr, "quien_descripcion"),
                            ObjIdEstructura = LongN(dr, "obj_id_estructura"),
                            ObjEstructura = Str(dr, "obj_estructura"),
                            ObjIdNivel = LongN(dr, "obj_id_nivel"),
                            ObjNivel = Str(dr, "obj_nivel"),
                            ObjClavePuesto = IntN(dr, "obj_clave_puesto"),
                            ObjClaveDivisional = Str(dr, "obj_clave_divisional"),
                            ObjClaveSubdireccion = Str(dr, "obj_clave_subdireccion"),
                            ObjClaveSucursal = Str(dr, "obj_clave_sucursal"),
                            ObjRegistro = IntN(dr, "obj_registro"),
                            ObjNombre = Str(dr, "obj_nombre"),
                            SoloSuLinea = Bool(dr, "solo_su_linea"),
                            ObjDescripcion = Str(dr, "obj_descripcion"),
                            Motivo = Str(dr, "motivo"),
                            AutorizadoPor = Str(dr, "autorizado_por"),
                            FecIni = Fecha(dr, "fec_ini"),
                            FecFin = FechaN(dr, "fec_fin"),
                            Activo = Bool(dr, "activo"),
                            Estado = Str(dr, "estado"),
                            FecCrea = Fecha(dr, "fec_crea")
                        });
                    }
                });
            return lista;
        }

        public long GuardarPermiso(PermisoNuevo n, string usuario)
        {
            long id = 0;
            Ejecutar("PORTAL.RADAR_SP_PERMISO_GUARDAR",
                p =>
                {
                    p.Add(Param("@quienTipo", SqlDbType.VarChar, n.QuienTipo, 15));
                    p.Add(Param("@quienValor", SqlDbType.VarChar, n.QuienValor, 30));
                    p.Add(Param("@objIdEstructura", SqlDbType.BigInt, n.ObjIdEstructura));
                    p.Add(Param("@objIdNivel", SqlDbType.BigInt, n.ObjIdNivel));
                    p.Add(Param("@objClavePuesto", SqlDbType.Int, n.ObjClavePuesto));
                    p.Add(Param("@objClaveDivisional", SqlDbType.VarChar, n.ObjClaveDivisional, 20));
                    p.Add(Param("@objClaveSubdireccion", SqlDbType.VarChar, n.ObjClaveSubdireccion, 20));
                    p.Add(Param("@objClaveSucursal", SqlDbType.VarChar, n.ObjClaveSucursal, 20));
                    p.Add(Param("@objRegistro", SqlDbType.Int, n.ObjRegistro));
                    p.Add(Param("@soloSuLinea", SqlDbType.Bit, n.SoloSuLinea));
                    p.Add(Param("@fecIni", SqlDbType.DateTime2, n.FecIni));
                    p.Add(Param("@fecFin", SqlDbType.DateTime2, n.FecFin));
                    p.Add(Param("@motivo", SqlDbType.NVarChar, n.Motivo, 500));
                    p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
                },
                dr => { if (dr.Read()) id = Long(dr, "id_permiso"); });
            return id;
        }

        public void DesactivarPermiso(long idPermiso, string usuario)
        {
            Ejecutar("PORTAL.RADAR_SP_PERMISO_DESACTIVAR",
                p =>
                {
                    p.Add(Param("@idPermiso", SqlDbType.BigInt, idPermiso));
                    p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
                }, null);
        }

        public ProbarPermisoRespuesta ProbarPermiso(int registroReal, int registroEmulado)
        {
            var r = new ProbarPermisoRespuesta { Reglas = new List<ReglaQuePermite>() };
            Ejecutar("PORTAL.RADAR_SP_PERMISO_PROBAR",
                p =>
                {
                    p.Add(Param("@registroReal", SqlDbType.Int, registroReal));
                    p.Add(Param("@registroEmulado", SqlDbType.Int, registroEmulado));
                },
                dr =>
                {
                    if (dr.Read())
                    {
                        r.Permitido = Bool(dr, "permitido");
                        r.Mensaje = Str(dr, "mensaje");
                    }
                    dr.NextResult();
                    while (dr.Read())
                        r.Reglas.Add(new ReglaQuePermite
                        {
                            IdPermiso = Long(dr, "id_permiso"), NombreEstructura = Str(dr, "nombre_estructura"),
                            Motivo = Str(dr, "motivo"), FecFin = FechaN(dr, "fec_fin")
                        });
                });
            return r;
        }

        // ==============================================================
        // P6 · Cargas
        // ==============================================================

        public long CrearCarga(string tipoCarga, string origen, string nombreArchivo, string usuario)
        {
            long id = 0;
            Ejecutar("PORTAL.RADAR_SP_CARGA_CREAR",
                p =>
                {
                    p.Add(Param("@tipoCarga", SqlDbType.VarChar, tipoCarga, 10));
                    p.Add(Param("@origen", SqlDbType.VarChar, origen, 5));
                    p.Add(Param("@nombreArchivo", SqlDbType.NVarChar, Recortar(nombreArchivo, 260), 260));
                    p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
                },
                dr => { if (dr.Read()) id = Long(dr, "id_carga"); });
            return id;
        }

        /// <summary>Copia las filas leídas a la tabla de paso con SqlBulkCopy.</summary>
        public void LlenarPaso(long idCarga, string tipoCarga, IList<string[]> filas)
        {
            string[] columnas = tipoCarga == "CARTERA" ? LayoutCarga.Cartera : LayoutCarga.Plantilla;
            int[] largos = tipoCarga == "CARTERA" ? LayoutCarga.LargosCartera : LayoutCarga.LargosPlantilla;

            var dt = new DataTable();
            dt.Columns.Add("id_carga", typeof(long));
            dt.Columns.Add("num_fila", typeof(int));
            foreach (var c in columnas) dt.Columns.Add(c, typeof(string));

            for (int i = 0; i < filas.Count; i++)
            {
                var fila = dt.NewRow();
                fila[0] = idCarga;
                fila[1] = i + 2;    // fila 1 = encabezados, igual que en Excel
                for (int c = 0; c < columnas.Length; c++)
                {
                    string v = c < filas[i].Length ? filas[i][c] : null;
                    fila[c + 2] = string.IsNullOrEmpty(v) ? (object)System.DBNull.Value : Recortar(v, largos[c]);
                }
                dt.Rows.Add(fila);
            }

            try
            {
                using (var bulk = new SqlBulkCopy(Cadena))
                {
                    bulk.DestinationTableName = tipoCarga == "CARTERA" ? "PORTAL.RADAR_STG_CARTERA_PROMOTOR" : "PORTAL.RADAR_STG_EMPLEADO_PLANTILLA";
                    bulk.BulkCopyTimeout = 300;
                    foreach (DataColumn col in dt.Columns) bulk.ColumnMappings.Add(col.ColumnName, col.ColumnName);
                    bulk.WriteToServer(dt);
                }
            }
            catch (SqlException ex)
            {
                throw Convertir(ex);
            }
        }

        public CargaDetalle ValidarCarga(long idCarga, string usuario)
        {
            return LeerDetalle("PORTAL.RADAR_SP_CARGA_VALIDAR", p =>
            {
                p.Add(Param("@idCarga", SqlDbType.BigInt, idCarga));
                p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
            });
        }

        public CargaDetalle DetalleCarga(long idCarga)
        {
            return LeerDetalle("PORTAL.RADAR_SP_CARGA_DETALLE", p => p.Add(Param("@idCarga", SqlDbType.BigInt, idCarga)));
        }

        public List<CargaError> ErroresCarga(long idCarga)
        {
            var lista = new List<CargaError>();
            Ejecutar("PORTAL.RADAR_SP_CARGA_ERRORES", p => p.Add(Param("@idCarga", SqlDbType.BigInt, idCarga)),
                dr => { while (dr.Read()) lista.Add(LeerError(dr)); });
            return lista;
        }

        public CargaAplicada AplicarCarga(long idCarga, string usuario, string confirmacion)
        {
            var r = new CargaAplicada();
            Ejecutar("PORTAL.RADAR_SP_CARGA_APLICAR",
                p =>
                {
                    p.Add(Param("@idCarga", SqlDbType.BigInt, idCarga));
                    p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
                    p.Add(Param("@confirmacion", SqlDbType.NVarChar, confirmacion, 20));
                },
                dr =>
                {
                    if (dr.Read())
                    {
                        r.Altas = Int(dr, "altas");
                        r.Bajas = Int(dr, "bajas");
                        r.Cambios = Int(dr, "cambios");
                        r.EmulacionesCerradas = Int(dr, "emulaciones_cerradas");
                        r.Mensaje = Str(dr, "mensaje");
                    }
                });
            return r;
        }

        public void CancelarCarga(long idCarga, string usuario)
        {
            Ejecutar("PORTAL.RADAR_SP_CARGA_CANCELAR",
                p =>
                {
                    p.Add(Param("@idCarga", SqlDbType.BigInt, idCarga));
                    p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
                }, null);
        }

        public List<CargaResumen> HistorialCargas(string tipoCarga)
        {
            var lista = new List<CargaResumen>();
            Ejecutar("PORTAL.RADAR_SP_CARGA_HISTORIAL",
                p => p.Add(Param("@tipoCarga", SqlDbType.VarChar, string.IsNullOrEmpty(tipoCarga) ? null : tipoCarga, 10)),
                dr =>
                {
                    while (dr.Read())
                    {
                        lista.Add(new CargaResumen
                        {
                            IdCarga = Long(dr, "id_carga"),
                            TipoCarga = Str(dr, "tipo_carga"),
                            Origen = Str(dr, "origen"),
                            NombreArchivo = Str(dr, "nombre_archivo"),
                            Estado = Str(dr, "estado"),
                            TotalFilas = Int(dr, "total_filas"),
                            Altas = Int(dr, "altas"),
                            Bajas = Int(dr, "bajas"),
                            Cambios = Int(dr, "cambios"),
                            Errores = Int(dr, "errores"),
                            UsrCrea = Str(dr, "usr_crea"),
                            FecCrea = Fecha(dr, "fec_crea"),
                            UsrAplicacion = Str(dr, "usr_aplicacion"),
                            FecAplicacion = FechaN(dr, "fec_aplicacion")
                        });
                    }
                });
            return lista;
        }

        // ------------------------------------------------------------------

        private CargaDetalle LeerDetalle(string sp, System.Action<SqlParameterCollection> parametros)
        {
            var r = new CargaDetalle { Errores = new List<CargaError>(), Diferencias = new List<CargaDiferencia>() };
            Ejecutar(sp, parametros, dr =>
            {
                if (dr.Read())
                {
                    r.Resumen = new CargaResumen
                    {
                        IdCarga = Long(dr, "id_carga"),
                        TipoCarga = Str(dr, "tipo_carga"),
                        Origen = Str(dr, "origen"),
                        NombreArchivo = Str(dr, "nombre_archivo"),
                        Estado = Str(dr, "estado"),
                        TotalFilas = Int(dr, "total_filas"),
                        Altas = Int(dr, "altas"),
                        Bajas = Int(dr, "bajas"),
                        Cambios = Int(dr, "cambios"),
                        Errores = Int(dr, "errores"),
                        VigentesAntes = Int(dr, "vigentes_antes"),
                        PctBajas = Dec(dr, "pct_bajas"),
                        RequiereConfirmacion = Bool(dr, "requiere_confirmacion"),
                        UsrCrea = Str(dr, "usr_crea"),
                        FecCrea = Fecha(dr, "fec_crea"),
                        FecAplicacion = FechaN(dr, "fec_aplicacion"),
                        UsrAplicacion = Str(dr, "usr_aplicacion")
                    };
                }
                dr.NextResult();
                while (dr.Read()) r.Errores.Add(LeerError(dr));
                dr.NextResult();
                while (dr.Read())
                    r.Diferencias.Add(new CargaDiferencia
                    {
                        Tipo = Str(dr, "tipo"), Registro = Int(dr, "registro"), Nombre = Str(dr, "nombre"),
                        Estructura = Str(dr, "estructura"), Detalle = Str(dr, "detalle")
                    });
            });
            return r;
        }

        // ==============================================================
        // Administración de estructuras y puestos
        // ==============================================================

        public EstructurasAdm EstructurasAdm()
        {
            var r = new EstructurasAdm { Estructuras = new List<EstructuraAdm>(), Puestos = new List<PuestoAdm>(), Niveles = new List<NivelAdm>() };
            Ejecutar("PORTAL.RADAR_SP_ESTRUCTURA_ADM_LISTA", null, dr =>
            {
                while (dr.Read())
                    r.Estructuras.Add(new EstructuraAdm
                    {
                        IdEstructura = Long(dr, "id_estructura"), ClaveEstructura = Str(dr, "clave_estructura"),
                        NombreEstructura = Str(dr, "nombre_estructura"), Posicion = Int(dr, "posicion"), EsStaff = Bool(dr, "es_staff"),
                        Activo = Bool(dr, "activo"), Puestos = Int(dr, "puestos"), Empleados = Int(dr, "empleados"),
                        FecAct = FechaN(dr, "fec_act"), UsrAct = Str(dr, "usr_act")
                    });
                dr.NextResult();
                while (dr.Read())
                    r.Puestos.Add(new PuestoAdm
                    {
                        IdEstructuraPuesto = Long(dr, "id_estructura_puesto"), IdEstructura = Long(dr, "id_estructura"),
                        ClavePuesto = Int(dr, "clave_puesto"), NombrePuesto = Str(dr, "nombre_puesto"), IdNivel = LongN(dr, "id_nivel"),
                        ClaveNivel = Str(dr, "clave_nivel"), NombreNivel = Str(dr, "nombre_nivel"), Posicion = Int(dr, "posicion"),
                        Alcance = Str(dr, "alcance"), Activo = Bool(dr, "activo"), Empleados = Int(dr, "empleados"),
                        FecAct = FechaN(dr, "fec_act"), UsrAct = Str(dr, "usr_act")
                    });
                dr.NextResult();
                while (dr.Read())
                    r.Niveles.Add(new NivelAdm { IdNivel = Long(dr, "id_nivel"), ClaveNivel = Str(dr, "clave_nivel"), NombreNivel = Str(dr, "nombre_nivel"), Orden = Int(dr, "orden") });
            });
            return r;
        }

        public long GuardarEstructura(EstructuraAdm e, string usuario)
        {
            long id = 0;
            Ejecutar("PORTAL.RADAR_SP_ESTRUCTURA_ADM_GUARDAR",
                p =>
                {
                    p.Add(Param("@id", SqlDbType.BigInt, e.IdEstructura));
                    p.Add(Param("@nombre", SqlDbType.NVarChar, e.NombreEstructura, 100));
                    p.Add(Param("@clave", SqlDbType.VarChar, e.ClaveEstructura, 30));
                    p.Add(Param("@posicion", SqlDbType.Int, e.Posicion));
                    p.Add(Param("@activo", SqlDbType.Bit, e.Activo));
                    p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
                },
                dr => { if (dr.Read()) id = Long(dr, "id"); });
            return id;
        }

        public long GuardarPuesto(PuestoAdm x, string usuario)
        {
            long id = 0;
            Ejecutar("PORTAL.RADAR_SP_ESTRUCTURA_PUESTO_GUARDAR",
                p =>
                {
                    p.Add(Param("@id", SqlDbType.BigInt, x.IdEstructuraPuesto));
                    p.Add(Param("@idEstructura", SqlDbType.BigInt, x.IdEstructura));
                    p.Add(Param("@nombre", SqlDbType.NVarChar, x.NombrePuesto, 150));
                    p.Add(Param("@clavePuesto", SqlDbType.Int, x.ClavePuesto));
                    p.Add(Param("@idNivel", SqlDbType.BigInt, x.IdNivel));
                    p.Add(Param("@posicion", SqlDbType.Int, x.Posicion));
                    p.Add(Param("@alcance", SqlDbType.VarChar, x.Alcance, 20));
                    p.Add(Param("@activo", SqlDbType.Bit, x.Activo));
                    p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
                },
                dr => { if (dr.Read()) id = Long(dr, "id"); });
            return id;
        }

        private static CargaError LeerError(SqlDataReader dr)
        {
            return new CargaError { NumFila = Int(dr, "num_fila"), Columna = Str(dr, "columna"), Valor = Str(dr, "valor"), Mensaje = Str(dr, "mensaje") };
        }

        private static string Recortar(string s, int max)
        {
            if (s == null) return null;
            return s.Length > max ? s.Substring(0, max) : s;
        }
    }

    /// <summary>Layout de los archivos de carga (10.9), en el orden de la tabla de paso.</summary>
    public static class LayoutCarga
    {
        public static readonly string[] Plantilla =
        {
            "registro", "nombre", "clave_puesto", "estructura", "clave_divisional", "divisional",
            "clave_subdireccion", "subdireccion", "clave_sucursal", "sucursal", "cencos", "clave_promotor", "es_staff"
        };
        public static readonly int[] LargosPlantilla = { 50, 200, 50, 100, 50, 150, 50, 150, 50, 150, 50, 50, 10 };
        public static readonly string[] ObligatoriasPlantilla = { "registro", "nombre", "clave_puesto", "estructura" };

        public static readonly string[] Cartera = { "registro_responsable", "estructura", "clave_promotor" };
        public static readonly int[] LargosCartera = { 50, 100, 50 };
        public static readonly string[] ObligatoriasCartera = { "registro_responsable", "estructura", "clave_promotor" };
    }
}
