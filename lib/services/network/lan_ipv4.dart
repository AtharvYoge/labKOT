/// Picks a restaurant-LAN IPv4 for Counter Settings (not Waiter/Kitchen).
class LanIpv4 {
  LanIpv4._();

  static bool isLoopback(String host) {
    final h = host.trim().toLowerCase();
    if (h.isEmpty || h == 'localhost' || h == '::1') return true;
    if (h == '0.0.0.0') return true;
    return h.startsWith('127.');
  }

  static bool isLinkLocal(String host) {
    final parts = _octets(host);
    if (parts == null) return false;
    return parts[0] == 169 && parts[1] == 254;
  }

  /// Private RFC1918 ranges used on restaurant Ethernet/Wi‑Fi.
  static bool isRfc1918(String host) {
    final parts = _octets(host);
    if (parts == null) return false;
    if (parts[0] == 10) return true;
    if (parts[0] == 192 && parts[1] == 168) return true;
    if (parts[0] == 172 && parts[1] >= 16 && parts[1] <= 31) return true;
    return false;
  }

  static bool isUsable(String host) {
    if (isLoopback(host) || isLinkLocal(host)) return false;
    return _octets(host) != null;
  }

  /// Filtered addresses, RFC1918 first. [primary] is the copy-IP target.
  static ({String? primary, List<String> addresses}) select(
    Iterable<String> hosts,
  ) {
    final usable = <String>[];
    final seen = <String>{};
    for (final raw in hosts) {
      final host = raw.trim();
      if (!isUsable(host) || !seen.add(host)) continue;
      usable.add(host);
    }
    usable.sort((a, b) {
      final pa = isRfc1918(a) ? 0 : 1;
      final pb = isRfc1918(b) ? 0 : 1;
      if (pa != pb) return pa.compareTo(pb);
      return a.compareTo(b);
    });
    return (
      primary: usable.isEmpty ? null : usable.first,
      addresses: List.unmodifiable(usable),
    );
  }

  static List<int>? _octets(String host) {
    final parts = host.trim().split('.');
    if (parts.length != 4) return null;
    final nums = <int>[];
    for (final part in parts) {
      final n = int.tryParse(part);
      if (n == null || n < 0 || n > 255) return null;
      nums.add(n);
    }
    return nums;
  }
}
