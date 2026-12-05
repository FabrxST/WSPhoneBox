
$ErrorActionPreference = 'Stop'

$ProjectRoot = Split-Path -Parent $PSScriptRoot
$ProjectFile = Join-Path $ProjectRoot 'WhatsAppPhoneBox.csproj'
$PublishDir = Join-Path $ProjectRoot 'artifacts\publish'

if (-not (Get-Command dotnet -ErrorAction SilentlyContinue)) {
    throw 'No se encontró .NET SDK. Instala el SDK requerido para compilar el proyecto.'
}

if (Test-Path $PublishDir) {
    Remove-Item $PublishDir -Recurse -Force
}

Write-Host "`nCompilando WhatsAppPhoneBox..." -ForegroundColor Cyan

dotnet publish $ProjectFile `
    -c Release `
    -r win-x64 `
    --self-contained true `
    -p:PublishSingleFile=true `
    -p:IncludeNativeLibrariesForSelfExtract=true `
    -p:EnableCompressionInSingleFile=true `
    -o $PublishDir

if ($LASTEXITCODE -ne 0) {
    throw 'La compilación ha fallado.'
}

Write-Host "`nCompilación completada correctamente." -ForegroundColor Green
Write-Host "Archivos generados: $PublishDir"
