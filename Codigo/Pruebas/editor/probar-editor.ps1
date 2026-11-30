# ==========================================================================
# RADAR · Banco de pruebas del editor (sin servidor)
#
# Arma editor.html con el marcado real de Views/Diseno/Editor.cshtml, los
# scripts de Scripts/radar-editor y un servidor simulado (mock-api.js), y lo
# corre en Edge sin ventana. Imprime OK / FALLO por cada prueba y deja dos
# capturas: demo.png (raíz) y demo-hijo.png (lienzo de Mis oportunidades).
#
# Uso (PowerShell):  .\probar-editor.ps1
# Requiere Edge y acceso a cdn.jsdelivr.net (jQuery 3.7.1, Bootstrap 5.2.3, Icons).
# ==========================================================================

$ErrorActionPreference = 'Stop'
$aqui = Split-Path -Parent $MyInvocation.MyCommand.Path
$mvc  = (Resolve-Path (Join-Path $aqui '..\..\MVC')).Path
$out  = Join-Path $env:TEMP 'radar-editor-pruebas'
New-Item -ItemType Directory -Force $out | Out-Null
Copy-Item (Join-Path $aqui '*.js') $out -Force

function ConvertTo-UrlArchivo([string]$ruta) { 'file:///' + ($ruta -replace '\\', '/') }

# --- Marcado del editor sin Razor ---
$cshtml  = Get-Content (Join-Path $mvc 'Views\Diseno\Editor.cshtml') -Raw -Encoding UTF8
function Get-Parcial([string]$nombre) {
    $t = Get-Content (Join-Path $mvc "Views\Diseno\$nombre.cshtml") -Raw -Encoding UTF8
    return [regex]::Replace($t, '(?s)@\*.*?\*@', '')   # quita los comentarios Razor
}
$parcial   = Get-Parcial '_RadarEditorComunes'
$parcialVp = Get-Parcial '_RadarVistaPrevia'
if ($cshtml -notmatch '(?s)<!-- RE:INICIO -->(.*)<!-- RE:FIN -->') { throw 'No se encontraron las marcas RE:INICIO / RE:FIN en Editor.cshtml' }
$cuerpo = $matches[1]
$cuerpo = $cuerpo.Replace('@idPagina', '7').Replace('@urlBase', '/Diseno/').Replace('@soloLectura', 'false').Replace('@mensajeBloqueo', '')
$cuerpo = $cuerpo.Replace('@Html.AntiForgeryToken()', '<input name="__RequestVerificationToken" type="hidden" value="tok">')
$cuerpo = $cuerpo.Replace('@Html.Partial("_RadarEditorComunes")', $parcial)
$cuerpo = $cuerpo.Replace('@Html.Partial("_RadarVistaPrevia")', $parcialVp)
if ($cuerpo -match '@Html\.') { throw "Quedó Razor sin reemplazar en Editor.cshtml: $($matches[0])" }

$scripts = ''
foreach ($f in '01-nucleo', '02-api', '03-estado', '04-paleta', '05-lienzo', '06-conexiones', '07-propiedades') {
    $scripts += '<script src="' + (ConvertTo-UrlArchivo (Join-Path $mvc "Scripts\radar-editor\$f.js")) + '"></script>' + "`n"
}
$scripts += '<script src="mock-api.js"></script><script src="demo.js"></script>' + "`n"
foreach ($f in '17-publicacion-comun', '08-editor', '09-vista-previa') {
    $scripts += '<script src="' + (ConvertTo-UrlArchivo (Join-Path $mvc "Scripts\radar-editor\$f.js")) + '"></script>' + "`n"
}
$scripts += '<script src="pruebas.js"></script>'

$html = @"
<!doctype html><html lang="es"><head><meta charset="utf-8"><title>Banco de pruebas · Editor RADAR</title>
<link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/bootstrap@5.2.3/dist/css/bootstrap.min.css">
<link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/bootstrap-icons@1.10.5/font/bootstrap-icons.css">
<link rel="stylesheet" href="$(ConvertTo-UrlArchivo (Join-Path $mvc 'Content\radar-editor.css'))">
</head><body>
$cuerpo
<pre id="resultados" style="white-space:pre-wrap"></pre>
<script src="https://cdn.jsdelivr.net/npm/jquery@3.7.1/dist/jquery.min.js"></script>
<script src="https://cdn.jsdelivr.net/npm/bootstrap@5.2.3/dist/js/bootstrap.bundle.min.js"></script>
$scripts
</body></html>
"@
$pagina = Join-Path $out 'editor.html'
[System.IO.File]::WriteAllText($pagina, $html, (New-Object System.Text.UTF8Encoding($false)))

# --- Edge sin ventana ---
$edge = 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
if (-not (Test-Path $edge)) { $edge = 'C:\Program Files\Microsoft\Edge\Application\msedge.exe' }
$url = ConvertTo-UrlArchivo $pagina
$perfil = Join-Path $out 'perfil'
$comunes = @('--headless=new', '--disable-gpu', '--no-first-run', "--user-data-dir=$perfil")

Start-Process -FilePath $edge -ArgumentList ($comunes + @('--window-size=1600,1200', '--virtual-time-budget=30000', '--dump-dom', $url)) `
    -RedirectStandardOutput (Join-Path $out 'dom.html') -Wait
foreach ($m in 'demo', 'demo-hijo') {
    Start-Process -FilePath $edge -ArgumentList ($comunes + @('--hide-scrollbars', '--window-size=1600,1000', '--virtual-time-budget=8000',
        "--screenshot=$(Join-Path $out "$m.png")", "$url`?$m")) -Wait
}

$dom = Get-Content (Join-Path $out 'dom.html') -Raw -Encoding UTF8
if ($dom -match '(?s)<pre id="resultados"[^>]*>(.*?)</pre>') {
    $r = [System.Net.WebUtility]::HtmlDecode($matches[1])
    $r
    $fallos = @($r -split "`n" | Where-Object { $_ -like 'FALLO*' }).Count
    ''
    "Pruebas con falla: $fallos. Capturas en $out"
} else {
    'No se obtuvieron resultados (¿hay red para el CDN?).'
}
