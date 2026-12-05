<#
.SYNOPSIS
  Revision de SOLO LECTURA de los manifiestos del sparse package de WhatsAppPhoneBox.

.DESCRIPTION
  Lee los dos manifiestos, comprueba su coherencia y consulta el entorno.
  NO registra paquetes, NO crea ni importa certificados, NO instala herramientas,
  NO modifica el registro ni politicas de Windows y NO escribe ningun archivo.

.EXAMPLE
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\check-sparse-manifest.ps1
#>
[CmdletBinding()]
param(
    [string]$ProjectRoot = '',
    [string]$ExternalLocation = ''
)

$ErrorActionPreference = 'Continue'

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
$SparseDir = Join-Path $ProjectRoot 'packaging\sparse'
if ([string]::IsNullOrEmpty($ExternalLocation)) {
    $ExternalLocation = Join-Path $ProjectRoot 'bin\Debug\net11.0-windows10.0.19041.0'
}

$script:ErrorCount = 0
$script:WarnCount = 0

function Write-Line {
    param([string]$Level, [string]$Text)
    $color = 'Gray'
    if ($Level -eq 'OK') { $color = 'Green' }
    elseif ($Level -eq 'ERROR') { $color = 'Red'; $script:ErrorCount++ }
    elseif ($Level -eq 'AVISO') { $color = 'Yellow'; $script:WarnCount++ }
    Write-Host ('[{0}] {1}' -f $Level.PadRight(5), $Text) -ForegroundColor $color
}

function Write-Section {
    param([string]$Title)
    Write-Host ''
    Write-Host ('=== ' + $Title + ' ===') -ForegroundColor Cyan
}

function Import-XmlFile {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) {
        Write-Line 'ERROR' ('No existe: ' + $Path)
        return $null
    }
    $doc = New-Object System.Xml.XmlDocument
    try {
        $doc.Load($Path)
        Write-Line 'OK' ('XML bien formado: ' + $Path)
        return $doc
    } catch {
        Write-Line 'ERROR' ('XML mal formado en ' + $Path + ': ' + $_.Exception.Message)
        return $null
    }
}

function Test-Equal {
    param([string]$Label, [string]$A, [string]$B)
    if ($A -ceq $B) {
        Write-Line 'OK' ('{0}: coinciden ("{1}")' -f $Label, $A)
    } else {
        Write-Line 'ERROR' ('{0}: NO coinciden ("{1}" frente a "{2}")' -f $Label, $A, $B)
    }
}

Write-Host 'Revision de manifiestos - solo lectura' -ForegroundColor Cyan
Write-Host ('Proyecto: ' + $ProjectRoot)

# ------------------------------------------------------------ Manifiesto del paquete
Write-Section 'Manifiesto de identidad (AppxManifest.xml)'
$appxPath = Join-Path $SparseDir 'AppxManifest.xml'
$appx = Import-XmlFile $appxPath

$pkgName = ''; $pkgPublisher = ''; $appId = ''; $exeName = ''
$logoPaths = @()

if ($null -ne $appx) {
    $nsF   = 'http://schemas.microsoft.com/appx/manifest/foundation/windows10'
    $nsUap = 'http://schemas.microsoft.com/appx/manifest/uap/windows10'
    $nsU3  = 'http://schemas.microsoft.com/appx/manifest/uap/windows10/3'
    $nsU10 = 'http://schemas.microsoft.com/appx/manifest/uap/windows10/10'
    $nsRes = 'http://schemas.microsoft.com/appx/manifest/foundation/windows10/restrictedcapabilities'

    $nsm = New-Object System.Xml.XmlNamespaceManager($appx.NameTable)
    $nsm.AddNamespace('f', $nsF)
    $nsm.AddNamespace('uap', $nsUap)
    $nsm.AddNamespace('uap3', $nsU3)
    $nsm.AddNamespace('uap10', $nsU10)
    $nsm.AddNamespace('rescap', $nsRes)

    $idNode = $appx.SelectSingleNode('/f:Package/f:Identity', $nsm)
    if ($null -eq $idNode) {
        Write-Line 'ERROR' 'No se encontro /Package/Identity (revisa el espacio de nombres raiz).'
    } else {
        $pkgName = $idNode.GetAttribute('Name')
        $pkgPublisher = $idNode.GetAttribute('Publisher')
        $ver = $idNode.GetAttribute('Version')
        $arch = $idNode.GetAttribute('ProcessorArchitecture')
        Write-Line 'INFO' ('Identity: Name={0} | Publisher={1} | Version={2} | Arch={3}' -f $pkgName, $pkgPublisher, $ver, $arch)
        if ($pkgPublisher -notlike 'CN=*') { Write-Line 'AVISO' 'Publisher no empieza por "CN=".' }
        if ($ver -notmatch '^\d+\.\d+\.\d+\.\d+$') { Write-Line 'ERROR' 'Version no tiene el formato n.n.n.n.' }
        if ($arch -ne 'neutral') { Write-Line 'AVISO' 'ProcessorArchitecture no es "neutral".' }
        if ($pkgName -notmatch '^[A-Za-z0-9][A-Za-z0-9.\-]*$') { Write-Line 'AVISO' 'El Name contiene caracteres poco habituales.' }
    }

    $allow = $appx.SelectSingleNode('/f:Package/f:Properties/uap10:AllowExternalContent', $nsm)
    if ($null -ne $allow -and $allow.InnerText.Trim() -eq 'true') {
        Write-Line 'OK' 'AllowExternalContent = true'
    } else {
        Write-Line 'ERROR' 'AllowExternalContent no esta en true.'
    }

    $logoNode = $appx.SelectSingleNode('/f:Package/f:Properties/f:Logo', $nsm)
    if ($null -ne $logoNode) { $logoPaths += $logoNode.InnerText.Trim() }

    $caps = @(
        @{ Xp = "/f:Package/f:Capabilities/uap3:Capability[@Name='userNotificationListener']"; Label = 'uap3:Capability userNotificationListener' },
        @{ Xp = "/f:Package/f:Capabilities/rescap:Capability[@Name='runFullTrust']"; Label = 'rescap:Capability runFullTrust' },
        @{ Xp = "/f:Package/f:Capabilities/rescap:Capability[@Name='unvirtualizedResources']"; Label = 'rescap:Capability unvirtualizedResources' }
    )
    foreach ($c in $caps) {
        if ($null -ne $appx.SelectSingleNode($c.Xp, $nsm)) {
            Write-Line 'OK' ('Capacidad declarada: ' + $c.Label)
        } else {
            Write-Line 'ERROR' ('Falta la capacidad: ' + $c.Label)
        }
    }

    $tdf = $appx.SelectSingleNode('/f:Package/f:Dependencies/f:TargetDeviceFamily', $nsm)
    if ($null -ne $tdf) {
        $minV = $tdf.GetAttribute('MinVersion')
        $maxV = $tdf.GetAttribute('MaxVersionTested')
        Write-Line 'INFO' ('TargetDeviceFamily: {0} | Min={1} | MaxTested={2}' -f $tdf.GetAttribute('Name'), $minV, $maxV)
        try {
            $build = [int](Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop).CurrentBuild
            $minBuild = ([version]$minV).Build
            if ($build -ge $minBuild) {
                Write-Line 'OK' ('Build de Windows {0} >= MinVersion {1}' -f $build, $minV)
            } else {
                Write-Line 'ERROR' ('Build de Windows {0} es menor que MinVersion {1}' -f $build, $minV)
            }
        } catch {
            Write-Line 'AVISO' ('No se pudo comparar la version de Windows: ' + $_.Exception.Message)
        }
    } else {
        Write-Line 'ERROR' 'Falta TargetDeviceFamily.'
    }

    $appNode = $appx.SelectSingleNode('/f:Package/f:Applications/f:Application', $nsm)
    if ($null -eq $appNode) {
        Write-Line 'ERROR' 'Falta el elemento Application.'
    } else {
        $appId = $appNode.GetAttribute('Id')
        $exeName = $appNode.GetAttribute('Executable')
        $trust = $appNode.GetAttribute('TrustLevel', $nsU10)
        $rb = $appNode.GetAttribute('RuntimeBehavior', $nsU10)
        Write-Line 'INFO' ('Application: Id={0} | Executable={1} | TrustLevel={2} | RuntimeBehavior={3}' -f $appId, $exeName, $trust, $rb)
        if ($trust -ne 'mediumIL') { Write-Line 'ERROR' 'TrustLevel deberia ser mediumIL.' }
        if ($rb -ne 'win32App') { Write-Line 'ERROR' 'RuntimeBehavior deberia ser win32App.' }

        $ve = $appNode.SelectSingleNode('uap:VisualElements', $nsm)
        if ($null -eq $ve) {
            Write-Line 'ERROR' 'Falta uap:VisualElements.'
        } else {
            if ($ve.GetAttribute('AppListEntry') -eq 'none') {
                Write-Line 'OK' 'AppListEntry = none (no aparecera en Inicio).'
            } else {
                Write-Line 'AVISO' 'AppListEntry no es "none".'
            }
            foreach ($a in 'Square150x150Logo', 'Square44x44Logo') {
                $v = $ve.GetAttribute($a)
                if ($v) { $logoPaths += $v }
            }
        }
    }
}

# ------------------------------------------------------------ Manifiesto del ejecutable
Write-Section 'Manifiesto del ejecutable (app.manifest)'
$sidePath = Join-Path $SparseDir 'app.manifest'
$side = Import-XmlFile $sidePath

if ($null -ne $side) {
    $nsm2 = New-Object System.Xml.XmlNamespaceManager($side.NameTable)
    $nsm2.AddNamespace('a', 'urn:schemas-microsoft-com:asm.v1')
    $nsm2.AddNamespace('m', 'urn:schemas-microsoft-com:msix.v1')
    $nsm2.AddNamespace('c', 'urn:schemas-microsoft-com:compatibility.v1')

    $msix = $side.SelectSingleNode('/a:assembly/m:msix', $nsm2)
    if ($null -eq $msix) {
        Write-Line 'ERROR' 'No se encontro el elemento msix.'
    } else {
        Write-Line 'INFO' ('msix: packageName={0} | publisher={1} | applicationId={2}' -f $msix.GetAttribute('packageName'), $msix.GetAttribute('publisher'), $msix.GetAttribute('applicationId'))
        if ($null -ne $appx) {
            Test-Equal 'packageName / Identity Name' $msix.GetAttribute('packageName') $pkgName
            Test-Equal 'publisher / Identity Publisher' $msix.GetAttribute('publisher') $pkgPublisher
            Test-Equal 'applicationId / Application Id' $msix.GetAttribute('applicationId') $appId
        } else {
            Write-Line 'AVISO' 'No se pudo comparar: el manifiesto del paquete no se cargo.'
        }
    }

    if ($null -ne $side.SelectSingleNode('/a:assembly/c:compatibility/c:application/c:supportedOS', $nsm2)) {
        Write-Line 'OK' 'Declara supportedOS en compatibility.'
    } else {
        Write-Line 'AVISO' 'No declara supportedOS.'
    }
}

# ------------------------------------------------------------ Carpeta de salida (ubicacion externa)
Write-Section 'Carpeta de salida (ubicacion externa candidata)'
Write-Line 'INFO' ('Ruta: ' + $ExternalLocation)
if (Test-Path -LiteralPath $ExternalLocation) {
    Write-Line 'OK' 'La carpeta existe.'
    if ($exeName) {
        $exePath = Join-Path $ExternalLocation $exeName
        if (Test-Path -LiteralPath $exePath) {
            Write-Line 'OK' ('Existe el ejecutable declarado: ' + $exeName)
        } else {
            Write-Line 'AVISO' ('No existe ' + $exeName + ' en esa carpeta. Ejecuta "dotnet build" primero.')
        }
    }
} else {
    Write-Line 'AVISO' 'La carpeta no existe todavia (ejecuta "dotnet build").'
}
if ($ExternalLocation -match '[^\x00-\x7F]') {
    Write-Line 'AVISO' 'La ruta contiene caracteres no ASCII. Se probara con una copia en una ruta ASCII.'
}

# ------------------------------------------------------------ Imagenes referenciadas
Write-Section 'Imagenes referenciadas por el manifiesto'
foreach ($rel in ($logoPaths | Select-Object -Unique)) {
    $inSparse = Test-Path -LiteralPath (Join-Path $SparseDir $rel)
    $inExternal = Test-Path -LiteralPath (Join-Path $ExternalLocation $rel)
    Write-Line 'INFO' ('{0} | en packaging\sparse: {1} | en carpeta de salida: {2}' -f $rel, $inSparse, $inExternal)
}
Write-Line 'INFO' 'Si faltan, se generaran en un paso posterior (no se crean ahora).'

# ------------------------------------------------------------ Add-AppxPackage
Write-Section 'Conjuntos de parametros de Add-AppxPackage (sintaxis declarada)'
try {
    $cmd = Get-Command Add-AppxPackage -ErrorAction Stop
    $looseExt = $false
    $pathExtUnsigned = $false
    foreach ($set in $cmd.ParameterSets) {
        $names = @($set.Parameters | ForEach-Object { $_.Name })
        $hasReg = $names -contains 'Register'
        $hasExt = $names -contains 'ExternalLocation'
        $hasUns = $names -contains 'AllowUnsigned'
        $hasPath = $names -contains 'Path'
        Write-Line 'INFO' ('Set {0}: Path={1} Register={2} ExternalLocation={3} AllowUnsigned={4}' -f $set.Name, $hasPath, $hasReg, $hasExt, $hasUns)
        if ($hasReg -and $hasExt) { $looseExt = $true }
        if ($hasPath -and $hasExt -and $hasUns) { $pathExtUnsigned = $true }
    }
    if ($looseExt) {
        Write-Line 'OK' 'Hay un conjunto con Register + ExternalLocation (registro de manifiesto suelto: posible segun la sintaxis).'
    } else {
        Write-Line 'AVISO' 'Ningun conjunto combina Register + ExternalLocation: registrar un manifiesto suelto con ubicacion externa no parece posible.'
    }
    if ($pathExtUnsigned) {
        Write-Line 'OK' 'Hay un conjunto con Path + ExternalLocation + AllowUnsigned (requiere un archivo .msix).'
    } else {
        Write-Line 'AVISO' 'Ningun conjunto combina Path + ExternalLocation + AllowUnsigned.'
    }
    Write-Line 'INFO' 'Que un parametro exista en la sintaxis no garantiza que Windows acepte el paquete.'
} catch {
    Write-Line 'ERROR' ('No se pudo consultar Add-AppxPackage: ' + $_.Exception.Message)
}

# ------------------------------------------------------------ Estado actual
Write-Section 'Estado actual (consulta)'
try {
    $existing = @(Get-AppxPackage -Name 'WhatsAppPhoneBox' -ErrorAction Stop)
    if ($existing.Count -eq 0) {
        Write-Line 'OK' 'No hay ningun paquete WhatsAppPhoneBox registrado.'
    } else {
        foreach ($p in $existing) { Write-Line 'AVISO' ('Ya registrado: {0} v{1}' -f $p.PackageFullName, $p.Version) }
    }
} catch {
    Write-Line 'AVISO' ('Get-AppxPackage fallo: ' + $_.Exception.Message)
}

$k = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock'
foreach ($n in 'AllowDevelopmentWithoutDevLicense', 'AllowAllTrustedApps') {
    $v = (Get-ItemProperty -Path $k -Name $n -ErrorAction SilentlyContinue).$n
    if ($null -eq $v) {
        Write-Line 'INFO' ($n + ': no definido')
    } else {
        Write-Line 'INFO' ('{0} = {1} (valor sin interpretar)' -f $n, $v)
    }
}

$mk = Get-Command makeappx.exe -ErrorAction SilentlyContinue | Select-Object -First 1
if ($mk) {
    Write-Line 'INFO' ('MakeAppx en PATH: ' + $mk.Source)
} else {
    Write-Line 'INFO' 'MakeAppx no esta en el PATH (sin el no se puede crear un .msix).'
}

# ------------------------------------------------------------ Resumen
Write-Section 'Resumen'
Write-Line 'INFO' ('Errores: {0} | Avisos: {1}' -f $script:ErrorCount, $script:WarnCount)
Write-Line 'INFO' 'Este script no ha registrado ni modificado nada.'