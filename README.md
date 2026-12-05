# WSPhoneBox

Aplicación para Windows que reenvía las notificaciones de WhatsApp Beta a PhoneBox.

## Características

- Captura notificaciones de WhatsApp Beta.
- Reenvía el nombre del contacto y la vista previa del mensaje.
- Integración con PhoneBox.
- Ejecución oculta en segundo plano.
- Inicio automático con Windows.

## Requisitos

- Windows 10 o Windows 11.
- WhatsApp Beta instalado.
- PhoneBox instalado y funcionando en el mismo PC.
- .NET SDK 11.0.100.

## Instalación para usuarios

### Antes de instalar

WSPhoneBox necesita **.NET SDK 11.0.100** para instalarse y compilarse.

Si todavía no lo tienes, descárgalo desde la página oficial:

https://dotnet.microsoft.com/download/dotnet/11.0

Asegúrate de instalar el **SDK**, no solamente el Runtime.

### Pasos de instalación

1. Descarga el proyecto desde GitHub mediante **Code → Download ZIP**.
2. Extrae el contenido del archivo ZIP en una carpeta.
3. Abre PowerShell dentro de esa carpeta.
4. Ejecuta este comando:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\tools\install.ps1"
```

El instalador compilará automáticamente la aplicación, copiará los archivos necesarios y configurará el inicio automático de Windows.

**No necesitas compilar la aplicación manualmente.**

## Iniciar manualmente

WSPhoneBox se inicia automáticamente con Windows. Si deseas iniciarlo manualmente:

```powershell
Start-Process "$env:LOCALAPPDATA\WhatsAppPhoneBox\WhatsAppPhoneBox.vbs"
```

## Desinstalación

Abre PowerShell dentro de la carpeta del proyecto y ejecuta:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\tools\uninstall.ps1"
```

Esto eliminará la aplicación instalada y su inicio automático, pero conservará el código fuente.

## Información para desarrolladores

Para generar el ejecutable manualmente:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\tools\build.ps1"
```

## Funcionamiento

WhatsAppPhoneBox utiliza Windows UserNotificationListener para capturar las notificaciones de WhatsApp Beta y enviarlas al servidor local de PhoneBox.

WhatsApp Beta y PhoneBox deben estar funcionando para que el reenvío pueda realizarse.
