# WSPhoneBox

WSPhoneBox es una aplicación para Windows que captura las notificaciones de WhatsApp Desktop y las reenvía automáticamente a dispositivos Android vinculados mediante PhoneBox.

Es compatible con **WhatsApp normal y WhatsApp Beta**, funciona en segundo plano y puede configurarse para iniciarse automáticamente al iniciar sesión en Windows.

## Características

- Captura notificaciones de WhatsApp para Windows.
- Reenvía el nombre del contacto y la vista previa del mensaje.
- Integración con PhoneBox mediante conexión local.
- Ejecución oculta en segundo plano.
- Inicio automático con Windows.
- Instalación y desinstalación mediante PowerShell.

## Requisitos

- Windows 10 (versión 2004 o posterior) o Windows 11, de 64 bits.
- WhatsApp Desktop o WhatsApp Beta instalado en Windows.
- PhoneBox instalado y configurado en un dispositivo Android.
- Dispositivo Android previamente vinculado con PhoneBox.
- Conexión entre el PC y el servidor local de PhoneBox.
- .NET SDK 11.0.100 para instalar desde el código fuente.

**Importante:** No es necesario tener WhatsApp normal y WhatsApp Beta instalados al mismo tiempo. WSPhoneBox detecta las notificaciones de cualquiera de las dos aplicaciones.

### Descargar .NET SDK

1. Entra en la página oficial de Microsoft:

   https://dotnet.microsoft.com/es-es/download/dotnet/11.0

2. Busca la sección **SDK 11.0.100**.
3. En la fila de Windows, selecciona **x64** dentro de Instaladores.
4. Descarga y ejecuta el instalador.
5. Sigue las instrucciones hasta terminar la instalación.

**Importante:** debes instalar .NET SDK, no solamente .NET Runtime. El SDK es necesario para que el instalador de WSPhoneBox pueda compilar la aplicación.

## 2. Descargar WSPhoneBox

1. Entra en el repositorio oficial:

   https://github.com/FabrxST/WSPhoneBox

2. Pulsa el botón verde **Code**.
3. Selecciona **Download ZIP**.
4. Espera a que termine la descarga.
5. Busca el archivo ZIP descargado, normalmente en la carpeta Descargas.
6. Haz clic derecho sobre él y selecciona **Extraer todo**.
7. Abre la carpeta extraída llamada `WSPhoneBox-main`.

No necesitas descargar ningún otro archivo ni generar el ejecutable manualmente.

## 3. Instalar WSPhoneBox

1. Abre la carpeta `WSPhoneBox-main` que acabas de extraer.
2. Haz clic en la barra de direcciones del Explorador de archivos, donde aparece la ruta de la carpeta.
3. Escribe `powershell` y pulsa Enter.
4. Se abrirá una ventana de PowerShell.
5. Copia el siguiente comando, pégalo en PowerShell y pulsa Enter:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\tools\install.ps1"
```

6. Espera a que termine el proceso.

El instalador realizará automáticamente las siguientes tareas:

- Compilar la aplicación.
- Generar el ejecutable.
- Copiar los archivos necesarios.
- Configurar el inicio automático con Windows.
- Preparar la ejecución oculta en segundo plano.

Cuando aparezca el mensaje **WhatsAppPhoneBox instalado correctamente**, la instalación habrá terminado.

## 4. Iniciar WSPhoneBox

Después de instalarlo, WSPhoneBox queda configurado para iniciarse automáticamente cuando vuelvas a iniciar sesión en Windows.

**Para ejecutarlo inmediatamente, sin reiniciar el equipo**, abre PowerShell y ejecuta:

```powershell
Start-Process "$env:LOCALAPPDATA\WhatsAppPhoneBox\WhatsAppPhoneBox.exe"
```

No necesitas volver a ejecutar el instalador.

A partir del siguiente inicio de sesión de Windows, WSPhoneBox se iniciará automáticamente y funcionará oculto en segundo plano.

Mantén WhatsApp y PhoneBox funcionando para recibir las notificaciones.

## 5. Desinstalar WSPhoneBox

Si deseas eliminar la aplicación:

1. Abre nuevamente la carpeta `WSPhoneBox-main` que extrajiste anteriormente.
2. Haz clic en la barra de direcciones del Explorador de archivos.
3. Escribe `powershell` y pulsa Enter.
4. Copia y ejecuta este comando:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\tools\uninstall.ps1"
```

La aplicación y su inicio automático serán eliminados.

**Recomendación:** conserva la carpeta `WSPhoneBox-main` para poder utilizar el desinstalador cuando lo necesites.

## Información adicional

WSPhoneBox utiliza Windows UserNotificationListener para capturar las notificaciones de WhatsApp y enviarlas al servidor local de PhoneBox:

`http://127.0.0.1:8765/api/notify`

Para consultar el código fuente, los cambios y las instrucciones adicionales, visita el repositorio oficial:

https://github.com/FabrxST/WSPhoneBox
