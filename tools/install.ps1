
$ErrorActionPreference = 'Stop'

$AppName = 'WhatsAppPhoneBox'
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$PublishDir = Join-Path $ProjectRoot 'artifacts\publish'
$InstallDir = Join-Path $env:LOCALAPPDATA $AppName
$StartupDir = [Environment]::GetFolderPath('Startup')
$ShortcutPath = Join-Path $StartupDir "$AppName.lnk"
$ExePath = Join-Path $InstallDir "$AppName.exe"
$VbsPath = Join-Path $InstallDir "$AppName.vbs"

Write-Host "`nPreparando WhatsAppPhoneBox..." -ForegroundColor Cyan

# Compilar la aplicación
& (Join-Path $PSScriptRoot 'build.ps1')

if (-not (Test-Path (Join-Path $PublishDir "$AppName.exe"))) {
    throw 'No se pudo generar el ejecutable.'
}

# Detener una instalación anterior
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

# Preparar instalación
if (Test-Path $InstallDir) {
    Remove-Item $InstallDir -Recurse -Force
}

New-Item -ItemType Directory -Path $InstallDir -Force | Out-Null
Copy-Item "$PublishDir\*" -Destination $InstallDir -Recurse -Force

# Crear lanzador oculto
$VbsContent = @"
Set shell = CreateObject("WScript.Shell")
shell.Run """$ExePath""", 0, False
"@

Set-Content -Path $VbsPath -Value $VbsContent -Encoding ASCII

# Crear inicio automático
$WshShell = New-Object -ComObject WScript.Shell
$Shortcut = $WshShell.CreateShortcut($ShortcutPath)
$Shortcut.TargetPath = "$env:WINDIR\System32\wscript.exe"
$Shortcut.Arguments = "//B //Nologo `"$VbsPath`""
$Shortcut.WorkingDirectory = $InstallDir
$Shortcut.Description = 'WhatsAppPhoneBox'
$Shortcut.Save()

Write-Host "`nWhatsAppPhoneBox instalado correctamente." -ForegroundColor Green
Write-Host 'Inicio automático: activado'
Write-Host 'Ejecución oculta: activada'
Write-Host "Ubicación: $InstallDir"
