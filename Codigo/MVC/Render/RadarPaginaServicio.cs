using System;
using System.Collections.Generic;
using System.Configuration;
using System.Diagnostics;
using System.Runtime.Caching;
using System.Threading;
using System.Web.Script.Serialization;
using Radar.Data;
using Radar.Models.Diseno;

namespace Radar.Render
{
    /// <summary>
    /// Punto de entrada para pintar la página RADAR de un usuario.
    ///
    /// Uso en RadarController (ver LEEME):
    ///     var usuario = new UsuarioEfectivo { RegistroReal = ..., RegistroEmulado = ..., CvePuesto = ..., Cencos = ..., IdOrigen = 1 };
    ///     ResultadoRender pagina = new RadarPaginaServicio().PintarPaginaUsuario(usuario);
    ///     if (pagina == null) { ...render actual... }
    ///
    /// El JSON publicado se guarda en caché por variante (origen + estructura + nivel + puesto)
    /// y se invalida al publicar. En una granja de servidores cada uno se entera
    /// al vencer la caché (RadarRender:CacheMinutos, 5 por defecto).
    /// </summary>
    public class RadarPaginaServicio
    {
        private static int _generacion;
        private static readonly object SinPagina = new object();

        private readonly DisenoRepositorio _repo;
        private readonly IPintorSeccion _pintor;
        private readonly OpcionesRender _opciones;

        public RadarPaginaServicio() : this(new DisenoRepositorio(), null, null) { }

        public RadarPaginaServicio(DisenoRepositorio repo, IPintorSeccion pintor, OpcionesRender opciones)
        {
            _repo = repo;
            _pintor = pintor;
            _opciones = opciones ?? OpcionesDesdeConfig();
        }

        /// <summary>Descarta la caché de todas las páginas (se llama al publicar).</summary>
        public static void Invalidar()
        {
            Interlocked.Increment(ref _generacion);
        }

        /// <summary>
        /// Pinta la variante publicada más específica para el usuario efectivo (sección 10.3).
        /// Regresa null si no hay página publicada para él: el portal sigue con su render actual.
        /// </summary>
        public ResultadoRender PintarPaginaUsuario(UsuarioEfectivo usuario)
        {
            var foto = PublicadaParaUsuario(usuario);
            if (foto == null) return null;
            return PintarFoto(foto.Item1, foto.Item2, usuario);
        }

        /// <summary>Pinta un JSON de diseño (borrador, versión o publicada) con los datos de un usuario.</summary>
        public ResultadoRender PintarJson(string disenoJson, int? numVersion, UsuarioEfectivo usuario)
        {
            return PintarFoto(Leer(disenoJson), numVersion, usuario);
        }

        /// <summary>Nombre de la página publicada que hoy vería el usuario (para la vista previa).</summary>
        public string NombrePaginaParaUsuario(UsuarioEfectivo usuario)
        {
            var foto = PublicadaParaUsuario(usuario);
            return foto == null ? null : foto.Item1.NombrePagina;
        }

        public static DisenoFoto Leer(string disenoJson)
        {
            var ser = new JavaScriptSerializer { MaxJsonLength = int.MaxValue };
            var foto = ser.Deserialize<DisenoFoto>(disenoJson ?? "{}");
            if (foto.Bloques == null) foto.Bloques = new List<BloqueFoto>();
            return foto;
        }

        // ------------------------------------------------------------------

        private ResultadoRender PintarFoto(DisenoFoto foto, int? numVersion, UsuarioEfectivo usuario)
        {
            var render = new DisenoRender(idSeccion => NoticiasSeguras(usuario, idSeccion), _pintor, _opciones);
            return new ResultadoRender
            {
                IdPagina = foto.IdPagina,
                NombrePagina = foto.NombrePagina,
                NumVersion = numVersion,
                Html = render.Pintar(foto)
            };
        }

        /// <summary>Si una sección falla, el resto de la página se pinta igual.</summary>
        private IList<NoticiaSeccion> NoticiasSeguras(UsuarioEfectivo usuario, long idSeccion)
        {
            try
            {
                return _repo.NoticiasSeccion(usuario, idSeccion);
            }
            catch (Exception ex)
            {
                Trace.TraceError("RADAR render: no se pudieron leer las noticias de la sección " + idSeccion + ": " + ex);
                return new List<NoticiaSeccion>();
            }
        }

        private Tuple<DisenoFoto, int?> PublicadaParaUsuario(UsuarioEfectivo u)
        {
            string llave = string.Format("radar-diseno|{0}|{1}|{2}|{3}|{4}",
                Volatile.Read(ref _generacion), u.IdOrigen, u.IdEstructura, u.IdNivel, u.CvePuesto);

            var cache = MemoryCache.Default;
            object valor = cache.Get(llave);
            if (valor == null)
            {
                DisenoPublicado pub = _repo.GetPaginaUsuario(u.IdOrigen, u.IdEstructura, u.IdNivel, u.CvePuesto);
                valor = pub == null ? SinPagina : (object)Tuple.Create(Leer(pub.DisenoJson), (int?)pub.NumVersion);
                cache.Set(llave, valor, DateTimeOffset.Now.AddMinutes(MinutosCache()));
            }
            return valor == SinPagina ? null : (Tuple<DisenoFoto, int?>)valor;
        }

        private static int MinutosCache()
        {
            int m;
            return int.TryParse(ConfigurationManager.AppSettings["RadarRender:CacheMinutos"], out m) && m >= 0 ? m : 5;
        }

        private static OpcionesRender OpcionesDesdeConfig()
        {
            var op = new OpcionesRender();
            bool titulos;
            if (bool.TryParse(ConfigurationManager.AppSettings["RadarRender:MostrarTitulos"], out titulos)) op.MostrarTitulos = titulos;
            int lateral;
            if (int.TryParse(ConfigurationManager.AppSettings["RadarRender:AnchoLateral"], out lateral)) op.AnchoLateral = lateral;
            return op;
        }
    }
}
