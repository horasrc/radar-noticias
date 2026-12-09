using System;
using System.Collections.Generic;
using System.Configuration;
using System.Globalization;
using System.Linq;
using System.Web;
using Radar.Models.Home;
using Solution_Radar.DataAccess.CapturasDinamicas;
using Solution_Radar.Models.ModuloDinamico;

namespace Radar.Servicios
{
    /// <summary>
    /// Tablero de una encuesta del módulo Captura Dinámica (vista TABLERO de /radar/home).
    /// Todo se calcula con las capturas de la encuesta (de todas sus versiones); con campo llave
    /// cuenta solo la última captura de cada valor (ej. un folio de venta editado cuenta una vez).
    ///
    ///  1 CONTEOS  total, en el mes, en la semana y hoy (con la suma de la primera columna numérica).
    ///  2 PERIODO  semana elegida (la actual por omisión), % de días hábiles con captura y racha.
    ///  3 FILTROS  salen del indicador elegido: una opción por respuesta de cada pregunta de opciones
    ///             que se muestra en el grid, y "≥ umbral" para las numéricas (parámetro de la sección,
    ///             ej. "umbral=100000").
    ///  4 GRID     las capturas con las columnas de "Grid y datos sensibles" de la encuesta (el
    ///             enmascarado lo hace el módulo según el perfil). Un jefe ve además su equipo:
    ///             un renglón por persona con su avance, o las capturas de una persona.
    ///  5 DETALLE  lo arma la página: la captura de la encuesta (nueva, o la del renglón elegido).
    /// </summary>
    public class TableroServicio
    {
        public const int MaxFilas = 200;
        private const decimal UmbralPredeterminado = 100000m;
        private static readonly CultureInfo Es = new CultureInfo("es-MX");

        private readonly ICapturaDinamicaRepositorio _encuestas;

        public TableroServicio() : this(CrearRepositorioEncuestas()) { }

        public TableroServicio(ICapturaDinamicaRepositorio encuestas)
        {
            _encuestas = encuestas;
        }

        /// <summary>El mismo repositorio que elige CapturasDinamicasController (appSetting CapturaDinamica:NombreConexion).</summary>
        public static ICapturaDinamicaRepositorio CrearRepositorioEncuestas()
        {
            string nombre = ConfigurationManager.AppSettings["CapturaDinamica:NombreConexion"];
            if (string.IsNullOrWhiteSpace(nombre)) nombre = "CapturaDinamica";
            var cs = ConfigurationManager.ConnectionStrings[nombre];
            if (cs != null && !string.IsNullOrWhiteSpace(cs.ConnectionString))
                return new CapturaDinamicaRepositorioSql(cs.ConnectionString);
            return new CapturaDinamicaRepositorioMock();
        }

        public TableroDatos Calcular(VistaHome vista, SeccionesTablero secciones, PersonaHome persona, string registro,
                                     TableroPeticion pet, HttpContextBase http)
        {
            if (vista == null || !vista.IdEncuesta.HasValue) throw new InvalidOperationException("La vista no es un tablero.");
            int idEncuesta = vista.IdEncuesta.Value;
            pet = pet ?? new TableroPeticion();

            var encuesta = _encuestas.ObtenerEncuesta(idEncuesta, null);
            if (encuesta == null) throw new InvalidOperationException("No se encontró la encuesta " + idEncuesta + " del tablero.");

            var token = new UsuarioToken
            {
                NumEmpleado = registro,
                NombreEmpleado = persona != null ? persona.Nombre : null,
                Puesto = persona != null ? persona.NombrePuesto : null
            };
            var captura = _encuestas.ObtenerCaptura(idEncuesta, token);
            string perfil = CapturaDinamicaPerfil.Obtener(http, token);
            var versiones = _encuestas.ObtenerRespuestasTodasVersiones(idEncuesta);
            var grid = CapturaDinamicaGridServicio.Construir(encuesta, versiones, _encuestas.ObtenerConfiguracionGrid(idEncuesta), perfil, null, 0);

            // Respuesta original y definición de su versión (para valores reales y la llave)
            var origen = new Dictionary<int, KeyValuePair<RespuestaEncuesta, EncuestaEditor>>();
            foreach (var v in versiones ?? new List<DatosExportacion>())
                foreach (var r in v.Respuestas ?? new List<RespuestaEncuesta>())
                    origen[r.IdRespuesta] = new KeyValuePair<RespuestaEncuesta, EncuestaEditor>(r, v.Definicion);

            var llave = CampoLlave.Obtener(encuesta);
            var datos = new TableroDatos
            {
                IdVista = vista.IdVista,
                IdEncuesta = idEncuesta,
                NombreEncuesta = encuesta.Nombre,
                PuedeCapturar = captura != null && captura.PuedeResponder,
                ConCampoLlave = llave != null,
                TextoCampoLlave = llave != null ? llave.Texto : null
            };

            // ---------------- Quién: yo, mi equipo o alguien de mi equipo ----------------
            var equipo = persona != null ? persona.Equipo : new List<MiembroEquipo>();
            datos.Equipo = equipo;
            datos.TieneEquipo = equipo.Count > 0;
            var miembro = string.IsNullOrEmpty(pet.Ejecutivo) ? null : equipo.FirstOrDefault(m => m.Registro == pet.Ejecutivo);
            datos.Modo = datos.TieneEquipo && (pet.Modo == "equipo" || miembro != null) ? "equipo" : "mios";
            datos.Ejecutivo = miembro != null ? miembro.Registro : null;
            datos.NombreEjecutivo = miembro != null ? miembro.Nombre : null;

            HashSet<string> alcance;
            if (miembro != null) alcance = new HashSet<string> { miembro.Registro };
            else if (datos.Modo == "equipo") alcance = new HashSet<string>(equipo.Select(m => m.Registro));
            else alcance = new HashSet<string> { registro };

            var filas = new List<Captura>();
            foreach (var f in grid.Filas)
            {
                DateTime fecha;
                if (!DateTime.TryParseExact(f.FechaRespuesta, new[] { "yyyy-MM-dd HH:mm", "yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd" },
                        CultureInfo.InvariantCulture, DateTimeStyles.None, out fecha)) continue;
                string quien = f.NumEmpleado ?? "";
                filas.Add(new Captura { Fila = f, Fecha = fecha, Registro = quien });
            }
            var mias = filas.Where(c => alcance.Contains(c.Registro)).ToList();

            // ---------------- 2 · Periodo ----------------
            DateTime hoy = DateTime.Today;
            DateTime lunes = Lunes(hoy);
            DateTime elegida;
            if (!string.IsNullOrEmpty(pet.Semana) &&
                DateTime.TryParseExact(pet.Semana, "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out elegida))
                lunes = Lunes(elegida);
            if (lunes > Lunes(hoy)) lunes = Lunes(hoy);
            DateTime domingo = lunes.AddDays(6);
            DateTime dia = hoy <= domingo ? hoy : domingo;       // "hoy" o el último día de la semana elegida

            datos.Periodo = Periodo(lunes, dia, hoy, mias);

            // ---------------- 1 · Conteos ----------------
            var numerica = grid.Columnas.FirstOrDefault(c => c.Tipo == CatalogoCapturaDinamica.TipoNumero && !c.Enmascarada);
            Func<IEnumerable<Captura>, string> suma = cs =>
            {
                if (numerica == null) return null;
                decimal t = 0; bool alguno = false;
                foreach (var c in cs)
                {
                    decimal? n = Numero(origen, c.Fila.IdRespuesta, numerica.Clave);
                    if (n.HasValue) { t += n.Value; alguno = true; }
                }
                return alguno ? numerica.Encabezado + ": " + t.ToString("#,0.##", Es) : null;
            };
            var periodos = new[]
            {
                new { Clave = "total", Titulo = "Total", Icono = "bi bi-collection", Filtro = (Func<Captura, bool>)(c => true) },
                new { Clave = "mes", Titulo = "En el mes", Icono = "bi bi-calendar3", Filtro = (Func<Captura, bool>)(c => c.Fecha.Year == dia.Year && c.Fecha.Month == dia.Month) },
                new { Clave = "semana", Titulo = "En la semana", Icono = "bi bi-calendar-week", Filtro = (Func<Captura, bool>)(c => c.Fecha.Date >= lunes && c.Fecha.Date <= domingo) },
                new { Clave = "hoy", Titulo = dia == hoy ? "Hoy" : dia.ToString("dddd d", Es), Icono = "bi bi-calendar-day", Filtro = (Func<Captura, bool>)(c => c.Fecha.Date == dia) }
            };
            foreach (var p in periodos)
            {
                var cs = mias.Where(p.Filtro).ToList();
                datos.Conteos.Add(new TableroConteo { Clave = p.Clave, Titulo = Mayuscula(p.Titulo), Icono = p.Icono, Valor = cs.Count, Suma = suma(cs) });
            }
            datos.Kpi = periodos.Any(p => p.Clave == pet.Kpi) ? pet.Kpi : "semana";
            var filtroKpi = periodos.First(p => p.Clave == datos.Kpi).Filtro;
            var base_ = mias.Where(filtroKpi).ToList();

            // ---------------- 3 · Filtros ----------------
            decimal umbral = Umbral(secciones != null ? secciones.ParametroFiltros : null);
            datos.Filtros.Add(new TableroFiltro { Clave = "", Grupo = "", Texto = "Todas", Cantidad = base_.Count });
            foreach (var c in grid.Columnas.Where(c => !c.Enmascarada))
            {
                if (c.Tipo == CatalogoCapturaDinamica.TipoNumero)
                {
                    int n = base_.Count(x => (Numero(origen, x.Fila.IdRespuesta, c.Clave) ?? decimal.MinValue) >= umbral);
                    if (n > 0)
                        datos.Filtros.Add(new TableroFiltro
                        {
                            Clave = "n|" + c.Clave + "|" + umbral.ToString(CultureInfo.InvariantCulture),
                            Grupo = c.Encabezado,
                            Texto = c.Encabezado + " ≥ " + umbral.ToString("#,0.##", Es),
                            Cantidad = n
                        });
                    continue;
                }
                if (!EsDeOpciones(c.Tipo)) continue;
                var conteo = new Dictionary<string, int>(StringComparer.OrdinalIgnoreCase);
                foreach (var x in base_)
                    foreach (var t in Opciones(x.Fila, c.Clave))
                        conteo[t] = (conteo.ContainsKey(t) ? conteo[t] : 0) + 1;
                foreach (var kv in conteo.OrderByDescending(k => k.Value).ThenBy(k => k.Key))
                    datos.Filtros.Add(new TableroFiltro { Clave = "o|" + c.Clave + "|" + kv.Key, Grupo = c.Encabezado, Texto = kv.Key, Cantidad = kv.Value });
            }
            datos.Filtro = datos.Filtros.Any(f => f.Clave == (pet.Filtro ?? "")) ? (pet.Filtro ?? "") : "";
            var filtradas = base_.Where(x => CumpleFiltro(x, datos.Filtro, origen)).OrderByDescending(x => x.Fecha).ThenByDescending(x => x.Fila.IdRespuesta).ToList();

            // ---------------- 4 · Grid ----------------
            if (datos.Modo == "equipo" && miembro == null && datos.Filtro == "")
            {
                datos.Grid = GridEquipo(equipo, filas, lunes, domingo, dia, hoy, filtroKpi);
            }
            else
            {
                var g = new TableroGrid { Tipo = "capturas", Total = filtradas.Count };
                g.Columnas.Add(new TableroColumna { Clave = "_fecha", Encabezado = "Fecha", Tipo = "fecha" });
                if (datos.Modo == "equipo") g.Columnas.Add(new TableroColumna { Clave = "_quien", Encabezado = "Ejecutivo", Tipo = "texto" });
                foreach (var c in grid.Columnas) g.Columnas.Add(new TableroColumna { Clave = c.Clave, Encabezado = c.Encabezado, Tipo = c.Tipo });

                var nombres = equipo.ToDictionary(m => m.Registro, m => m.Nombre);
                foreach (var x in filtradas.Take(MaxFilas))
                {
                    var fila = new TableroFila { IdRespuesta = x.Fila.IdRespuesta, Registro = x.Registro, Propia = x.Registro == registro };
                    fila.Valores["_fecha"] = x.Fecha.ToString("dd/MM/yyyy HH:mm", Es);
                    if (datos.Modo == "equipo")
                        fila.Valores["_quien"] = nombres.ContainsKey(x.Registro) ? nombres[x.Registro] : (x.Fila.NombreEmpleado ?? x.Registro);
                    foreach (var c in grid.Columnas)
                    {
                        string val;
                        fila.Valores[c.Clave] = x.Fila.Valores.TryGetValue(c.Clave, out val) ? val : null;
                    }
                    // La llave real solo viaja en las capturas propias (son las que se pueden editar)
                    if (llave != null && fila.Propia) fila.Llave = LlaveReal(origen, x.Fila.IdRespuesta, llave.Clave);
                    g.Filas.Add(fila);
                }
                datos.Grid = g;
            }
            return datos;
        }

        // ------------------------------------------------------------------

        private class Captura
        {
            public FilaGrid Fila;
            public DateTime Fecha;
            public string Registro;
        }

        private static TableroPeriodo Periodo(DateTime lunes, DateTime dia, DateTime hoy, List<Captura> capturas)
        {
            var p = new TableroPeriodo
            {
                Semana = lunes.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
                Etiqueta = EtiquetaSemana(lunes),
                EsActual = lunes == Lunes(hoy)
            };
            for (int i = 0; i < 12; i++)
            {
                var l = Lunes(hoy).AddDays(-7 * i);
                p.Semanas.Add(new TableroSemana { Lunes = l.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture), Etiqueta = (i == 0 ? "Semana actual · " : "") + EtiquetaSemana(l) });
            }
            var dias = new HashSet<DateTime>(capturas.Select(c => c.Fecha.Date));
            int habiles, conCaptura;
            Avance(lunes, dia, dias, out habiles, out conCaptura);
            p.DiasHabiles = habiles;
            p.DiasConCaptura = conCaptura;
            p.PorcentajeCaptura = habiles == 0 ? 0 : Math.Round(100m * conCaptura / habiles, 1);
            p.Racha = Racha(dia, hoy, dias);
            p.TextoRacha = TextoRacha(p.Racha);
            return p;
        }

        private static TableroGrid GridEquipo(List<MiembroEquipo> equipo, List<Captura> todas, DateTime lunes, DateTime domingo,
                                              DateTime dia, DateTime hoy, Func<Captura, bool> filtroKpi)
        {
            var g = new TableroGrid { Tipo = "equipo", Total = equipo.Count };
            g.Columnas.Add(new TableroColumna { Clave = "nombre", Encabezado = "Ejecutivo", Tipo = "texto" });
            g.Columnas.Add(new TableroColumna { Clave = "puesto", Encabezado = "Puesto", Tipo = "texto" });
            g.Columnas.Add(new TableroColumna { Clave = "kpi", Encabezado = "Capturas", Tipo = "numero" });
            g.Columnas.Add(new TableroColumna { Clave = "semana", Encabezado = "En la semana", Tipo = "numero" });
            g.Columnas.Add(new TableroColumna { Clave = "hoy", Encabezado = dia == hoy ? "Hoy" : "Último día", Tipo = "numero" });
            g.Columnas.Add(new TableroColumna { Clave = "avance", Encabezado = "% captura semana", Tipo = "estatus" });
            g.Columnas.Add(new TableroColumna { Clave = "capturo", Encabezado = "Captura semana", Tipo = "sino" });
            g.Columnas.Add(new TableroColumna { Clave = "racha", Encabezado = "Racha", Tipo = "racha" });

            foreach (var m in equipo)
            {
                var suyas = todas.Where(c => c.Registro == m.Registro).ToList();
                var dias = new HashSet<DateTime>(suyas.Select(c => c.Fecha.Date));
                int habiles, conCaptura;
                Avance(lunes, dia, dias, out habiles, out conCaptura);
                int semana = suyas.Count(c => c.Fecha.Date >= lunes && c.Fecha.Date <= domingo);
                int racha = Racha(dia, hoy, dias);
                decimal pct = habiles == 0 ? 0 : Math.Round(100m * conCaptura / habiles, 0);

                var f = new TableroFila { Registro = m.Registro };
                f.Valores["nombre"] = m.Nombre;
                f.Valores["puesto"] = m.NombrePuesto;
                f.Valores["kpi"] = suyas.Count(filtroKpi).ToString(CultureInfo.InvariantCulture);
                f.Valores["semana"] = semana.ToString(CultureInfo.InvariantCulture);
                f.Valores["hoy"] = suyas.Count(c => c.Fecha.Date == dia).ToString(CultureInfo.InvariantCulture);
                f.Valores["avance"] = pct.ToString(CultureInfo.InvariantCulture);
                f.Valores["capturo"] = semana > 0 ? "Sí" : "No";
                f.Valores["racha"] = racha.ToString(CultureInfo.InvariantCulture);
                g.Filas.Add(f);
            }
            g.Filas = g.Filas.OrderByDescending(f => int.Parse(f.Valores["semana"], CultureInfo.InvariantCulture)).ThenBy(f => f.Valores["nombre"]).ToList();
            return g;
        }

        /// <summary>Días hábiles (lunes a viernes) de la semana hasta "dia" y cuántos tienen captura.</summary>
        private static void Avance(DateTime lunes, DateTime dia, HashSet<DateTime> dias, out int habiles, out int conCaptura)
        {
            habiles = 0; conCaptura = 0;
            for (var d = lunes; d <= dia && d < lunes.AddDays(7); d = d.AddDays(1))
            {
                if (d.DayOfWeek == DayOfWeek.Saturday || d.DayOfWeek == DayOfWeek.Sunday) continue;
                habiles++;
                if (dias.Contains(d)) conCaptura++;
            }
        }

        /// <summary>
        /// Días hábiles seguidos con captura (positivo) o sin captura (negativo) hasta "dia".
        /// Si "dia" es hoy y aún no captura, la racha positiva se cuenta desde ayer (todavía no se rompe).
        /// </summary>
        private static int Racha(DateTime dia, DateTime hoy, HashSet<DateTime> dias)
        {
            if (dias.Count == 0) return 0;
            DateTime d = Habil(dia);
            if (d == Habil(hoy) && !dias.Contains(d) && dias.Contains(Habil(d.AddDays(-1)))) d = Habil(d.AddDays(-1));
            bool con = dias.Contains(d);
            int n = 0;
            for (int i = 0; i < 260; i++)
            {
                if (dias.Contains(d) != con) break;
                n++;
                d = Habil(d.AddDays(-1));
            }
            return con ? n : -n;
        }

        private static DateTime Habil(DateTime d)
        {
            while (d.DayOfWeek == DayOfWeek.Saturday || d.DayOfWeek == DayOfWeek.Sunday) d = d.AddDays(-1);
            return d.Date;
        }

        private static string TextoRacha(int r)
        {
            if (r > 0) return r == 1 ? "1 día con capturas" : r + " días seguidos con capturas";
            if (r < 0) return -r == 1 ? "1 día sin capturar" : (-r) + " días seguidos sin capturar";
            return "Sin capturas todavía";
        }

        private static DateTime Lunes(DateTime d)
        {
            int dif = ((int)d.DayOfWeek + 6) % 7;
            return d.Date.AddDays(-dif);
        }

        private static string EtiquetaSemana(DateTime lunes)
        {
            DateTime dom = lunes.AddDays(6);
            if (lunes.Month == dom.Month)
                return lunes.Day + " - " + dom.Day + " " + dom.ToString("MMMM yyyy", Es);
            return lunes.ToString("d MMM", Es).TrimEnd('.') + " - " + dom.ToString("d MMM yyyy", Es).Replace(".", "");
        }

        private static string Mayuscula(string s)
        {
            return string.IsNullOrEmpty(s) ? s : char.ToUpper(s[0], Es) + s.Substring(1);
        }

        private static bool EsDeOpciones(string tipo)
        {
            return tipo == CatalogoCapturaDinamica.TipoUnica || tipo == CatalogoCapturaDinamica.TipoDesplegable ||
                   tipo == CatalogoCapturaDinamica.TipoSiNo || tipo == CatalogoCapturaDinamica.TipoMultiple;
        }

        /// <summary>Textos elegidos en una pregunta de opciones (selección múltiple separada por "; ", sin el dato adicional).</summary>
        private static IEnumerable<string> Opciones(FilaGrid f, string clave)
        {
            string v;
            if (!f.Valores.TryGetValue(clave, out v) || string.IsNullOrWhiteSpace(v)) yield break;
            foreach (var parte in v.Split(new[] { "; " }, StringSplitOptions.RemoveEmptyEntries))
            {
                string t = parte;
                int i = t.IndexOf(": ", StringComparison.Ordinal);   // "Créditos: Personales" → "Créditos"
                if (i > 0 && !t.StartsWith("Otro", StringComparison.OrdinalIgnoreCase)) t = t.Substring(0, i);
                if (t.StartsWith("Otro:", StringComparison.OrdinalIgnoreCase)) t = "Otro";
                t = t.Trim();
                if (t.Length > 0) yield return t;
            }
        }

        private static bool CumpleFiltro(Captura x, string filtro, Dictionary<int, KeyValuePair<RespuestaEncuesta, EncuestaEditor>> origen)
        {
            if (string.IsNullOrEmpty(filtro)) return true;
            var partes = filtro.Split(new[] { '|' }, 3);
            if (partes.Length < 3) return true;
            if (partes[0] == "n")
            {
                decimal u;
                if (!decimal.TryParse(partes[2], NumberStyles.Number, CultureInfo.InvariantCulture, out u)) return true;
                return (Numero(origen, x.Fila.IdRespuesta, partes[1]) ?? decimal.MinValue) >= u;
            }
            return Opciones(x.Fila, partes[1]).Any(t => string.Equals(t, partes[2], StringComparison.OrdinalIgnoreCase));
        }

        private static decimal? Numero(Dictionary<int, KeyValuePair<RespuestaEncuesta, EncuestaEditor>> origen, int idRespuesta, string clave)
        {
            KeyValuePair<RespuestaEncuesta, EncuestaEditor> o;
            if (!origen.TryGetValue(idRespuesta, out o) || o.Key.Respuestas == null) return null;
            var r = o.Key.Respuestas.FirstOrDefault(x => x.ClavePregunta == clave && x.ValorNumero.HasValue);
            return r != null ? r.ValorNumero : null;
        }

        private static string LlaveReal(Dictionary<int, KeyValuePair<RespuestaEncuesta, EncuestaEditor>> origen, int idRespuesta, string clave)
        {
            KeyValuePair<RespuestaEncuesta, EncuestaEditor> o;
            if (!origen.TryGetValue(idRespuesta, out o)) return null;
            var p = o.Value.Preguntas.FirstOrDefault(q => q.Clave == clave);
            return p == null ? null : CapturaDinamicaGridServicio.TextoRespuesta(p, o.Key);
        }

        /// <summary>"umbral=100000" en el parámetro de la sección de filtros.</summary>
        private static decimal Umbral(string parametro)
        {
            if (!string.IsNullOrWhiteSpace(parametro))
            {
                foreach (var par in parametro.Split(';', '&', ','))
                {
                    var kv = par.Split('=');
                    decimal u;
                    if (kv.Length == 2 && kv[0].Trim().Equals("umbral", StringComparison.OrdinalIgnoreCase) &&
                        decimal.TryParse(kv[1].Trim(), NumberStyles.Number, CultureInfo.InvariantCulture, out u)) return u;
                }
            }
            return UmbralPredeterminado;
        }
    }

    /// <summary>Parámetros de las secciones del tablero que usa el cálculo.</summary>
    public class SeccionesTablero
    {
        public string ParametroFiltros { get; set; }

        public static SeccionesTablero De(VistaHome v)
        {
            var s = v.Secciones.FirstOrDefault(x => x.TipoSeccion == TipoSeccion.Filtros);
            return new SeccionesTablero { ParametroFiltros = s != null ? s.Parametro : null };
        }
    }
}
