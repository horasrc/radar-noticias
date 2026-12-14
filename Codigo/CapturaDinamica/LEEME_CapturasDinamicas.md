# Módulo Captura Dinámica — referencia técnica

Guía de instalación completa y solución de problemas: `README.md` en la raíz del repositorio.

## 1. Archivos (copiar a la misma ruta dentro de `Solution_Radar`)

```
Solution_Radar
├── Controllers
│   └── CapturasDinamicasController.cs   vistas + API JSON; elige repositorio SQL o mock
├── Models
│   └── ModuloDinamico
│       ├── CapturaDinamicaModelos.cs        (Encuesta, Pregunta, Opción, Regla, Respuesta...)
│       ├── CapturaDinamicaResultados.cs     (DTO de resultados + cálculo)
│       ├── CapturaDinamicaExcel.cs          (exportación a Excel .xlsx, sin NuGet)
│       └── CapturaDinamicaGrid.cs           (grid y datos sensibles: configuración, enmascarado, perfil)
├── DataAccess
│   └── CapturasDinamicas
│       ├── ICapturaDinamicaRepositorio.cs   (contrato de datos)
│       ├── CapturaDinamicaRepositorioSql.cs (SQL Server con ADO.NET)
│       ├── CapturaDinamicaRepositorioMock.cs(datos de ejemplo en memoria)
│       ├── Script_CapturaDinamica.sql       (tablas portal.capturadinamica_*; se ejecuta en SSMS, no se copia)
│       └── ModeloEntidadRelacion.md         (diagrama entidad-relación; documentación, no se copia)
├── Views
│   └── CapturasDinamicas                    (18 archivos: copiar TODOS)
│       ├── Administrador.cshtml             vista principal: listado de encuestas
│       ├── _ListadoEncuestas.cshtml           parcial que usa Administrador
│       ├── Editor.cshtml                    vista principal: constructor (solo incluye _Editor con el layout)
│       ├── _Editor.cshtml                     parcial con TODO el constructor (también se carga por AJAX)
│       ├── _EditorEncabezado.cshtml             parcial que usa _Editor (nombre, estatus, botones, pestañas)
│       ├── _EditorConstructor.cshtml            parcial que usa _Editor (lista, panel, tipos de pregunta)
│       ├── _EditorConfiguracion.cshtml          parcial que usa _Editor (publicación y segmentación)
│       ├── _EditorVistaPrevia.cshtml            parcial que usa _Editor (Desktop / Tablet / Móvil)
│       ├── _EditorResultados.cshtml             parcial que usa _Editor (resultados)
│       ├── _EditorModales.cshtml                parcial que usa _Editor (modales e historial de versiones)
│       ├── Captura.cshtml                   vista principal: pantalla del usuario final
│       ├── _CapturaFormulario.cshtml          parcial que usa Captura
│       ├── MisRespuestas.cshtml             vista principal: encuestas que contestó el usuario
│       ├── _MisRespuestas.cshtml              parcial que usa MisRespuestas (lista + detalle en solo lectura)
│       ├── UltimaRespuesta.cshtml           vista principal: última encuesta que contestó el usuario
│       ├── _UltimaRespuesta.cshtml            parcial que usa UltimaRespuesta (detalle en solo lectura)
│       ├── ConfiguracionGrid.cshtml         vista principal: grid y datos sensibles de una encuesta
│       └── _ConfiguracionGrid.cshtml          parcial que usa ConfiguracionGrid
├── CSS
│   └── Page2026
│       └── CapturasDinamicas
│           └── CapturasDinamicas.css
└── Scripts
    └── CapturasDinamicas
        ├── cd.core.js        utilerías, catálogo de tipos, Token, toasts/modales
        ├── cd.api.js         ÚNICO punto de llamadas AJAX
        ├── cd.renderer.js    dibuja la encuesta, lógica condicional y validaciones
        ├── cd.editor.js      constructor (lista, panel, reglas, configuración, vista previa)
        ├── cd.resultados.js  pestaña Resultados
        ├── cd.listado.js     listado del administrador
        ├── cd.captura.js     pantalla del usuario final
        ├── cd.misrespuestas.js  "Mis respuestas" del usuario
        └── cd.grid.js        grid y datos sensibles (configuración + vista previa)
```

Después de copiar, en Visual Studio: **Mostrar todos los archivos** → clic derecho sobre cada archivo
nuevo → **Incluir en el proyecto**. Se requieren las referencias **System.Configuration** y
**System.IO.Compression** (*Referencias → Agregar referencia → Ensamblados*).
Si el namespace raíz del proyecto no es `Solution_Radar`, ajústalo en los `.cs`.
Todos los archivos están en UTF-8 con firma (BOM) para que los acentos se vean bien.

## 2. URLs

### Páginas completas (con `_LayoutRadar2026`)

| Pantalla | URL |
|---|---|
| Administrador (listado) | `/CapturasDinamicas/Administrador` |
| Constructor | `/CapturasDinamicas/Editor/{id}` (`#resultados` abre resultados) |
| Captura (usuario final) | `/CapturasDinamicas/Captura/{id}` |
| Mis respuestas (usuario final) | `/CapturasDinamicas/MisRespuestas` |
| Última respuesta (usuario final) | `/CapturasDinamicas/UltimaRespuesta/{id}` (`{id}` opcional: sin él, la última de cualquier encuesta) |
| Grid y datos sensibles (administrador) | `/CapturasDinamicas/ConfiguracionGrid/{id}` |

### Vistas parciales (sin layout, para cargarlas por AJAX)

| Acción | Devuelve |
|---|---|
| `/CapturasDinamicas/AdministradorParcial` | `_ListadoEncuestas` (listado de encuestas) |
| `/CapturasDinamicas/EditorParcial/{id}` | `_Editor` (constructor completo). Opcional `?pestana=constructor\|configuracion\|preview\|resultados` |
| `/CapturasDinamicas/CapturaParcial/{id}` | `_CapturaFormulario` (encuesta para responder). Opcional `?llave=valor`: precarga el campo llave y busca su última captura (para modificarla) |
| `/CapturasDinamicas/MisRespuestasParcial` | `_MisRespuestas` (encuestas que contestó el usuario) |
| `/CapturasDinamicas/UltimaRespuestaParcial/{id}` | `_UltimaRespuesta` (última respuesta del usuario a la encuesta `{id}`, en solo lectura; sin `{id}`, la última de cualquier encuesta) |
| `/CapturasDinamicas/ConfiguracionGridParcial/{id}` | `_ConfiguracionGrid` (grid y datos sensibles). Para el botón «Volver» por AJAX define `CD.config.volverListado()`; para abrirla desde el listado por AJAX, `CD.config.abrirConfiguracionGrid(id)` |

Cada parcial trae su `<link>` de CSS y sus `<script>`, y se puede cargar varias veces: los eventos usan
*namespaces* (`.cdGlobal`, `.cdListado`, `.cdEditor`) y se quitan antes de registrarse, así que no se duplican.

## 3. Cómo llamar el módulo desde el portal

### Lo que necesita la página del portal

La página donde se muestre el módulo (normalmente cualquiera que use `_LayoutRadar2026`) debe tener,
**antes** de insertar la parcial:

| Requisito | En el portal lo da |
|---|---|
| jQuery 3.x | `_LayoutRadar2026` |
| Bootstrap 5 JS (para modales y offcanvas) | `_LayoutRadar2026` |
| Bootstrap CSS y Bootstrap Icons | `_LayoutRadar2026` (`~/Content/bootstrap.css`, `~/bootstrap-icons/...`) |
| Objeto global `Token` (usuario) | `~/Scripts/Token/Page.js`. Se lee al guardar y al responder, no al cargar |

### Opción A: abrir la página completa (lo más simple)

Un enlace en el menú del portal; la página ya trae el layout:

```html
<a href="@Url.Action("Administrador", "CapturasDinamicas")">Captura dinámica</a>                 <!-- administrador -->
<a href="@Url.Action("Captura", "CapturasDinamicas", new { id = 4 })">Seguimiento de visitas</a>  <!-- ejecutivos -->
<a href="@Url.Action("MisRespuestas", "CapturasDinamicas")">Mis respuestas</a>                   <!-- ejecutivos -->
<a href="@Url.Action("UltimaRespuesta", "CapturasDinamicas", new { id = 4 })">Mi última visita</a> <!-- ejecutivos -->
```

### Opción B: cargarlo por AJAX dentro de una pantalla del portal

En la vista `.cshtml` del portal (por ejemplo, una sección de `Views/Radar/...`):

```html
<div id="cdContenedor"></div>

<script>
    // 1) URLs generadas por Razor (funciona aunque el sitio esté en un directorio virtual)
    var cdUrls = {
        listado: '@Url.Action("AdministradorParcial", "CapturasDinamicas")',
        editor:  '@Url.Action("EditorParcial", "CapturasDinamicas")',
        captura: '@Url.Action("CapturaParcial", "CapturasDinamicas")',
        misRespuestas: '@Url.Action("MisRespuestasParcial", "CapturasDinamicas")'
    };

    // 2) Navegación interna del módulo (opcional): sin esto, "Editar" y "< Encuestas" cambian de página
    window.CD = window.CD || {};
    CD.config = CD.config || { urls: {} };
    CD.config.abrirEditor = function (idEncuesta, pestana) {      // pestana: null o 'resultados'
        cdCargar(cdUrls.editor + '/' + idEncuesta + (pestana ? '?pestana=' + pestana : ''));
    };
    CD.config.abrirListado = function () {
        cdCargar(cdUrls.listado);
    };
    // "Mis respuestas": "Responder de nuevo" y "Ver mis respuestas" también se quedan en el contenedor
    CD.config.abrirCaptura = function (idEncuesta) { cdCargar(cdUrls.captura + '/' + idEncuesta); };
    CD.config.abrirMisRespuestas = function () { cdCargar(cdUrls.misRespuestas); };

    // 3) Carga una parcial en el contenedor
    function cdCargar(url) {
        $.ajax({ url: url, type: 'GET', cache: false })
            .done(function (html) { $('#cdContenedor').html(html); })     // .html() de jQuery: ejecuta los <script>
            .fail(function () { $('#cdContenedor').html('<div class="alert alert-danger">No se pudo cargar el módulo.</div>'); });
    }

    // 4) Qué mostrar al entrar
    $(function () {
        cdCargar(cdUrls.listado);                     // administrador: listado de encuestas
        // cdCargar(cdUrls.captura + '/4');           // ejecutivos: responder la encuesta 4
        // cdCargar(cdUrls.misRespuestas);            // ejecutivos: ver lo que han contestado
        // cdCargar(cdUrls.editor + '/1');            // abrir directo el constructor de la encuesta 1
    });
</script>
```

Reglas importantes:

- **Inserta el HTML con jQuery** (`.html()`, `.load(url)` o `.append()`). Si se inserta con
  `element.innerHTML = html`, el navegador **no ejecuta** los `<script>` de la parcial y el módulo no arranca.
- **No uses `.load('url #selector')`**: con selector, jQuery tampoco ejecuta los scripts.
- **`@Url.Action` solo funciona dentro de un `.cshtml`**. Si tu código está en un `.js`, pon las URLs en la
  vista (como `cdUrls`) o escribe la ruta completa (`/CapturasDinamicas/AdministradorParcial`), recordando
  el directorio virtual si existe.
- **Usa `cache: false`** para que IE no guarde en caché la respuesta del GET.
- **Si el portal tiene su propio helper de AJAX** (`ApiManager`, `MainAjaxSolution`...), sirve igual mientras
  pida la URL por GET y ponga el HTML con jQuery (`$('#cdContenedor').html(respuesta)`).
- `CD.config.abrirEditor` / `abrirListado` se consultan al hacer clic, así que se pueden definir antes o
  después de cargar la parcial. Ctrl + clic en "Editar" sigue abriendo la página completa en otra pestaña.
- Desde otra vista Razor (sin AJAX) también se puede usar: `@Html.Action("CapturaParcial", "CapturasDinamicas", new { id = 4 })`.

## 4. Notas sobre `_LayoutRadar2026`

- El layout del portal carga **jQuery dos veces** (CDN antes de `@RenderBody()` y `~/Scripts/jquery-3.7.1.min.js`
  después) y **Bootstrap dos veces** (bundle 5.3.2 por CDN y `~/Scripts/bootstrap.js` 5.2.3 sin Popper).
  El módulo funciona igual con o sin esas cargas repetidas: no usa `data-bs-toggle` / `data-bs-dismiss`;
  pestañas, acordeones y menús son propios, y modales/offcanvas se abren con la API JS (`CD.ui.modal`, `CD.ui.offcanvas`).
- **Recomendación** (afecta a todo el portal; probar primero en Desarrollo): dejar una sola copia, antes de
  `@RenderBody()`, con `~/Scripts/jquery-3.7.1.min.js` y `~/Scripts/bootstrap.bundle.min.js`, y comentar las
  cargas repetidas de después del `@RenderBody()`. El layout del proyecto de prueba ya está así.
- El usuario se toma del objeto global `Token` (`NumEmpleado`, `NombreEmpleado`, `Puesto`, `Cencos`).
- JavaScript en ES5 (sin flechas, `let/const`, template strings ni `Promise`).
- C# compatible con C# 5 (sin interpolación `$""`, `?.` ni `nameof`).

## 5. Funciones especiales

### Secciones con subnumeración (14, 14.1, 14.2…)
- Tipo de pregunta **Sección**: título y descripción opcional; agrupa las preguntas que le siguen hasta la siguiente sección.
- Numeración: antes de la primera sección 1, 2, 3…; cada sección toma el siguiente número y sus preguntas
  se subnumeran (14.1, 14.2…). Se aplica en Constructor, captura, Mis respuestas, Resultados y Excel
  (`CD.numeracion` en `cd.core.js` y `NumeracionCapturaDinamica` en C#: misma regla).
- La sección no se contesta: no guarda filas, no se valida y no cuenta en el progreso ni en el total de preguntas.
- Lógica condicional: una regla puede **mostrar, ocultar o ir a** una sección; ocultarla oculta sus preguntas.
  El encabezado se muestra solo si alguna de sus preguntas está visible.
- Base de datos: solo una fila nueva en `tc_tipopregunta` (`IdTipoPregunta = 11`, `Clave = 'seccion'`); el script la agrega.

### Dato adicional por opción y comentario
- En preguntas **Opción única, Selección múltiple, Sí/No y Desplegable**, cada opción puede pedir un dato
  extra al elegirla (botón junto a la opción en el panel de edición):
  - **Texto**: etiqueta + formato (libre, correo, teléfono de 10 dígitos o número). El teléfono se guarda solo con dígitos.
  - **Lista**: sus propias opciones; quien responde elige **una** (ej. el producto de cada KPI, el banco).
  - **Obligatorio** cuando se elige la opción.
- Casilla **Permitir comentario** de la pregunta: campo libre debajo de las opciones.
- Guardado (`tp_respuestapregunta`): la opción en `ClaveOpcion`; texto del dato en `ValorTexto`; elección de la
  lista en `ClaveDetalle`; comentario en una fila con `ClaveOpcion = '__comentario'`.
- Definición (`tp_preguntaopcion`): columnas `Detalle`, `DetalleEtiqueta`, `DetalleFormato`, `DetalleObligatorio`;
  las opciones de la lista son filas `TipoOpcion = 'D'` con `ClavePadre` = clave de la opción.
- Resultados y Excel: desglose por sub-opción debajo de cada opción; textos y comentarios en "Respuestas escritas".

### Id interno de las opciones
- En el Constructor, cada opción (opción única, selección múltiple, Sí/No, desplegable), cada fila y columna de
  matriz y cada opción de la lista del dato adicional tiene a su izquierda un cuadro **Id** opcional (máx. 50).
  No aplica a "Otro" ni a la multiselección dependiente.
- Se guarda en `tp_preguntaopcion.IdInterno` (`Script_CapturaDinamica.sql` agrega la columna si falta). Vacío = `NULL`.
- Es para ligar las respuestas con otras aplicaciones: sale en la consulta SQL del listado y en el Excel.
- **No viaja a quien contesta**: `ObtenerCaptura` y `ObtenerMiRespuesta` lo quitan con
  `EncuestaEditor.SinIdsInternos()`. El editor y el Excel sí lo reciben.
- Las respuestas guardan la `Clave` de la opción (no el `IdOpcion`, que cambia al guardar); el Id interno se
  obtiene uniendo `tp_preguntaopcion` por `IdPregunta` + `Clave`.

### Listado de encuestas (administrador)
- La primera columna es el **Id** de la encuesta: es el número que se usa en `Captura/{id}`,
  `CapturaParcial/{id}` y `EditorParcial/{id}`.
- El buscador encuentra por nombre o por Id exacto.
- La columna **Vigencia** muestra las fechas o "Sin vigencia".
- Botón **base de datos** (cilindro): modal con la consulta SQL de las respuestas, ya armada con el Id de la
  encuesta, en cuatro formas: **detalle** (una fila por valor contestado), **una fila por persona y pregunta**
  (`STRING_AGG`, SQL Server 2017+), **última respuesta por persona** (igual que la anterior, pero solo la
  respuesta más reciente de cada persona, o de una con `@numEmpleado`; es lo que muestra `UltimaRespuesta/{id}`)
  y **resumen por opción**. Incluye textos de pregunta, opción, fila de matriz,
  sub-opción e Id interno. Las preguntas se leen de la versión que contestó cada persona. **Copiar consulta**
  usa el portapapeles; sin HTTPS deja el texto seleccionado para Ctrl+C. Se genera en `cd.listado.js`.

### Exportar a Excel
- **Resultados → Exportar a Excel** descarga la versión seleccionada; en el **listado**, el ícono de Excel
  (solo en encuestas con respuestas) descarga la última versión con respuestas.
- `GET /CapturasDinamicas/ExportarExcel?id={idEncuesta}&idVersion={opcional}` → archivo `.xlsx`
  (`Encuesta_{id}_{nombre}_v{n}_{aaaammdd}.xlsx`).
- Hoja **Respuestas**: una fila por respuesta y una columna por pregunta (matriz: una columna por renglón;
  dependiente: una por nivel; selección múltiple separada por "; "; "Otro: texto"; fecha con hora si se capturó).
  En encuestas **anónimas** no se incluyen número de empleado ni nombre. Con **campo llave** se exportan todas
  las capturas y la columna "Última captura del registro" indica cuál cuenta en resultados.
- Hoja **Resumen**: datos generales y conteo / porcentaje por opción (igual que la pestaña Resultados).
- **Id interno**: si una pregunta tiene opciones con Id, la hoja Respuestas agrega a su lado la columna
  "· Id interno" (opción·sub-opción, o fila·columna en matriz; varias separadas por "; ") y la hoja Resumen
  agrega al final la columna "Id interno". Sin Id en la encuesta, el archivo no cambia.
- `CapturaDinamicaExcel.cs` escribe el `.xlsx` directamente (Office Open XML en un ZIP); no usa NuGet.
  Requiere la referencia **System.IO.Compression**.

### Mis respuestas
- Lista las respuestas del usuario del `Token` (`NumEmpleado`), de la más reciente a la más antigua:
  encuesta, versión, registro (valor del campo llave), fecha y preguntas respondidas. Buscador por encuesta o registro.
- **Ver** abre la respuesta en **solo lectura** con el mismo diseño de la captura (`CD.Renderer` con
  `soloLectura: true`): solo se muestran las preguntas que el usuario vio según la lógica condicional y las
  que dejó en blanco dicen "Sin respuesta".
- **Responder de nuevo** aparece si la encuesta tiene versión publicada y admite otra respuesta
  (varias respuestas por usuario o campo llave). Usa `CD.config.abrirCaptura(idEncuesta)` si existe; si no,
  navega a `Captura/{id}`.
- Al terminar una captura aparece **Ver mis respuestas** (usa `CD.config.abrirMisRespuestas()` si existe).
- Endpoints: `POST ListarMisRespuestas (usuario)` y `POST ObtenerMiRespuesta (id, usuario)`. El detalle solo se
  entrega si la respuesta es del mismo `NumEmpleado`. **TODO seguridad:** el usuario viaja desde el navegador
  (objeto `Token`), igual que en el resto del módulo; si el portal tiene el usuario en sesión del servidor,
  úsenlo en `LeerUsuario` del controller.
- No requiere cambios en las tablas. En encuestas anónimas el usuario sí ve su propia respuesta.

### Última respuesta
- `/CapturasDinamicas/UltimaRespuesta/{id}` abre directo, en **solo lectura**, la respuesta más reciente del
  usuario del `Token` a la encuesta `{id}`, con el mismo encabezado y diseño que **Ver** de Mis respuestas.
  Sin `{id}` muestra la última encuesta que contestó, sea cual sea.
- Con **campo llave** es la última captura que hizo el usuario, de cualquier valor de la llave.
- Si no ha contestado, dice "Aún no has contestado esta encuesta" con el botón **Responder** (usa
  `CD.config.abrirCaptura(idEncuesta)` si existe; si no, navega a `Captura/{id}`).
- **Responder de nuevo** aparece igual que en Mis respuestas, y **< Mis respuestas** muestra la lista completa.
- Por AJAX: `cdCargar('@Url.Action("UltimaRespuestaParcial", "CapturasDinamicas")/4')`.
- Usa los mismos endpoints (`ListarMisRespuestas` + `ObtenerMiRespuesta`) y `CD.MisRespuestas.ultima({ idEncuesta })`
  de `cd.misrespuestas.js`; no requiere cambios en las tablas.
- La misma información en SQL (para usarla en otros lados): listado del administrador → botón **base de datos**
  → **Última respuesta por persona**. Toma la más reciente por `FechaRespuesta` y, si empatan, el `IdRespuesta`
  mayor (misma regla que la pantalla).

### Grid y datos sensibles (configuración posterior a crear la encuesta)
Se configura en una **pantalla aparte** (botón con ícono de tabla en el listado → `ConfiguracionGrid/{id}`),
después de crear y probar la encuesta, para no complicar el constructor. La configuración es **por encuesta**
y usa la `Clave` de cada pregunta, así que se conserva al publicar versiones nuevas (las preguntas nuevas
aparecen sin marcar).

Por cada pregunta (las secciones no aplican):

| Ajuste | Efecto |
|---|---|
| **Mostrar en grid** | La pregunta es columna en el grid de otro módulo (ej. Oportunidades). Orden con las flechas y encabezado opcional (vacío = texto de la pregunta). |
| **Sensible** | El valor se **enmascara** para los perfiles que no tienen acceso completo. |
| **Enmascarado** | **Total** `••••••` (no deja ver ni el largo) o **Parcial**: con texto la inicial de cada palabra (`J••• P••••`); si la mayoría son dígitos, los últimos (hasta 4 y nunca más de la mitad: `••••••••••••5678`, `•••-••08`). Para **saldos** usar Total. |

- **Perfiles con acceso completo**: lista de perfiles (puesto) que ven las sensibles completas. Cualquier otro
  perfil las ve enmascaradas, así que un perfil nuevo queda protegido por omisión. Se compara sin
  mayúsculas, acentos ni espacios dobles.
- **Vista previa**: muestra el grid con la configuración aún sin guardar, simulando un perfil (máx. 50 filas).
- **Con campo llave** el grid trae la **última captura** de cada valor (ej. un renglón por cliente).
- **En encuestas anónimas** no se envía quién respondió.

**Cómo lo consume el otro módulo** (el enmascarado se hace en el **servidor**: al perfil sin acceso nunca le
llega el valor real):

```js
// llaves (opcional): valores del campo llave de los renglones visibles, ej. los clientes del grid
CD.api.obtenerDatosGrid(4, ['CLI-1001', 'CLI-1002']).done(function (d) {
    // d.Columnas: [{ Clave, Encabezado, Tipo, Sensible, Enmascarada }]
    // d.Filas:    [{ IdRespuesta, FechaRespuesta, NumEmpleado, NombreEmpleado, Llave, Valores: { k1: '•••-••01', k2: 'Interesado' } }]
    // d.AccesoCompleto: true si el perfil del usuario ve los datos completos
});
```

Requiere `CD.config.urls.obtenerDatosGrid = '@Url.Action("ObtenerDatosGrid", "CapturasDinamicas")'` y cargar
`cd.core.js` + `cd.api.js`. Desde C# (otro controller del portal) se puede usar directamente
`CapturaDinamicaGridServicio.Construir(...)` con el repositorio.

Endpoints: `GET ObtenerConfiguracionGrid (id)`, `POST GuardarConfiguracionGrid (datos, usuario)`,
`POST VistaPreviaGrid (id, datos, perfil)`, `POST ObtenerDatosGrid (id, llaves, usuario)`.

**IMPORTANTE — perfil del usuario.** Por omisión el perfil es el `Puesto` del `Token` que manda el navegador,
que el usuario podría alterar. En el portal hay que leerlo del **servidor** reemplazando
`CapturaDinamicaPerfil.Obtener` una sola vez (por ejemplo en `Global.asax → Application_Start`):

```csharp
CapturaDinamicaPerfil.Obtener = (contexto, tokenNavegador) =>
    ((TokenServidor)contexto.Session["Token"]).Puesto;   // o claims, o consulta a la tabla de empleados
```

Esto es **enmascarado al mostrar**; los valores siguen guardados en claro en `tp_respuestapregunta` (igual que
hoy) y la exportación a Excel y la pestaña Resultados del administrador muestran todo. Si se requiere cifrado
en la base, se puede activar TDE o Always Encrypted de SQL Server sin cambiar el módulo.

### Función al guardar
- En **Configuración → Publicación → Función al guardar (opcional)** se escribe el nombre de una función
  JavaScript de la página donde se contesta la encuesta, por ejemplo `MiModulo.alGuardar` (sin paréntesis;
  `window.` al inicio es opcional). Es por versión: se copia al crear una versión nueva.
- Al guardar una respuesta con éxito, `cd.captura.js` busca la función en `window` y, **si existe**, la ejecuta
  con un objeto: `{ IdEncuesta, IdVersion, IdRespuesta, NombreEncuesta, Respuestas, Usuario }`
  (`this` es el objeto que la contiene). Se ejecuta después de mostrar el mensaje final y antes del evento
  `cd:respuesta-guardada`.
- Si no existe, no pasa nada (solo un aviso en la consola). Si falla, la respuesta ya quedó guardada y el error
  sale en la consola.
- Ejemplo, en la página del portal que muestra la captura:
  ```js
  window.MiModulo = {
      alGuardar: function (d) {
          // d.IdRespuesta, d.Respuestas[...], d.Usuario.NumEmpleado
          $('#miGrid').trigger('recargar');
      }
  };
  ```
- Seguridad: solo se acepta un nombre (letras, números, `_` y `$` separados por puntos). No se evalúa código:
  se valida en el constructor y en el servidor (`PublicacionConfig.ValidarFuncionAlGuardar`).
- Base de datos: columna `FuncionAlGuardar VARCHAR(200) NULL` en `capturadinamica_tp_encuestaversion`;
  `Script_CapturaDinamica.sql` la agrega si falta. **Ejecuta el script antes de copiar el código nuevo**,
  porque el repositorio SQL ya la lee.

### Vigencia: con fechas o sin vigencia
- En **Configuración → Publicación → Vigencia** se elige **Con fechas** (inicio y cierre) o **Sin vigencia**.
- **Sin vigencia** = `FechaInicio` y `FechaCierre` en `NULL`: la encuesta se puede contestar en cualquier
  momento mientras esté **Publicada**. Para terminarla se usa **Cerrar encuesta** (menú de tres puntos).
- No requiere cambios en la base: las columnas ya aceptan nulos y `ObtenerCaptura` solo valida las fechas que existen.
- Al publicar se piden las dos fechas o ninguna.

### Fecha → calendario de Outlook
- Configuración por pregunta de fecha: `PermitirCalendario`, `CalendarioPedirHora`, `CalendarioTitulo`, `CalendarioDuracion`.
- Al enviar, `cd.renderer.js` (`eventosCalendario`) arma los eventos de las fechas visibles con la casilla
  marcada y descarga el `.ics` desde `GET /CapturasDinamicas/DescargarCalendario?eventos=[...]`
  (el controller genera el iCalendar; no usa la base). Sin hora → evento de todo el día.
- La hora capturada se guarda en `ValorTexto` de la respuesta de la fecha.

### Campo llave
- `Pregunta.EsLlave` (solo texto o número, uno por encuesta, obligatorio).
- `POST /CapturasDinamicas/BuscarPorLlave (id, clave, valor)` → `BusquedaLlaveResultado` con la última
  captura de **todas las versiones** de la encuesta cuyo valor coincida (`CampoLlave.Normalizar`:
  ignora mayúsculas y espacios; en números ignora ceros decimales).
- `cd.renderer.js` (`buscarLlave` / `cargarRespuestas`) carga las respuestas e ignora preguntas u opciones
  que ya no existan en la versión actual.
- Con campo llave no aplica "una respuesta por usuario" y `CapturaDinamicaResultadosServicio` cuenta solo
  la última captura de cada valor.
- `CapturaParcial/{id}?llave=valor` abre la captura con ese valor puesto y dispara la búsqueda (lo usa el tablero de
  `/radar/home` para modificar una captura).

## 6. Base de datos

`CapturaDinamicaRepositorioSql.cs` implementa el repositorio con ADO.NET contra las tablas
`portal.capturadinamica_*`, con las mismas reglas de negocio que el mock. El diagrama y la explicación
del modelo están en `DataAccess/CapturasDinamicas/ModeloEntidadRelacion.md`.

- Una versión publicada/cerrada/archivada **con respuestas no se sobrescribe**: se actualiza el
  borrador existente o se crea una versión nueva.
- Al publicar, la versión publicada anterior pasa a **Archivada** (histórico).
- **Una respuesta por usuario** cuando la versión lo indica, excepto en encuestas con campo llave
  (ahí se permiten varias capturas).
- Cada guardado se hace en una transacción.

### Elección del repositorio (constructor del controller)

1. appSetting `CapturaDinamica:NombreConexion` → nombre de la cadena en `<connectionStrings>`.
2. Si no existe, busca la cadena `CapturaDinamica`.
3. Si no hay cadena → `CapturaDinamicaRepositorioMock` (memoria).

### Instalación en el portal

1. Ejecutar `Script_CapturaDinamica.sql` en SSMS sobre la base de `CNN`. Se puede ejecutar varias
   veces; al final muestra un resumen (19 tablas, 17 llaves foráneas, 8 índices).
2. En `<appSettings>` del `Web.config` del portal:
   ```xml
   <add key="CapturaDinamica:NombreConexion" value="CNN" />
   ```
3. `CapturaDinamica:CargarDatosPrueba = true` siembra encuestas de ejemplo en una base vacía.
   **Solo para pruebas**: no usarlo en el portal.

### Uso desde RADAR (noticias)

En RADAR una noticia con acción de tipo `ENCUESTA DINAMICA` guarda `IdEncuesta`; al dar clic,
`radar-encuesta.js` abre un modal y carga `CapturaParcial/{id}`. Las encuestas que se pueden elegir salen de
`PORTAL.RADAR_VW_ENCUESTA` (última versión publicada y vigente). Detalle en `Codigo/LEEME.md`, sección
"Encuestas · módulo Captura Dinámica".

Al guardar una captura, `cd.captura.js` dispara en `document` el evento `cd:respuesta-guardada` con
`{ IdEncuesta, IdRespuesta }`: la página `/radar/home` lo usa para cerrar el modal, mostrar la vista destino de la
noticia y recalcular sus tableros (`Codigo/LEEME.md`, "Página del usuario /radar/home").

### Pendientes marcados con `TODO BD`

- Validar la **segmentación** en `ObtenerCaptura`.
- Calcular `PoblacionObjetivo` con la tabla de empleados.

El JavaScript y las vistas no dependen de la base: hablan solo con el controller mediante `cd.api.js`.
