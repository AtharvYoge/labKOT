/// Inline validation helpers for Studio editors.
class StudioValidators {
  StudioValidators._();

  static String? required(String? value, {String label = 'This field'}) {
    if (value == null || value.trim().isEmpty) return '$label is required';
    return null;
  }

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final v = value.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v)) {
      return 'Enter a valid email';
    }
    return null;
  }

  static String? phone(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final digits = value.replaceAll(RegExp(r'[^\d+]'), '');
    if (digits.length < 8) return 'Enter a valid phone number';
    return null;
  }

  static String? website(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final v = value.trim();
    if (!v.contains('.') || v.contains(' ')) {
      return 'Enter a valid website';
    }
    return null;
  }

  static String? gst(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final v = value.trim().toUpperCase();
    // Soft check — Indian GSTIN is 15 chars when fully provided.
    if (v.length != 15 && v.isNotEmpty && v.length < 10) {
      return 'GST number looks incomplete';
    }
    return null;
  }

  static String? taxPercent(String? value) {
    if (value == null || value.trim().isEmpty) return 'Tax % is required';
    final n = double.tryParse(value.trim());
    if (n == null) return 'Enter a number';
    if (n < 0 || n > 100) return 'Tax % must be between 0 and 100';
    return null;
  }

  static ColorParseResult parseHexColor(String? value) {
    if (value == null || value.trim().isEmpty) {
      return const ColorParseResult(error: 'Color is required');
    }
    var hex = value.trim();
    if (hex.startsWith('#')) hex = hex.substring(1);
    if (hex.length == 6) {
      final n = int.tryParse(hex, radix: 16);
      if (n != null) {
        return ColorParseResult(argb: 0xFF000000 | n);
      }
    }
    return const ColorParseResult(error: 'Use #RRGGBB');
  }
}

class ColorParseResult {
  const ColorParseResult({this.argb, this.error});
  final int? argb;
  final String? error;
  bool get isValid => error == null && argb != null;
}
