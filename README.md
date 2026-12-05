# WSPhoneBox

Aplicación para reenviar las notificaciones de WhatsApp Beta de Windows a PhoneBox.

## Características
- Captura notificaciones de WhatsApp Beta.
- Reenvía el nombre del contacto y la vista previa del mensaje.
- Integración con PhoneBox.
- Ejecución oculta en segundo plano.
- Inicio automático con Windows.
- Instalación y desinstalación mediante PowerShell.

## Requisitos
- Windows 10 o Windows 11.
- WhatsApp Beta instalado.
- PhoneBox instalado y funcionando en el mismo PC.
- .NET SDK 11.0.100 para compilar.

## Instalación
Ejecuta desde la carpeta del proyecto:

    powershell.exe -NoProfile -ExecutionPolicy Bypass -File '.\tools\install.ps1'

## Iniciar manualmente
    Start-Process "$env:LOCALAPPDATA\WhatsAppPhoneBox\WhatsAppPhoneBox.vbs"

## Desinstalación
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File '.\tools\uninstall.ps1'

## Compilación
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File '.\tools\build.ps1'

## Funcionamiento
WhatsAppPhoneBox captura las notificaciones mediante Windows UserNotificationListener y las envía al servidor local de PhoneBox.

WhatsApp Beta y PhoneBox deben estar funcionando para que el reenvío pueda realizarse.
