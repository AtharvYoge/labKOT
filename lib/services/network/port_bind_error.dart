/// Staff-facing HTTP bind failures. Port 8765 is never changed.
String friendlyPortBindError(Object error, int port) {
  final raw = error.toString().toLowerCase();
  final inUse =
      raw.contains('address already in use') ||
      raw.contains('eaddrinuse') ||
      raw.contains('errno = 48') ||
      raw.contains('errno = 98') ||
      raw.contains('errno = 10048') ||
      raw.contains('only one usage of each socket address');
  if (inUse) {
    return 'Port $port is already in use by another application. '
        'Close the other LabKOT Counter window or the program using that port, '
        'then try again. The Counter port cannot be changed — Waiter and Kitchen '
        'expect $port.';
  }
  return 'Could not start the Counter server on port $port. $error';
}
