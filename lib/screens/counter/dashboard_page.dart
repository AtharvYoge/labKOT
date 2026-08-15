import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../providers/order_provider.dart';
import '../../runtime/runtime.dart';
import '../../services/configuration/configuration_service.dart';
import '../../services/network/network_sync_status.dart';
import '../../utils/operations_snapshot.dart';
import '../../widgets/counter/dashboard/attention_panel.dart';
import '../../widgets/counter/dashboard/dashboard_header.dart';
import '../../widgets/counter/dashboard/system_health_strip.dart';

/// Live restaurant operations command center for LabKOT Counter.
///
/// Composition comes exclusively from [DashboardConfiguration.layout] via
/// [DashboardRuntime] → [RuntimeRenderer] → [RendererFactory].
class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key, this.onOpenBilling});

  /// Switches CounterShell to the Billing destination.
  final VoidCallback? onOpenBilling;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  Timer? _clockTimer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    RuntimeBootstrap.ensureInitialized();
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final orderService = OrderProvider.of(context);
    final config = ConfigurationService.instance;

    return ListenableBuilder(
      listenable: Listenable.merge([
        orderService,
        NetworkSyncStatus.instance,
        config,
      ]),
      builder: (context, _) {
        final ops = OperationsSnapshot.from(orderService, now: _now);
        final media = MediaQuery.sizeOf(context);
        final renderContext = RenderContext(
          snapshot: config.snapshot,
          theme: Theme.of(context),
          screenSize: media,
          platform: defaultTargetPlatform,
          locale: Localizations.maybeLocaleOf(context),
          extra: {
            'operations': ops,
            'onOpenBilling': widget.onOpenBilling,
          },
        );

        final body = RuntimeBootstrap.engine.dashboard.buildBody(
          renderContext,
          config.dashboard,
          attentionSlot: AttentionPanel(items: ops.attentionItems),
        );

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              sliver: SliverToBoxAdapter(
                child: DashboardHeader(
                  now: ops.now,
                  systemOnline: ops.systemOnline,
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              sliver: SliverToBoxAdapter(child: body),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              sliver: SliverToBoxAdapter(
                child: SystemHealthStrip(
                  systemOnline: ops.systemOnline,
                  connectedDevices: ops.connectedDevices,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
