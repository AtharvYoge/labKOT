import 'builders/dashboard_builders.dart';
import 'builders/receipt_builders.dart';
import 'builders/surface_stub_builders.dart';
import 'render_registry.dart';
import 'runtime_renderer.dart';
import 'surfaces/counter_runtime.dart';
import 'surfaces/dashboard_runtime.dart';
import 'surfaces/receipt_runtime.dart';
import 'surfaces/waiter_runtime.dart';
import 'surfaces/workflow_runtime.dart';

/// Boots the Runtime Render Engine with default builders + surface runtimes.
///
/// Call once at app start (or in tests). Future Studio modules only save
/// metadata; builders registered here interpret that metadata.
class RuntimeEngine {
  RuntimeEngine._({
    required this.renderer,
    required this.dashboard,
    required this.receipt,
    required this.workflow,
    required this.waiter,
    required this.counter,
  });

  final RuntimeRenderer renderer;
  final DashboardRuntime dashboard;
  final ReceiptRuntime receipt;
  final WorkflowRuntime workflow;
  final WaiterRuntime waiter;
  final CounterRuntime counter;

  RenderRegistry get registry => renderer.registry;

  static RuntimeEngine? _instance;

  /// Shared engine; creates + registers defaults on first access.
  static RuntimeEngine get instance => _instance ??= create();

  /// Fresh engine with all foundation builders registered.
  static RuntimeEngine create({RuntimeRenderer? renderer}) {
    final runtime = renderer ?? RuntimeRenderer();
    registerDefaultBuilders(runtime.registry);
    return RuntimeEngine._(
      renderer: runtime,
      dashboard: DashboardRuntime(runtime),
      receipt: ReceiptRuntime(runtime),
      workflow: const PassthroughWorkflowRuntime(),
      waiter: DefaultWaiterRuntime(runtime),
      counter: DefaultCounterRuntime(runtime),
    );
  }

  /// Test helper — drops the singleton.
  static void resetInstanceForTesting() {
    _instance = null;
  }

  /// Invalidates definition caches after configuration sync / version bump.
  void onConfigurationUpdated({required int newVersion}) {
    renderer.onConfigurationUpdated(newVersion: newVersion);
  }
}

/// Registers dashboard, receipt, waiter, and counter builders.
void registerDefaultBuilders(RenderRegistry registry) {
  registerDashboardBuilders(registry);
  registerReceiptBuilders(registry);
  registerWaiterBuilders(registry);
  registerCounterBuilders(registry);
}
