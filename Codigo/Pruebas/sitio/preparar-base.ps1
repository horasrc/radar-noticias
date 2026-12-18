# ==========================================================================
# RADAR · Sitio de prueba · 1) Preparar la base RADAR_PRUEBA en LocalDB
#
# BORRA y vuelve a crear la base RADAR_PRUEBA (solo en SQL Server LocalDB de esta
# compu; no toca INT_COMER) y carga, en este orden:
#   1. Los scripts EJEMPLO v16 de Requisitos_Final (tablas, SP y datos de noticias).
#   2. Los scripts del editor y de la sección 10: Codigo\SQL\01 ... 06.
#   3. 10_RADAR_pruebas_plantilla.sql: deja una plantilla de ejemplo, la cartera del BDM
#      y reglas de emulación (staff, subdirector "solo su línea", analista por 7 días).
#      prueba-jerarquia.sql: pruebas del 17 al 20; deja publicada la jerarquía del mes actual.
#   4. semilla.sql: la página "Portal Sucursal" del mock, publicada.
#   5. semilla-roles.sql, semilla-requisito1.sql, semilla-home.sql (página /radar/home) y
#      semilla-consulta.sql (Mi Avance: lista de una consulta y su encuesta, script 16).
#
# Uso (PowerShell):  .\preparar-base.ps1        (pide confirmación)
#                    .\preparar-base.ps1 -Si    (sin preguntar)
# ==========================================================================
param([switch]$Si)

$ErrorActionPreference = 'Stop'
$aqui = Split-Path -Parent $MyInvocation.MyCommand.Path
$sqlDir = (Resolve-Path (Join-Path $aqui '..\..\SQL')).Path
$reqDir = (Resolve-Path (Join-Path $aqui '..\..\..\Requisitos_Final')).Path
$servidor = '(localdb)\MSSQLLocalDB'
$base = 'RADAR_PRUEBA'

# sqlcmd: el del PATH o el de las herramientas de cliente de SQL Server
$sqlcmd = (Get-Command sqlcmd.exe -ErrorAction SilentlyContinue | Select-Object -First 1).Source
if (-not $sqlcmd) {
    $sqlcmd = Get-ChildItem 'C:\Program Files\Microsoft SQL Server\Client SDK\ODBC\*\Tools\Binn\sqlcmd.exe' -ErrorAction SilentlyContinue |
              Sort-Object FullName -Descending | Select-Object -First 1 -ExpandProperty FullName
}
if (-not $sqlcmd) { throw 'No se encontró sqlcmd.exe. Instala las herramientas de línea de comandos de SQL Server.' }

if (-not $Si) {
    $r = Read-Host "Esto BORRA y vuelve a crear la base $base en $servidor. ¿Continuar? (s/n)"
    if ($r -notmatch '^[sS]') { 'Cancelado.'; return }
}

function Invoke-Sql([string]$archivo, [string]$bd = $base, [switch]$MostrarPruebas) {
    $salida = & $sqlcmd -S $servidor -E -I -b -d $bd -f 65001 -i $archivo 2>&1
    $codigo = $LASTEXITCODE
    $errores = @($salida | Where-Object { "$_" -match '^Msg \d+' })
    if ($MostrarPruebas) {
        $ok = @($salida | Where-Object { "$_" -like 'OK*' }).Count
        $fallo = @($salida | Where-Object { "$_" -like 'FALLO*' })
        "   $ok pruebas OK" + $(if ($fallo.Count) { ", $($fallo.Count) FALLO" } else { '' })
        $fallo | ForEach-Object { "   $_" }
    }
    if ($codigo -ne 0 -or $errores.Count) {
        $salida | Select-Object -Last 15 | ForEach-Object { "   $_" }
        throw "Falló $([System.IO.Path]::GetFileName($archivo))"
    }
}

"== Creando la base $base"
& $sqlcmd -S $servidor -E -b -Q "IF DB_ID('$base') IS NOT NULL BEGIN ALTER DATABASE [$base] SET SINGLE_USER WITH ROLLBACK IMMEDIATE; DROP DATABASE [$base]; END; CREATE DATABASE [$base];" | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'No se pudo crear la base. ¿Está instalado SQL Server LocalDB? (sqllocaldb info)' }
& $sqlcmd -S $servidor -E -b -d $base -Q "CREATE SCHEMA PORTAL" | Out-Null

"== Scripts EJEMPLO v16 (Requisitos_Final)"
$tmp = Join-Path $env:TEMP 'radar-sitio-sql'
New-Item -ItemType Directory -Force $tmp | Out-Null
foreach ($n in 'noticias', 'procesos', 'noticias_d', 'procesos_d') {
    $origen = Join-Path $reqDir "EJEMPLO_${n}_v16_25Nov.txt"
    if (-not (Test-Path $origen)) { throw "No se encontró $origen" }
    $texto = [System.IO.File]::ReadAllText($origen, [System.Text.Encoding]::UTF8).Replace('USE [INT_COMER]', "USE [$base]")
    $destino = Join-Path $tmp "$n.sql"
    [System.IO.File]::WriteAllText($destino, $texto, (New-Object System.Text.UTF8Encoding($false)))
    "   EJEMPLO_${n}_v16"
    Invoke-Sql $destino
}

"== Módulo Captura Dinámica (encuestas): Codigo\CapturaDinamica\DataAccess\CapturasDinamicas\Script_CapturaDinamica.sql"
# Antes del 07: la vista RADAR_VW_ENCUESTA lee las encuestas del módulo si sus tablas ya existen
Invoke-Sql (Join-Path $aqui '..\..\CapturaDinamica\DataAccess\CapturasDinamicas\Script_CapturaDinamica.sql')

"== Editor, sección 10 y administrador de noticias (Codigo\SQL 00-08, 11, 12 y 16-20)"
foreach ($f in '00_RADAR_catalogos_iconos_colores', '01_RADAR_editor_tablas', '02_RADAR_editor_datos', '03_RADAR_plantilla_tablas',
               '04_RADAR_editor_sp', '05_RADAR_plantilla_sp', '06_RADAR_noticias_estructura',
               '07_RADAR_admin_noticias', '08_RADAR_publicacion_roles', '11_RADAR_estructuras_puestos', '12_RADAR_home_tablero',
               '16_RADAR_home_consulta', '17_RADAR_jerarquia_estructura',
               '18_RADAR_jerarquia_uso', '19_RADAR_poblacion_congelada',
               '20_RADAR_jerarquia_admin') {
    "   $f"
    Invoke-Sql (Join-Path $sqlDir "$f.sql")
}

"== Plantilla de ejemplo, cartera y permisos (10_RADAR_pruebas_plantilla)"
Invoke-Sql (Join-Path $sqlDir '10_RADAR_pruebas_plantilla.sql') -MostrarPruebas

"== Jerarquía de las estructuras desde la plantilla (prueba-jerarquia.sql, script 17)"
Invoke-Sql (Join-Path $aqui 'prueba-jerarquia.sql') -MostrarPruebas

"== Página del mock publicada (semilla.sql)"
Invoke-Sql (Join-Path $aqui 'semilla.sql')

"== Roles de ejemplo: staff y gestor de grupos (semilla-roles.sql)"
Invoke-Sql (Join-Path $aqui 'semilla-roles.sql')

"== Requisito1: acción ENCUESTA DINAMICA de ejemplo (semilla-requisito1.sql)"
Invoke-Sql (Join-Path $aqui 'semilla-requisito1.sql')

"== Página del usuario /radar/home: vistas, tableros y ejemplos de acciones (semilla-home.sql)"
"   (las encuestas de los tableros las crea el sitio al iniciar: src\SemillaTableros.cs)"
Invoke-Sql (Join-Path $aqui 'semilla-home.sql')

"== Mi Avance: lista de una consulta y su encuesta (semilla-consulta.sql)"
"   (si la encuesta todavía no existe, vuelve a ejecutarlo después de iniciar el sitio)"
Invoke-Sql (Join-Path $aqui 'semilla-consulta.sql')

''
"Base $base lista. Ahora ejecuta .\iniciar-sitio.ps1"
