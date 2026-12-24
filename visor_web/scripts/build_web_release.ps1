param(
    [string]$BaseHref = "/visor_quiniela/",
    [switch]$SkipTests
)

$ErrorActionPreference = "Stop"
$ProjectDir = Split-Path -Parent $PSScriptRoot
Push-Location $ProjectDir

try {
    Write-Host "=== La Quiniplaya: Visualizador Web — Build Release ===" -ForegroundColor Green
    Write-Host "Directorio: $ProjectDir"
    Write-Host "Base href:  $BaseHref"

    flutter pub get
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

    flutter analyze
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

    if (-not $SkipTests) {
        flutter test
        if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    }

    flutter build web --release --base-href $BaseHref
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

    $BuildWeb = Join-Path $ProjectDir "build\web"
    $RepoDir = Join-Path $BuildWeb "repositorio"
    if (-not (Test-Path $RepoDir)) {
        New-Item -ItemType Directory -Path $RepoDir -Force | Out-Null
    }

    # Garantizar archivos de servidor Apache/PHP en build/web
    Copy-Item (Join-Path $ProjectDir "web\.htaccess") (Join-Path $BuildWeb ".htaccess") -Force
    Copy-Item (Join-Path $ProjectDir "web\api_repositorio.php") (Join-Path $BuildWeb "api_repositorio.php") -Force
    Copy-Item (Join-Path $ProjectDir "web\repositorio\.htaccess") (Join-Path $RepoDir ".htaccess") -Force

    # Verificar integridad del paquete listo para FileZilla
    $required = @(
        "index.html",
        ".htaccess",
        "api_repositorio.php",
        "repositorio\.htaccess"
    )
    foreach ($rel in $required) {
        $full = Join-Path $BuildWeb $rel
        if (-not (Test-Path $full)) {
            throw "Falta archivo requerido en build/web: $rel"
        }
    }

    Write-Host ""
    Write-Host "Build web completado correctamente." -ForegroundColor Green
    Write-Host "Carpeta lista para subir por FileZilla a /visor_quiniela/:" -ForegroundColor Cyan
    Write-Host "  $BuildWeb"
    Write-Host "Carpeta del repositorio único en el servidor:" -ForegroundColor Cyan
    Write-Host "  /visor_quiniela/repositorio/"
} finally {
    Pop-Location
}
