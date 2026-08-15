/// Cash-drawer kick connector (ESC/POS `ESC p m`).
enum CashDrawerPin {
  /// Drawer kick connector pin 2 (`m = 0`).
  pin2,

  /// Drawer kick connector pin 5 (`m = 1`).
  pin5,
}

extension CashDrawerPinX on CashDrawerPin {
  /// ESC/POS `m` parameter for `ESC p`.
  int get escPosM => switch (this) {
        CashDrawerPin.pin2 => 0,
        CashDrawerPin.pin5 => 1,
      };

  String get label => switch (this) {
        CashDrawerPin.pin2 => 'Pin 2',
        CashDrawerPin.pin5 => 'Pin 5',
      };
}

/// Parameters for an ESC/POS cash-drawer pulse (`ESC p m t1 t2`).
class CashDrawerPulse {
  const CashDrawerPulse({
    this.pin = CashDrawerPin.pin2,
    this.onTimeMs = 50,
    this.offTimeMs = 200,
  });

  /// Common receipt-printer defaults (pin 2, ~50 ms on / ~200 ms off).
  static const CashDrawerPulse standard = CashDrawerPulse();

  final CashDrawerPin pin;

  /// Pulse ON duration in milliseconds (encoded as `t1 = ms / 2`, clamped 0–510).
  final int onTimeMs;

  /// Pulse OFF duration in milliseconds (encoded as `t2 = ms / 2`, clamped 0–510).
  final int offTimeMs;

  int get t1 => _toEscPosTicks(onTimeMs);
  int get t2 => _toEscPosTicks(offTimeMs);

  static int _toEscPosTicks(int milliseconds) {
    final ticks = (milliseconds / 2).round();
    return ticks.clamp(0, 255);
  }
}

/// Outcome of a cash-drawer open attempt.
class CashDrawerResult {
  const CashDrawerResult({
    required this.accepted,
    required this.byteCount,
    this.wasStub = false,
    this.unsupported = false,
    this.message,
  });

  final bool accepted;
  final int byteCount;
  final bool wasStub;

  /// True when the adapter reports no cash-drawer capability.
  final bool unsupported;
  final String? message;
}

/// Builds capability-aware ESC/POS cash-drawer pulse bytes.
///
/// Command: `ESC p m t1 t2` (`0x1B 0x70 …`) — Epson-compatible drawer kick.
/// Does not touch ReceiptRuntime or receipt layout.
abstract final class EscPosCashDrawer {
  /// Raw pulse command bytes (no `ESC @` init).
  static List<int> pulseCommands([CashDrawerPulse pulse = CashDrawerPulse.standard]) {
    return <int>[
      0x1B,
      0x70,
      pulse.pin.escPosM,
      pulse.t1,
      pulse.t2,
    ];
  }

  /// Standalone job: initialize printer then pulse (safe for isolated kick).
  static List<int> pulseJob([CashDrawerPulse pulse = CashDrawerPulse.standard]) {
    return <int>[
      0x1B,
      0x40, // ESC @
      ...pulseCommands(pulse),
    ];
  }
}
