using System;
using System.Configuration;
using System.Data;
using System.Data.SqlClient;

namespace Radar.Data
{
    /// <summary>
    /// Error de negocio que lanzan los SP de RADAR (THROW 50001..50099).
    /// El mensaje ya viene listo para mostrarse al usuario.
    /// </summary>
    public class DisenoException : Exception
    {
        public int Codigo { get; private set; }

        public DisenoException(int codigo, string mensaje, Exception interna)
            : base(mensaje, interna)
        {
            Codigo = codigo;
        }

        /// <summary>50011: la página la tiene otro usuario (RN-11).</summary>
        public bool EsCandado { get { return Codigo == 50011; } }
    }

    /// <summary>
    /// Base de los repositorios: abre la conexión, llama un SP y convierte
    /// los THROW de negocio (>= 50000) en DisenoException.
    /// </summary>
    public abstract class RepositorioBase
    {
        /// <summary>Nombre de la cadena de conexión en Web.config (appSettings "RadarEditor:ConnectionStringName").</summary>
        private static readonly string NombreConexion =
            ConfigurationManager.AppSettings["RadarEditor:ConnectionStringName"] ?? "INT_COMER";

        protected const int TiempoComandoSeg = 60;

        protected readonly string Cadena;

        protected RepositorioBase()
        {
            var cs = ConfigurationManager.ConnectionStrings[NombreConexion];
            if (cs == null)
                throw new ConfigurationErrorsException("No existe la cadena de conexión '" + NombreConexion + "' en Web.config.");
            Cadena = cs.ConnectionString;
        }

        protected RepositorioBase(string cadenaConexion)
        {
            Cadena = cadenaConexion;
        }

        /// <summary>P8: todas las llamadas de este repositorio van dentro de la transacción de la sesión.</summary>
        protected RepositorioBase(SesionBd sesion)
        {
            Sesion = sesion;
            Cadena = sesion.Cadena;
        }

        protected readonly SesionBd Sesion;

        /// <summary>Abre una conexión con transacción (se deshace si no se llama Confirmar).</summary>
        public SesionBd IniciarSesion()
        {
            return new SesionBd(Cadena);
        }

        protected void Ejecutar(string sp, Action<SqlParameterCollection> parametros, Action<SqlDataReader> lector)
        {
            if (Sesion != null) { EjecutarEnSesion(sp, parametros, lector); return; }
            try
            {
                using (var cn = new SqlConnection(Cadena))
                using (var cmd = new SqlCommand(sp, cn))
                {
                    cmd.CommandType = CommandType.StoredProcedure;
                    cmd.CommandTimeout = TiempoComandoSeg;
                    if (parametros != null) parametros(cmd.Parameters);
                    cn.Open();
                    using (var dr = cmd.ExecuteReader())
                    {
                        if (lector != null) lector(dr);
                        // Consume el resto de los resultados para que lleguen los errores
                        // que el SP lance después del primer SELECT.
                        while (dr.NextResult()) { }
                    }
                }
            }
            catch (SqlException ex)
            {
                throw Convertir(ex);
            }
        }

        private void EjecutarEnSesion(string sp, Action<SqlParameterCollection> parametros, Action<SqlDataReader> lector)
        {
            try
            {
                using (var cmd = new SqlCommand(sp, Sesion.Conexion, Sesion.Transaccion))
                {
                    cmd.CommandType = CommandType.StoredProcedure;
                    cmd.CommandTimeout = TiempoComandoSeg;
                    if (parametros != null) parametros(cmd.Parameters);
                    using (var dr = cmd.ExecuteReader())
                    {
                        if (lector != null) lector(dr);
                        while (dr.NextResult()) { }
                    }
                }
            }
            catch (SqlException ex)
            {
                Sesion.Fallo = true;   // con XACT_ABORT el SP ya deshizo la transacción
                throw Convertir(ex);
            }
        }

        protected static Exception Convertir(SqlException ex)
        {
            if (ex.Number >= 50000)
                return new DisenoException(ex.Number, ex.Message, ex);
            return ex;
        }

        protected static SqlParameter Param(string nombre, SqlDbType tipo, object valor, int tamano = 0)
        {
            var p = new SqlParameter(nombre, tipo);
            if (tamano != 0) p.Size = tamano;
            p.Value = valor ?? DBNull.Value;
            return p;
        }

        protected static string Str(IDataRecord r, string c) { object v = r[c]; return v == DBNull.Value ? null : Convert.ToString(v); }
        protected static long Long(IDataRecord r, string c) { return Convert.ToInt64(r[c]); }
        protected static long? LongN(IDataRecord r, string c) { object v = r[c]; return v == DBNull.Value ? (long?)null : Convert.ToInt64(v); }
        protected static int Int(IDataRecord r, string c) { object v = r[c]; return v == DBNull.Value ? 0 : Convert.ToInt32(v); }
        protected static int? IntN(IDataRecord r, string c) { object v = r[c]; return v == DBNull.Value ? (int?)null : Convert.ToInt32(v); }
        protected static bool Bool(IDataRecord r, string c) { object v = r[c]; return v != DBNull.Value && Convert.ToBoolean(v); }
        protected static decimal Dec(IDataRecord r, string c) { object v = r[c]; return v == DBNull.Value ? 0m : Convert.ToDecimal(v); }
        protected static DateTime Fecha(IDataRecord r, string c) { return Convert.ToDateTime(r[c]); }
        protected static DateTime? FechaN(IDataRecord r, string c) { object v = r[c]; return v == DBNull.Value ? (DateTime?)null : Convert.ToDateTime(v); }
    }
}
