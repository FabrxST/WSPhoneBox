
using System.Text;
using System.Text.Json;
using System.Threading;
using Windows.UI.Notifications;
using Windows.UI.Notifications.Management;

namespace WhatsAppPhoneBox;

internal static class Program
{
    private const string WhatsAppAumid =
        "5319275A.51895FA4EA97F_cv1g1gvanyjgm!App";

    private const string PhoneBoxUrl =
        "http://127.0.0.1:8765/api/notify";

    private const int PollIntervalMs = 750;
    private const int NotificationDurationSeconds = 15;

    private static readonly HttpClient Http = new()
    {
        Timeout = TimeSpan.FromSeconds(5)
    };

    private static readonly HashSet<(uint Id, long Created, string Content)> Processed = new();

    private static readonly Dictionary<string, DateTimeOffset> RecentlySent = new();

    private static readonly TimeSpan DuplicateWindow =
        TimeSpan.FromSeconds(5);

    private static async Task Main()
    {
        // Evitar que se ejecuten dos instancias simultáneamente.
        using var singleInstance = new Mutex(
            true,
            @"Local\WhatsAppPhoneBox",
            out bool isFirstInstance
        );

        if (!isFirstInstance)
            return;

        Console.OutputEncoding = Encoding.UTF8;

        using var cancellation = new CancellationTokenSource();

        Console.CancelKeyPress += (_, e) =>
        {
            e.Cancel = true;
            cancellation.Cancel();
        };

        Console.WriteLine("WhatsAppPhoneBox");
        Console.WriteLine("Escuchando notificaciones de WhatsApp Beta...");
        Console.WriteLine("Las notificaciones se enviarán automáticamente a PhoneBox.");
        Console.WriteLine("Presiona Ctrl+C para salir.");
        Console.WriteLine();

        UserNotificationListener listener;

        try
        {
            listener = UserNotificationListener.Current;

            var access = listener.GetAccessStatus();

            if (access != UserNotificationListenerAccessStatus.Allowed)
            {
                Console.WriteLine($"Permiso del listener: {access}");
                Console.WriteLine("No se puede acceder a las notificaciones.");
                return;
            }
        }
        catch (Exception ex)
        {
            Console.WriteLine($"Error al iniciar el listener: {ex.Message}");
            return;
        }

        // Ignorar las notificaciones que ya existían al iniciar.
        try
        {
            var initial = await listener.GetNotificationsAsync(
                NotificationKinds.Toast
            );

            foreach (var notification in initial)
            {
                if (IsWhatsApp(notification))
                    Processed.Add(CreateKey(notification));
            }
        }
        catch (Exception ex)
        {
            Console.WriteLine(
                $"Error al obtener notificaciones iniciales: {ex.Message}"
            );
            return;
        }

        Console.WriteLine("Listener iniciado correctamente.");
        Console.WriteLine();

        while (!cancellation.Token.IsCancellationRequested)
        {
            try
            {
                var notifications = await listener.GetNotificationsAsync(
                    NotificationKinds.Toast
                );

                foreach (var notification in notifications)
                {
                    if (!IsWhatsApp(notification))
                        continue;

                    var key = CreateKey(notification);

                    if (Processed.Contains(key))
                        continue;

                    var texts = GetTexts(notification);

                    if (texts.Count == 0)
                        continue;

                    string title = texts[0].Trim();

                    string message = string.Join(
                        Environment.NewLine,
                        texts.Skip(1)
                             .Where(t => !string.IsNullOrWhiteSpace(t))
                             .Select(t => t.Trim())
                    );

                    if (string.IsNullOrWhiteSpace(title))
                        title = "WhatsApp";

                    if (string.IsNullOrWhiteSpace(message))
                        message = "Nuevo mensaje";

                    // Crear una clave basada en el contacto y el contenido.
                    string contentKey =
                        $"{title}\n{message}".Trim().ToUpperInvariant();

                    var now = DateTimeOffset.UtcNow;

                    // Eliminar registros de duplicados antiguos.
                    foreach (var oldKey in RecentlySent
                        .Where(x => now - x.Value > DuplicateWindow)
                        .Select(x => x.Key)
                        .ToList())
                    {
                        RecentlySent.Remove(oldKey);
                    }

                    // Evitar reenviar el mismo contenido durante 5 segundos.
                    if (RecentlySent.TryGetValue(
                        contentKey,
                        out var lastSent
                    ) && now - lastSent < DuplicateWindow)
                    {
                        Processed.Add(key);
                        continue;
                    }

                    bool sent = await SendToPhoneBox(title, message);

                    if (sent)
                    {
                        Processed.Add(key);
                        RecentlySent[contentKey] = now;

                        Console.WriteLine(
                            $"[{DateTime.Now:HH:mm:ss}] Enviado: {title}"
                        );
                    }
                }
            }
            catch (OperationCanceledException)
            {
                break;
            }
            catch (Exception ex)
            {
                Console.WriteLine(
                    $"[{DateTime.Now:HH:mm:ss}] Error: {ex.Message}"
                );
            }

            try
            {
                await Task.Delay(
                    PollIntervalMs,
                    cancellation.Token
                );
            }
            catch (OperationCanceledException)
            {
                break;
            }
        }

        Console.WriteLine();
        Console.WriteLine("WhatsAppPhoneBox detenido.");
        Http.Dispose();
    }

    private static bool IsWhatsApp(UserNotification notification)
    {
        try
        {
            return string.Equals(
                notification.AppInfo?.AppUserModelId,
                WhatsAppAumid,
                StringComparison.OrdinalIgnoreCase
            );
        }
        catch
        {
            return false;
        }
    }

    private static List<string> GetTexts(UserNotification notification)
    {
        var binding = notification.Notification?
            .Visual?
            .GetBinding(KnownNotificationBindings.ToastGeneric);

        if (binding is null)
            return new List<string>();

        return binding.GetTextElements()
            .Select(element => element.Text ?? string.Empty)
            .ToList();
    }

    private static (
        uint Id,
        long Created,
        string Content
    ) CreateKey(UserNotification notification)
    {
        string content = string.Join(
            "\n",
            GetTexts(notification)
        );

        return (
            notification.Id,
            notification.CreationTime.UtcDateTime.Ticks,
            content
        );
    }

    private static async Task<bool> SendToPhoneBox(
        string title,
        string message
    )
    {
        try
        {
            var payload = new
            {
                title,
                text = message,
                seconds = NotificationDurationSeconds
            };

            string json = JsonSerializer.Serialize(payload);

            using var content = new StringContent(
                json,
                Encoding.UTF8,
                "application/json"
            );

            using var response = await Http.PostAsync(
                PhoneBoxUrl,
                content
            );

            if (!response.IsSuccessStatusCode)
            {
                Console.WriteLine(
                    $"PhoneBox respondió: {(int)response.StatusCode} " +
                    $"{response.StatusCode}"
                );

                return false;
            }

            return true;
        }
        catch (Exception ex)
        {
            Console.WriteLine(
                $"No se pudo enviar a PhoneBox: {ex.Message}"
            );

            return false;
        }
    }
}
