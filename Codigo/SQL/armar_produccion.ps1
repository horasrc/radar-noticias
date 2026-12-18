# ==========================================================================
# RADAR · Arma RADAR_produccion.sql: un solo script con todo lo de RADAR que va
# a producción, en el orden correcto (00-08, 11, 12 y 16-20).
#
# No incluye: 09 y 10 (pruebas), 13 (configuración: se llena a mano), 14
# (ejemplos, solo para un portal de prueba) ni 15 (SP de consulta opcional).
#
# Vuelve a ejecutarlo cada vez que cambie alguno de esos scripts:
#   powershell -ExecutionPolicy Bypass -File .\armar_produccion.ps1
# ==========================================================================
$ErrorActionPreference = 'Stop'
$aqui = Split-Path -Parent $MyInvocation.MyCommand.Path
$scripts = '00_RADAR_catalogos_iconos_colores', '01_RADAR_editor_tablas', '02_RADAR_editor_datos',
           '03_RADAR_plantilla_tablas', '04_RADAR_editor_sp', '05_RADAR_plantilla_sp',
           '06_RADAR_noticias_estructura', '07_RADAR_admin_noticias', '08_RADAR_publicacion_roles',
           '11_RADAR_estructuras_puestos', '12_RADAR_home_tablero', '16_RADAR_home_consulta',
           '17_RADAR_jerarquia_estructura', '18_RADAR_jerarquia_uso', '19_RADAR_poblacion_congelada',
           '20_RADAR_jerarquia_admin'
$utf8 = New-Object System.Text.UTF8Encoding($false)
$sb = New-Object System.Text.StringBuilder

$lista = ($scripts | ForEach-Object { "--   $_.sql" }) -join "`n"
[void]$sb.Append(@"
--=============================================================================
-- RADAR · Script único para PRODUCCIÓN
--
-- Junta, en este orden:
$lista
--
-- NO se edita a mano: se arma con Codigo\SQL\armar_produccion.ps1 a partir de
-- los scripts de arriba. Si cambias uno, vuelve a armarlo.
-- No incluye 09 y 10 (pruebas), 13 (configuración), 14 (ejemplos) ni 15 (SP opcional).
--
-- Antes de ejecutar:
--   1. Respaldo de la base.
--   2. Deben existir las tablas y SP de RADAR v16 (PORTAL.RADAR_TC_NOTICIA...) y,
--      antes del 07, las tablas del módulo Captura Dinámica (encuestas).
--   3. Cambia [INT_COMER] abajo por el nombre de tu base.
--   4. Revisa la lista @administradores (sección del script 08, casi al final).
--
-- Se puede ejecutar varias veces: cada parte crea solo lo que falta.
-- Si no encuentra RADAR v16 no crea nada: sale primero "No encuentro
-- PORTAL.RADAR_TC_NOTICIA..." y luego varios "Invalid object name" que son
-- de esa misma causa (revisa la base en el USE).
--=============================================================================

USE [INT_COMER]
GO

IF OBJECT_ID(N'[PORTAL].[RADAR_TC_NOTICIA]', N'U') IS NULL
BEGIN
    DECLARE @bd NVARCHAR(128) = DB_NAME();
    RAISERROR(N'No encuentro PORTAL.RADAR_TC_NOTICIA en la base %s: ¿es la base correcta? No se ejecutó nada.', 16, 1, @bd);
    SET NOEXEC ON;
END
GO

"@)

foreach ($s in $scripts) {
    $texto = [System.IO.File]::ReadAllText((Join-Path $aqui "$s.sql"), [System.Text.Encoding]::UTF8)
    $texto = $texto.TrimStart([char]0xFEFF).TrimEnd()
    [void]$sb.Append("`r`n--#############################################################################`r`n")
    [void]$sb.Append("--# $s.sql`r`n")
    [void]$sb.Append("--#############################################################################`r`n")
    [void]$sb.Append("PRINT N'== $s';`r`nGO`r`n")
    [void]$sb.Append($texto)
    [void]$sb.Append("`r`nGO`r`n")
}

[void]$sb.Append(@"

SET NOEXEC OFF;
GO
PRINT N'== RADAR listo.';
GO
"@)

$salida = Join-Path $aqui 'RADAR_produccion.sql'
# Con BOM UTF-8 para que SSMS respete los acentos
[System.IO.File]::WriteAllText($salida, ($sb.ToString() -replace "`r`n", "`n"), (New-Object System.Text.UTF8Encoding($true)))
"Listo: $salida"
