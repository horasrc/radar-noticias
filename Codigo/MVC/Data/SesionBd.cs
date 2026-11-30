using System;
using System.Data.SqlClient;

namespace Radar.Data
{
    /// <summary>
    /// P8 · Una conexión con una transacción abierta. Los repositorios creados con
    /// ella ejecutan todo dentro de la misma transacción; si no se llama
    /// <see cref="Confirmar"/>, al hacer Dispose se deshace todo.
    /// Se usa para publicar varios cambios de contenido de golpe (todo o nada).
    /// </summary>
    public sealed class SesionBd : IDisposable
    {
        public string Cadena { get; private set; }
        public SqlConnection Conexion { get; private set; }
        public SqlTransaction Transaccion { get; private set; }

        /// <summary>Un SP falló dentro de la sesión (la transacción puede estar deshecha).</summary>
        public bool Fallo { get; internal set; }

        private bool _confirmada;

        internal SesionBd(string cadena)
        {
            Cadena = cadena;
            Conexion = new SqlConnection(cadena);
            Conexion.Open();
            Transaccion = Conexion.BeginTransaction();
        }

        public void Confirmar()
        {
            Transaccion.Commit();
            _confirmada = true;
        }

        public void Dispose()
        {
            try
            {
                if (!_confirmada && Transaccion != null && Transaccion.Connection != null) Transaccion.Rollback();
            }
            catch (InvalidOperationException) { }   // el SP ya la había deshecho
            catch (SqlException) { }
            if (Transaccion != null) Transaccion.Dispose();
            if (Conexion != null) Conexion.Dispose();
        }
    }
}
