import 'runtime_engine.dart';

/// Single entry point for Runtime Render Engine boot + cache invalidation.
///
/// Application startup:
/// ConfigurationService → [RuntimeBootstrap.ensureInitialized] → RuntimeEngine
///
/// Avoid calling [RuntimeEngine.create] from multiple app shells.
abstract final class RuntimeBootstrap {
  static bool _booted = false;

  /// Shared engine (builders registered once).
  static RuntimeEngine get engine => RuntimeEngine.instance;

  /// Idempotent boot — safe to call from every [OrderService] init path.
  static RuntimeEngine ensureInitialized() {
    if (_booted) return RuntimeEngine.instance;
    final instance = RuntimeEngine.instance;
    _booted = true;
    return instance;
  }

  /// Invalidate render definition caches after configuration sync / save.
  ///
  /// Call only when [configurationVersion] advances or `configuration_updated`
  /// applies a new snapshot — not on every Flutter rebuild.
  static void onConfigurationChanged({required int configurationVersion}) {
    ensureInitialized().onConfigurationUpdated(
      newVersion: configurationVersion,
    );
  }

  /// Test helper.
  static void resetForTesting() {
    _booted = false;
    RuntimeEngine.resetInstanceForTesting();
  }
}
