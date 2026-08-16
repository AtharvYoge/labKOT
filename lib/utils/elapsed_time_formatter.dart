/// Formats how long an order has been waiting (kitchen dashboard timer).
class ElapsedTimeFormatter {
  /// Returns a readable wait duration, e.g. "2m 15s" or "1h 5m".
  static String format(Duration elapsed) {
    if (elapsed.isNegative) return '0s';

    final hours = elapsed.inHours;
    final minutes = elapsed.inMinutes.remainder(60);
    final seconds = elapsed.inSeconds.remainder(60);

    if (hours > 0) return '${hours}h ${minutes}m';
    if (minutes > 0) return '${minutes}m ${seconds}s';
    return '${seconds}s';
  }

  /// Label for the kitchen UI, e.g. "Waiting 3m 20s".
  static String waitingLabel(Duration elapsed) => 'Waiting ${format(elapsed)}';

  /// True when the order has waited longer than [threshold].
  static bool isLongWait(
    Duration elapsed, {
    Duration threshold = const Duration(minutes: 15),
  }) {
    return elapsed >= threshold;
  }
}
