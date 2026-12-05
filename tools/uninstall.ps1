
$ErrorActionPreference = 'Stop'

$AppName = 'WhatsAppPhoneBox'
$InstallDir = Join-Path $env:LOCALAPPDATA $AppName
$StartupDir = [Environment]::GetFolderPath('Startup')
$ShortcutPath = Join-Path $StartupDir "$AppName.lnk"

Write-Host "`nDesinstalando WhatsAppPhoneBox..." -ForegroundColor Cyan

# Detener únicamente nuestra instalación
$Processes = Get-CimInstance Win32_Process -Filter "Name = '$AppName.exe'"

foreach ($Process in $Processes) {
    if ($Process.ExecutablePath -and
        $Process.ExecutablePath.StartsWith(
            $InstallDir,
            [StringComparison]::OrdinalIgnoreCase
        )) {
        Stop-Process -Id $Process.ProcessId -Force
    }
}

# Eliminar inicio automático
if (Test-Path $ShortcutPath) {
    Remove-Item $ShortcutPath -Force
}

# Eliminar aplicación instalada
if (Test-Path $InstallDir) {
    Remove-Item $InstallDir -Recurse -Force
}

Write-Host "`nWhatsAppPhoneBox desinstalado correctamente." -ForegroundColor Green
Write-Host 'Se conservaron el código fuente y los archivos del proyecto.'
