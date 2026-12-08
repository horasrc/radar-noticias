using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Text;
using System.Web;

namespace Solution_Radar.Models.ModuloDinamico
{
    // =====================================================================
    //  GRID Y DATOS SENSIBLES
    //
    //  Se configura DESPUÉS de crear la encuesta (pantalla ConfiguracionGrid):
    //   - qué preguntas se muestran como columnas en el grid de otro módulo
    //     del portal (por ejemplo Oportunidades), con su encabezado y orden;
    //   - qué preguntas son sensibles (nombre del cliente, saldo...) y cómo
    //     se enmascaran para los perfiles que no tienen acceso completo.
    //
    //  La configuración es por encuesta y usa la Clave de cada pregunta, así
    //  que se conserva aunque se publiquen versiones nuevas.
    //
    //  El enmascarado se hace en el SERVIDOR: a un perfil sin acceso completo
    //  nunca le llega el valor real.
    // =====================================================================

    public static class TipoEnmascarado
    {
        public const string Total = "total";       // ••••••
        public const string Parcial = "parcial";   // J••• P•••• / ••••••5678
    }

    /// <summary>Configuración de grid y datos sensibles de una encuesta.</summary>
    public class ConfiguracionGrid
    {
        public int IdEncuesta { get; set; }
        public string NombreEncuesta { get; set; }           // solo lectura (lo llena el servidor)
        public bool Anonima { get; set; }                    // solo lectura
        public string TextoCampoLlave { get; set; }          // solo lectura: pregunta llave de la versión vigente
        public List<ConfiguracionPreguntaGrid> Preguntas { get; set; }

        /// <summary>
        /// Perfiles (puestos) que ven completas las preguntas sensibles.
        /// Cualquier otro perfil las ve enmascaradas (un perfil nuevo queda protegido por omisión).
        /// </summary>
        public List<string> PerfilesAccesoCompleto { get; set; }

        public string FechaModificacion { get; set; }        // solo lectura
        public string ModificadoPor { get; set; }            // solo lectura

        public ConfiguracionGrid()
        {
            Preguntas = new List<ConfiguracionPreguntaGrid>();
            PerfilesAccesoCompleto = new List<string>();
        }
    }

    public class ConfiguracionPreguntaGrid
    {
        public string ClavePregunta { get; set; }
        public bool MostrarEnGrid { get; set; }
        public int Orden { get; set; }                       // orden de la columna en el grid
        public string Encabezado { get; set; }               // vacío = texto de la pregunta
        public bool Sensible { get; set; }
        public string Enmascarado { get; set; }              // TipoEnmascarado.Total | Parcial

        // Solo lectura (los llena el servidor con la versión vigente)
        public string Numero { get; set; }
        public string Texto { get; set; }
        public string Tipo { get; set; }
        public bool EsLlave { get; set; }
    }

    // ---------------- Datos que recibe el grid de otro módulo ----------------

    public class ColumnaGrid
    {
        public string Clave { get; set; }
        public string Encabezado { get; set; }
        public string Tipo { get; set; }
        public bool Sensible { get; set; }
        public bool Enmascarada { get; set; }                // true = este usuario la ve enmascarada
    }

    public class FilaGrid
    {
        public int IdRespuesta { get; set; }
        public string FechaRespuesta { get; set; }
        public string NumEmpleado { get; set; }              // null en encuestas anónimas
        public string NombreEmpleado { get; set; }           // null en encuestas anónimas
        /// <summary>
        /// Valor del campo llave (para ligar la fila con el registro del grid, ej. el cliente).
        /// Si se pidieron llaves, es el valor tal como se pidió; si no, se enmascara cuando la llave es sensible.
        /// </summary>
        public string Llave { get; set; }
        public Dictionary<string, string> Valores { get; set; }   // ClavePregunta -> texto ya formateado / enmascarado

        public FilaGrid()
        {
            Valores = new Dictionary<string, string>();
        }
    }

    public class DatosGrid
    {
        public int IdEncuesta { get; set; }
        public string NombreEncuesta { get; set; }
        public bool ConCampoLlave { get; set; }
        public string TextoCampoLlave { get; set; }
        public bool Anonima { get; set; }
        public string Perfil { get; set; }
        public bool AccesoCompleto { get; set; }
        public List<ColumnaGrid> Columnas { get; set; }
        public List<FilaGrid> Filas { get; set; }

        public DatosGrid()
        {
            Columnas = new List<ColumnaGrid>();
            Filas = new List<FilaGrid>();
        }
    }

    // =====================================================================
    //  PERFIL DEL USUARIO PARA DATOS SENSIBLES
    // =====================================================================
    /// <summary>
    /// Decide el perfil con el que se aplica el enmascarado.
    ///
    /// IMPORTANTE: por omisión usa el Puesto del objeto Token que manda el navegador,
    /// que el usuario podría alterar. En el portal, reemplacen esta función por una que
    /// lea el perfil del lado del servidor (sesión, claims, base de datos), por ejemplo
    /// en Global.asax → Application_Start:
    ///
    ///     CapturaDinamicaPerfil.Obtener = (contexto, tokenNavegador) =>
    ///         ((TokenServidor)contexto.Session["Token"]).Puesto;
    /// </summary>
    public static class CapturaDinamicaPerfil
    {
        public static Func<HttpContextBase, UsuarioToken, string> Obtener =
            delegate(HttpContextBase contexto, UsuarioToken tokenNavegador)
            {
                return tokenNavegador == null ? null : tokenNavegador.Puesto;
            };
    }

    // =====================================================================
    //  SERVICIO
    // =====================================================================
    public static class CapturaDinamicaGridServicio
    {
        public const int MaxFilasVistaPrevia = 50;

        /// <summary>
        /// Completa la configuración guardada con las preguntas de la versión vigente
        /// (las que no estaban configuradas se agregan sin marcar) y quita claves que ya no existen.
        /// </summary>
        public static ConfiguracionGrid Completar(ConfiguracionGrid guardada, EncuestaEditor vigente)
        {
            var cfg = guardada ?? new ConfiguracionGrid();
            cfg.IdEncuesta = vigente.IdEncuesta;
            cfg.NombreEncuesta = vigente.Nombre;
            cfg.Anonima = vigente.Publicacion != null && vigente.Publicacion.Anonima;
            var llave = CampoLlave.Obtener(vigente);
            cfg.TextoCampoLlave = llave != null ? llave.Texto : null;

            var ordenadas = vigente.Preguntas.OrderBy(p => p.Orden).ToList();
            var numeros = NumeracionCapturaDinamica.Calcular(ordenadas);
            var previas = (cfg.Preguntas ?? new List<ConfiguracionPreguntaGrid>())
                .Where(x => x != null && !string.IsNullOrEmpty(x.ClavePregunta))
                .GroupBy(x => x.ClavePregunta).ToDictionary(g => g.Key, g => g.First());

            var lista = new List<ConfiguracionPreguntaGrid>();
            int siguienteOrden = previas.Count == 0 ? 0 : previas.Values.Max(x => x.Orden);
            foreach (var p in ordenadas)
            {
                if (p.Tipo == CatalogoCapturaDinamica.TipoSeccion) { continue; }
                ConfiguracionPreguntaGrid c;
                if (!previas.TryGetValue(p.Clave, out c))
                {
                    c = new ConfiguracionPreguntaGrid { ClavePregunta = p.Clave, Orden = ++siguienteOrden };
                }
                c.Enmascarado = c.Enmascarado == TipoEnmascarado.Parcial ? TipoEnmascarado.Parcial : TipoEnmascarado.Total;
                c.Numero = numeros[p.Clave];
                c.Texto = p.Texto;
                c.Tipo = p.Tipo;
                c.EsLlave = p.EsLlave;
                lista.Add(c);
            }
            cfg.Preguntas = lista;
            cfg.PerfilesAccesoCompleto = LimpiarPerfiles(cfg.PerfilesAccesoCompleto);
            return cfg;
        }

        /// <summary>
        /// Valida y limpia lo que manda la pantalla antes de guardar.
        /// Regresa el mensaje de error o null si está bien. Solo se guardan las claves de la versión vigente.
        /// </summary>
        public static string ValidarParaGuardar(ConfiguracionGrid cfg, EncuestaEditor vigente)
        {
            if (cfg == null) { return "No se recibió la configuración."; }
            if (vigente == null) { return "No se encontró la encuesta."; }
            var claves = new HashSet<string>(vigente.Preguntas.Where(p => p.Tipo != CatalogoCapturaDinamica.TipoSeccion).Select(p => p.Clave));
            var limpias = new List<ConfiguracionPreguntaGrid>();
            var vistas = new HashSet<string>();
            foreach (var c in cfg.Preguntas ?? new List<ConfiguracionPreguntaGrid>())
            {
                if (c == null || c.ClavePregunta == null || !claves.Contains(c.ClavePregunta) || !vistas.Add(c.ClavePregunta)) { continue; }
                string enc = (c.Encabezado ?? "").Trim();
                if (enc.Length > 100) { return "El encabezado de columna admite máximo 100 caracteres."; }
                limpias.Add(new ConfiguracionPreguntaGrid
                {
                    ClavePregunta = c.ClavePregunta,
                    MostrarEnGrid = c.MostrarEnGrid,
                    Orden = c.Orden,
                    Encabezado = enc.Length == 0 ? null : enc,
                    Sensible = c.Sensible,
                    Enmascarado = c.Enmascarado == TipoEnmascarado.Parcial ? TipoEnmascarado.Parcial : TipoEnmascarado.Total
                });
            }
            cfg.IdEncuesta = vigente.IdEncuesta;
            cfg.Preguntas = limpias;
            cfg.PerfilesAccesoCompleto = LimpiarPerfiles(cfg.PerfilesAccesoCompleto);
            if (cfg.PerfilesAccesoCompleto.Count > 50) { return "Máximo 50 perfiles con acceso completo."; }
            return null;
        }

        /// <summary>Quita vacíos y repetidos (sin distinguir mayúsculas ni acentos).</summary>
        public static List<string> LimpiarPerfiles(IEnumerable<string> perfiles)
        {
            var vistos = new HashSet<string>();
            var lista = new List<string>();
            foreach (var p in perfiles ?? new List<string>())
            {
                if (string.IsNullOrWhiteSpace(p)) { continue; }
                string limpio = p.Trim();
                if (limpio.Length > 100) { limpio = limpio.Substring(0, 100); }
                if (vistos.Add(NormalizarPerfil(limpio))) { lista.Add(limpio); }
            }
            return lista;
        }

        public static bool TieneAccesoCompleto(ConfiguracionGrid cfg, string perfil)
        {
            if (cfg == null || string.IsNullOrWhiteSpace(perfil)) { return false; }
            string n = NormalizarPerfil(perfil);
            return (cfg.PerfilesAccesoCompleto ?? new List<string>()).Any(x => NormalizarPerfil(x) == n);
        }

        /// <summary>Mayúsculas, sin acentos ni espacios sobrantes: "Gerente  de Sucursal" = "gerente de sucursal".</summary>
        public static string NormalizarPerfil(string perfil)
        {
            if (string.IsNullOrWhiteSpace(perfil)) { return ""; }
            string d = perfil.Trim().Normalize(NormalizationForm.FormD);
            var sb = new StringBuilder();
            bool espacio = false;
            foreach (char c in d)
            {
                if (CharUnicodeInfo.GetUnicodeCategory(c) == UnicodeCategory.NonSpacingMark) { continue; }
                if (char.IsWhiteSpace(c)) { if (!espacio) { sb.Append(' '); } espacio = true; continue; }
                espacio = false;
                sb.Append(char.ToUpperInvariant(c));
            }
            return sb.ToString();
        }

        /// <summary>
        /// Arma los datos del grid.
        /// versiones: definición y respuestas de cada versión con respuestas (la clave de la pregunta une versiones).
        /// llaves: opcional, solo las capturas de esos valores del campo llave (ej. los clientes visibles en el grid).
        /// Con campo llave se regresa solo la última captura de cada valor.
        /// </summary>
        public static DatosGrid Construir(EncuestaEditor vigente, List<DatosExportacion> versiones,
                                          ConfiguracionGrid cfg, string perfil, IEnumerable<string> llaves, int maxFilas)
        {
            cfg = Completar(cfg, vigente);
            bool accesoCompleto = TieneAccesoCompleto(cfg, perfil);
            bool anonima = cfg.Anonima;

            var datos = new DatosGrid
            {
                IdEncuesta = cfg.IdEncuesta,
                NombreEncuesta = cfg.NombreEncuesta,
                Anonima = anonima,
                Perfil = perfil,
                AccesoCompleto = accesoCompleto
            };

            var columnas = cfg.Preguntas.Where(c => c.MostrarEnGrid).OrderBy(c => c.Orden).ThenBy(c => c.Numero).ToList();
            foreach (var c in columnas)
            {
                datos.Columnas.Add(new ColumnaGrid
                {
                    Clave = c.ClavePregunta,
                    Encabezado = string.IsNullOrWhiteSpace(c.Encabezado) ? c.Texto : c.Encabezado.Trim(),
                    Tipo = c.Tipo,
                    Sensible = c.Sensible,
                    Enmascarada = c.Sensible && !accesoCompleto
                });
            }
            var porClave = cfg.Preguntas.ToDictionary(c => c.ClavePregunta);

            // Respuestas de todas las versiones, cada una con la definición de su versión
            var todas = new List<KeyValuePair<RespuestaEncuesta, EncuestaEditor>>();
            foreach (var v in versiones ?? new List<DatosExportacion>())
            {
                foreach (var r in v.Respuestas ?? new List<RespuestaEncuesta>())
                {
                    todas.Add(new KeyValuePair<RespuestaEncuesta, EncuestaEditor>(r, v.Definicion));
                }
            }

            // Campo llave: última captura de cada valor
            var llave = CampoLlave.Obtener(vigente);
            datos.ConCampoLlave = llave != null;
            datos.TextoCampoLlave = llave != null ? llave.Texto : null;
            var pedidas = new Dictionary<string, string>();   // normalizada -> como la pidió el módulo
            foreach (var l in llaves ?? new List<string>())
            {
                string n = CampoLlave.Normalizar(l);
                if (n != null && !pedidas.ContainsKey(n)) { pedidas.Add(n, l.Trim()); }
            }

            IEnumerable<KeyValuePair<RespuestaEncuesta, EncuestaEditor>> filas = todas;
            if (llave != null)
            {
                filas = todas.Where(x => CampoLlave.Valor(x.Key, llave.Clave) != null)
                             .GroupBy(x => CampoLlave.Valor(x.Key, llave.Clave))
                             .Select(g => g.OrderByDescending(x => x.Key.IdRespuesta).First());
                if (pedidas.Count > 0) { filas = filas.Where(x => pedidas.ContainsKey(CampoLlave.Valor(x.Key, llave.Clave))); }
            }
            else if (pedidas.Count > 0)
            {
                filas = Enumerable.Empty<KeyValuePair<RespuestaEncuesta, EncuestaEditor>>();   // sin campo llave no hay con qué filtrar
            }

            ConfiguracionPreguntaGrid cfgLlave = null;
            if (llave != null) { porClave.TryGetValue(llave.Clave, out cfgLlave); }

            foreach (var x in filas.OrderByDescending(f => f.Key.IdRespuesta).Take(maxFilas > 0 ? maxFilas : int.MaxValue))
            {
                var r = x.Key;
                var def = x.Value;
                var fila = new FilaGrid
                {
                    IdRespuesta = r.IdRespuesta,
                    FechaRespuesta = r.FechaRespuesta,
                    NumEmpleado = anonima ? null : r.NumEmpleado,
                    NombreEmpleado = anonima ? null : r.NombreEmpleado
                };
                if (llave != null)
                {
                    string n = CampoLlave.Valor(r, llave.Clave);
                    string pedida;
                    if (pedidas.TryGetValue(n, out pedida)) { fila.Llave = pedida; }   // el módulo ya la conoce
                    else
                    {
                        string real = TextoRespuesta(def.Preguntas.FirstOrDefault(p => p.Clave == llave.Clave) ?? llave, r);
                        fila.Llave = cfgLlave != null && cfgLlave.Sensible && !accesoCompleto ? Enmascarar(real, cfgLlave.Enmascarado) : real;
                    }
                }
                foreach (var c in datos.Columnas)
                {
                    var p = def.Preguntas.FirstOrDefault(q => q.Clave == c.Clave);
                    string texto = p == null ? null : TextoRespuesta(p, r);
                    fila.Valores[c.Clave] = c.Enmascarada ? Enmascarar(texto, porClave[c.Clave].Enmascarado) : texto;
                }
                datos.Filas.Add(fila);
            }
            return datos;
        }

        /// <summary>Respuesta de la pregunta como texto (sin el comentario libre).</summary>
        public static string TextoRespuesta(Pregunta p, RespuestaEncuesta r)
        {
            var lista = (r.Respuestas ?? new List<RespuestaPregunta>())
                .Where(x => x.ClavePregunta == p.Clave && x.ClaveOpcion != CatalogoCapturaDinamica.ClaveComentario).ToList();
            if (lista.Count == 0) { return null; }
            switch (p.Tipo)
            {
                case CatalogoCapturaDinamica.TipoUnica:
                case CatalogoCapturaDinamica.TipoDesplegable:
                case CatalogoCapturaDinamica.TipoSiNo:
                case CatalogoCapturaDinamica.TipoMultiple:
                    return string.Join("; ", lista.Select(x => CapturaDinamicaExcel.TextoConDetalle(p, x)));
                case CatalogoCapturaDinamica.TipoNumero:
                case CatalogoCapturaDinamica.TipoEscala:
                    return lista[0].ValorNumero.HasValue
                        ? lista[0].ValorNumero.Value.ToString("#,0.##########", CultureInfo.InvariantCulture)
                        : null;
                case CatalogoCapturaDinamica.TipoFecha:
                    return CapturaDinamicaExcel.FechaTexto(lista[0].ValorFecha) +
                           (string.IsNullOrEmpty(lista[0].ValorTexto) ? "" : " " + lista[0].ValorTexto);
                case CatalogoCapturaDinamica.TipoMatriz:
                    return string.Join("; ", lista.Where(x => x.ClaveFila != null).Select(x =>
                        CapturaDinamicaExcel.TextoOpcion(p.Filas, x.ClaveFila) + ": " + CapturaDinamicaExcel.TextoOpcion(p.Columnas, x.ClaveOpcion)));
                case CatalogoCapturaDinamica.TipoDependiente:
                    return string.Join("; ", lista
                        .Select(x => (p.OpcionesDependientes ?? new List<OpcionDependiente>()).FirstOrDefault(o => o.Clave == x.ClaveOpcion))
                        .Where(o => o != null).Select(o => o.Texto));
                default:
                    return lista[0].ValorTexto;
            }
        }

        /// <summary>
        /// Total: "••••••" (no deja ver ni el largo).
        /// Parcial: con al menos la mitad de dígitos deja los últimos (hasta 4, nunca más de la mitad): ••••••5678, •••-••08;
        /// con texto, la inicial de cada palabra (J••• P••••).
        /// </summary>
        public static string Enmascarar(string valor, string tipo)
        {
            if (string.IsNullOrEmpty(valor)) { return valor; }
            const char punto = '•';
            if (tipo != TipoEnmascarado.Parcial) { return new string(punto, 6); }

            int digitos = valor.Count(char.IsDigit);
            int alfanum = valor.Count(char.IsLetterOrDigit);
            var sb = new StringBuilder();
            if (digitos >= 4 && digitos * 2 >= alfanum)
            {
                // Se ven a lo más los últimos 4 dígitos y nunca más de la mitad (1008 -> ••08)
                int visibles = Math.Min(4, digitos / 2);
                int restantes = digitos;
                foreach (char c in valor)
                {
                    if (char.IsDigit(c)) { sb.Append(restantes <= visibles ? c : punto); restantes--; }
                    else if (char.IsLetter(c)) { sb.Append(punto); }
                    else { sb.Append(c); }
                }
                return sb.ToString();
            }
            foreach (var palabra in valor.Split(' '))
            {
                if (sb.Length > 0) { sb.Append(' '); }
                if (palabra.Length == 0) { continue; }
                sb.Append(palabra[0]);
                sb.Append(new string(punto, Math.Min(Math.Max(palabra.Length - 1, 2), 6)));
            }
            return sb.ToString();
        }
    }
}
