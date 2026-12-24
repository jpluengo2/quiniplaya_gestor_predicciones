param(
    [int]$Port = 8088,
    [string]$PhpExe = ""
)

$ErrorActionPreference = "Stop"
$ProjectDir = Split-Path -Parent $PSScriptRoot
$BuildWeb = Join-Path $ProjectDir "build\web"
$Router = Join-Path $PSScriptRoot "local_php_router.php"

if (-not (Test-Path (Join-Path $BuildWeb "index.html"))) {
    Write-Host "No se encontró build/web/index.html. Ejecutando compilación release primero..." -ForegroundColor Yellow
    & (Join-Path $PSScriptRoot "build_web_release.ps1")
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

if ([string]::IsNullOrWhiteSpace($PhpExe)) {
    $cmd = Get-Command php -ErrorAction SilentlyContinue
    if ($cmd) {
        $PhpExe = $cmd.Source
    } elseif (Test-Path "F:\xampp\php\php.exe") {
        $PhpExe = "F:\xampp\php\php.exe"
    } elseif (Test-Path "C:\xampp\php\php.exe") {
        $PhpExe = "C:\xampp\php\php.exe"
    } else {
        throw "No se encontró php.exe en PATH ni en XAMPP. Indica -PhpExe 'ruta\a\php.exe'."
    }
}

$url = "http://127.0.0.1:$Port/visor_quiniela/index.html"
Write-Host "=== Servidor PHP local de prueba — La Quiniplaya Visualizador Web ===" -ForegroundColor Green
Write-Host "PHP:         $PhpExe"
Write-Host "URL local:   $url" -ForegroundColor Cyan
Write-Host "Repositorio: $(Join-Path $BuildWeb 'repositorio')" -ForegroundColor Yellow
Write-Host ""
Write-Host "Puedes copiar/borrar archivos JSON y MD dentro de la carpeta 'repositorio' y pulsar"
Write-Host "el botón 'Actualizar' del visor web para simular tu flujo semanal de FileZilla."
Write-Host "Pulsa Ctrl+C para detener el servidor."
Write-Host ""

& $PhpExe -S "127.0.0.1:$Port" $Router
