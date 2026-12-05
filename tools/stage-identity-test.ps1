<#
.SYNOPSIS
  Prepara (SIN registrar nada) carpetas y archivos para probar la identidad de
  WhatsAppPhoneBox desde una ruta ASCII.

.DESCRIPTION
  Crea solo dentro de -Root (por defecto D:\Dev\WhatsAppPhoneBox):
    identity\AppxManifest.xml       copia del manifiesto de packaging\sparse
    identity\Assets\*.png           imagenes referenciadas por el manifiesto
    run\Assets\*.png                las mismas imagenes junto al futuro ejecutable
  NO registra paquetes, NO crea certificados, NO instala herramientas,
  NO modifica el registro ni politicas de Windows y NO toca el proyecto.
  Admite -WhatIf para ver que haria sin crear nada.

.EXAMPLE
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\stage-identity-test.ps1
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [string]$Root = 'D:\Dev\WhatsAppPhoneBox',
    [string]$ProjectRoot = ''
)

$ErrorActionPreference = 'Stop'

$ScriptDir = $PSScriptRoot
if ([string]::IsNullOrEmpty($ScriptDir)) {
    if ($MyInvocation.MyCommand.Path) {
        $ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
    } else {
        $ScriptDir = (Get-Location).Path
    }
}
if ([string]::IsNullOrEmpty($ProjectRoot)) {
    $ProjectRoot = Split-Path -Parent $ScriptDir
}

function New-LogoPng {
    param([string]$Path, [int]$Size)

    Add-Type -AssemblyName System.Drawing
    $bmp = New-Object System.Drawing.Bitmap($Size, $Size)
    try {
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        try {
            $g.SmoothingMode = 'AntiAlias'
            $g.TextRenderingHint = 'AntiAliasGridFit'
            $g.Clear([System.Drawing.Color]::FromArgb(255, 37, 99, 235))

            $fontSize = [single]($Size * 0.5)
            $font = New-Object System.Drawing.Font('Segoe UI', $fontSize, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
            $fmt = New-Object System.Drawing.StringFormat
            $fmt.Alignment = 'Center'
            $fmt.LineAlignment = 'Center'
            $rect = New-Object System.Drawing.RectangleF(0, 0, $Size, $Size)
            $g.DrawString('W', $font, [System.Drawing.Brushes]::White, $rect, $fmt)
            $font.Dispose()
            $fmt.Dispose()
        } finally {
            $g.Dispose()
        }
        $bmp.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png)
    } finally {
        $bmp.Dispose()
    }
}

try {
    Write-Host 'Preparacion de archivos (sin registro)' -ForegroundColor Cyan
    Write-Host ('Proyecto : ' + $ProjectRoot)
    Write-Host ('Destino  : ' + $Root)

    if ($Root -match '[^\x00-\x7F]') {
        throw 'La ruta de destino contiene caracteres no ASCII. Usa una ruta solo ASCII.'
    }
    $qualifier = Split-Path -Qualifier $Root
    if ([string]::IsNullOrEmpty($qualifier) -or -not (Test-Path -LiteralPath ($qualifier + '\'))) {
        throw ('La unidad de destino no existe: ' + $qualifier)
    }

    $sourceManifest = Join-Path $ProjectRoot 'packaging\sparse\AppxManifest.xml'
    if (-not (Test-Path -LiteralPath $sourceManifest)) {
        throw ('No se encuentra el manifiesto de origen: ' + $sourceManifest)
    }

    $identityDir = Join-Path $Root 'identity'
    $identityAssets = Join-Path $identityDir 'Assets'
    $runDir = Join-Path $Root 'run'
    $runAssets = Join-Path $runDir 'Assets'

    $logos = @(
        @{ Name = 'storelogo.png'; Size = 50 },
        @{ Name = 'Square44x44Logo.png'; Size = 44 },
        @{ Name = 'Square150x150Logo.png'; Size = 150 }
    )

    foreach ($dir in @($identityAssets, $runAssets)) {
        if ($PSCmdlet.ShouldProcess($dir, 'Crear carpeta')) {
            New-Item -ItemType Directory -Force -Path $dir | Out-Null
        }
    }

    $manifestTarget = Join-Path $identityDir 'AppxManifest.xml'
    if ($PSCmdlet.ShouldProcess($manifestTarget, 'Copiar manifiesto')) {
        Copy-Item -LiteralPath $sourceManifest -Destination $manifestTarget -Force
    }

    foreach ($dir in @($identityAssets, $runAssets)) {
        foreach ($logo in $logos) {
            $target = Join-Path $dir $logo.Name
            if ($PSCmdlet.ShouldProcess($target, 'Generar PNG')) {
                New-LogoPng -Path $target -Size $logo.Size
            }
        }
    }

    Write-Host ''
    if (Test-Path -LiteralPath $Root) {
        Write-Host 'Archivos presentes en el destino:' -ForegroundColor Cyan
        Get-ChildItem -LiteralPath $Root -Recurse -File | ForEach-Object {
            Write-Host ('  {0,7} bytes  {1}' -f $_.Length, $_.FullName)
        }
    } else {
        Write-Host 'El destino aun no existe (modo -WhatIf o fallo previo).'
    }
    Write-Host ''
    Write-Host 'Hecho. No se ha registrado ningun paquete ni se ha modificado el proyecto.' -ForegroundColor Green
}
catch {
    Write-Host ('ERROR: ' + $_.Exception.Message) -ForegroundColor Red
    exit 1
}