/// Staff-facing Counter connection errors (no stack traces on the floor).
String friendlyCounterConnectionError({
  required String? raw,
  required String host,
  required int port,
}) {
  final target = host.trim().isEmpty ? 'Counter' : '$host:$port';
  if (raw == null || raw.trim().isEmpty) {
    return 'Could not reach $target. Start LabKOT Counter and use the same Wi‑Fi.';
  }
  final lower = raw.toLowerCase();
  if (lower.contains('address is not set') ||
      lower.contains('counter address')) {
    return 'Enter the Counter IP from LabKOT Counter → Settings, or tap Find Counter.';
  }
  if (lower.contains('connection refused') ||
      lower.contains('errno = 61') ||
      lower.contains('errno = 111') ||
      lower.contains('os error: 61') ||
      lower.contains('os error: 111')) {
    return 'Nothing is listening at $target. Start LabKOT Counter on the billing computer and copy the IP from Settings.';
  }
  if (lower.contains('timed out') ||
      lower.contains('timeout') ||
      lower.contains('connection timed')) {
    return 'No response from $target. Join the restaurant Wi‑Fi (not cellular) and confirm the IP in Counter → Settings.';
  }
  if (lower.contains('network is unreachable') ||
      lower.contains('network unreachable') ||
      lower.contains('no address associated') ||
      lower.contains('socketexception: failed host lookup') ||
      lower.contains('failed host lookup')) {
    return 'This tablet is offline or the address is invalid. Connect to restaurant Wi‑Fi and enter the numeric IP from Counter → Settings.';
  }
  if (lower.contains('connection reset') || lower.contains('broken pipe')) {
    return 'Counter dropped the connection. It should reconnect automatically; if not, tap Connect again.';
  }
  return 'Could not reach $target. $raw';
}
