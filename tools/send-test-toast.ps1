# Envía un aviso (toast) de prueba para comprobar que el sondeo detecta avisos nuevos.
# Ejecutar con Windows PowerShell 5.1:  powershell.exe -ExecutionPolicy Bypass -File .\tools\send-test-toast.ps1
# No funciona con PowerShell 7 (pwsh), que no carga estos tipos de Windows Runtime.

$ErrorActionPreference = 'Stop'

$null = [Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime]
$null = [Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime]

# AUMID del propio Windows PowerShell 5.1 (escrito de memoria, no verificado en tu equipo).
$appId = '{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}\WindowsPowerShell\v1.0\powershell.exe'

$xml = New-Object Windows.Data.Xml.Dom.XmlDocument
$xml.LoadXml('<toast><visual><binding template="ToastGeneric"><text>Contacto de prueba</text><text>Mensaje de prueba 1</text></binding></visual></toast>')

$toast = [Windows.UI.Notifications.ToastNotification]::new($xml)
[Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($appId).Show($toast)

Write-Host 'Aviso de prueba enviado.'