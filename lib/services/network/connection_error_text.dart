/// Staff-facing Counter connection errors (no stack traces, IPs, or ports).
String friendlyCounterConnectionError({
  required String? raw,
  required String host,
  required int port,
}) {
  // [host] / [port] are kept for call-site compatibility; staff copy never
  // surfaces them. Debug banners still show the raw endpoint separately.
  if (raw == null || raw.trim().isEmpty) {
    return 'Could not reach Counter. Start LabKOT Counter and join the same Wi‑Fi.';
  }
  final lower = raw.toLowerCase();
  if (lower.contains('address is not set') ||
      lower.contains('counter address')) {
    return 'Find Counter on this Wi‑Fi, or enter the Counter address.';
  }
  if (lower.contains('connection refused') ||
      lower.contains('errno = 61') ||
      lower.contains('errno = 111') ||
      lower.contains('os error: 61') ||
      lower.contains('os error: 111')) {
    return 'Counter is not available yet. Start LabKOT Counter on the billing computer and join the same Wi‑Fi.';
  }
  if (lower.contains('timed out') ||
      lower.contains('timeout') ||
      lower.contains('connection timed')) {
    return 'No response from Counter. Join the restaurant Wi‑Fi (not cellular) and try Find Counter again.';
  }
  if (lower.contains('network is unreachable') ||
      lower.contains('network unreachable') ||
      lower.contains('no address associated') ||
      lower.contains('socketexception: failed host lookup') ||
      lower.contains('failed host lookup')) {
    return 'This tablet is offline or not on restaurant Wi‑Fi. Connect to the same network as Counter.';
  }
  if (lower.contains('connection reset') || lower.contains('broken pipe')) {
    return 'Counter dropped the connection. It should reconnect automatically; if not, find Counter again.';
  }
  return 'Could not reach Counter. Start LabKOT Counter and join the same restaurant Wi‑Fi.';
}
