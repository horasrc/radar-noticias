# RADAR · Editor visual de secciones — código

Implementa todo el diseño funcional v1:

- Pasos 2–9 del plan (sección 9): tablas, SP, capa MVC, pantallas P1 (lista de páginas), P2 (editor),
  P3 (versiones), P4 (vista previa "Ver como") y el render de la página final para `RadarController`.
- Sección 10: estructuras y niveles, plantilla de empleados, cartera de promotores, emulación con
  permisos y bitácora, pantallas P5 (permisos) y P6 (carga de plantilla por CSV/Excel), y el
  encabezado del portal (Estructura, "Ver como", franja de emulación).

## Estructura

```
Codigo/
  SQL/                                (ejecutar en este orden)
    00_RADAR_catalogos_iconos_colores.sql  solo si faltan: RADAR_TC_ICONO y RADAR_TC_COLOR (de los ejemplos v16 procesos)
    01_RADAR_editor_tablas.sql        5 tablas del editor + índices
    02_RADAR_editor_datos.sql         catálogo de la paleta (RADAR_TC_TIPO_BLOQUE)
    03_RADAR_plantilla_tablas.sql     11 tablas de la sección 10 + catálogos de estructura, nivel y puesto
    04_RADAR_editor_sp.sql            SP RADAR_SP_DISENO_* + función RADAR_FN_DISENO_JSON
    05_RADAR_plantilla_sp.sql         SP de perfil, emulación, permisos, bitácora y cargas
    06_RADAR_noticias_estructura.sql  id_estructura en noticias + RADAR_SP_GET_NOTICIAS_SECCION (v16 + @estructuraID)
    07_RADAR_admin_noticias.sql       P7 · SP RADAR_SP_ADM_* del administrador de noticias
    08_RADAR_publicacion_roles.sql    P8 · cambios pendientes, publicación de contenido, población, conflictos y roles
    09_RADAR_pruebas_editor.sql       36 pruebas del editor (solo ambiente de prueba)
    10_RADAR_pruebas_plantilla.sql    54 pruebas de la sección 10 (solo ambiente de prueba; ver aviso)
    11_RADAR_estructuras_puestos.sql  alcance (tramo de control) del puesto + SP de la pantalla Estructuras y puestos
    12_RADAR_home_tablero.sql         /radar/home: acomodo en columnas, carruseles, vistas de inicio y bajo demanda, tableros de encuesta + SP RADAR_SP_HOME_*
    13_RADAR_home_configurar.sql      /radar/home en tu portal: vistas de inicio, carruseles, anchos, tableros y vista destino (revisa con @aplicar = 0)
    14_RADAR_home_ejemplos.sql        /radar/home en un portal de PRUEBA: encuestas con capturas, tableros y noticias de ejemplo (revisa con @aplicar = 0)
    15_RADAR_sp_administrador_portal.sql  SP RADAR_SP_GET_ADMINISTRADOR_PORTAL: página, vistas, secciones y grupos de noticias que ve un usuario, con cuántas noticias tiene en cada grupo
    16_RADAR_home_consulta.sql        /radar/home: secciones CONSULTA (lista de una consulta de RADAR_TC_CONSULTA, noticias GRID_DINAMICO) y ENCUESTA (captura del renglón) + SP RADAR_SP_HOME_CONSULTA
    17_RADAR_jerarquia_estructura.sql jerarquía de las estructuras (Requisitos_Estructura, fase 1): padre-hijo mensual, tabla de cierre, cargas y consulta de superiores/dependientes
    18_RADAR_jerarquia_uso.sql        fase 2: "Mi equipo" (RADAR_SP_HOME_PERSONA) y la emulación "solo su línea" leen la jerarquía, con respaldo en la plantilla
    19_RADAR_poblacion_congelada.sql  fase 3: población congelada de cada ejecución de noticia o encuesta (y avance de encuestas)
    20_RADAR_jerarquia_admin.sql      fase 4: SP de la pantalla Jerarquía (estado, árbol, mover a mano, cargas y poblaciones)
    RADAR_produccion.sql              TODO lo de producción en un solo script (00-08, 11, 12 y 16-20); se arma con armar_produccion.ps1, no editar a mano
    armar_produccion.ps1              vuelve a armar RADAR_produccion.sql cuando cambie alguno de esos scripts
  MVC/
    App_Start/RadarEditorBundles.cs
    Content/radar-editor.css          pantallas de administración (P1–P6)
    Content/radar-pagina.css          página final y vista previa
    Content/radar-portal.css          encabezado del portal y franja de emulación
    Controllers/
      RadarJsonController.cs          base { Ok, Mensaje, Codigo, Datos }
      DisenoController.cs             P1–P4
      PermisosController.cs           P5
      CargasController.cs             P6
      EmulacionController.cs          "Ver como" y cambio de estructura en el portal
      RadarInicioController.cs        /radar/home: Home, Vista, Accion, Tablero
    Data/RepositorioBase.cs, DisenoRepositorio.cs, PlantillaRepositorio.cs
    Filters/DisenoFiltros.cs          [AutorizaEditor], [ValidaAntiforgeryJson]
    Filters/EmulacionFiltros.cs       RN-17: [RadarSoloLecturaEnEmulacion], [PermitirEnEmulacion]
    Models/Diseno/*, Models/Plantilla/PlantillaModelos.cs
    Render/DisenoRender.cs, RadarPaginaServicio.cs, HomeRender.cs (vistas de /radar/home)
    Servicios/
      ServicioEmulacion.cs            usuario real, estructura, emulación (RN-14…RN-23) e IUsuarioPortal
      LectorArchivoCarga.cs           CSV (UTF-8/ANSI, , ; tab) y Excel .xlsx sin librerías externas
      TableroServicio.cs              conteos, periodo, filtros, grid y equipo de un tablero de encuesta
    Scripts/radar-editor/
      01-nucleo.js … 08-editor.js     editor
      09-vista-previa.js              modal P4
      10-permisos.js                  P5
      11-cargas.js                    P6
      22-jerarquia.js                 Jerarquía (fase 4)
      paginas.js                      P1
    Scripts/radar-portal/radar-menu.js     menús, acordeón, panel y modal con data-ra-toggle (va en todos los bundles; ver Decisiones)
    Scripts/radar-portal/radar-portal.js   encabezado del portal (independiente del editor)
    Scripts/radar-portal/radar-encuesta.js abre en un modal la encuesta de una noticia ENCUESTA DINAMICA
    Scripts/radar-portal/radar-home.js     /radar/home: carruseles, acciones de las noticias y vistas bajo demanda
    Scripts/radar-portal/radar-tablero.js  /radar/home: las 5 secciones de un tablero de encuesta
    Views/RadarInicio/Home.cshtml    /radar/home (con Content/radar-home.css)
    Views/Diseno/                     Index, Editor, VistaPrevia y parciales (_RadarAdminNav, _RadarPagina…)
    Views/Permisos/Index.cshtml       P5
    Views/Cargas/Index.cshtml         P6
    Views/Jerarquia/Index.cshtml     Jerarquía (JerarquiaController, Data/JerarquiaRepositorio.cs, Models/Jerarquia/)
    Views/Shared/_RadarEncabezadoUsuario.cshtml   encabezado del portal
  CapturaDinamica/                    módulo de encuestas Captura Dinámica (copia de ModuloCapturaDinamico, commit da427c4)
    Controllers/ Models/ DataAccess/ Views/ CSS/ Scripts/   se copian al portal tal cual (namespace Solution_Radar)
    DataAccess/CapturasDinamicas/Script_CapturaDinamica.sql   tablas portal.capturadinamica_*
    LEEME_CapturasDinamicas.md        referencia técnica del módulo · Manual_Usuario_CapturaDinamica.pdf
    Documentacion/ManualUsuario/     fuente del manual de usuario (manual.html + img/; regenerar el PDF con Edge, ver su LEEME)
  Manual_usuario_RADAR.pdf            manual de usuario de RADAR (exportado del documento en Claude Docs; sección 15 = encuestas, 16 = página /radar/home, 17 = jerarquía de las estructuras)
  Pruebas/editor/
    probar-editor.ps1                 banco de pruebas del editor en Edge sin ventana (59 pruebas + capturas)
```

## Instalación

1. Si se usan encuestas: ejecutar primero `CapturaDinamica/DataAccess/CapturasDinamicas/Script_CapturaDinamica.sql`
   (tablas del módulo; ver **Encuestas · módulo Captura Dinámica**). Después, en orden `00`, `01` → `08` y luego
   `11` sobre `INT_COMER` (descomentar el `USE`).
   `00` crea y llena los catálogos de iconos y colores (`RADAR_TC_ICONO`, `RADAR_TC_COLOR`) solo si la base
   no los tiene; vienen de los ejemplos v16 de procesos y los usa el Administrador de noticias. RADAR ya no
   necesita `RADAR_TC_PUESTO` (también de procesos): los nombres de puesto salen de `RADAR_TC_ESTRUCTURA_PUESTO`.
   Si se usa `sqlcmd`, agregar `-I` (QUOTED_IDENTIFIER ON); los índices filtrados lo exigen.
   SSMS ya lo trae encendido. `03` trae los puestos por estructura leídos de la foto de la plantilla:
   **validarlos contra la fuente oficial** (faltan las claves de Director General y Ej Jr de Seguros BDM).
   `06` reemplaza el SP del portal `RADAR_SP_GET_NOTICIAS_SECCION` (v16 + estructura + Requisito1). Se adapta
   a la versión de `PORTAL.fn_obtieneOnclic` de la base: con 7 parámetros usa la llamada de los scripts v16;
   con 8 (INT_COMER) le pasa además `b.id_vista` y `e.MostrarEnIDSeccion`. Con otra firma avisa y **no toca
   el SP** (las columnas y la tabla de encuestas sí se crean). Las tablas de procesos
   `RADAR_TC_PATRON_NOTICIA` y `RADAR_STG_NOTICIA` son opcionales: si no existen, se omiten.
2. Opcional, en el ambiente de prueba: `09` y `10`. Cada línea dice `OK` o `FALLO`.
   **`10` borra la plantilla, la cartera, los permisos y la bitácora** antes de empezar y deja cargada una
   plantilla de ejemplo; nunca correrlo en producción.
3. Copiar el código de `MVC/` al proyecto del portal e incluirlo en el `.csproj` (detalle abajo, en
   **Paso 3 en detalle**). Referencias: `System.Runtime.Caching` (caché del render) y
   `System.IO.Compression` (lectura de .xlsx).
4. En `App_Start/BundleConfig.cs`: `RadarEditorBundles.Registrar(bundles);`
5. En `App_Start/FilterConfig.cs` (RN-17, una vez para todo el portal):
   `filters.Add(new Radar.Filters.RadarSoloLecturaEnEmulacionAttribute());`
6. El `_Layout` del portal debe cargar Bootstrap 5.2.3 (CSS y `bootstrap.bundle`), Bootstrap Icons y
   jQuery 3.7.1, y tener `@RenderSection("scripts", required: false)` después de ellos.
7. En `Web.config`:

```xml
<appSettings>
  <add key="RadarEditor:ConnectionStringName" value="INT_COMER" />
  <add key="RadarEditor:Roles" value="Administrador RADAR" />

  <!-- Render de la página final (todas opcionales) -->
  <add key="RadarRender:CacheMinutos" value="5" />
  <add key="RadarRender:MostrarTitulos" value="false" />
  <add key="RadarRender:AnchoLateral" value="3" />

  <!-- Vista previa: los mismos CSS/JS que carga el _Layout del portal (separados por ;) -->
  <add key="RadarRender:EstilosVistaPrevia" value="~/Content/bootstrap.min.css;~/Content/bootstrap-icons.css" />
  <add key="RadarRender:ScriptsVistaPrevia" value="~/Scripts/jquery-3.7.1.min.js;~/Scripts/bootstrap.bundle.min.js" />
</appSettings>
<system.web>
  <!-- P6: archivos de hasta 10 MB (en KB) -->
  <httpRuntime targetFramework="4.8" maxRequestLength="11264" />
</system.web>
<system.webServer>
  <security><requestFiltering><requestLimits maxAllowedContentLength="11534336" /></requestFiltering></security>
</system.webServer>
```

### Paso 3 en detalle: copiar `MVC/` al proyecto del portal

Se hace en Visual Studio con la solución del portal abierta. Son cuatro partes.

**3.1 Copiar las carpetas.** `Codigo\MVC` tiene la misma estructura que un proyecto ASP.NET MVC 5: cada
carpeta se copia dentro de la carpeta del mismo nombre del portal (se agregan archivos, no se borra nada).

| Carpeta en `Codigo\MVC` | Qué tiene | A dónde va en el portal |
|---|---|---|
| `App_Start\RadarEditorBundles.cs` | Paquetes de JS y CSS de RADAR | `App_Start\` |
| `Content\` (3 CSS) | Estilos de administración, página final y portal | `Content\` |
| `Controllers\` (9) | Diseno, Noticias, Publicacion, Roles, Estructuras, Permisos, Cargas, Emulacion y la base RadarJsonController | `Controllers\` |
| `Data\` (6) | Repositorios que llaman a los SP | `Data\` (carpeta nueva) |
| `Filters\` (2) | Autorización por rol y solo lectura al emular | `Filters\` |
| `Models\` (4 subcarpetas) | Diseno, Noticias, Plantilla, Publicacion | `Models\` |
| `Render\` (2) | Arma la página final del portal y su caché | `Render\` (carpeta nueva) |
| `Servicios\` (6) | Roles, emulación, publicación, lector de Excel, validador | `Servicios\` (carpeta nueva) |
| `Scripts\radar-editor\`, `Scripts\radar-portal\` | JavaScript | `Scripts\` |
| `Views\` (7 carpetas + `Shared\_RadarEncabezadoUsuario.cshtml`) | Pantallas `.cshtml` | `Views\` (el de `Shared` junto a lo que ya existe) |

Si el portal ya tiene un archivo con el mismo nombre (por ejemplo otro `DisenoController.cs`), no
reemplazarlo: hay que combinarlos.

**3.2 Incluir los archivos en el `.csproj`.** Los proyectos MVC 5 (.NET Framework) solo compilan y publican
lo que está en el `.csproj`; copiarlos a la carpeta no basta.

1. En el Explorador de soluciones, activar **Mostrar todos los archivos**.
2. Los archivos copiados salen en gris: seleccionarlos → clic derecho → **Incluir en el proyecto**.
3. Revisar que los `.cs` queden como *Compilar* y los `.cshtml`, `.js` y `.css` como *Contenido*. Un
   `.cshtml` en "Ninguno" no se publica y la pantalla da 404 o "vista no encontrada" en el servidor.

**3.3 Namespaces `Radar.*`.** Todo usa el namespace raíz `Radar` (`Radar.Controllers`, `Radar.Data`,
`Radar.Filters`, `Radar.Models.*`, `Radar.Render`, `Radar.Servicios`).

- **Dejarlo como `Radar` (recomendado).** Funciona tal cual: MVC encuentra los controladores por nombre.
  Solo cuidar que el portal no tenga ya un controlador con el mismo nombre, y escribir los pasos 4 y 5
  con ese namespace.
- **Cambiarlo al del portal** (p. ej. `MiPortal.Radar`): Buscar y reemplazar (Ctrl+Shift+H)
  `namespace Radar` y `Radar.` en los `.cs` **y en los `.cshtml`**, que también lo mencionan:
  `@model Radar.Models.Diseno.ResultadoRender`, `@model Radar.Models.Diseno.VistaPreviaModelo`,
  `Radar.Models.Diseno.PaginaResumen`, `Radar.Servicios.ServicioRoles.Perfil` (barra lateral) y
  `Radar.Servicios.PerfilRadar`, `Radar.Servicios.ServicioEmulacion`, `@model Radar.Servicios.ContextoRadar`
  (encabezado del portal). Si falta uno, compila pero la pantalla falla al abrir con "El tipo o el nombre
  del espacio de nombres no existe".

**3.4 Referencias.** Vienen con .NET Framework 4.8; no son NuGet. Clic derecho en **Referencias** →
**Agregar referencia…** → **Ensamblados** → **Framework**:

| Referencia | La usa | Para qué |
|---|---|---|
| `System.Runtime.Caching` | `Render\RadarPaginaServicio.cs` (`MemoryCache`) | Guarda la página armada en memoria unos minutos (`RadarRender:CacheMinutos`) para no ir a la base en cada visita |
| `System.IO.Compression` | `Servicios\LectorArchivoCarga.cs` (`ZipArchive`) | Lee los `.xlsx` de la carga de plantilla (un `.xlsx` es un ZIP con XML): no hace falta Excel ni EPPlus en el servidor |

Si falta una, al compilar sale "El tipo o el nombre del espacio de nombres 'Caching' (o 'Compression') no existe…".

**Comprobar:** compilar (Ctrl+Shift+B) sin errores, hacer los pasos 4 a 7 y abrir `~/Diseno` con un
Administrador RADAR: si se ve la barra lateral con sus enlaces, quedó listo.

Pantallas de administración. Todas comparten el encabezado y la barra lateral; cada quien ve en la barra
solo las que su rol permite:

| Pantalla | Dirección | Quién entra |
|---|---|---|
| Páginas (P1) | `~/Diseno` | Administrador RADAR y Staff de contenidos |
| Editor de una página (P2) | `~/Diseno/Editor?idPagina=N` | Administrador RADAR y Staff (solo el administrador publica) |
| Noticias (P7) | `~/Noticias` | Administrador, Staff y Gestor de grupos (el gestor solo ve sus grupos) |
| Encuestas (módulo Captura Dinámica) | `~/CapturasDinamicas/Administrador` | El enlace lo ven Administrador RADAR y Staff; el módulo no tiene roles propios (los maneja el portal) |
| Publicación de contenido (P8) | `~/Publicacion` | Administrador, Staff y Gestor (solo el administrador publica) |
| Permisos de emulación (P5) | `~/Permisos` | Administrador RADAR |
| Estructuras y puestos | `~/Estructuras` | Administrador RADAR |
| Jerarquía | `~/Jerarquia` | Administrador RADAR |
| Carga de plantilla (P6) | `~/Cargas` | Administrador RADAR |
| Roles y accesos (P8) | `~/Roles` | Administrador RADAR |

Las vistas `.cshtml` van en UTF-8 **con BOM**. Sin BOM, ASP.NET las leyó con la página de códigos
de Windows y los acentos salieron dobles ("PÃ¡ginas"); si se editan, conservar la codificación.

## Integración en el portal (pasos 9 y 10)

**1. Quién es el usuario real.** Por defecto (`UsuarioPortalPredeterminado`) se toma
`Session["RadarRegistro"]` si el portal lo pone al iniciar sesión; si no, el número al final de
`User.Identity.Name` (`DOMINIO\55555558` → 55555558). El rol de administrador sale de
`RadarEditor:Roles`. Si el portal lo sabe de otra forma, implementar `IUsuarioPortal` y en
`Application_Start`: `ServicioEmulacion.ProveedorUsuario = new MiProveedor();`

**2. En la acción de RadarController que pinta la página:**

```csharp
var ctx = new ServicioEmulacion().Contexto(HttpContext);          // usuario efectivo (RN-15), revalida RN-23
ViewBag.Ctx = ctx;
ViewBag.PaginaRadar = ctx.UsuarioEfectivo == null
    ? null                                                          // la persona no está en la plantilla
    : new RadarPaginaServicio().PintarPaginaUsuario(ctx.UsuarioEfectivo);   // null si no hay página publicada
```

`ctx.UsuarioEfectivo` trae registro real y emulado, puesto, cencos, estructura y nivel: son los datos
que hoy recibe `RADAR_SP_GET_NOTICIAS_SECCION`, así que también sirven para el render actual.

**3. En el `_Layout`:**

```cshtml
@Styles.Render("~/Content/radar-portal")                              @* en <head> *@
@Html.Partial("~/Views/Shared/_RadarEncabezadoUsuario.cshtml", (Radar.Servicios.ContextoRadar)ViewBag.Ctx)   @* en el encabezado *@
@Scripts.Render("~/bundles/radar-portal")                              @* después de jQuery y Bootstrap *@
```

**4. En la vista:**

```cshtml
@{ var paginaRadar = ViewBag.PaginaRadar as Radar.Models.Diseno.ResultadoRender; }
@if (paginaRadar != null) { @Html.Partial("~/Views/Diseno/_RadarPagina.cshtml", paginaRadar) }
else { @* render actual *@ }
```

**5. Botones que registran algo** (gestionar oportunidad, encuestas, campañas): agregarles
`data-radar-escritura` para que se deshabiliten al emular. El servidor ya rechaza cualquier POST
mientras se emula (filtro del paso 5 de la instalación), salvo las acciones con `[PermitirEnEmulacion]`.

### Qué hace el encabezado

- **Estructura** (10.3): dropdown si la persona está en varias estructuras; entra a la de menor posición.
- **Ver como** (10.4): búsqueda por registro, nombre, clave de promotor o sucursal desde 3 caracteres,
  máximo 20, con filtros por estructura y nivel; muestra nombre, puesto, estructura y sucursal; recuerda
  las 5 últimas personas. Solo lista a quien la persona puede emular (RN-21). El staff con permiso entra
  con el selector abierto (D8). Sin permiso no aparece (RN-14).
- **Franja** (RN-16): "Estás viendo como {nombre} · {puesto} · {sucursal}" fija arriba, con
  "Volver a mi vista". Cada inicio y fin queda en `RADAR_TC_BITACORA_EMULACION` con la regla que lo
  permitió (RN-18, RN-22). Si la regla vence o se desactiva, en la siguiente petición regresa a su vista
  con un aviso (RN-23).

### Cómo pinta la página

- Zona **arriba**, luego **izquierda | centro | derecha** (laterales de `col-lg-3` si tienen bloques; el
  centro toma el resto), luego **abajo**. En cada zona, una `row` por fila y una `col-lg-N` por bloque
  (con `offset-lg-N` si hay hueco). En celular todo se apila; "oculto en celular" usa `d-none d-md-block`.
- **Sección** → llama a `RADAR_SP_GET_NOTICIAS_SECCION` (una vez por sección, con la estructura de la
  persona) y pega `detalle_plantilla` tal cual. Si dentro de la sección se acomodaron **Grupos**, se pinta
  cada grupo en su lugar.
- **Vista / Contenedor** con bloques internos → se pinta su lienzo dentro, igual que la raíz.
- **Encabezado** → `<div class="radar-encabezado" data-radar-encabezado>` vacío: lo llena el portal.
- Si una sección falla, se registra con `Trace` y el resto de la página se pinta.

**Pintor de noticias enchufable.** Las plantillas actuales son *slides* de carrusel; el contenedor del
carrusel lo pone hoy el portal. El pintor por defecto (`PintorSeccionRadar`) solo concatena las noticias:
las de primer nivel en orden de `id_noticia` y las hijas (`noticia_padre`) dentro de
`<div class="radar-noticias-hijas" data-radar-noticia-padre="N" hidden>`. Para conservar el HTML exacto
de hoy, implementar `IPintorSeccion` con la lógica actual de `RadarController` y pasarlo:
`new RadarPaginaServicio(new DisenoRepositorio(), miPintor, null)`.

**Caché.** El JSON publicado se guarda por variante (origen + estructura + nivel + puesto) y se invalida al
publicar y al aplicar una carga (RN-26) en ese servidor; en una granja, los demás lo toman al vencer
`RadarRender:CacheMinutos`.

## Pantallas de la sección 10

**P1 · Variantes.** "Nueva página" y "Duplicar" piden estructura, nivel y puesto. Cada persona ve la
variante publicada más específica: estructura + puesto → estructura + nivel → estructura sola → puesto →
general. Nivel y puesto se excluyen en el formulario.

**P5 · Permisos de emulación.** Tabla de reglas con filtros (estado, quién, estructura) y badge de estado;
"Nueva regla" en 3 pasos (Quién → A quién → Vigencia y motivo, con resumen en palabras); "Probar permiso"
(responde lo mismo que el comportamiento real y con qué regla); desactivar (borrado lógico); bitácora
por fechas, persona real o emulada, exportable a CSV.

**P6 · Carga de plantilla y cartera.** Elegir tipo, descargar el layout de ejemplo, subir CSV o .xlsx
(10 MB). Se copia a la misma tabla de paso que el ETL y se valida con los mismos SP: tabla de errores
por fila (descargable), contadores y tabla de altas, bajas y cambios contra la plantilla vigente.
"Aplicar" no se permite con errores; si las bajas pasan del 10 % pide escribir CONFIRMAR (RN-25).
Al aplicar se cierran las emulaciones de personas dadas de baja y se refresca la caché (RN-26).
Solo una carga en proceso a la vez (RN-24). Historial con origen (ETL, CSV, XLSX), usuario, fecha y conteos.

**Estructuras y puestos** (`/Estructuras`, solo Administrador RADAR). Lista en acordeón: cada estructura
con su clave, número de puestos y de empleados de la plantilla vigente; al abrirla, sus puestos con clave,
nivel, alcance (tramo) y empleados. "Nueva estructura" y "Editar estructura" piden nombre, clave
(mayúsculas, números y `_`), orden y si está activa. "Agregar puesto" y el lápiz de cada fila piden
estructura, nombre, clave de puesto, nivel, orden, alcance y si está activo (puede entrar a Radar).
El **alcance** se guarda en la columna nueva `RADAR_TC_ESTRUCTURA_PUESTO.alcance`: `ESTRUCTURA` (toda la
estructura), `DIVISIONAL`, `SUBDIRECCION`, `SUCURSAL` o `PROPIO` (solo su información; los niveles
superiores consolidan sus indicadores con los valores de estos puestos). Validaciones (50150–50159): clave
de estructura única, clave de puesto única entre los activos de la estructura, el alcance no puede ser
más amplio que el nivel del puesto (un puesto de sucursal no ve "Toda la estructura"), y no se puede
cambiar la clave ni la estructura de un puesto que tiene empleados en la plantilla vigente (se da de
alta el puesto nuevo y se cambia la plantilla). Al desactivar una estructura o un puesto con empleados
se avisa que esas personas ya no entrarán a Radar con él. Al ejecutar `11_RADAR_estructuras_puestos.sql`
el alcance inicial se toma del nivel (en sucursal: gerentes → su sucursal, los demás → propio).
"Plantilla de empleados" lleva a la carga de plantilla (P6). **Pendiente:** que los indicadores y
oportunidades del portal lean `alcance` (hoy se guarda y se regresa en `RADAR_SP_PLANTILLA_CATALOGOS`; si se vuelve a ejecutar `05`, ejecutar después `11`).

**ETL semanal.** Mismo camino que la carga manual:
`EXEC RADAR_SP_CARGA_CREAR 'PLANTILLA', 'ETL', NULL, 'etl'` → insertar en
`RADAR_STG_EMPLEADO_PLANTILLA` con ese `id_carga` (todo como texto) → `RADAR_SP_CARGA_VALIDAR` →
`RADAR_SP_CARGA_APLICAR`. Si las bajas pasan del 10 % el ETL recibe el error 50045 y la carga queda
"Validada" para que un administrador la revise y confirme en P6.

## Jerarquía de las estructuras (Requisitos_Estructura · scripts 17 a 20)

Guarda quién cuelga de quién en cada estructura, con cualquier número de niveles, y todas las relaciones
antecesor → descendiente ya calculadas (tabla de cierre), para responder "mis dependientes" y "mis
superiores" con un solo `WHERE`. Fase 1 (17): las tablas, las cargas y la consulta. Fase 2 (18): "Mi equipo"
de los tableros y la emulación "solo su línea" la usan (ver **Uso en el portal**, abajo). Fase 3 (19):
población congelada de cada ejecución de noticia o encuesta (ver **Población congelada**, abajo). Fase 4 (20):
la pantalla `/Jerarquia` para administrarlo todo (ver **Pantalla Jerarquía**, abajo).

| Tabla | Qué guarda |
|---|---|
| `RADAR_TB_CARGA_ESTRUCTURA` | cada carga: estructura, mes (`cve_mes` AAAAMM), origen, estado y altas / cambios / transferencias / bajas / errores |
| `RADAR_STG_JERARQUIA_ESTRUCTURA` | los nodos recibidos, con el error o la acción de cada uno |
| `RADAR_TC_JERARQUIA_ESTRUCTURA` | padre-hijo publicado, **por mes**; los nodos que se van quedan con `activo = 0` |
| `RADAR_TC_JERARQUIA_CIERRE` | antecesor → descendiente con `distancia` (solo nodos activos; cada nodo consigo mismo con 0) |
| `RADAR_TB_CIERRE_CONTROL` | por mes y estructura: `SUCIA` (el padre-hijo cambió) o `LISTA` |
| `RADAR_TC_ESTRUCTURA.fuente_jerarquia` | SP que genera los nodos de esa estructura (NULL = desde la plantilla) |

Se reutiliza nuestra `RADAR_TC_ESTRUCTURA` (el diseño original crea otra con el mismo nombre) y no se crea
`RADAR_TC_USUARIO`: las personas salen de `RADAR_TC_EMPLEADO_PLANTILLA`.

**Flujo** (`RADAR_SP_CARGA_ESTRUCTURA_EJECUTAR` hace los tres pasos; `@idEstructura` NULL = todas):

1. `RADAR_SP_CARGA_ESTRUCTURA_CREAR` abre la carga (RECIBIDA) y corre el generador. Con `@manual = 1` no
   corre nada: quien llama inserta los nodos en la tabla de paso con ese `id_carga`.
2. `RADAR_SP_CARGA_ESTRUCTURA_VALIDAR`: errores por nodo (sin clave / nombre / tipo, persona sin
   `num_empleado`, clave o persona repetida, padre que no viene, más de una raíz, ciclos o nodos que no
   cuelgan de la raíz) → **INVALIDA**. Sin errores compara contra el último mes publicado: sin diferencias
   → **SIN_CAMBIOS** (no se reconstruye nada); con diferencias → **VALIDADA**.
3. `RADAR_SP_CARGA_ESTRUCTURA_PUBLICAR`, en una sola transacción: si el mes es nuevo copia el anterior
   (historia), aplica altas, cambios, transferencias (conservan su `id_nodo`) y bajas lógicas; el trigger
   `RADAR_TR_JERARQUIA_INVALIDA_CIERRE` deja el cierre SUCIA y `RADAR_SP_GENERA_JERARQUIA_CIERRE` lo
   regenera → LISTA y la carga **PUBLICADA**. Si algo falla se deshace todo y la carga queda en ERROR. No
   se publica un mes anterior al último publicado (50184) ni una validación vieja (50190: vuelve a validar).

**Generador desde la plantilla** (`RADAR_SP_FUENTE_ESTRUCTURA_PLANTILLA`): raíz `R` = la estructura,
unidades `U:D<divisional>`, `U:S<subdirección>`, `U:U<sucursal>` y personas `P:<registro>`. Con alcance
(script 11) `DIVISIONAL`, `SUBDIRECCION` o `SUCURSAL` la persona es **titular** de esa unidad; con
`ESTRUCTURA`, de la raíz; con `PROPIO` cuelga de su unidad más baja. Así sus dependientes operativos
(`es_titular = 0`) son exactamente el equipo que hoy calcula `RADAR_SP_HOME_PERSONA` (lo comprueban las pruebas).

**Agregar otra fuente** (Premier, ONE…) sin tocar el validador ni el publicador: crear
`PORTAL.RADAR_SP_FUENTE_ESTRUCTURA_<NOMBRE> @idCarga BIGINT` que inserte en la tabla de paso
`clave_nodo`, `clave_nodo_padre`, `nom_nodo`, `tipo_nodo` (R raíz · U unidad · P persona), `nivel`,
`num_empleado` y `es_titular`, y registrarlo en `RADAR_TC_ESTRUCTURA.fuente_jerarquia`. Solo se aceptan SP
de `PORTAL` con ese prefijo.

**Consultar:**

```sql
-- Dependientes (o superiores) de una persona; @cveMes NULL = mes actual (usa el último publicado <= ese mes)
EXEC PORTAL.RADAR_SP_CONSULTA_JERARQUIA_CIERRE @idEstructura = 1, @numEmpleado = 99999999, @modo = 'DEPENDIENTES';
EXEC PORTAL.RADAR_SP_CONSULTA_JERARQUIA_CIERRE @idEstructura = 1, @numEmpleado = 55555558, @modo = 'SUPERIORES';
-- Job mensual o diario: todas las estructuras activas, solo se reconstruyen las que cambiaron
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_EJECUTAR @usuario = 'job';
-- Qué cambió en una carga (errores, altas, cambios, transferencias y bajas)
EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_DETALLE @idCarga = 12;
```

La consulta rechaza un cierre SUCIA (50188). Si se corrige un nodo a mano en `RADAR_TC_JERARQUIA_ESTRUCTURA`,
el trigger lo deja SUCIA hasta ejecutar `RADAR_SP_CONTROLA_ACTUALIZACION_CIERRE`. Errores 50180–50191.

**Uso en el portal (script 18).** Sin cambios en C# ni en JS: se vuelven a crear `RADAR_SP_HOME_PERSONA`,
`RADAR_FN_EMULACION_REGLAS` y `RADAR_FN_EMULACION_PERMITIDOS` (si vuelves a ejecutar `05` o `12`, ejecuta
después `11` y `18`).

- **Mi equipo** (tableros de `/radar/home`): los dependientes operativos (`es_titular = 0`) de la persona en su
  estructura, a cualquier profundidad. La primera fila del SP trae `origen_equipo` = `JERARQUIA` o `PLANTILLA`.
- **Emulación "solo su línea"**: si el objetivo está en la misma estructura de la fila que habilita la regla,
  puede emularlo quien tenga al objetivo colgando de su unidad (gerente → su sucursal, subdirector → su
  subdirección…). Nacional sigue siendo "cualquiera"; un objetivo en otra estructura sigue con las claves.
- **Respaldo** (`RADAR_FN_JERARQUIA_VIGENTE`): se usa la regla de antes (claves de la plantilla) si la estructura
  tiene `usa_jerarquia = 0` (interruptor nuevo en `RADAR_TC_ESTRUCTURA`), no hay mes publicado, el cierre está
  SUCIA o, en las que se generan desde la plantilla, la plantilla cambió después de la última carga de
  jerarquía. Por eso, **al final del ETL de plantilla** (y después de aplicar una carga en P6) corre
  `EXEC PORTAL.RADAR_SP_CARGA_ESTRUCTURA_EJECUTAR @usuario = 'etl';`. Mientras no corra, manda la plantilla.
- Con la jerarquía generada desde la plantilla el resultado es **el mismo** que antes (las pruebas lo
  comparan persona por persona); cambia cuando la jerarquía viene de otra fuente o se corrige con una carga.

**Población congelada (script 19).** Cada ejecución de una noticia o encuesta guarda a quién iba dirigida,
resuelto con la jerarquía del mes; si la jerarquía cambia después, la lista de esa ejecución no cambia.
Se administra en la pestaña Poblaciones de la pantalla Jerarquía o directo en SQL.

| Objeto | Qué hace |
|---|---|
| `RADAR_TB_EJECUCION_NOTICIA` | cada ejecución: `tipo_ejecucion` (`NOTICIA` / `ENCUESTA`), `id_version`, mes y estructura usados, raíz, filtros, estado (`CONGELADA` / `CANCELADA`) y `total_usuarios` |
| `RADAR_TD_EJECUCION_USUARIO` | la población: registro, nombre, puesto, cencos, nodo y unidad de origen, `es_titular` y `profundidad` (niveles debajo de la raíz). Un trigger impide cambiarla o borrarla (50208) |
| `RADAR_SP_EJECUCION_CONGELAR` | resuelve y guarda la población en una transacción. Raíz: `@registroRaiz` (sus dependientes, como en Mi equipo), `@claveNodoRaiz` (`'U:S2'`, `'R'`…, él incluido) o nada (toda la estructura). Filtros: `@profundidadMax`, `@soloOperativos`, `@clavePuesto`. No entra quien tiene un puesto inactivo |
| `RADAR_FN_EJECUCION_POBLACION` | la población de una ejecución `CONGELADA`, para que el proceso que genera las noticias haga `INSERT … SELECT` |
| `RADAR_SP_EJECUCION_AVANCE` | encuestas: total, contestaron, pendientes, % y respuestas de gente fuera de la población; luego quién contestó y quién falta |
| `RADAR_SP_EJECUCION_DETALLE` / `_CANCELAR` / `_DEPURAR` | ver una ejecución; cancelarla (la lista queda como evidencia); borrar canceladas o meses viejos |

En una ejecución `ENCUESTA`, `id_version` es el `IdVersion` de Captura Dinámica, y al congelar o cancelar
`PoblacionObjetivo` de esa versión queda en las personas distintas de sus ejecuciones congeladas (si ya no le
queda ninguna, no se toca). En `NOTICIA`, `id_version` es libre (el patrón o proceso que la genera). Congelar
exige la jerarquía publicada del mes con su cierre LISTA (50201, 50202); en el mes actual, si la plantilla
cambió después de la última jerarquía pide correr `RADAR_SP_CARGA_ESTRUCTURA_EJECUTAR` (50203). Errores 50200–50209.

```sql
DECLARE @id BIGINT;
EXEC PORTAL.RADAR_SP_EJECUCION_CONGELAR @tipo = 'ENCUESTA', @idVersion = 6, @idEstructura = 1,
     @registroRaiz = 99999999, @soloOperativos = 1, @usuario = 'admin', @idEjecucion = @id OUTPUT;
EXEC PORTAL.RADAR_SP_EJECUCION_AVANCE @idEjecucion = @id;
```

**Pantalla Jerarquía (script 20).** `/Jerarquia`, solo Administrador RADAR (menú lateral, debajo de
Estructuras y puestos). Archivos: `Controllers\JerarquiaController.cs`, `Data\JerarquiaRepositorio.cs`,
`Models\Jerarquia\`, `Views\Jerarquia\Index.cshtml`, `Scripts\radar-editor\22-jerarquia.js` (bundle
`~/bundles/radar-jerarquia`). Cuatro pestañas:

- **Estado**: por estructura, su situación (`En uso`, `Sin jerarquía`, `Pendiente de regenerar` = cierre SUCIA,
  `Plantilla más nueva`, `Apagada`), mes, personas y última carga; el interruptor `usa_jerarquia`; **Generar**
  (una o todas, `RADAR_SP_CARGA_ESTRUCTURA_EJECUTAR`) y **Regenerar** el cierre.
- **Árbol**: el árbol del mes plegable y con búsqueda; al elegir a una persona, sus superiores y dependientes.
  **Mover a** cambia de padre a una persona o unidad: crea una carga manual con el árbol publicado y ese cambio,
  la valida y muestra las diferencias; nada cambia hasta **Publicar**. En una estructura que se genera desde la
  plantilla, la siguiente generación (al final del ETL) deshace el cambio: lo que deba durar va en la plantilla.
- **Cargas**: historial de cargas de jerarquía con su detalle (altas, cambios, transferencias, bajas, errores).
- **Poblaciones**: las ejecuciones congeladas; **Nueva población** (encuesta o noticia, a toda la estructura, a
  los dependientes de una persona o a una unidad, con niveles, solo operativos o puesto) con **Vista previa**
  (`@simular = 1` de `RADAR_SP_EJECUCION_CONGELAR`: la lista sin guardar nada) antes de **Congelar**; **Avance**
  de las encuestas y **Cancelar**.

| SP (script 20) | Qué hace |
|---|---|
| `RADAR_SP_JERARQUIA_ADM_RESUMEN` | una fila por estructura con su situación, mes vigente, conteos y última carga |
| `RADAR_SP_JERARQUIA_ADM_ARBOL` | encabezado del mes y los nodos con padre, puesto y personas debajo |
| `RADAR_SP_JERARQUIA_ADM_MOVER` | carga manual con un nodo bajo otro padre, ya validada (errores 50210–50213); se publica con `RADAR_SP_CARGA_ESTRUCTURA_PUBLICAR` |
| `RADAR_SP_JERARQUIA_ADM_USA` | prende o apaga `usa_jerarquia` (50214) |
| `RADAR_SP_JERARQUIA_ADM_CARGAS` | las últimas cargas, de una estructura o de todas |
| `RADAR_SP_EJECUCION_ADM_LISTA` / `_ENCUESTAS` | lista de ejecuciones con nombres legibles; versiones de encuesta para elegir |

## P7 · Administrador de noticias (Requisitos_Final\Req_Administrador_Noticias.txt)

Pantalla `/Noticias` (rol Administrador RADAR). Archivos: `SQL\07_RADAR_admin_noticias.sql` (SP `RADAR_SP_ADM_*`,
sin tablas nuevas), `Controllers\NoticiasController.cs`, `Data\NoticiasRepositorio.cs`, `Servicios\ValidadorNoticias.cs`,
`Models\Noticias\`, `Views\Noticias\`, scripts `12-noticias-comun.js` (vista previa, selectores de icono/color/acción),
`13-noticias-editor.js` (integración con P2), `14-noticias-admin.js`, `15-noticias-asistente.js`, `16-noticias-catalogos.js`.

- **Estructura y noticias:** árbol Vista › Sección › Grupo; cada formulario dice a qué pertenece y qué contiene.
  Noticias del grupo con filtro, editar, duplicar (p. ej. para otra persona), activar/desactivar y asignar acción en lote.
- **Asistente de noticia (6 pasos):** ubicación y persona (búsqueda en la plantilla vigente) → plantilla → contenido
  (solo los campos que usa la plantilla, con selector de icono y de color) → acción → relación padre/hija → vigencia.
  Vista previa en vivo en un iframe sin scripts: con datos, esqueleto o código generado (mismo reemplazo que
  `RADAR_SP_GET_NOTICIAS_SECCION`, con valores de ejemplo para lo vacío).
- **Plantillas:** editor HTML con menú de comodines, esqueletos iniciales y las mismas tres vistas previas.
- **Acciones:** tipos de objeto (clase Modal, Modal_Popup, Vista, Link, Vacio) y objetos, con campos según la clase.
- **Iconos y colores:** catálogos `RADAR_TC_ICONO` / `RADAR_TC_COLOR` que alimentan los selectores.
- **Filtro por uso en páginas** (árbol de Estructura): *Todas*, *Sin usar en ninguna página*, *Usadas en alguna página* o *Usadas en la página…* (cada página activa del editor; las no publicadas dicen "borrador"). Sale de `RADAR_FN_ADM_PAGINAS` (07): un grupo cuenta como usado también donde está colocada su sección. Los padres que no cumplen el filtro se ven atenuados como contexto; al pasar el mouse sobre un elemento se ven las páginas donde aparece.
- **Reglas:** pestaña con las reglas de validación (campos, longitudes y errores 50100–50119).
- **Integración con P2:** la paleta trae lo nuevo (botón "Recargar"); el panel de propiedades de un bloque de grupo
  o de sección lista sus noticias y permite cambiarles la acción.

## P8 · Versionamiento, publicación y roles (requisitos 2 y 3)

Archivos: `SQL\08_RADAR_publicacion_roles.sql` (4 tablas + 3 columnas en `RADAR_TC_DISENO_VERSION`; `07` ganó
`@soloValidar` en los SP de guardar y `@activo` en `RADAR_SP_ADM_GUARDAR_NOTICIA`), `Data\SesionBd.cs`,
`Data\PublicacionRepositorio.cs`, `Servicios\ServicioContenido.cs`, `ServicioPublicacion.cs`, `ServicioRoles.cs`,
`Controllers\PublicacionController.cs`, `RolesController.cs`, `Views\Publicacion\`, `Views\Roles\`, scripts
`17-publicacion-comun.js`, `18-publicacion.js`, `19-shell.js`, `20-roles.js`.

**2a · ¿Qué se versiona?** Antes, una versión de página guardaba solo el layout (bloques y conexiones); el
contenido se escribía directo en producción. Ahora:

- La **versión de página** guarda el layout, una foto del estado de las vistas, secciones y grupos a los que apunta
  (`contenido_json`), cuántas personas la ven (`poblacion`) y el resumen de lo que cambió (`resumen_json`).
- El **contenido** (vistas, secciones, grupos, noticias, plantillas y acciones) tiene su propio historial:
  `RADAR_TC_CAMBIO_CONTENIDO` (cada cambio, con quién y qué) y `RADAR_TC_PUBLICACION_CONTENIDO` (cada publicación).

**2c / 2d · Cambios pendientes.** Guardar en Noticias ya no toca lo que lee el portal: el cambio se revisa con las
mismas reglas (`@soloValidar = 1`, sin escribir) y queda pendiente. El administrador muestra producción + pendientes
y marca lo que está "sin publicar". Activar, inactivar y reemplazar también quedan pendientes. Al publicar se aplican
con los SP de siempre en **una transacción** (todo o nada), en este orden: activaciones de padres a hijos → cambios
→ inactivaciones de hijos a padres. Excepciones que no afectan a nadie: el alta de una vista, sección, grupo,
plantilla o acción se crea directo (aviso "nuevo") para poder colocarla en el editor; una **noticia nueva** nace
inactiva y se activa al publicar; iconos y colores se guardan directo.

**2e · Resumen y conflictos.** Antes de publicar (pantalla Publicación o botón Publicar del editor) se ve qué cambia,
en qué páginas publicadas se nota, a cuántas personas y los conflictos (`RADAR_SP_PUB_CONFLICTOS`): bloques que
apuntan a algo inactivo o vencido y noticias con acción, tipo o plantilla inactiva (impiden publicar); acciones rotas
(Link sin liga, Vista sin destino, modal sin #id), grupos vacíos e hijas con padre inactivo (avisos). Al **restaurar**
una versión se revisa lo mismo y lo que cambió desde que se publicó (`RADAR_SP_PUB_REVISAR_VERSION`).

**2b · Población objetivo.** `RADAR_FN_PAGINA_PERSONAS` aplica a toda la plantilla vigente la misma regla de
variantes que el portal; el resumen dice cuántas personas verán la página, de qué estructura y puesto, y qué página
ven hoy. Publicar exige marcar "Confirmo…" (el servidor lo vuelve a pedir: error 50131). Una página se puede publicar
junto con los cambios de contenido que la tocan.

**3 · Roles** (`RADAR_TC_ROL`, `RADAR_TC_USUARIO_ROL`, `RADAR_TC_USUARIO_ROL_GRUPO`; pantalla Roles y accesos):

| Rol | Páginas | Estructura, plantillas y acciones | Noticias | Publicar | Permisos, cargas, roles |
|---|---|---|---|---|---|
| ADMIN · Administrador RADAR | Sí | Sí | Todas | Sí | Sí |
| STAFF · Staff de contenidos | Editar | Sí (pendiente) | Todas (pendiente) | No | No |
| GESTOR · Gestor de grupos | No | Solo ver | Solo de sus grupos (pendiente) | No | No |

**Primeros administradores.** En una instalación nueva nadie tiene rol y nadie entra a las pantallas de
administración. Al final del script 08 está la lista `@administradores` (por registro, sin dominio): se les da
el rol ADMIN si no lo tienen. Cámbiala antes de ejecutarlo; a los demás se les da el rol desde `~/Roles`.

Sigue siendo ADMIN quien tenga el rol de `RadarEditor:Roles`. Filtro nuevo: `[AutorizaRadar("ADMIN", "STAFF")]`;
`[AutorizaEditor]` = solo ADMIN. El usuario se compara con `User.Identity.Name` completo o solo con lo que va
después de `\` (el registro).

**Estilo.** Las pantallas de administración usan la paleta del Administrador de catálogos (vino `#8f1d22`, fondo
gris claro, tarjetas blancas, mosaicos oscuros): encabezado con la marca y la sesión, barra lateral con navegación por
rol e indicadores. El contenedor de cada pantalla lleva la clase `ra-shell` y el parcial `_RadarAdminNav`.

**Sitio de prueba.** La barra oscura de arriba solo existe ahí: simula con qué usuario entras (`?u=`) y abre la
pantalla que esa persona usaría ("¿Para qué sirve esta barra?" lo explica). Usuarios nuevos: `ana_staff` (staff) y
`gestor_kpis` (gestor de KPIs Sucursal y Ofertas navideñas), sembrados por `semilla-roles.sql`.

Decisiones a revisar: solo ADMIN publica (el staff y el gestor preparan); el staff y el gestor solo descartan sus
propios pendientes; las personas por cambio son los destinatarios de las noticias que toca (con varios cambios
elegidos se suman); los conflictos con pendientes se calculan con todos los pendientes, no solo los elegidos;
mientras se aplica una publicación, una lectura con `NOLOCK` del portal podría ver la transacción a medias por
milisegundos (es el momento de publicar).
## Requisito1 · Conexión de noticias y encuestas

**Punto 1 · Conectar un objeto con un elemento superior o inferior.** Una noticia (el objeto que vive dentro de un
grupo) puede conectarse con **cualquier** vista, sección y/o grupo de noticias, aunque no sean los suyos en la
jerarquía VISTA-SECCION-GRUPO-NOTICIA. Se guarda en tres columnas nuevas de `RADAR_TC_NOTICIA` (en `SQL\06`):
`[IdVistaDestino] [int] NULL`, `[IdSeccionDestino] [int] NULL`, `[IdGrupoNoticiaDestino] [int] NULL`; cada una es
opcional e independiente (ninguna, una o varias).

- **En el editor de páginas:** al elegir un bloque de grupo o sección, cada noticia del panel tiene el botón
  **Conectar** (ícono de curva). Abre "Conectar noticia #N" con tres listas (vista, sección y grupo destino, con su
  ruta) y **Elegir en el lienzo**: el siguiente clic en un bloque lo pone como destino (Esc cancela). La conexión se
  dibuja en el lienzo como flecha **morada punteada** con el número de la noticia, desde el bloque de la noticia hasta
  el bloque destino (si los dos están en el lienzo abierto).
- **En el administrador:** paso **5. Relación** del asistente, sección "¿Se conecta con otro elemento?"; la lista
  de noticias muestra la conexión en la columna Relación.
- Reglas: el destino debe existir y estar activo (50140). Queda como cambio pendiente y se publica como cualquier
  otro (P8); si después el destino se inactiva, el resumen de publicación lo marca como aviso.
- Portal: `RADAR_SP_GET_NOTICIAS_SECCION` regresa las tres columnas y reemplaza los comodines `{id_vista_destino}`,
  `{id_seccion_destino}` e `{id_grupo_destino}`, para que la plantilla los ponga, por ejemplo, en
  `data-vista-destino="{id_vista_destino}"`. **Pendiente:** definir con el equipo del portal qué hace el clic
  (navegar, abrir o resaltar el destino).

**Punto 2 · Encuesta en ENCUESTA DINAMICA.** En el paso **4. Acción**, si la acción elegida es de tipo
`ENCUESTA DINAMICA`, aparece **Encuesta**: un buscador y la lista de encuestas por nombre; es obligatoria (50141) y
se guarda su id en `RADAR_TC_NOTICIA.[IdEncuesta] [int] NULL`. Con otra acción no aplica y se borra.

- Las encuestas salen del **módulo Captura Dinámica** (ver la sección siguiente) por la vista
  `PORTAL.RADAR_VW_ENCUESTA` (07). Sin el módulo, la vista lee la tabla de ejemplo `RADAR_TC_ENCUESTA` (06).
  Solo se pueden elegir encuestas **publicadas y dentro de sus fechas** (50142).
- El tipo `ENCUESTA DINAMICA` viene **inactivo** en EJEMPLO v16 y sin acciones: en el sitio de prueba
  `semilla-requisito1.sql` lo activa y crea la acción "Responder encuesta"; en producción se hace desde
  Noticias → Acciones.
- Portal: el SP regresa `IdEncuesta`, reemplaza `{id_encuesta}` y, en `{onClic}`, abre la encuesta en un modal.

Decisiones a revisar: los ids son `int` como pide el requerimiento (las tablas usan `bigint`); el gestor de grupos
solo ve en las listas de destino su propia rama del árbol; los procesos que generan noticias (`RADAR_STG_NOTICIA`,
patrones) no copian todavía estas columnas.

## Encuestas · módulo Captura Dinámica

`Codigo/CapturaDinamica/` es el módulo de encuestas (constructor, captura, resultados, Excel, Mis respuestas, grid).
Es copia del repositorio `ModuloCapturaDinamico` (commit `da427c4`); su manual técnico está en
`CapturaDinamica/LEEME_CapturasDinamicas.md` y el de usuario en `Manual_Usuario_CapturaDinamica.pdf`
(fuente en `CapturaDinamica/Documentacion/ManualUsuario`). Desde la copia se le agregó: Id interno de las opciones,
consulta SQL de las respuestas, Id en el Excel y apertura desde una noticia; el manual de RADAR lo explica en su sección 15.
Si el portal ya tiene el módulo instalado, **no hay que volver a copiarlo**: solo hacer los pasos de base de datos.

**Cómo se conecta con las noticias**

| Dónde | Qué pasa |
|---|---|
| Base de datos (07) | La vista `PORTAL.RADAR_VW_ENCUESTA` lee `portal.capturadinamica_tp_encuesta` y su última versión **publicada** (`IdEstatus = 2`). `vigente = 1` si la encuesta está activa y hoy está dentro de sus fechas (sin fecha = sin límite). |
| Administrador de noticias | Paso **4. Acción**: con una acción de tipo `ENCUESTA DINAMICA` aparece **Encuesta** con las encuestas vigentes del módulo (`RADAR_SP_ADM_ENCUESTAS`). Al guardar se valida que siga vigente (50142). |
| Acciones `Modal_Popup` | En **Parámetro de la acción** hay una lista de encuestas del módulo: al elegir una, el parámetro queda en `../CapturasDinamicas/CapturaParcial/{id}` (la vista parcial que abre el portal). Con `ENCUESTA DINAMICA` el parámetro se oculta porque no se usa. |
| Modal **Asignar acción** (editor de páginas y Noticias) | Igual que en el asistente: con `ENCUESTA DINAMICA` pide la encuesta (obligatoria, se guarda en `IdEncuesta`) y oculta el parámetro; con `Modal_Popup` la casilla del parámetro trae la lista de encuestas. `RADAR_SP_ADM_NOTICIA_ACCION` valida 50141/50142 y borra `IdEncuesta` al asignar otra acción. |
| Publicación (08) | Si la encuesta de una noticia ya no está publicada o venció, el resumen de publicación lo marca. |
| Página final (06) | `RADAR_SP_GET_NOTICIAS_SECCION` pone en `{onClic}` `RadarEncuesta.abrir(this, IdEncuesta, event)` en lugar de `fn_obtieneOnclic` (solo para `ENCUESTA DINAMICA` con encuesta). |
| Navegador | `Scripts/radar-portal/radar-encuesta.js` (va en el bundle `~/bundles/radar-portal`) abre un modal y carga `/CapturasDinamicas/CapturaParcial/{id}`. La captura toma al usuario del objeto `Token` del portal y guarda en las tablas del módulo. |

**Instalación**

1. Base de datos, en este orden: `Script_CapturaDinamica.sql` (si el portal aún no tiene las tablas
   `portal.capturadinamica_*`), luego `06`, `07` y `08`. El `07` avisa cuál fuente usa:
   *"RADAR_VW_ENCUESTA lee las encuestas del módulo Captura Dinámica."* Si dice *AVISO … tabla de ejemplo*, el módulo
   no estaba instalado: instalarlo y volver a ejecutar el `07`.
2. Código (solo si el portal no tiene el módulo): copiar `CapturaDinamica/Controllers`, `Models`, `DataAccess`,
   `Views`, `CSS` y `Scripts` a las mismas carpetas del portal e incluirlos en el `.csproj`
   (detalle en `LEEME_CapturasDinamicas.md`).
3. `Web.config`: `<add key="CapturaDinamica:NombreConexion" value="CNN" />` (la misma base que RADAR).
4. Nada más en RADAR: `radar-encuesta.js` ya va en `~/bundles/radar-portal` y el encabezado
   (`_RadarEncabezadoUsuario`) le da la ruta de la captura (`data-radar-encuesta-url`).

**Notas**

- **Respuestas por base de datos:** en el administrador del módulo, el botón con ícono de base de datos de cada encuesta
  abre la consulta SQL ya armada con su Id, en tres formas: detalle (una fila por valor contestado), una fila por
  persona y pregunta (`STRING_AGG`), y resumen por opción. Se copia y se ejecuta en SSMS. Las respuestas están en
  `portal.capturadinamica_tp_respuestaencuesta` (una por persona) y `..._tp_respuestapregunta` (una por valor);
  no guardan desde qué noticia se contestó (las noticias de una encuesta: `RADAR_TC_NOTICIA.IdEncuesta`).
  Cambio hecho sobre la copia del módulo (`cd.listado.js`, `_ListadoEncuestas.cshtml`), no en `ModuloCapturaDinamico`.
- **Id interno de las opciones:** en el constructor, cada opción (y cada fila/columna de matriz y opción de una lista
  de dato adicional) tiene a su izquierda un cuadro **Id** opcional, de hasta 50 caracteres, para ligar las respuestas con
  otras aplicaciones. Se guarda en `portal.capturadinamica_tp_preguntaopcion.IdInterno` (columna que agrega
  `Script_CapturaDinamica.sql` si falta) y sale en las tres consultas SQL como `IdInternoOpcion`, `IdInternoFila`,
  `IdInternoDetalle` (o `IdInterno` en la de una fila por persona). No se muestra a quien contesta y tampoco viaja
  al navegador en la captura ni en "Mis respuestas" (`EncuestaEditor.SinIdsInternos()`). Se copia a la versión nueva
  al editar una encuesta publicada. No aplica a la multiselección dependiente ni a "Otro".
  En el Excel: la hoja **Respuestas** agrega una columna "· Id interno" junto a cada pregunta que tenga Id
  (opción·sub-opción o fila·columna en matriz) y la hoja **Resumen** una columna final "Id interno";
  si la encuesta no tiene Id, el Excel queda igual que antes.
- Mientras se emula ("Ver como") no se abren encuestas: emular es de solo lectura (RN-17).
- El modal usa la vista parcial del módulo, que trae su CSS y sus scripts; no hace falta cargarlos en el `_Layout`.
- En el sitio de prueba el módulo usa la misma base `RADAR_PRUEBA` y carga 5 encuestas de ejemplo
  (`CapturaDinamica:CargarDatosPrueba`); se administran en `/CapturasDinamicas/Administrador`.

## Página del usuario /radar/home (Requisitos_Radar, capturas 1 a 9)

`http://<portal>/radar/home` pinta, para la persona que entra (o la que emula con "Ver como"), las **vistas →
secciones → grupos → noticias** que tiene configuradas en RADAR, con el encabezado del mock (logo, "Hola,
nombre", puesto · sucursal, Ver como, campana, ayuda y avatar). Es responsiva: en celular todo va a lo ancho, en
tableta se usa `ancho_col_md` y en pantalla grande `ancho_col`.

**Base de datos (`SQL\12_RADAR_home_tablero.sql`).** Columnas nuevas, todas opcionales:

| Tabla | Columnas | Para qué |
|---|---|---|
| `RADAR_TC_VISTA` | `en_inicio`, `tipo_vista` (`NOTICIAS`/`TABLERO`), `IdEncuesta` | vistas que se ven al entrar; las demás son **bajo demanda**. Un TABLERO se calcula con las capturas de su encuesta |
| `RADAR_TC_SECCION` | `fila`, `columna`, `ancho_col`, `ancho_col_md` (1-12), `tipo_seccion`, `parametro_seccion`, `mostrar_titulo` | acomodo en columnas que se cambia desde la base: secciones con la misma `fila` van lado a lado, con la misma `columna` se apilan; el ancho es el de la primera sección de la columna (si nadie lo dice, se reparten los 12) |
| `RADAR_TC_GRUPO_NOTICIA` | `ancho_col`, `ancho_col_md`, `carrusel`, `elementos_visibles` | grupos lado a lado y **carrusel** izquierda-derecha configurable (flechas, teclado y deslizar) |

SP nuevos: `RADAR_SP_HOME_ESTRUCTURA` (vistas de inicio o una vista, con sus secciones y grupos; solo vistas
vigentes con noticias para la persona o de tipo TABLERO), `RADAR_SP_HOME_ACCION` (la acción de una noticia, solo
si es de la persona) y `RADAR_SP_HOME_PERSONA` (persona y su **equipo**: los puestos de alcance PROPIO dentro del
alcance de su puesto, script 11). Las noticias se leen con el mismo `RADAR_SP_GET_NOTICIAS_SECCION`.

**Acciones de una noticia** (`ValidarLink` del portal; si la página no lo tiene, lo resuelve `radar-home.js`):

| Configuración en Noticias › Acciones | Qué pasa al dar clic |
|---|---|
| POPUP_HTML (clase `Modal`) | abre `#promptsModalHTML` con la imagen y/o el texto HTML del objeto |
| PARCIAL_POPUP (`Modal_Popup`) | carga en el modal la vista parcial de `accion_persona` (una encuesta del módulo se abre como `CapturaParcial`) |
| ENCUESTA DINAMICA | abre la encuesta (`IdEncuesta`) en su modal; **si la noticia tiene `IdVistaDestino`**, al guardar se cierra la captura y aparece esa vista (ej. Accesos rápidos › Mis Cantadas → tablero "Ventas cantadas") |
| VISTA_PARCIAL (`Vista`) con `IdVistaDestino` | agrega la vista al final de la página; un segundo clic la enfoca; la vista bajo demanda tiene botón para cerrarla |
| GRID_DINAMICO | ejecuta la consulta de la noticia (`id_consulta`) y la muestra en la sección `CONSULTA` de su vista destino o, sin vista destino, de la vista donde está la noticia (script 16, ver abajo) |
| HIPERVINCULO / VACIO | el vínculo de la plantilla / nada |

**Tablero de una encuesta** (`tipo_vista = 'TABLERO'`; capturas 3 a 9). Cada sección dice qué zona es con
`tipo_seccion`; las zonas las llena `radar-tablero.js` con `/RadarInicio/Tablero` y además pintan las noticias de
sus grupos (por ejemplo los botones "Historial ventas", "Rachas", "Citas"):

1. `CONTEOS`: total, en el mes, en la semana y hoy (y la suma del primer campo numérico). Elegir uno reinicia el
   flujo y limpia 3, 4 y 5.
2. `PERIODO`: semana (la actual por omisión, nunca futura), **% de captura diaria** (días hábiles con captura) y
   **racha** (días hábiles seguidos con o sin capturas).
3. `FILTROS`: se arman de lo elegido en 1 con las columnas del grid de la encuesta: una opción por respuesta de
   las preguntas de opciones (KPI, estatus…) y "≥ umbral" de las numéricas (`parametro_seccion = 'umbral=100000'`).
   Si la persona tiene equipo, aquí están las pestañas **Mis capturas / Mi equipo** y la lista de ejecutivos.
4. `GRID`: la consulta dinámica con las **columnas configuradas en el grid de la encuesta** (las sensibles se
   enmascaran según el perfil, como en el módulo). En "Mi equipo" sin persona elegida es un renglón por ejecutivo
   con capturas, semana, hoy, % de captura, "Captura semana Sí/No" y **Rachas**; al elegir uno se ven sus capturas.
5. `DETALLE`: la encuesta para capturar (**Nueva**) o, al elegir un renglón propio, la misma encuesta con su campo
   llave precargado para modificar la venta (se guarda como captura nueva y el grid muestra la última por llave).
   Las capturas del equipo se ven en solo lectura. Al guardar se recalculan 1 a 4.

El módulo de encuestas permite una sola captura abierta en la página: si hay dos tableros, la tiene el último que
se usó y el otro muestra "Abrir la captura aquí".

**Lista de una consulta + encuesta** (`SQL\16_RADAR_home_consulta.sql`; en cualquier vista, no solo tableros).
Para datos que **no** son capturas de la encuesta (prospectos, clientes, cartera de otra tabla). Ejemplo: Mi Avance
→ tarjetas "Prospectos del mes", "Prospectos última semana"… → pestañas "Todas (7) | Clientes (3)…" → lista con
lápiz → la encuesta a la derecha con el número de cliente ya puesto.

- Sección `CONSULTA`: la lista. Sale de una consulta de `RADAR_TC_CONSULTA` (`detalle_consulta`): al abrir la vista,
  la del parámetro `consulta=N`; al dar clic en una noticia **GRID_DINAMICO** (tarjeta o pestaña), la `id_consulta`
  de esa noticia. La noticia elegida queda marcada.
- Sección `ENCUESTA`: donde se abre la encuesta del renglón (acomódala con `fila`/`columna`/`ancho_col`, por ejemplo
  lista con ancho 8 y encuesta con ancho 4 en la misma fila). Si la vista no la tiene, la encuesta se abre en un modal.
- Parámetro de la sección `CONSULTA` (`parametro_seccion`, separado por `;`):

  | Clave | Qué hace |
  |---|---|
  | `consulta=8` | consulta que se ejecuta al abrir la vista (opcional; sin ella dice "Elige una opción") |
  | `encuesta=4` | encuesta que abre el lápiz |
  | `llave=NoCliente` | columna cuyo valor se pone en el **campo llave** de la encuesta (si ya tiene captura, carga la última para actualizarla) |
  | `titulo=Cliente` | columna que se muestra como título de la captura |
  | `pestanas=Tipo` | arma las pestañas "Todas (n) \| valor (n)" con esa columna (opcional) |
  | `html=Combinada,val1` | columnas que traen HTML y se pintan tal cual (las demás se pintan como texto) |
  | `ocultar=NoticiaID,Contenedor` | columnas que no se muestran (también las que empiezan con `_`) |

- La consulta puede usar `@registro` (o `@numEmpleado`), `@cvePuesto`, `@cencos`, `@origenID`, `@estructuraID`,
  `@idNoticia` y `@idSeccion`. Se ejecuta **en solo lectura** (la aplicación deshace cualquier cambio) y muestra hasta
  1,000 renglones. Si falla, la persona ve "No se pudo obtener la lista (consulta #N)" y el detalle queda en el log.
- Al guardar la captura, la lista se vuelve a leer (conserva pestaña, búsqueda y renglón): si la consulta junta las
  capturas de la encuesta (por ejemplo una columna "Última visita"), se ve al momento.

Configurarlo (después del 16):

```sql
-- La lista y la encuesta, lado a lado (# de tu vista y de tus secciones)
UPDATE PORTAL.RADAR_TC_SECCION SET tipo_seccion = 'CONSULTA', fila = 2, columna = 1, ancho_col = 8, ancho_col_md = 12,
       parametro_seccion = N'consulta=8; encuesta=4; llave=NoCliente; titulo=Cliente; pestanas=Tipo'
 WHERE id_seccion = 7;
-- (una sección nueva o una existente de la misma vista)
UPDATE PORTAL.RADAR_TC_SECCION SET tipo_seccion = 'ENCUESTA', fila = 2, columna = 2, ancho_col = 4, ancho_col_md = 12
 WHERE id_seccion = 9;
-- Las tarjetas / pestañas: acción GRID_DINAMICO y su consulta
UPDATE PORTAL.RADAR_TC_NOTICIA SET id_objeto = 26, id_consulta = 8 WHERE id_noticia = 21;
```

**Configurarlo en el portal.** Después del 12, llena la sección "TU CONFIGURACIÓN" de `SQL\13_RADAR_home_configurar.sql` con los # de tus vistas, grupos y noticias y los nombres de tus encuestas, y ejecútalo: con `@aplicar = 0` solo valida y muestra cómo quedaría; con `@aplicar = 1` guarda. No uses `semilla-home.sql` en el portal (es del sitio de prueba). Para ver en un portal de prueba los mismos ejemplos del sitio de prueba, ejecuta `14_RADAR_home_ejemplos.sql` indicando el # de una noticia que la persona ya ve (copia de ella su persona, puesto, cencos y origen) y copia `Content/radar-home-ejemplo.svg` (la imagen del ejemplo "Modal imagen").

**En el portal.** Copiar los archivos nuevos (`Controllers/RadarInicioController.cs`, `Data/HomeRepositorio.cs`,
`Models/Home/`, `Render/HomeRender.cs`, `Servicios/TableroServicio.cs`, `Views/RadarInicio/`,
`Scripts/radar-portal/radar-home.js`, `radar-tablero.js` y `radar-consulta.js`, `radar-encuesta.js`, `Content/radar-home.css`) y los bundles de
`RadarEditorBundles.cs`, y registrar la ruta **antes** de la de RADAR (el portal ya tiene `RadarController`):

```csharp
routes.MapRoute("RadarHome", "radar/home", new { controller = "RadarInicio", action = "Home" });
```

**En el sitio de prueba** (`preparar-base.ps1` ya corre el 12 y `semilla-home.sql`; las encuestas "Ventas
cantadas" y "Gestión de citas" con capturas de cinco semanas las crea el sitio al iniciar, `src\SemillaTableros.cs`):
`http://localhost:5080/radar/home?u=DOM%5C99999999` (Gerente Plaza, con equipo en la sucursal Nuevo León). Al
entrar: Indicadores, Menús generales (carruseles) y **Ejemplos de acciones** (una noticia por tipo de acción).
Accesos rápidos abre los tableros: Mis Cantadas (encuesta y luego su tablero), Oportunidades, Gestión Citas.
**Mi Avance** abre la lista de una consulta (`semilla-consulta.sql`; si al preparar la base la encuesta aún no existía, vuélvelo a ejecutar después de iniciar el sitio): las
tarjetas cargan prospectos de `PORTAL.RADAR_EJEMPLO_PROSPECTO` (tabla solo del sitio de prueba), con pestañas por
tipo, y el lápiz abre "Seguimiento de visitas a clientes" a la derecha.

## Contrato JSON de los controladores

Todas las acciones de datos responden `{ Ok, Mensaje, Codigo, Datos }`. `Codigo = 50011`: la página la
tiene otro usuario (RN-11). Fechas en el formato de MVC 5: `"\/Date(1795631753593)\/"`. Los POST mandan el
token antifalsificación en el encabezado `RequestVerificationToken` (o en el campo
`__RequestVerificationToken`, que usa `Liberar` al cerrar la pestaña).

| Controlador | Acciones |
|---|---|
| `Diseno` | `Index`, `Paginas`, `Catalogos`, `GuardarPagina`, `DuplicarPagina`, `Editor`, `Paleta`, `CargarLienzo`, `GuardarLienzo`, `Renovar`, `Liberar`, `Publicar`, `Versiones`, `Restaurar`, `BuscarEmpleado`, `VistaPrevia` |
| `Permisos` | `Index`, `Catalogos`, `Lista`, `Guardar`, `Desactivar`, `Probar`, `BuscarPersona`, `Bitacora`, `BitacoraCsv` |
| `Cargas` | `Index`, `Subir` (multipart), `Detalle`, `Aplicar`, `Cancelar`, `Historial`, `Errores` (CSV), `Layout` (CSV) |
| `Emulacion` | `Buscar`, `Catalogos`, `Iniciar`, `Terminar`, `CambiarEstructura`, `Contexto` |
| `Diseno` (P8) | `ResumenPublicacion`, `Publicar(confirmaPoblacion, idsCambios)`, `RevisarVersion` |
| `Publicacion` | `Index`, `Indicadores`, `Cambios`, `Resumen`, `Publicar`, `Descartar`, `Historial` |
| `Roles` | `Index`, `Catalogos`, `Lista`, `Guardar`, `Activar` |
| `RadarInicio` | `Home` (/radar/home), `Vista(id)`, `Accion(id)`, `Tablero(IdVista, Semana, Kpi, Filtro, Modo, Ejecutivo)` |

## Probarlo en esta compu (sitio de prueba)

`Pruebas/sitio` es un sitio MVC 5 mínimo que compila el código de `MVC/` tal cual, más un controlador
`Portal` que simula `RadarController`. Usa SQL Server LocalDB (base `RADAR_PRUEBA`, no toca `INT_COMER`),
IIS Express y el SDK de .NET, y carga Bootstrap y jQuery del CDN. El usuario se simula con `?u=` (la
barra gris de arriba cambia entre administrador, staff, subdirector, gerente sin regla y el BDM en
4 estructuras). En PowerShell:

```powershell
cd Codigo\Pruebas\sitio
.\preparar-base.ps1      # borra y vuelve a crear RADAR_PRUEBA con los EJEMPLO v16, 01-08, 11, 12 y datos de prueba
.\iniciar-sitio.ps1      # compila y levanta http://localhost:5080 (Q para detener)
```

Si PowerShell no deja ejecutar scripts: `Set-ExecutionPolicy -Scope Process Bypass` en esa misma ventana.
Cada vez que cambie algo en `MVC/`, basta con volver a correr `iniciar-sitio.ps1`.

**Con Visual Studio 2022** (carga de trabajo "Desarrollo de ASP.NET y web"):

1. Una sola vez: `.\preparar-base.ps1` (crea la base `RADAR_PRUEBA`).
2. Abrir `Codigo\Pruebas\sitio\RadarPrueba.sln` y presionar **F5**: compila, levanta IIS Express en
   http://localhost:5080 y abre el editor como administrador. Se pueden poner puntos de interrupción
   en controladores, repositorios, render y servicio de emulación.
3. En el Explorador de soluciones, la carpeta **Radar** y las vistas, scripts y estilos son *enlaces* a
   `Codigo\MVC`: lo que se edite ahí cambia los archivos reales. Al compilar se copian a la raíz del sitio
   (no editar esas copias). Si se cambia una vista o un script con el sitio corriendo, recompilar
   (Ctrl+Shift+B) y recargar la página.
4. Solo son del sitio de prueba: `Global.asax`, `Web.config`, `Views\Web.config`, `Views\_ViewStart`,
   `Views\Shared\_Layout`, `Views\Portal` y `Controllers\PortalController.cs`.

## Instalarlo en otra compu (desde GitHub)

El proyecto está en un repositorio **privado**: https://github.com/horasrc/radar-noticias (rama `main`).
Trae `Codigo`, `Requisitos` y `Requisitos_Final`; `preparar-base.ps1` necesita los `EJEMPLO_*_v16` de
`Requisitos_Final`, así que la carpeta debe clonarse completa.

**Requisitos de la compu** (una sola vez):

| Qué | Para qué | Cómo se obtiene |
|---|---|---|
| Git para Windows | Clonar y sincronizar | https://git-scm.com/download/win (trae el inicio de sesión de GitHub por navegador) |
| SDK de .NET (6 u 8) | Compilar el sitio (`dotnet build`, apunta a .NET Framework 4.8) | https://dotnet.microsoft.com/download |
| .NET Framework 4.8 | Ejecutar el sitio | Ya viene en Windows 10 y 11 |
| IIS Express | Levantar http://localhost:5080 | Visual Studio 2022 (carga "Desarrollo de ASP.NET y web") o el instalador de IIS Express |
| SQL Server LocalDB | La base `RADAR_PRUEBA` | Visual Studio, o SQL Server Express eligiendo "LocalDB" |
| `sqlcmd` | Ejecutar los scripts SQL | "Microsoft Command Line Utilities for SQL Server" (ODBC); `preparar-base.ps1` lo busca solo |
| Internet a cdn.jsdelivr.net | Bootstrap, jQuery e iconos | Si la red de la empresa lo bloquea, las pantallas salen sin estilo |

Comprobar en PowerShell: `git --version`, `dotnet --version`, `sqllocaldb info` y `sqlcmd -?`.

**Primera vez:**

```powershell
cd $HOME\Documents
git clone https://github.com/horasrc/radar-noticias.git     # pide iniciar sesión en GitHub (repo privado)
cd radar-noticias\Codigo\Pruebas\sitio
Set-ExecutionPolicy -Scope Process Bypass                     # solo para esta ventana
.\preparar-base.ps1      # crea RADAR_PRUEBA: EJEMPLO v16, SQL 01-08 y 11, plantilla, página publicada y roles
.\iniciar-sitio.ps1      # compila y abre http://localhost:5080 (Q para detener)
```

La base se crea desde cero: trae la página "Portal Sucursal" publicada y los usuarios de la barra del sitio de
prueba (Administrador, Ana · staff, Gabriel · gestor, Sofía, Rigoberto, Juan, Pedro, Gerente Plaza), pero no lo que se
haya creado a mano en otra compu (para eso, el ejemplo de Navidad del manual se repite en unos minutos).

**Sin Git: descargar el ZIP** (para solo probarlo):

1. Entrar a https://github.com/horasrc/radar-noticias con la cuenta de GitHub (el repo es privado: sin sesión
   aparece "404") → botón verde **Code** → **Download ZIP**.
2. Descomprimir en una ruta corta, p. ej. `C:\Proyectos\radar-noticias-main`; adentro deben quedar directamente
   `Codigo`, `Requisitos` y `Requisitos_Final`.
3. Windows marca los archivos del ZIP como descargados de internet. Desbloquearlos y seguir como en "Primera vez":

```powershell
cd C:\Proyectos\radar-noticias-main
Get-ChildItem -Recurse | Unblock-File
cd Codigo\Pruebas\sitio
Set-ExecutionPolicy -Scope Process Bypass
.\preparar-base.ps1
.\iniciar-sitio.ps1
```

El ZIP es una copia fija: no se puede hacer `git pull` ni `git push`. Para tener cambios nuevos, bajar el ZIP otra vez
(y volver a correr `.\preparar-base.ps1` si cambió algo en `Codigo\SQL`). Para trabajar en las dos compus, mejor
instalar Git y clonar.

**Mantener las dos compus iguales:**

```powershell
git pull                          # antes de trabajar: trae lo que se subió desde la otra compu
git add -A
git commit -m "qué cambié"
git push                          # al terminar
```

Si cambió algo en `Codigo\SQL`, volver a correr `.\preparar-base.ps1` (borra y recrea la base de prueba) o solo
el script cambiado con `sqlcmd -S "(localdb)\MSSQLLocalDB" -E -I -d RADAR_PRUEBA -f 65001 -i <archivo>`.
Después, `.\iniciar-sitio.ps1`.

**Problemas comunes:**

| Mensaje | Qué hacer |
|---|---|
| `No se encontró sqlcmd.exe` | Instalar las Command Line Utilities de SQL Server y abrir otra ventana de PowerShell |
| `No se encontró IIS Express` | Instalar IIS Express o Visual Studio con la carga de ASP.NET |
| `No se encontró el SDK de .NET` | Instalar el SDK y abrir otra ventana |
| No se puede cargar el script… ejecución de scripts deshabilitada | `Set-ExecutionPolicy -Scope Process Bypass` en esa ventana |
| El puerto 5080 está ocupado | `.\iniciar-sitio.ps1 -Puerto 5090` |
| Acentos como "PÃ¡ginas" | Las vistas `.cshtml` deben quedar en UTF-8 con BOM (`iniciar-sitio.ps1` lo corrige en las copias) |
| `git push` rechazado (fetch first) | `git pull` y luego `git push` otra vez |

## Pruebas

- **SQL:** `09_RADAR_pruebas_editor.sql` (36) y `10_RADAR_pruebas_plantilla.sql` (54: cargas con errores,
  RN-24, perfil en 4 estructuras, cartera del BDM, 10 casos de permisos incluido "solo su línea" y
  persona fuera de plantilla, RN-21, Probar = real, bitácora, RN-23, RN-25, RN-26, ETL = CSV, variantes
  por estructura + puesto y noticias por estructura). `Pruebas/sitio/prueba-jerarquia.sql` (63, scripts 17, 18 y 19:
  plantilla → árbol, dependientes = equipo de `RADAR_SP_HOME_PERSONA` en cada persona, SIN_CAMBIOS, árbol de
  8 niveles, carga inválida con ciclo, altas / cambios / transferencias / bajas, historia mensual, mes anterior
  rechazado con rollback, trigger SUCIA, validación vieja y generadores fuera del contrato o con falla; fase 2:
  Mi equipo y emulación iguales con y sin jerarquía para cada persona, una persona movida solo en la jerarquía
  cambia de equipo y de "línea", y los respaldos: plantilla más nueva, `usa_jerarquia = 0` y cierre SUCIA; fase 3:
  población de toda la estructura, de un gerente (= su Mi equipo), de un subdirector (= consulta
  DEPENDIENTES), por nodo, profundidad y puesto, avance de la encuesta, la población no cambia al mover a
  alguien después, no se puede modificar, errores 50200–50209, PoblacionObjetivo, cancelar y depurar).
- **Editor sin servidor:** `Pruebas/editor/probar-editor.ps1` (59 comprobaciones con mouse y teclado
  simulados en Edge, más capturas en `%TEMP%\radar-editor-pruebas`). Si cambias el marcado de
  `Editor.cshtml`, conserva las marcas `<!-- RE:INICIO -->` y `<!-- RE:FIN -->`.
- **Sitio MVC real** (carpeta temporal, no incluida): IIS Express + MVC 5.2.9 + LocalDB con los datos
  EJEMPLO v16 y la plantilla de la foto. Escenario del editor (20 comprobaciones); P1, P5 y P6 en
  navegador; por HTTP con usuarios distintos: staff, subdirector, gerente sin regla y BDM en
  4 estructuras ("Ver como", RN-14, RN-15, RN-16, RN-17 con 403, RN-21, RN-23, cambio de estructura);
  carga de CSV con `;` y acentos y de un .xlsx con textos compartidos, texto enriquecido, número en
  notación científica y celdas en línea.

## Decisiones tomadas al codificar (revisar)

- **Menús sin el data-API de Bootstrap.** El layout del portal (`_LayoutRadar2026`) carga
  `~/Scripts/bootstrap.js` 5.2.3 **sin Popper**, y con `data-bs-toggle="dropdown"` el menú no abre (por ejemplo
  "Elegir" icono o la paleta de colores en Noticias); en otros layouts Bootstrap se carga dos veces y cada copia
  atiende el clic. Arreglo de raíz en el portal: cambiar ese script por `~/Scripts/bootstrap.bundle.min.js`. RADAR usa `data-ra-toggle` (dropdown, collapse,
  offcanvas y modal), que atiende `Scripts/radar-portal/radar-menu.js` (`RadarMenu.abrir/cerrar`) y dispara los mismos
  eventos `show.bs.dropdown`... Funciona con o sin Popper y con una o dos copias de Bootstrap. Las pestañas y `data-bs-dismiss`
  siguen con Bootstrap (repetirlos no hace daño). En código nuevo de RADAR no uses `data-bs-toggle="dropdown"`.
Editor y render (pasos 2–9):

1. **RN-05 según el mock.** La raíz acepta Vistas y Secciones; una Vista puede ir dentro de otra; una
   Sección dentro de una Vista debe pertenecer a esa Vista, y un Grupo dentro de una Sección también.
2. **`id_nivel` en `RADAR_TC_PAGINA`** (lo necesita el paso 2 de la 10.3).
3. **Prioridad de variantes:** entre "estructura sola" y "general" se agregó "puesto sin estructura".
4. Un bloque con bloques internos no puede cambiar de tipo ni de referencia.
5. Las conexiones hacia otro lienzo se ignoran en silencio, igual que las repetidas (RN-07).
6. `THROW` en lugar de `RAISERROR`; cada SP deshace su propia transacción. Los mensajes con `%` se
   escriben `%%` porque `THROW` lo interpreta.
7. Se agregaron SP y acciones que no estaban en la tabla de la sección 7 (SET_PAGINA, DUPLICAR_PAGINA,
   CATALOGOS, GET_DISENO, BUSCA_EMPLEADO, Renovar).
8. Quitar un bloque sin bloques internos no pide confirmación; con bloques internos sí (RN-08).
9. Duplicar (menú ⋮) solo en contenedores, para no violar RN-06.
10. "Apunta a" es de solo lectura en propiedades.
11. Íconos de Bootstrap Icons 1.x antiguos.
12. El título del bloque no se muestra en la página final (`RadarRender:MostrarTitulos`); el alto es mínimo.
13. Una Vista sin secciones acomodadas no pinta nada; una Sección con Grupos acomodados pinta solo esos.
14. Los colores de borde/fondo solo aceptan `#rgb` o `#rrggbb` (también en el SP).

Sección 10:

15. **La plantilla cargada es la foto completa**: quien no venga en el archivo se da de baja (por eso la
    confirmación reforzada de RN-25).
16. **Las pantallas de administración (editor, permisos, cargas) sí guardan aunque el administrador esté
    emulando en el portal**: lo que guardan queda a su nombre, no al de la persona emulada.
17. **"Solo su línea"** compara divisional, subdirección o sucursal según el nivel del puesto con el que la
    regla incluye a quien emula (Nacional = cualquiera).
18. Una regla para una **persona** (registro) aplica aunque esa persona no esté en la plantilla
    (p. ej., un analista); las de puesto, estructura y staff requieren estar en la plantilla vigente.
19. El **staff** se marca con `es_staff = 1` o por pertenecer a la estructura Staff; su puesto no tiene que
    existir en `RADAR_TC_ESTRUCTURA_PUESTO`.
20. La **vista previa** del editor queda en bitácora como emulación del administrador, ya cerrada
    (origen `vista_previa`, RN-20).
21. El **perfil** de la persona (estructuras y si puede emular) se relee cada 10 min. Si en ese lapso se
    quita una regla, el selector puede verse todavía, pero el servidor rechaza búsqueda y emulación.
22. Una nueva carga cancela la anterior del mismo tipo que quedó "Validada" sin aplicar.
23. Estructuras y puestos se reconocen en el archivo por clave (`SEGUROS_BDM`) o por nombre
    ("Seguros BDM"), sin importar mayúsculas ni acentos; los encabezados igual ("Clave Puesto" = `clave_puesto`).

## Pendiente

- **Equipo de procesos:** en `RADAR_SP_STG_ACTUALIZA_NOTICIAS`, agregar `id_estructura` al INSERT y
  `b.id_estructura` al SELECT para que cada noticia herede la estructura de su patrón (fuera del alcance
  del editor, sección 1; detalle en `06_RADAR_noticias_estructura.sql`). Mientras tanto, las noticias sin
  estructura se ven en cualquier estructura.
- Validar contra la fuente oficial las claves de puesto por estructura (`03`).
- Confirmar con el equipo cómo arma hoy `RadarController` el contenedor de cada sección (carruseles)
  para implementar `IPintorSeccion` con esa misma lógica.
- Decidir cómo sabe el portal el registro del usuario real (ver "Integración", punto 1).
