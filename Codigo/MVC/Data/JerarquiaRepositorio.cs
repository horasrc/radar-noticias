using System;
using System.Collections.Generic;
using System.Data;
using System.Data.SqlClient;
using Radar.Models.Jerarquia;

namespace Radar.Data
{
    /// <summary>
    /// Fase 4: lo que usa la pantalla /Jerarquia. Llama los SP de los scripts 17 (cargas y cierre),
    /// 19 (población congelada) y 20 (consultas de la pantalla).
    /// </summary>
    public class JerarquiaRepositorio : RepositorioBase
    {
        public JerarquiaRepositorio() { }

        public JerarquiaRepositorio(string cadenaConexion) : base(cadenaConexion) { }

        // ---------------- Estructuras, árbol y cargas ----------------

        public List<Fila> Resumen()
        {
            List<Fila> r = null;
            Ejecutar("PORTAL.RADAR_SP_JERARQUIA_ADM_RESUMEN", null, dr => r = Leer(dr));
            return r;
        }

        public ResultadoDetalle Arbol(long idEstructura, int? cveMes)
        {
            var r = new ResultadoDetalle();
            Ejecutar("PORTAL.RADAR_SP_JERARQUIA_ADM_ARBOL",
                p =>
                {
                    p.Add(Param("@idEstructura", SqlDbType.BigInt, idEstructura));
                    p.Add(Param("@cveMes", SqlDbType.Int, cveMes));
                },
                dr => LeerDetalle(dr, r));
            return r;
        }

        /// <summary>Superiores o dependientes de una persona (RADAR_SP_CONSULTA_JERARQUIA_CIERRE).</summary>
        public List<Fila> Consulta(long idEstructura, long registro, string modo)
        {
            List<Fila> r = null;
            Ejecutar("PORTAL.RADAR_SP_CONSULTA_JERARQUIA_CIERRE",
                p =>
                {
                    p.Add(Param("@idEstructura", SqlDbType.BigInt, idEstructura));
                    p.Add(Param("@numEmpleado", SqlDbType.BigInt, registro));
                    p.Add(Param("@modo", SqlDbType.VarChar, modo, 12));
                },
                dr => r = Leer(dr));
            return r;
        }

        /// <summary>Genera desde su fuente (crear + validar + publicar); idEstructura null = todas.</summary>
        public void Generar(long? idEstructura, string usuario)
        {
            Ejecutar("PORTAL.RADAR_SP_CARGA_ESTRUCTURA_EJECUTAR",
                p =>
                {
                    p.Add(Param("@idEstructura", SqlDbType.BigInt, idEstructura));
                    p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
                    p.Add(Param("@devolver", SqlDbType.Bit, false));
                },
                null);
        }

        /// <summary>Regenera el cierre que quedó SUCIA.</summary>
        public List<Fila> Regenerar(long idEstructura)
        {
            List<Fila> r = null;
            Ejecutar("PORTAL.RADAR_SP_CONTROLA_ACTUALIZACION_CIERRE",
                p => p.Add(Param("@idEstructura", SqlDbType.BigInt, idEstructura)),
                dr => r = Leer(dr));
            return r;
        }

        public void Usar(long idEstructura, bool usa, string usuario)
        {
            Ejecutar("PORTAL.RADAR_SP_JERARQUIA_ADM_USA",
                p =>
                {
                    p.Add(Param("@idEstructura", SqlDbType.BigInt, idEstructura));
                    p.Add(Param("@usa", SqlDbType.Bit, usa));
                    p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
                },
                null);
        }

        /// <summary>Crea y valida la carga manual que mueve el nodo; regresa su id.</summary>
        public long Mover(long idEstructura, string claveNodo, string claveNuevoPadre, string usuario)
        {
            long id = 0;
            Ejecutar("PORTAL.RADAR_SP_JERARQUIA_ADM_MOVER",
                p =>
                {
                    p.Add(Param("@idEstructura", SqlDbType.BigInt, idEstructura));
                    p.Add(Param("@claveNodo", SqlDbType.VarChar, claveNodo, 20));
                    p.Add(Param("@claveNuevoPadre", SqlDbType.VarChar, claveNuevoPadre, 20));
                    p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
                },
                dr => { if (dr.Read()) id = Long(dr, "id_carga"); });
            return id;
        }

        public void PublicarCarga(long idCarga, string usuario)
        {
            Ejecutar("PORTAL.RADAR_SP_CARGA_ESTRUCTURA_PUBLICAR",
                p =>
                {
                    p.Add(Param("@idCarga", SqlDbType.BigInt, idCarga));
                    p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
                    p.Add(Param("@devolver", SqlDbType.Bit, false));
                },
                null);
        }

        public List<Fila> Cargas(long? idEstructura)
        {
            List<Fila> r = null;
            Ejecutar("PORTAL.RADAR_SP_JERARQUIA_ADM_CARGAS",
                p => p.Add(Param("@idEstructura", SqlDbType.BigInt, idEstructura)),
                dr => r = Leer(dr));
            return r;
        }

        /// <summary>La carga (encabezado) y sus errores y diferencias (filas).</summary>
        public ResultadoDetalle DetalleCarga(long idCarga)
        {
            var r = new ResultadoDetalle();
            Ejecutar("PORTAL.RADAR_SP_CARGA_ESTRUCTURA_DETALLE",
                p => p.Add(Param("@idCarga", SqlDbType.BigInt, idCarga)),
                dr => LeerDetalle(dr, r));
            return r;
        }

        // ---------------- Poblaciones congeladas ----------------

        public List<Fila> Ejecuciones(string estado)
        {
            List<Fila> r = null;
            Ejecutar("PORTAL.RADAR_SP_EJECUCION_ADM_LISTA",
                p => p.Add(Param("@estado", SqlDbType.VarChar, string.IsNullOrEmpty(estado) ? null : estado, 10)),
                dr => r = Leer(dr));
            return r;
        }

        public List<Fila> Encuestas()
        {
            List<Fila> r = null;
            Ejecutar("PORTAL.RADAR_SP_EJECUCION_ADM_ENCUESTAS", null, dr => r = Leer(dr));
            return r;
        }

        /// <summary>Vista previa: la población que quedaría, sin guardar nada.</summary>
        public List<Fila> Simular(CongelarPeticion d, string usuario)
        {
            List<Fila> r = null;
            Ejecutar("PORTAL.RADAR_SP_EJECUCION_CONGELAR", p => ParamsCongelar(p, d, usuario, true), dr => r = Leer(dr));
            return r;
        }

        public long Congelar(CongelarPeticion d, string usuario)
        {
            long id = 0;
            Ejecutar("PORTAL.RADAR_SP_EJECUCION_CONGELAR", p => ParamsCongelar(p, d, usuario, false),
                dr => { if (dr.Read()) id = Long(dr, "id_ejecucion"); });
            return id;
        }

        public ResultadoDetalle Ejecucion(long idEjecucion)
        {
            var r = new ResultadoDetalle();
            Ejecutar("PORTAL.RADAR_SP_EJECUCION_DETALLE",
                p => p.Add(Param("@idEjecucion", SqlDbType.BigInt, idEjecucion)),
                dr => LeerDetalle(dr, r));
            return r;
        }

        public ResultadoDetalle Avance(long idEjecucion)
        {
            var r = new ResultadoDetalle();
            Ejecutar("PORTAL.RADAR_SP_EJECUCION_AVANCE",
                p => p.Add(Param("@idEjecucion", SqlDbType.BigInt, idEjecucion)),
                dr => LeerDetalle(dr, r));
            return r;
        }

        public void Cancelar(long idEjecucion, string motivo, string usuario)
        {
            Ejecutar("PORTAL.RADAR_SP_EJECUCION_CANCELAR",
                p =>
                {
                    p.Add(Param("@idEjecucion", SqlDbType.BigInt, idEjecucion));
                    p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
                    p.Add(Param("@motivo", SqlDbType.NVarChar, string.IsNullOrEmpty(motivo) ? null : motivo, 300));
                },
                null);
        }

        // ---------------- Apoyo ----------------

        private static void ParamsCongelar(SqlParameterCollection p, CongelarPeticion d, string usuario, bool simular)
        {
            p.Add(Param("@tipo", SqlDbType.VarChar, d.Tipo, 10));
            p.Add(Param("@idVersion", SqlDbType.BigInt, d.IdVersion));
            p.Add(Param("@idEstructura", SqlDbType.BigInt, d.IdEstructura));
            p.Add(Param("@registroRaiz", SqlDbType.Int, d.RegistroRaiz));
            p.Add(Param("@claveNodoRaiz", SqlDbType.VarChar, string.IsNullOrEmpty(d.ClaveNodoRaiz) ? null : d.ClaveNodoRaiz, 20));
            p.Add(Param("@profundidadMax", SqlDbType.Int, d.ProfundidadMax));
            p.Add(Param("@soloOperativos", SqlDbType.Bit, d.SoloOperativos));
            p.Add(Param("@clavePuesto", SqlDbType.Int, d.ClavePuesto));
            p.Add(Param("@nombre", SqlDbType.NVarChar, string.IsNullOrEmpty(d.Nombre) ? null : d.Nombre, 150));
            p.Add(Param("@usuario", SqlDbType.VarChar, usuario, 50));
            p.Add(Param("@devolver", SqlDbType.Bit, true));
            p.Add(Param("@simular", SqlDbType.Bit, simular));
        }

        private static void LeerDetalle(SqlDataReader dr, ResultadoDetalle r)
        {
            var enc = Leer(dr);
            r.Encabezado = enc.Count > 0 ? enc[0] : null;
            r.Filas = dr.NextResult() ? Leer(dr) : new List<Fila>();
        }

        /// <summary>Lee el resultado actual completo: una Fila por renglón.</summary>
        private static List<Fila> Leer(SqlDataReader dr)
        {
            var lista = new List<Fila>();
            while (dr.Read())
            {
                var f = new Fila();
                for (int i = 0; i < dr.FieldCount; i++)
                    f[dr.GetName(i)] = dr.IsDBNull(i) ? null : dr.GetValue(i);
                lista.Add(f);
            }
            return lista;
        }
    }
}
