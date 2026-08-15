/// Compile-time commercial release identity (no runtime dependency on plugins).
///
/// Override via `--dart-define`:
/// - `LABKOT_CHANNEL` = `dev` | `staging` | `production`
/// - `LABKOT_BUILD_LABEL` = optional CI label
/// - `LABKOT_STRICT_RELEASE` = `true` to treat missing license/signing as hard fail
/// - `LABKOT_LICENSE_SALT` = optional HMAC salt for local license fingerprints
abstract final class AppReleaseInfo {
  /// Marketing product name.
  static const productName = 'LabKOT';

  /// Pubspec-aligned marketing version (keep in sync with `pubspec.yaml`).
  static const versionName = String.fromEnvironment(
    'LABKOT_VERSION_NAME',
    defaultValue: '1.0.0',
  );

  /// Monotonic build number (keep in sync with pubspec `+N`).
  static const versionCode = int.fromEnvironment(
    'LABKOT_VERSION_CODE',
    defaultValue: 1,
  );

  static const channel = String.fromEnvironment(
    'LABKOT_CHANNEL',
    defaultValue: 'dev',
  );

  static const buildLabel = String.fromEnvironment(
    'LABKOT_BUILD_LABEL',
    defaultValue: '',
  );

  static const strictRelease = bool.fromEnvironment(
    'LABKOT_STRICT_RELEASE',
    defaultValue: false,
  );

  static const licenseSalt = String.fromEnvironment(
    'LABKOT_LICENSE_SALT',
    defaultValue: 'labkot-local-license-v1',
  );

  static const supportEmail = 'support@labkot.app';
  static const privacyUrl = 'https://labkot.app/privacy';
  static const termsUrl = 'https://labkot.app/terms';

  /// Android application ids (flavors).
  static const androidBillingId = 'com.labkot.billing';
  static const androidWaiterId = 'com.labkot.waiter';
  static const androidKitchenId = 'com.labkot.kitchen';

  /// Shared reverse-DNS for iOS / desktop / Linux.
  static const bundleId = 'com.labkot.pos';

  static bool get isProductionChannel => channel == 'production';
  static bool get isDevChannel => channel == 'dev' || channel.isEmpty;

  static String get displayVersion {
    final label = buildLabel.trim();
    if (label.isEmpty) return '$versionName ($versionCode)';
    return '$versionName ($versionCode · $label)';
  }

  static String get channelLabel {
    switch (channel) {
      case 'production':
        return 'Production';
      case 'staging':
        return 'Staging';
      default:
        return 'Development';
    }
  }

  static Map<String, dynamic> toJson() => {
        'productName': productName,
        'versionName': versionName,
        'versionCode': versionCode,
        'channel': channel,
        'buildLabel': buildLabel,
        'strictRelease': strictRelease,
        'displayVersion': displayVersion,
        'bundleId': bundleId,
      };
}
