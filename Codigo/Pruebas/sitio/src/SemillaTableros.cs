using System;
using System.Collections.Generic;
using System.Configuration;
using System.Data.SqlClient;
using System.Diagnostics;
using System.Globalization;
using System.Linq;
using Solution_Radar.DataAccess.CapturasDinamicas;
using Solution_Radar.Models.ModuloDinamico;

namespace SitioPrueba
{
    /// <summary>
    /// SOLO sitio de prueba (Requisitos_Radar): encuestas de ejemplo para los tableros de /radar/home.
    ///   - "Ventas cantadas"  (campo llave: folio)   → vista "Ventas cantadas"  (mock de las capturas 1, 3 a 5)
    ///   - "Gestión de citas" (campo llave: cliente) → vista "Mi gestión de citas" (captura 9)
    ///   - "Seguimiento de visitas a clientes" (ya existe) → vista "Mis oportunidades" (captura 8): se le agregan visitas
    /// Con capturas del Gerente Plaza (99999999) y de su equipo de la sucursal Nuevo León, repartidas en las últimas
    /// cinco semanas. Se ejecuta al iniciar el sitio si CapturaDinamica:CargarDatosPrueba = true y no existen.
    /// Al final liga las vistas y noticias de semilla-home.sql con las encuestas (por nombre).
    /// </summary>
    public static class SemillaTableros
    {
        private const string Ventas = "Ventas cantadas";
        private const string Citas = "Gestión de citas";
        private const string Visitas = "Seguimiento de visitas a clientes";

        private static readonly UsuarioToken Admin = new UsuarioToken { NumEmpleado = "00000000", NombreEmpleado = "Administrador Portal" };

        private static readonly UsuarioToken[] Personas =
        {
            new UsuarioToken { NumEmpleado = "99999999", NombreEmpleado = "Gerente Plaza", Puesto = "Gerente de Plaza" },
            new UsuarioToken { NumEmpleado = "55555556", NombreEmpleado = "Pedro Ramírez", Puesto = "Ej Premier" },
            new UsuarioToken { NumEmpleado = "55555557", NombreEmpleado = "Pablo Gómez", Puesto = "Ej One" },
            new UsuarioToken { NumEmpleado = "55555558", NombreEmpleado = "Leticia Hernández", Puesto = "Ej Jr" }
        };

        public static void Asegurar()
        {
            if (!string.Equals(ConfigurationManager.AppSettings["CapturaDinamica:CargarDatosPrueba"], "true", StringComparison.OrdinalIgnoreCase)) return;
            string nombre = ConfigurationManager.AppSettings["CapturaDinamica:NombreConexion"];
            var cs = ConfigurationManager.ConnectionStrings[string.IsNullOrWhiteSpace(nombre) ? "CapturaDinamica" : nombre];
            if (cs == null) return;
            try
            {
                var repo = new CapturaDinamicaRepositorioSql(cs.ConnectionString);
                repo.AsegurarDatosDePrueba();            // primero las 5 encuestas del módulo (solo si la base está vacía)
                var existentes = repo.ListarEncuestas();
                var rnd = new Random(2026);

                if (!existentes.Any(e => e.Nombre == Ventas)) CrearVentas(repo, cs.ConnectionString, rnd);
                if (!existentes.Any(e => e.Nombre == Citas)) CrearCitas(repo, cs.ConnectionString, rnd);
                var visitas = existentes.FirstOrDefault(e => e.Nombre == Visitas);
                if (visitas != null) AgregarVisitas(repo, cs.ConnectionString, visitas.IdEncuesta, rnd);

                Ligar(cs.ConnectionString);
            }
            catch (Exception ex)
            {
                Trace.TraceError("Sitio de prueba: no se pudieron sembrar las encuestas de los tableros: " + ex);
            }
        }

        // ------------------------------------------------------------------

        private static void CrearVentas(ICapturaDinamicaRepositorio repo, string cadena, Random rnd)
        {
            var e = repo.CrearEncuesta(Ventas, "Registra tus ventas del día: KPI, folio, cuenta o póliza y monto.", Admin);
            var kpis = new[] { "Adq. de Clientes (#)", "CSG ($)", "TDC (#)", "Seguros ($)", "Cotizaciones", "Portabilidad (#)", "Ahorro Flexible" };
            e.Preguntas = new List<Pregunta>
            {
                P("v1", 1, CatalogoCapturaDinamica.TipoDesplegable, "KPI", true, p => p.Opciones = Ops("v1", kpis)),
                P("v2", 2, CatalogoCapturaDinamica.TipoTexto, "Núm. de folio", true, p => { p.EsLlave = true; p.MaxCaracteres = 20; }),
                P("v3", 3, CatalogoCapturaDinamica.TipoTexto, "# Cuenta", false, p => p.MaxCaracteres = 20),
                P("v4", 4, CatalogoCapturaDinamica.TipoTexto, "# Póliza", false, p => p.MaxCaracteres = 20),
                P("v5", 5, CatalogoCapturaDinamica.TipoNumero, "Monto", false, p => { p.ValorMinimo = 0; p.PermitirDecimales = true; }),
                P("v6", 6, CatalogoCapturaDinamica.TipoTexto, "Comentario opcional (#Folio, # Cuentas, # Póliza)", false, p => { p.TextoLargo = true; p.MaxCaracteres = 500; })
            };
            e.Publicacion = Publicacion("¡Venta registrada! Ya cuenta en tu tablero.");
            var pub = Publicar(repo, e);

            repo.GuardarConfiguracionGrid(Grid(pub.IdEncuesta, new[] { "v1", "KPI" }, new[] { "v2", "Folio" }, new[] { "v5", "Monto" }, new[] { "v3", "Cuenta" }, new[] { "v4", "Póliza" }), Admin);

            int folio = 10240;
            // Gerente: captura todos los días hábiles recientes (racha); el equipo con distintos ritmos
            var ritmo = new Dictionary<string, int[]>
            {
                { "99999999", new[] { 0, 1, 2, 3, 4, 5, 6, 8, 9, 11, 13, 15, 16, 20, 23, 27, 30 } },
                { "55555556", new[] { 6, 7, 8, 9, 12, 14, 16, 21, 22, 28 } },
                { "55555557", new[] { 13, 15, 19, 26, 29, 33 } },
                { "55555558", new[] { 0, 1, 2, 5, 6, 7, 8, 9, 12, 13, 14, 15, 16, 19, 20 } }
            };
            foreach (var u in Personas)
            {
                foreach (int atras in ritmo[u.NumEmpleado])
                {
                    var dia = HabilAtras(atras);
                    int n = 1 + rnd.Next(2);
                    for (int k = 0; k < n; k++)
                    {
                        int kpi = Math.Min(rnd.Next(kpis.Length), rnd.Next(kpis.Length));
                        var r = new List<RespuestaPregunta>
                        {
                            new RespuestaPregunta { ClavePregunta = "v1", ClaveOpcion = "v1o" + (kpi + 1) },
                            new RespuestaPregunta { ClavePregunta = "v2", ValorTexto = "F-" + (folio++) }
                        };
                        if (kpi == 3) r.Add(new RespuestaPregunta { ClavePregunta = "v4", ValorTexto = "POL-" + rnd.Next(100000, 999999) });
                        else r.Add(new RespuestaPregunta { ClavePregunta = "v3", ValorTexto = rnd.Next(10000000, 99999999).ToString(CultureInfo.InvariantCulture) });
                        decimal monto = kpi == 0 || kpi == 4 ? 0 : Math.Round((decimal)(5000 + rnd.Next(0, 60) * 5000), 0);
                        if (monto > 0) r.Add(new RespuestaPregunta { ClavePregunta = "v5", ValorNumero = monto });
                        Guardar(repo, cadena, pub, u, r, dia.AddHours(9 + rnd.Next(9)).AddMinutes(rnd.Next(60)));
                    }
                }
            }
        }

        private static void CrearCitas(ICapturaDinamicaRepositorio repo, string cadena, Random rnd)
        {
            var e = repo.CrearEncuesta(Citas, "Captura y gestión de actividad comercial: citas con clientes y su resultado.", Admin);
            var productos = new[] { "Revolvente TDC WE", "Ahorros Plazo", "Adq. Clientes UPG One", "Seguro de vida" };
            var tipos = new[] { "Domicilio", "Sucursal", "Cita integral", "Llamada" };
            var estatus = new[] { "Cita", "Venta", "Sin venta" };
            e.Preguntas = new List<Pregunta>
            {
                P("c1", 1, CatalogoCapturaDinamica.TipoTexto, "Número de cliente", true, p => { p.EsLlave = true; p.MaxCaracteres = 12; }),
                P("c2", 2, CatalogoCapturaDinamica.TipoTexto, "Nombre del cliente", true, p => p.MaxCaracteres = 120),
                P("c3", 3, CatalogoCapturaDinamica.TipoUnica, "Tipo de cita", true, p => p.Opciones = Ops("c3", tipos)),
                P("c4", 4, CatalogoCapturaDinamica.TipoSiNo, "¿Es referencia?", false, p => p.Opciones = Ops("c4", "Sí", "No")),
                P("c5", 5, CatalogoCapturaDinamica.TipoSiNo, "¿Con acompañamiento?", false, p => p.Opciones = Ops("c5", "Sí", "No")),
                P("c6", 6, CatalogoCapturaDinamica.TipoDesplegable, "Producto", true, p => p.Opciones = Ops("c6", productos)),
                P("c7", 7, CatalogoCapturaDinamica.TipoNumero, "Monto", false, p => { p.ValorMinimo = 0; }),
                P("c8", 8, CatalogoCapturaDinamica.TipoUnica, "Estatus", true, p => p.Opciones = Ops("c8", estatus)),
                P("c9", 9, CatalogoCapturaDinamica.TipoFecha, "Fecha de la cita", false, p => { p.PermitirCalendario = true; })
            };
            e.Publicacion = Publicacion("Cita registrada.");
            var pub = Publicar(repo, e);
            repo.GuardarConfiguracionGrid(Grid(pub.IdEncuesta, new[] { "c1", "Num Cte" }, new[] { "c2", "Nombre del cliente" }, new[] { "c3", "Tipo de cita" },
                new[] { "c4", "Referencia" }, new[] { "c5", "Acompañamiento" }, new[] { "c6", "Producto" }, new[] { "c7", "Monto" }, new[] { "c8", "Estatus" }), Admin);

            var nombres = new[] { "Roberto Fernández", "Verónica Saldívar", "María González", "Raúl Domínguez", "Ana Torres", "Luis Ortega", "Carmen Ruiz", "Jorge Salas" };
            int cliente = 123400;
            foreach (var u in Personas)
            {
                int total = u.NumEmpleado == "99999999" ? 12 : 6 + rnd.Next(6);
                for (int i = 0; i < total; i++)
                {
                    var dia = HabilAtras(rnd.Next(25));
                    int est = rnd.Next(estatus.Length);
                    var r = new List<RespuestaPregunta>
                    {
                        new RespuestaPregunta { ClavePregunta = "c1", ValorTexto = (cliente++).ToString(CultureInfo.InvariantCulture) },
                        new RespuestaPregunta { ClavePregunta = "c2", ValorTexto = nombres[rnd.Next(nombres.Length)] },
                        new RespuestaPregunta { ClavePregunta = "c3", ClaveOpcion = "c3o" + (1 + rnd.Next(tipos.Length)) },
                        new RespuestaPregunta { ClavePregunta = "c4", ClaveOpcion = "c4o" + (1 + rnd.Next(2)) },
                        new RespuestaPregunta { ClavePregunta = "c5", ClaveOpcion = "c5o" + (1 + rnd.Next(2)) },
                        new RespuestaPregunta { ClavePregunta = "c6", ClaveOpcion = "c6o" + (1 + rnd.Next(productos.Length)) },
                        new RespuestaPregunta { ClavePregunta = "c8", ClaveOpcion = "c8o" + (est + 1) },
                        new RespuestaPregunta { ClavePregunta = "c9", ValorFecha = dia.AddDays(rnd.Next(1, 10)).ToString("yyyy-MM-dd", CultureInfo.InvariantCulture) }
                    };
                    if (est == 1) r.Add(new RespuestaPregunta { ClavePregunta = "c7", ValorNumero = 25000 * (1 + rnd.Next(12)) });
                    Guardar(repo, cadena, pub, u, r, dia.AddHours(9 + rnd.Next(9)).AddMinutes(rnd.Next(60)));
                }
            }
        }

        /// <summary>Visitas del gerente y su equipo en la encuesta de seguimiento (una vez: marca en el comentario).</summary>
        private static void AgregarVisitas(ICapturaDinamicaRepositorio repo, string cadena, int idEncuesta, Random rnd)
        {
            using (var cn = new SqlConnection(cadena))
            using (var cmd = new SqlCommand(@"SELECT COUNT(*) FROM portal.capturadinamica_tp_respuestaencuesta r
                     JOIN portal.capturadinamica_tp_encuestaversion v ON v.IdVersion = r.IdVersion
                     WHERE v.IdEncuesta = @e AND r.NumEmpleado = '99999999'", cn))
            {
                cmd.Parameters.AddWithValue("@e", idEncuesta);
                cn.Open();
                if ((int)cmd.ExecuteScalar() > 0) return;
            }
            var cap = repo.ObtenerCaptura(idEncuesta, Personas[0]);
            if (cap == null || !cap.PuedeResponder) return;
            var pub = cap.Encuesta;
            var comentarios = new[] { "Interesado en tarjeta, pide más información.", "Revisar tasa de inversión.", "Agendar con su esposa.", "Pidió llamada la próxima semana." };
            int cliente = 2100;
            foreach (var u in Personas)
            {
                int total = u.NumEmpleado == "99999999" ? 9 : 4 + rnd.Next(5);
                for (int i = 0; i < total; i++)
                {
                    var dia = HabilAtras(rnd.Next(20));
                    var r = new List<RespuestaPregunta>
                    {
                        new RespuestaPregunta { ClavePregunta = "k1", ValorTexto = "CLI-" + (cliente++) },
                        new RespuestaPregunta { ClavePregunta = "k2", ClaveOpcion = "k2o" + (1 + rnd.Next(4)) },
                        new RespuestaPregunta { ClavePregunta = "k3", ClaveOpcion = "k3o" + (1 + rnd.Next(4)) },
                        new RespuestaPregunta { ClavePregunta = "k4", ValorFecha = dia.AddDays(3 + rnd.Next(10)).ToString("yyyy-MM-dd", CultureInfo.InvariantCulture) },
                        new RespuestaPregunta { ClavePregunta = "k5", ValorTexto = comentarios[rnd.Next(comentarios.Length)] }
                    };
                    Guardar(repo, cadena, pub, u, r, dia.AddHours(9 + rnd.Next(9)).AddMinutes(rnd.Next(60)));
                }
            }
        }

        /// <summary>Vistas TABLERO y noticias de semilla-home.sql → encuestas (por nombre).</summary>
        private static void Ligar(string cadena)
        {
            const string sql = @"
DECLARE @ventas INT = (SELECT MIN(IdEncuesta) FROM portal.capturadinamica_tp_encuesta WHERE Nombre = N'Ventas cantadas');
DECLARE @citas INT = (SELECT MIN(IdEncuesta) FROM portal.capturadinamica_tp_encuesta WHERE Nombre = N'Gestión de citas');
DECLARE @visitas INT = (SELECT MIN(IdEncuesta) FROM portal.capturadinamica_tp_encuesta WHERE Nombre = N'Seguimiento de visitas a clientes');
IF OBJECT_ID(N'PORTAL.RADAR_TC_VISTA', N'U') IS NOT NULL AND COL_LENGTH(N'PORTAL.RADAR_TC_VISTA', N'IdEncuesta') IS NOT NULL
BEGIN
    UPDATE PORTAL.RADAR_TC_VISTA SET IdEncuesta = @ventas  WHERE nombre_vista = N'Ventas cantadas'     AND ISNULL(IdEncuesta, -1) <> ISNULL(@ventas, -1);
    UPDATE PORTAL.RADAR_TC_VISTA SET IdEncuesta = @citas   WHERE nombre_vista = N'Mi gestión de citas' AND ISNULL(IdEncuesta, -1) <> ISNULL(@citas, -1);
    UPDATE PORTAL.RADAR_TC_VISTA SET IdEncuesta = @visitas WHERE nombre_vista = N'Mis oportunidades'   AND ISNULL(IdEncuesta, -1) <> ISNULL(@visitas, -1);
    UPDATE PORTAL.RADAR_TC_NOTICIA SET IdEncuesta = @ventas WHERE usr_crea = 'semilla-home' AND val1 IN (N'Mis Cantadas', N'Encuesta + vista') AND ISNULL(IdEncuesta, -1) <> ISNULL(@ventas, -1);
    UPDATE PORTAL.RADAR_TC_NOTICIA SET IdEncuesta = @ventas WHERE id_noticia = 18 AND usr_act = 'semilla-home' AND ISNULL(IdEncuesta, -1) <> ISNULL(@ventas, -1);
    UPDATE PORTAL.RADAR_TC_NOTICIA SET IdEncuesta = @citas  WHERE usr_crea = 'semilla-home' AND val1 = N'Encuesta' AND ISNULL(IdEncuesta, -1) <> ISNULL(@citas, -1);
    UPDATE PORTAL.RADAR_TC_NOTICIA SET accion_persona = CONCAT('../CapturasDinamicas/CapturaParcial/', @citas)
     WHERE usr_crea = 'semilla-home' AND val1 = N'Vista parcial' AND @citas IS NOT NULL;
END;";
            using (var cn = new SqlConnection(cadena))
            using (var cmd = new SqlCommand(sql, cn))
            {
                cn.Open();
                cmd.ExecuteNonQuery();
            }
        }

        // ------------------------------------------------------------------

        private static EncuestaEditor Publicar(ICapturaDinamicaRepositorio repo, EncuestaEditor e)
        {
            var r = repo.Publicar(e, Admin);
            if (!r.Exito) throw new InvalidOperationException("No se pudo publicar " + e.Nombre + ": " + r.Mensaje);
            return (EncuestaEditor)r.Datos;
        }

        private static void Guardar(ICapturaDinamicaRepositorio repo, string cadena, EncuestaEditor pub, UsuarioToken u,
                                    List<RespuestaPregunta> respuestas, DateTime fecha)
        {
            var r = repo.GuardarRespuesta(new RespuestaEncuesta { IdEncuesta = pub.IdEncuesta, IdVersion = pub.IdVersion, Respuestas = respuestas }, u);
            if (!r.Exito) throw new InvalidOperationException("No se pudo guardar una respuesta de " + pub.Nombre + ": " + r.Mensaje);
            long id = Convert.ToInt64(r.Datos, CultureInfo.InvariantCulture);
            using (var cn = new SqlConnection(cadena))
            using (var cmd = new SqlCommand("UPDATE portal.capturadinamica_tp_respuestaencuesta SET FechaRespuesta = @f WHERE IdRespuesta = @id", cn))
            {
                cmd.Parameters.AddWithValue("@f", fecha > DateTime.Now ? DateTime.Now.AddMinutes(-5) : fecha);
                cmd.Parameters.AddWithValue("@id", id);
                cn.Open();
                cmd.ExecuteNonQuery();
            }
        }

        private static PublicacionConfig Publicacion(string mensajeFinal)
        {
            return new PublicacionConfig
            {
                FechaInicio = DateTime.Today.AddDays(-60).ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
                FechaCierre = null,
                RespuestaUnica = false,
                Anonima = false,
                RequiereAutenticacion = true,
                MensajeFinal = mensajeFinal
            };
        }

        private static ConfiguracionGrid Grid(int idEncuesta, params string[][] columnas)
        {
            var cfg = new ConfiguracionGrid { IdEncuesta = idEncuesta };
            for (int i = 0; i < columnas.Length; i++)
                cfg.Preguntas.Add(new ConfiguracionPreguntaGrid { ClavePregunta = columnas[i][0], Encabezado = columnas[i][1], MostrarEnGrid = true, Orden = i + 1 });
            return cfg;
        }

        /// <summary>El día hábil (lunes a viernes) que está "n" días hábiles antes de hoy (0 = hoy o el último hábil).</summary>
        private static DateTime HabilAtras(int n)
        {
            var d = DateTime.Today;
            while (d.DayOfWeek == DayOfWeek.Saturday || d.DayOfWeek == DayOfWeek.Sunday) d = d.AddDays(-1);
            while (n > 0)
            {
                d = d.AddDays(-1);
                if (d.DayOfWeek != DayOfWeek.Saturday && d.DayOfWeek != DayOfWeek.Sunday) n--;
            }
            return d;
        }

        private static Pregunta P(string clave, int orden, string tipo, string texto, bool obligatoria, Action<Pregunta> config)
        {
            var p = new Pregunta { Clave = clave, Orden = orden, Tipo = tipo, Texto = texto, Obligatoria = obligatoria };
            config?.Invoke(p);
            return p;
        }

        private static List<OpcionPregunta> Ops(string prefijo, params string[] textos)
        {
            var lista = new List<OpcionPregunta>();
            for (int i = 0; i < textos.Length; i++) lista.Add(new OpcionPregunta { Clave = prefijo + "o" + (i + 1), Texto = textos[i] });
            return lista;
        }
    }
}
