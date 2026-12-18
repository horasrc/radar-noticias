# ==========================================================================
# RADAR · Sitio de prueba · 2) Compilar y levantar el sitio en IIS Express
#
# Copia al sitio las vistas, scripts y estilos de Codigo\MVC, compila el C#
# (Codigo\MVC + un controlador "Portal" que simula RadarController) y lo levanta en
#   http://localhost:5080
# Se queda corriendo en esta ventana; para detenerlo, presiona Q o cierra la ventana.
#
# Requiere: .NET SDK (para compilar), IIS Express, SQL Server LocalDB con la base
# RADAR_PRUEBA (.\preparar-base.ps1) y acceso a cdn.jsdelivr.net (Bootstrap, jQuery).
#
# Uso (PowerShell):  .\iniciar-sitio.ps1            (abre el navegador)
#                    .\iniciar-sitio.ps1 -Puerto 5090 -SinNavegador
# ==========================================================================
param([int]$Puerto = 5080, [switch]$SinNavegador)

$ErrorActionPreference = 'Stop'
$aqui = Split-Path -Parent $MyInvocation.MyCommand.Path
$mvc = (Resolve-Path (Join-Path $aqui '..\..\MVC')).Path
$web = Join-Path $aqui 'web'

if (-not (Get-Command dotnet -ErrorAction SilentlyContinue)) { throw 'No se encontró el SDK de .NET (dotnet). Instálalo desde https://dotnet.microsoft.com/download' }
$iis = @('C:\Program Files\IIS Express\iisexpress.exe', 'C:\Program Files (x86)\IIS Express\iisexpress.exe') |
       Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $iis) { throw 'No se encontró IIS Express. Se instala con Visual Studio o desde https://www.microsoft.com/download/details.aspx?id=48264' }

"== Copiando vistas, scripts y estilos de Codigo\MVC"
foreach ($carpeta in 'Views\Diseno', 'Views\Permisos', 'Views\Cargas', 'Views\Noticias', 'Views\Publicacion', 'Views\Roles', 'Views\Estructuras', 'Views\Jerarquia', 'Views\RadarInicio', 'Views\CapturasDinamicas', 'Scripts', 'Content', 'CSS') {
    $destino = Join-Path $web $carpeta
    if (Test-Path -LiteralPath $destino) { Remove-Item -LiteralPath $destino -Recurse -Force -Confirm:$false }
}
Copy-Item (Join-Path $mvc 'Views\Diseno')   (Join-Path $web 'Views\Diseno')   -Recurse
Copy-Item (Join-Path $mvc 'Views\Permisos') (Join-Path $web 'Views\Permisos') -Recurse
Copy-Item (Join-Path $mvc 'Views\Cargas')   (Join-Path $web 'Views\Cargas')   -Recurse
Copy-Item (Join-Path $mvc 'Views\Noticias') (Join-Path $web 'Views\Noticias') -Recurse
Copy-Item (Join-Path $mvc 'Views\Publicacion') (Join-Path $web 'Views\Publicacion') -Recurse
Copy-Item (Join-Path $mvc 'Views\Roles') (Join-Path $web 'Views\Roles') -Recurse
Copy-Item (Join-Path $mvc 'Views\Estructuras') (Join-Path $web 'Views\Estructuras') -Recurse
Copy-Item (Join-Path $mvc 'Views\Jerarquia') (Join-Path $web 'Views\Jerarquia') -Recurse
Copy-Item (Join-Path $mvc 'Views\RadarInicio') (Join-Path $web 'Views\RadarInicio') -Recurse
Copy-Item (Join-Path $mvc 'Views\Shared\*.cshtml') (Join-Path $web 'Views\Shared') -Force
Copy-Item (Join-Path $mvc 'Scripts') (Join-Path $web 'Scripts') -Recurse
Copy-Item (Join-Path $mvc 'Content') (Join-Path $web 'Content') -Recurse
# Módulo Captura Dinámica (encuestas)
$cd = (Resolve-Path (Join-Path $aqui '..\..\CapturaDinamica')).Path
Copy-Item (Join-Path $cd 'Views\CapturasDinamicas') (Join-Path $web 'Views\CapturasDinamicas') -Recurse
Copy-Item (Join-Path $cd 'Scripts\CapturasDinamicas') (Join-Path $web 'Scripts\CapturasDinamicas') -Recurse
Copy-Item (Join-Path $cd 'CSS') (Join-Path $web 'CSS') -Recurse

# Las vistas del sitio de prueba también en UTF-8 con BOM (ASP.NET lee sin BOM con la página de códigos de Windows)
$bom = New-Object System.Text.UTF8Encoding($true)
Get-ChildItem (Join-Path $web 'Views') -Recurse -Filter *.cshtml | ForEach-Object {
    $b = [System.IO.File]::ReadAllBytes($_.FullName)
    if (-not ($b.Length -ge 3 -and $b[0] -eq 239 -and $b[1] -eq 187 -and $b[2] -eq 191)) {
        $t = [System.IO.File]::ReadAllText($_.FullName, (New-Object System.Text.UTF8Encoding($false)))
        [System.IO.File]::WriteAllText($_.FullName, $t, $bom)
    }
}

"== Compilando"
& dotnet build (Join-Path $aqui 'src\Sitio.csproj') -nologo -v q
if ($LASTEXITCODE -ne 0) { throw 'La compilación falló (revisa los errores arriba).' }

$url = "http://localhost:$Puerto"
''
"Sitio de prueba en $url  (Q en esta ventana para detenerlo)"
"  Editor (administrador):   $url/Diseno?u=admin_prueba"
"  Permisos de emulación:    $url/Permisos"
"  Carga de plantilla:       $url/Cargas"
"  Administrador de noticias: $url/Noticias"
"  Publicación de contenido: $url/Publicacion"
"  Roles y accesos:          $url/Roles"
"  Estructuras y puestos:    $url/Estructuras"
"  Jerarquía:                $url/Jerarquia"
"  Encuestas (Captura Dinámica): $url/CapturasDinamicas/Administrador"
"  Staff de contenidos:      $url/Noticias?u=ana_staff"
"  Gestor de grupos:         $url/Noticias?u=gestor_kpis"
"  Portal como Sofía (staff): $url/Portal?u=DOM%5C44444444"
"  Página del usuario (vistas y tableros): $url/radar/home?u=DOM%5C99999999"
"  La barra gris de arriba del sitio cambia de usuario simulado."
''
if (-not $SinNavegador) {
    Start-Job -ScriptBlock { param($u) Start-Sleep -Seconds 4; Start-Process $u } -ArgumentList "$url/Diseno?u=admin_prueba" | Out-Null
}
& $iis /path:$web /port:$Puerto /clr:v4.0
