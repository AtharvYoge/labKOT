import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../models/configuration/configuration_sections.dart';
import '../../models/configuration/configuration_snapshot.dart';
import '../../models/table_status.dart';
import '../../runtime/runtime.dart';
import '../../studio/dashboard_canvas_controller.dart';
import '../../utils/operations_snapshot.dart';
import 'dashboard_builder_canvas.dart';
import 'dashboard_builder_inspector.dart';
import 'dashboard_builder_palette.dart';

/// Studio Dashboard Builder — canvas + live [DashboardRuntime] preview.
///
/// Draft changes flow to the parent via [onDraftChanged]. Persistence is owned
/// by Studio Save → [ConfigurationService] (version bump, Runtime refresh,
/// LAN broadcast). Reset restores the last-saved [sourceDashboard] baseline.
class DashboardBuilderPanel extends StatefulWidget {
  const DashboardBuilderPanel({
    super.key,
    required this.sourceDashboard,
    required this.previewSnapshot,
    this.onDraftChanged,
  });

  /// Last-saved / baseline layout — target for Reset (and Studio Discard).
  final DashboardConfiguration sourceDashboard;

  /// Full snapshot used for RenderContext (branding, entities, features).
  /// Canvas initializes from [previewSnapshot.dashboard] so unsaved Studio
  /// draft edits survive section switches.
  final ConfigurationSnapshot previewSnapshot;

  /// Fired whenever the in-memory canvas draft changes (including Reset).
  final ValueChanged<DashboardConfiguration>? onDraftChanged;

  @override
  State<DashboardBuilderPanel> createState() => _DashboardBuilderPanelState();
}

class _DashboardBuilderPanelState extends State<DashboardBuilderPanel> {
  late final DashboardCanvasController _controller;

  @override
  void initState() {
    super.initState();
    RuntimeBootstrap.ensureInitialized();
    _controller = DashboardCanvasController(
      widget.sourceDashboard,
      draft: widget.previewSnapshot.dashboard,
    );
    _controller.addListener(_emitDraft);
  }

  @override
  void didUpdateWidget(covariant DashboardBuilderPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Do not auto-reset on parent rebuild — preserve in-memory edits.
    // Baseline identity changes after Save / Discard (parent remounts via key).
  }

  @override
  void dispose() {
    _controller.removeListener(_emitDraft);
    _controller.dispose();
    super.dispose();
  }

  void _emitDraft() {
    widget.onDraftChanged?.call(_controller.draft);
  }

  void _resetToBaseline() {
    _controller.reset(widget.sourceDashboard);
  }

  OperationsSnapshot get _previewOps => OperationsSnapshot(
        now: DateTime.now(),
        totalTables: 12,
        activeTables: 4,
        statusCounts: {
          for (final s in TableStatus.values)
            s: s == TableStatus.available ? 8 : 1,
        },
        activeOrders: 3,
        kitchenNew: 1,
        kitchenPreparing: 1,
        kitchenReady: 1,
        pendingBills: 2,
        pendingAmount: 1280,
        oldestBillingTable: null,
        longestKitchenWait: const Duration(minutes: 8),
        attentionItems: const [
          AttentionItem(
            message: 'Preview attention item',
            severity: AttentionSeverity.info,
          ),
        ],
        systemOnline: true,
        connectedDevices: 2,
      );

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1100;

    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final selected = _controller.selected;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(
              dirty: _controller.isDirty,
              onReset: _resetToBaseline,
              onRemove: selected == null ? null : _controller.removeSelected,
            ),
            const Divider(height: 1),
            Expanded(
              child: wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          width: 232,
                          child: DashboardBuilderPalette(
                            controller: _controller,
                          ),
                        ),
                        const VerticalDivider(width: 1),
                        Expanded(flex: 3, child: _canvasPane()),
                        const VerticalDivider(width: 1),
                        SizedBox(
                          width: 280,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: DashboardBuilderInspector(
                              controller: _controller,
                            ),
                          ),
                        ),
                        const VerticalDivider(width: 1),
                        Expanded(flex: 2, child: _livePreview()),
                      ],
                    )
                  : ListView(
                      padding: const EdgeInsets.all(12),
                      children: [
                        SizedBox(
                          height: 168,
                          child: DashboardBuilderPalette(
                            controller: _controller,
                            horizontal: true,
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(height: 280, child: _canvasPane()),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 360,
                          child: DashboardBuilderInspector(
                            controller: _controller,
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(height: 360, child: _livePreview()),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _canvasPane() {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Canvas · 12 columns · Save to apply',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 8),
          Expanded(child: DashboardBuilderCanvas(controller: _controller)),
        ],
      ),
    );
  }

  Widget _livePreview() {
    final snapshot = widget.previewSnapshot.copyWith(
      dashboard: _controller.draft,
    );
    final renderContext = RenderContext(
      snapshot: snapshot,
      theme: Theme.of(context),
      screenSize: const Size(1280, 800),
      platform: defaultTargetPlatform,
      extra: {
        'operations': _previewOps,
        'onOpenBilling': null,
      },
    );
    final body = RuntimeBootstrap.engine.dashboard.buildBody(
      renderContext,
      _controller.draft,
    );

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Live Preview',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            'DashboardRuntime.buildBody · reflects draft until Save',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(12),
                  child: body,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.dirty,
    required this.onReset,
    this.onRemove,
  });

  final bool dirty;
  final VoidCallback onReset;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Dashboard Builder',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                Text(
                  dirty
                      ? 'Unsaved layout — use Studio Save, or Reset to last saved'
                      : 'Palette · select · inspect · Studio Save persists layout',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          ),
          if (onRemove != null)
            TextButton.icon(
              onPressed: onRemove,
              icon: const Icon(Icons.delete_outline, size: 18),
              label: const Text('Remove'),
            ),
          OutlinedButton.icon(
            onPressed: dirty ? onReset : null,
            icon: const Icon(Icons.restart_alt, size: 18),
            label: const Text('Reset'),
          ),
        ],
      ),
    );
  }
}
