/// LAN server settings for the billing master terminal.
///
/// On the same Android device/emulator, clients use loopback.
/// On separate tablets, set [hostOverride] to the billing device IP
/// (e.g. `192.168.1.50`) before starting waiter/kitchen apps.
class ServerConfig {
  static const int port = 8765;

  /// Billing device IP on restaurant Wi‑Fi. `null` = same device (`127.0.0.1`).
  static String? hostOverride;

  static String get host => hostOverride ?? '127.0.0.1';

  static Uri get baseUri => Uri.http('$host:$port', '');

  static Uri uri(String path) => baseUri.replace(path: path);

  static Uri wsUri() => Uri.parse('ws://$host:$port/ws');
}
