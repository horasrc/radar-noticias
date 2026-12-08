# Manual de usuario: fuente

`manual.html` + `img/` generan `Manual_Usuario_CapturaDinamica.pdf` (en `Codigo/CapturaDinamica`).
Copia del repositorio `ModuloCapturaDinamico` (`Documentacion/ManualUsuario`) con lo agregado en RADAR:
Id interno de las opciones, consulta SQL de las respuestas, Id en el Excel y apertura desde una noticia.

Para regenerar el PDF después de editar el HTML (PowerShell, desde `Codigo/CapturaDinamica`):

```powershell
& "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe" --headless=new --disable-gpu --no-pdf-header-footer `
  --print-to-pdf="$PWD\Manual_Usuario_CapturaDinamica.pdf" "file:///$($PWD -replace '\','/')/Documentacion/ManualUsuario/manual.html"
```

Las capturas se tomaron del sitio de prueba (`Codigo/Pruebas/sitio`) con las encuestas de ejemplo (datos ficticios).
