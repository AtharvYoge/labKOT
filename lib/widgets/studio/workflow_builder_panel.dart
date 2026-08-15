import 'package:flutter/material.dart';

import '../../models/configuration/configuration_sections.dart';
import '../../models/configuration/configuration_snapshot.dart';
import '../../runtime/runtime.dart';
import '../../studio/component_registry.dart';
import '../../studio/workflow_canvas_controller.dart';
import 'kitchen_stations_editor.dart';
import 'workflow_builder_canvas.dart';
import 'workflow_builder_inspector.dart';
import 'workflow_builder_palette.dart';

/// Studio Workflow Builder — graph canvas + live [WorkflowRuntime.resolve] preview.
///
/// Draft changes flow via [onDraftChanged]. Persistence is owned by Studio Save
/// → [ConfigurationService] (version bump, Runtime refresh, LAN broadcast).
/// Reset restores the last-saved [sourceWorkflow] baseline.
class WorkflowBuilderPanel extends StatefulWidget {
  const WorkflowBuilderPanel({
    super.key,
    required this.sourceWorkflow,
    required this.previewSnapshot,
    this.onDraftChanged,
  });

  /// Last-saved / baseline graph — target for Reset (and Studio Discard).
  final WorkflowConfiguration sourceWorkflow;

  /// Full snapshot used for remount draft survival across section switches.
  /// Canvas initializes from [previewSnapshot.workflow].
  final ConfigurationSnapshot previewSnapshot;

  /// Fired whenever the in-memory canvas draft changes (including Reset).
  final ValueChanged<WorkflowConfiguration>? onDraftChanged;

  @override
  State<WorkflowBuilderPanel> createState() => _WorkflowBuilderPanelState();
}

class _WorkflowBuilderPanelState extends State<WorkflowBuilderPanel> {
  late final WorkflowCanvasController _controller;

  @override
  void initState() {
    super.initState();
    RuntimeBootstrap.ensureInitialized();
    _controller = WorkflowCanvasController(
      widget.sourceWorkflow,
      draft: widget.previewSnapshot.workflow,
    );
    _controller.addListener(_emitDraft);
  }

  @override
  void didUpdateWidget(covariant WorkflowBuilderPanel oldWidget) {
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

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1100;

    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final canRemove =
            _controller.selectionKind != WorkflowCanvasSelection.none;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(
              dirty: _controller.isDirty,
              connecting: _controller.isConnecting,
              onReset: () => _controller.reset(widget.sourceWorkflow),
              onRemove: canRemove ? _controller.removeSelected : null,
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: KitchenStationsEditor(controller: _controller),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          width: 232,
                          child: WorkflowBuilderPalette(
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
                            child: WorkflowBuilderInspector(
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
                          child: WorkflowBuilderPalette(
                            controller: _controller,
                            horizontal: true,
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(height: 320, child: _canvasPane()),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 320,
                          child: WorkflowBuilderInspector(
                            controller: _controller,
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(height: 280, child: _livePreview()),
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
            'Canvas · nodes & edges · Save to apply',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          if (_controller.isConnecting) ...[
            const SizedBox(height: 4),
            Text(
              'Tap a target node to connect from ${_controller.connectFromNodeId}',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Theme.of(context).colorScheme.tertiary,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
          const SizedBox(height: 8),
          Expanded(child: WorkflowBuilderCanvas(controller: _controller)),
        ],
      ),
    );
  }

  Widget _livePreview() {
    final graph =
        RuntimeBootstrap.engine.workflow.resolve(_controller.draft);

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
            'WorkflowRuntime.resolve · Studio only',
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
                color: Theme.of(context).colorScheme.surface,
              ),
              child: graph.isEmpty
                  ? Center(
                      child: Text(
                        'Empty execution graph',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.all(14),
                      children: [
                        _PreviewStat(
                          label: 'Entries',
                          value: graph.entryNodeIds.isEmpty
                              ? '—'
                              : graph.entryNodeIds.join(', '),
                        ),
                        _PreviewStat(
                          label: 'Edges',
                          value: '${graph.edges.length}',
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Order',
                          style:
                              Theme.of(context).textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                        const SizedBox(height: 6),
                        for (var i = 0; i < graph.orderedNodes.length; i++) ...[
                          if (i > 0)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Icon(
                                Icons.arrow_downward,
                                size: 14,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                          _OrderTile(node: graph.orderedNodes[i]),
                        ],
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewStat extends StatelessWidget {
  const _PreviewStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
          Expanded(
            child: Text(value, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}

class _OrderTile extends StatelessWidget {
  const _OrderTile({required this.node});

  final WorkflowExecutionNode node;

  @override
  Widget build(BuildContext context) {
    final label = ComponentRegistry.find(node.componentId)?.label ??
        node.componentId;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            Text(
              node.componentId,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            Text(
              node.id,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 10,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.dirty,
    required this.connecting,
    required this.onReset,
    this.onRemove,
  });

  final bool dirty;
  final bool connecting;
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
                  'Workflow Builder',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                Text(
                  dirty
                      ? 'Unsaved workflow — use Studio Save, or Reset to last saved'
                      : connecting
                          ? 'Connect mode — tap a target node'
                          : 'Palette · canvas · edges · Studio Save persists',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: dirty
                            ? colorScheme.tertiary
                            : colorScheme.onSurfaceVariant,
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
