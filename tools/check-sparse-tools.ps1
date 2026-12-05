<#
.SYNOPSIS
  Diagnostico de SOLO LECTURA de las herramientas necesarias para un sparse package.

.DESCRIPTION
  Comprueba Windows SDK, MakeAppx, SignTool, la herramienta winapp, cmdlets de empaquetado,
  politicas de sideloading, paquetes relacionados y certificados existentes.

  NO crea certificados, NO importa nada a almacenes de confianza, NO instala herramientas
  y NO modifica configuracion de Windows.
  Solo escribe un archivo si se usa el parametro -SaveReport.

.EXAMPLE
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\check-sparse-tools.ps1
#>
[CmdletBinding()]
param(
    [string]$ProjectRoot = '',
    [switch]$SaveReport
)

$ErrorActionPreference = 'Continue'
$script:Report = New-Object System.Collections.Generic.List[string]

# Carpeta del script: se calcula aqui (no en el bloque param) y con alternativas.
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

function Write-Line {
    param([string]$Level, [string]$Text)
    $color = switch ($Level) {
        'OK'    { 'Green' }
        'FALTA' { 'Red' }
        'AVISO' { 'Yellow' }
        default { 'Gray' }
    }
    $line = '[{0}] {1}' -f $Level.PadRight(5), $Text
    Write-Host $line -ForegroundColor $color
    $script:Report.Add($line)
}

function Write-Section {
    param([string]$Title)
    Write-Host ''
    $script:Report.Add('')
    Write-Host ('=== ' + $Title + ' ===') -ForegroundColor Cyan
    $script:Report.Add('=== ' + $Title + ' ===')
}

function Get-FileVer {
    param([string]$Path)
    try { return (Get-Item -LiteralPath $Path -ErrorAction Stop).VersionInfo.FileVersion } catch { return '?' }
}

function ConvertTo-SafeVersion {
    param([string]$Text)
    try { return [version]$Text } catch { return [version]'0.0' }
}

# ---------------------------------------------------------------- Entorno
Write-Section 'Entorno'
Write-Line 'INFO' ('Fecha: ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz'))
Write-Line 'INFO' ('PowerShell: {0} {1}' -f $PSVersionTable.PSEdition, $PSVersionTable.PSVersion)
Write-Line 'INFO' ('Carpeta del script: ' + $ScriptDir)
if ($PSVersionTable.PSEdition -ne 'Desktop') {
    Write-Line 'AVISO' 'No es Windows PowerShell 5.1. Los cmdlets Appx pueden no aparecer aqui. Usa powershell.exe.'
}

try {
    $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop
    Write-Line 'INFO' ('Windows (segun registro): {0} | {1} | build {2}.{3}' -f $cv.ProductName, $cv.DisplayVersion, $cv.CurrentBuild, $cv.UBR)
} catch {
    Write-Line 'AVISO' ('No se pudo leer la version de Windows: ' + $_.Exception.Message)
}

Write-Line 'INFO' ('Arquitectura del SO: ' + $env:PROCESSOR_ARCHITECTURE)

try {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $isAdmin = (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    Write-Line 'INFO' ('Ejecutando como administrador: ' + $isAdmin)
} catch {
    Write-Line 'AVISO' ('No se pudo determinar si hay privilegios de administrador: ' + $_.Exception.Message)
}

# ---------------------------------------------------------------- Ruta del proyecto
Write-Section 'Ruta del proyecto'
Write-Line 'INFO' ('Ruta: ' + $ProjectRoot)
if (Test-Path -LiteralPath $ProjectRoot) {
    Write-Line 'OK' 'La carpeta existe.'
} else {
    Write-Line 'FALTA' 'La carpeta no existe.'
}
if ($ProjectRoot -match '[^\x00-\x7F]') {
    Write-Line 'AVISO' 'La ruta contiene caracteres no ASCII (por ejemplo tildes). Puede dar problemas al registrar la ubicacion externa del paquete.'
} else {
    Write-Line 'OK' 'La ruta es solo ASCII.'
}

# ---------------------------------------------------------------- Windows SDK
Write-Section 'Windows SDK (MakeAppx y SignTool)'

$roots = @()
foreach ($k in 'HKLM:\SOFTWARE\Microsoft\Windows Kits\Installed Roots', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows Kits\Installed Roots') {
    if (Test-Path $k) {
        $v = (Get-ItemProperty $k -ErrorAction SilentlyContinue).KitsRoot10
        if ($v) { $roots += $v; Write-Line 'INFO' ('KitsRoot10 en registro: ' + $v) }
    }
}
$roots += (Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10')
$roots += (Join-Path $env:ProgramFiles 'Windows Kits\10')
$roots = @($roots | Where-Object { $_ } | Select-Object -Unique | Where-Object { Test-Path $_ })

$found = @()
if ($roots.Count -eq 0) {
    Write-Line 'FALTA' 'No se encontro ninguna carpeta "Windows Kits\10".'
} else {
    foreach ($root in $roots) {
        Write-Line 'INFO' ('Carpeta de kits: ' + $root)

        $inc = Join-Path $root 'Include'
        if (Test-Path $inc) {
            $vers = @(Get-ChildItem $inc -Directory -ErrorAction SilentlyContinue | ForEach-Object { $_.Name })
            if ($vers.Count -gt 0) { Write-Line 'INFO' ('  Versiones de SDK (Include): ' + ($vers -join ', ')) }
        }

        $bin = Join-Path $root 'bin'
        if (-not (Test-Path $bin)) { continue }

        # Disposicion actual: bin\<version>\<arq>\herramienta
        foreach ($d in @(Get-ChildItem $bin -Directory -ErrorAction SilentlyContinue)) {
            foreach ($arch in 'x64', 'x86', 'arm64') {
                foreach ($tool in 'makeappx.exe', 'signtool.exe') {
                    $p = Join-Path (Join-Path $d.FullName $arch) $tool
                    if (Test-Path -LiteralPath $p) {
                        $found += [pscustomobject]@{ Tool = $tool; Arch = $arch; Version = $d.Name; Path = $p }
                    }
                }
            }
        }
        # Disposicion antigua: bin\<arq>\herramienta
        foreach ($arch in 'x64', 'x86', 'arm64') {
            foreach ($tool in 'makeappx.exe', 'signtool.exe') {
                $p = Join-Path (Join-Path $bin $arch) $tool
                if (Test-Path -LiteralPath $p) {
                    $found += [pscustomobject]@{ Tool = $tool; Arch = $arch; Version = '(bin directo)'; Path = $p }
                }
            }
        }
    }
}

$sdkMakeAppx = @($found | Where-Object { $_.Tool -eq 'makeappx.exe' })
$sdkSignTool = @($found | Where-Object { $_.Tool -eq 'signtool.exe' })

foreach ($f in ($found | Sort-Object Tool, @{ Expression = { ConvertTo-SafeVersion $_.Version }; Descending = $true }, Arch)) {
    Write-Line 'INFO' ('  {0,-12} {1,-5} {2,-14} v{3} | {4}' -f $f.Tool, $f.Arch, $f.Version, (Get-FileVer $f.Path), $f.Path)
}
if ($sdkMakeAppx.Count -gt 0) { Write-Line 'OK' ('MakeAppx encontrado en el SDK: {0} ubicacion(es).' -f $sdkMakeAppx.Count) } else { Write-Line 'FALTA' 'MakeAppx no encontrado en el SDK.' }
if ($sdkSignTool.Count -gt 0) { Write-Line 'OK' ('SignTool encontrado en el SDK: {0} ubicacion(es).' -f $sdkSignTool.Count) } else { Write-Line 'FALTA' 'SignTool no encontrado en el SDK.' }

# ---------------------------------------------------------------- PATH y herramientas sueltas
Write-Section 'Herramientas accesibles desde el PATH'
$pathTools = @{}
foreach ($name in 'makeappx.exe', 'signtool.exe', 'winapp', 'winget', 'dotnet', 'msbuild') {
    $cmd = Get-Command $name -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) {
        Write-Line 'OK' ('{0}: {1}' -f $name, $cmd.Source)
        $pathTools[$name] = $cmd.Source
    } else {
        Write-Line 'INFO' ('{0}: no esta en el PATH' -f $name)
    }
}

# ---------------------------------------------------------------- NuGet: Microsoft.Windows.SDK.BuildTools
Write-Section 'Posible fuente alternativa: paquete NuGet de herramientas (solo lectura)'
$nugetBase = Join-Path $env:USERPROFILE '.nuget\packages\microsoft.windows.sdk.buildtools'
$nugetTools = @()
if (Test-Path $nugetBase) {
    Write-Line 'INFO' ('Carpeta encontrada: ' + $nugetBase)
    $nugetTools = @(Get-ChildItem $nugetBase -Include makeappx.exe, signtool.exe -Recurse -ErrorAction SilentlyContinue)
    foreach ($t in $nugetTools) { Write-Line 'INFO' ('  ' + $t.FullName) }
    if ($nugetTools.Count -eq 0) { Write-Line 'INFO' 'La carpeta existe pero no contiene makeappx.exe ni signtool.exe.' }
} else {
    Write-Line 'INFO' 'No hay paquete Microsoft.Windows.SDK.BuildTools en la cache de NuGet del usuario.'
}

# ---------------------------------------------------------------- Cmdlets
Write-Section 'Cmdlets de PowerShell'
foreach ($c in 'Add-AppxPackage', 'Get-AppxPackage', 'Remove-AppxPackage', 'New-SelfSignedCertificate', 'Export-PfxCertificate', 'Import-PfxCertificate', 'Get-AuthenticodeSignature') {
    if (Get-Command $c -ErrorAction SilentlyContinue) {
        Write-Line 'OK' ($c + ': disponible')
    } else {
        Write-Line 'FALTA' ($c + ': no disponible en esta sesion')
    }
}

# ---------------------------------------------------------------- Servicios
Write-Section 'Servicios (consulta)'
foreach ($s in 'AppXSvc', 'WpnService') {
    $svc = Get-Service -Name $s -ErrorAction SilentlyContinue
    if ($svc) {
        Write-Line 'INFO' ('{0}: estado={1}, inicio={2}' -f $s, $svc.Status, $svc.StartType)
    } else {
        Write-Line 'FALTA' ($s + ': no existe')
    }
}

# ---------------------------------------------------------------- Politicas de instalacion de paquetes
Write-Section 'Politicas de instalacion de paquetes (valores del registro, sin interpretar)'
$keys = @(
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock',
    'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Appx'
)
foreach ($k in $keys) {
    if (Test-Path $k) {
        $props = Get-ItemProperty $k -ErrorAction SilentlyContinue
        $names = @($props.PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' })
        if ($names.Count -eq 0) {
            Write-Line 'INFO' ($k + ': existe, sin valores')
        } else {
            foreach ($n in $names) { Write-Line 'INFO' ('{0} -> {1} = {2}' -f $k, $n.Name, $n.Value) }
        }
    } else {
        Write-Line 'INFO' ($k + ': no existe')
    }
}

# ---------------------------------------------------------------- Paquetes relacionados
Write-Section 'Paquetes instalados relacionados (usuario actual)'
foreach ($pattern in '5319275A*', '*WhatsAppPhoneBox*') {
    try {
        $pk = @(Get-AppxPackage -Name $pattern -ErrorAction Stop)
        if ($pk.Count -eq 0) {
            Write-Line 'INFO' ($pattern + ': ninguno')
        } else {
            foreach ($p in $pk) {
                Write-Line 'INFO' ('{0}: {1} | version {2} | familia {3}' -f $pattern, $p.Name, $p.Version, $p.PackageFamilyName)
            }
        }
    } catch {
        Write-Line 'AVISO' ('Get-AppxPackage {0} fallo: {1}' -f $pattern, $_.Exception.Message)
    }
}

# ---------------------------------------------------------------- Certificados existentes
Write-Section 'Certificados existentes con "WhatsAppPhoneBox" (solo conteo)'
foreach ($store in 'Cert:\CurrentUser\My', 'Cert:\CurrentUser\TrustedPeople', 'Cert:\LocalMachine\TrustedPeople') {
    try {
        $n = @(Get-ChildItem $store -ErrorAction Stop | Where-Object { $_.Subject -like '*WhatsAppPhoneBox*' }).Count
        Write-Line 'INFO' ('{0}: {1}' -f $store, $n)
    } catch {
        Write-Line 'AVISO' ('{0}: no se pudo leer ({1})' -f $store, $_.Exception.Message)
    }
}

# ---------------------------------------------------------------- .NET
Write-Section '.NET'
if ($pathTools.ContainsKey('dotnet')) {
    try {
        $sdks = & dotnet --list-sdks 2>&1
        foreach ($l in $sdks) { Write-Line 'INFO' ('SDK: ' + $l) }
    } catch {
        Write-Line 'AVISO' ('dotnet --list-sdks fallo: ' + $_.Exception.Message)
    }
}

# ---------------------------------------------------------------- Resumen
Write-Section 'Resumen'
$anyMakeAppx = ($sdkMakeAppx.Count -gt 0) -or ($pathTools.ContainsKey('makeappx.exe')) -or (@($nugetTools | Where-Object { $_.Name -eq 'makeappx.exe' }).Count -gt 0)
$anySignTool = ($sdkSignTool.Count -gt 0) -or ($pathTools.ContainsKey('signtool.exe')) -or (@($nugetTools | Where-Object { $_.Name -eq 'signtool.exe' }).Count -gt 0)
$hasWinapp = $pathTools.ContainsKey('winapp')

if ($anyMakeAppx) { Write-Line 'OK' 'MakeAppx: disponible por alguna via.' } else { Write-Line 'FALTA' 'MakeAppx: no encontrado.' }
if ($anySignTool) { Write-Line 'OK' 'SignTool: disponible por alguna via.' } else { Write-Line 'FALTA' 'SignTool: no encontrado.' }
if ($hasWinapp) { Write-Line 'OK' 'winapp: encontrado en el PATH.' } else { Write-Line 'INFO' 'winapp: no encontrado (opcional).' }
Write-Line 'INFO' 'Este script no ha modificado nada en el sistema.'

if ($SaveReport) {
    $out = Join-Path $ScriptDir 'diagnostico-sdk.txt'
    [System.IO.File]::WriteAllLines($out, $script:Report, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host ''
    Write-Host ('Informe guardado en: ' + $out) -ForegroundColor Cyan
}