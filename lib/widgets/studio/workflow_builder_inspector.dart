import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/configuration/configuration_sections.dart';
import '../../studio/component_registry.dart';
import '../../studio/workflow_canvas_controller.dart';
import '../../studio/workflow_node_templates.dart';

/// Context-aware properties inspector for selected workflow nodes / edges.
///
/// Edits the Studio draft (display name, enabled, template props, position,
/// edge labels). Persistence is owned by Studio Save → [ConfigurationService].
/// Runtime execution handlers remain no-ops.
class WorkflowBuilderInspector extends StatefulWidget {
  const WorkflowBuilderInspector({
    super.key,
    required this.controller,
  });

  final WorkflowCanvasController controller;

  @override
  State<WorkflowBuilderInspector> createState() =>
      _WorkflowBuilderInspectorState();
}

class _WorkflowBuilderInspectorState extends State<WorkflowBuilderInspector> {
  late final TextEditingController _displayName;
  late final TextEditingController _edgeLabel;
  late final TextEditingController _posX;
  late final TextEditingController _posY;
  late final FocusNode _displayNameFocus;
  late final FocusNode _edgeLabelFocus;
  late final FocusNode _posXFocus;
  late final FocusNode _posYFocus;

  final Map<String, TextEditingController> _propControllers = {};
  final Map<String, FocusNode> _propFocus = {};

  String? _boundNodeId;
  String? _boundEdgeId;

  @override
  void initState() {
    super.initState();
    _displayName = TextEditingController();
    _edgeLabel = TextEditingController();
    _posX = TextEditingController();
    _posY = TextEditingController();
    _displayNameFocus = FocusNode();
    _edgeLabelFocus = FocusNode();
    _posXFocus = FocusNode();
    _posYFocus = FocusNode();
    widget.controller.addListener(_syncFromSelection);
    _syncFromSelection();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncFromSelection);
    _displayNameFocus.dispose();
    _edgeLabelFocus.dispose();
    _posXFocus.dispose();
    _posYFocus.dispose();
    _displayName.dispose();
    _edgeLabel.dispose();
    _posX.dispose();
    _posY.dispose();
    for (final c in _propControllers.values) {
      c.dispose();
    }
    for (final f in _propFocus.values) {
      f.dispose();
    }
    super.dispose();
  }

  void _ensurePropControllers(List<WorkflowPropField> fields) {
    final keys = {for (final f in fields) f.key};
    for (final key in _propControllers.keys.toList()) {
      if (!keys.contains(key)) {
        _propControllers.remove(key)?.dispose();
        _propFocus.remove(key)?.dispose();
      }
    }
    for (final field in fields) {
      _propControllers.putIfAbsent(field.key, TextEditingController.new);
      _propFocus.putIfAbsent(field.key, FocusNode.new);
    }
  }

  void _setText(TextEditingController c, String next, {required bool force}) {
    if (!force && c.text == next) return;
    c.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
  }

  void _syncFromSelection() {
    final node = widget.controller.selectedNode;
    final edge = widget.controller.selectedEdge;

    if (node != null) {
      final fields = WorkflowNodeTemplates.fields(node.componentId);
      _ensurePropControllers(fields);
      final selectionChanged = _boundNodeId != node.id;
      _boundNodeId = node.id;
      _boundEdgeId = null;

      final display =
          WorkflowNodeTemplates.displayNameOf(node.props) ?? '';
      if (selectionChanged ||
          (!_displayNameFocus.hasFocus && _displayName.text != display)) {
        _setText(_displayName, display, force: selectionChanged);
      }

      final xText = node.x.toStringAsFixed(0);
      final yText = node.y.toStringAsFixed(0);
      if (selectionChanged || (!_posXFocus.hasFocus && _posX.text != xText)) {
        _setText(_posX, xText, force: selectionChanged);
      }
      if (selectionChanged || (!_posYFocus.hasFocus && _posY.text != yText)) {
        _setText(_posY, yText, force: selectionChanged);
      }

      for (final field in fields) {
        final c = _propControllers[field.key]!;
        final focus = _propFocus[field.key]!;
        final next = node.props[field.key]?.toString() ?? '';
        if (selectionChanged || (!focus.hasFocus && c.text != next)) {
          _setText(c, next, force: selectionChanged);
        }
      }
    } else if (edge != null) {
      final selectionChanged = _boundEdgeId != edge.id;
      _boundEdgeId = edge.id;
      _boundNodeId = null;
      final next = edge.label ?? '';
      if (selectionChanged ||
          (!_edgeLabelFocus.hasFocus && _edgeLabel.text != next)) {
        _setText(_edgeLabel, next, force: selectionChanged);
      }
    } else {
      _boundNodeId = null;
      _boundEdgeId = null;
    }
    if (mounted) setState(() {});
  }

  void _commitPosition() {
    final x = double.tryParse(_posX.text.trim());
    final y = double.tryParse(_posY.text.trim());
    if (x == null || y == null) {
      _syncFromSelection();
      return;
    }
    widget.controller.setSelectedPosition(x: x, y: y);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final colorScheme = Theme.of(context).colorScheme;
        final kind = widget.controller.selectionKind;
        final issues = widget.controller.selectionValidationIssues;

        return DecoratedBox(
          decoration: BoxDecoration(
            color: colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colorScheme.outlineVariant),
          ),
          child: switch (kind) {
            WorkflowCanvasSelection.none => _Empty(
                connecting: widget.controller.isConnecting,
                connectFrom: widget.controller.connectFromNodeId,
                onCancelConnect: widget.controller.cancelConnect,
              ),
            WorkflowCanvasSelection.node => _NodeBody(
                controller: widget.controller,
                displayName: _displayName,
                displayNameFocus: _displayNameFocus,
                posX: _posX,
                posY: _posY,
                posXFocus: _posXFocus,
                posYFocus: _posYFocus,
                propControllers: _propControllers,
                propFocus: _propFocus,
                issues: issues,
                onCommitPosition: _commitPosition,
              ),
            WorkflowCanvasSelection.edge => _EdgeBody(
                controller: widget.controller,
                label: _edgeLabel,
                labelFocus: _edgeLabelFocus,
                issues: issues,
              ),
          },
        );
      },
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({
    required this.connecting,
    required this.connectFrom,
    required this.onCancelConnect,
  });

  final bool connecting;
  final String? connectFrom;
  final VoidCallback onCancelConnect;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Properties',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 8),
          if (connecting) ...[
            Text(
              'Connecting from $connectFrom — tap a target node',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colorScheme.tertiary,
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: onCancelConnect,
              child: const Text('Cancel connect'),
            ),
          ] else
            Text(
              'Select a node or edge to edit display name, props, position, and labels.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
            ),
        ],
      ),
    );
  }
}

class _NodeBody extends StatelessWidget {
  const _NodeBody({
    required this.controller,
    required this.displayName,
    required this.displayNameFocus,
    required this.posX,
    required this.posY,
    required this.posXFocus,
    required this.posYFocus,
    required this.propControllers,
    required this.propFocus,
    required this.issues,
    required this.onCommitPosition,
  });

  final WorkflowCanvasController controller;
  final TextEditingController displayName;
  final FocusNode displayNameFocus;
  final TextEditingController posX;
  final TextEditingController posY;
  final FocusNode posXFocus;
  final FocusNode posYFocus;
  final Map<String, TextEditingController> propControllers;
  final Map<String, FocusNode> propFocus;
  final List<String> issues;
  final VoidCallback onCommitPosition;

  @override
  Widget build(BuildContext context) {
    final node = controller.selectedNode!;
    final descriptor = ComponentRegistry.find(node.componentId);
    final fields = WorkflowNodeTemplates.fields(node.componentId);
    final colorScheme = Theme.of(context).colorScheme;
    final registryLabel = descriptor?.label ?? node.componentId;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      children: [
        Text(
          'Properties',
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 2),
        Text(
          registryLabel,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        Text(
          node.componentId,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: displayName,
          focusNode: displayNameFocus,
          decoration: InputDecoration(
            labelText: 'Display name',
            hintText: registryLabel,
            border: const OutlineInputBorder(),
            isDense: true,
            helperText: 'Studio label · optional',
          ),
          onChanged: controller.setDisplayName,
        ),
        const SizedBox(height: 8),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: const Text('Enabled'),
          subtitle: Text(
            'Disabled nodes are skipped by WorkflowRuntime.resolve',
            style: Theme.of(context).textTheme.labelSmall,
          ),
          value: node.enabled,
          onChanged: controller.setNodeEnabled,
        ),
        if (fields.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'Template props',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 6),
          for (final field in fields) ...[
            TextField(
              controller: propControllers[field.key],
              focusNode: propFocus[field.key],
              keyboardType: field.kind == WorkflowPropFieldKind.number
                  ? const TextInputType.numberWithOptions(decimal: true)
                  : TextInputType.text,
              inputFormatters: field.kind == WorkflowPropFieldKind.number
                  ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))]
                  : null,
              decoration: InputDecoration(
                labelText: field.label,
                hintText: field.hint,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (v) => controller.setNodeProp(field.key, v),
            ),
            const SizedBox(height: 8),
          ],
        ],
        Text(
          'Position',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: posX,
                focusNode: posXFocus,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
                decoration: const InputDecoration(
                  labelText: 'X',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onEditingComplete: onCommitPosition,
                onSubmitted: (_) => onCommitPosition(),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: posY,
                focusNode: posYFocus,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
                decoration: const InputDecoration(
                  labelText: 'Y',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onEditingComplete: onCommitPosition,
                onSubmitted: (_) => onCommitPosition(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (controller.isConnecting &&
            controller.connectFromNodeId == node.id)
          OutlinedButton.icon(
            onPressed: controller.cancelConnect,
            icon: const Icon(Icons.link_off, size: 18),
            label: const Text('Cancel connect'),
          )
        else
          FilledButton.tonalIcon(
            onPressed: () => controller.beginConnect(node.id),
            icon: const Icon(Icons.link, size: 18),
            label: const Text('Connect from here'),
          ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: controller.resetSelectedToTemplate,
          icon: const Icon(Icons.restart_alt, size: 18),
          label: const Text('Reset to template defaults'),
        ),
        if (issues.isNotEmpty) ...[
          const SizedBox(height: 12),
          _ValidationBlock(issues: issues),
        ],
        const SizedBox(height: 16),
        const Divider(height: 1),
        const SizedBox(height: 12),
        Text(
          'Metadata',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 8),
        _MetaRow(label: 'Instance', value: node.id),
        _MetaRow(label: 'Registry', value: node.componentId),
        _MetaRow(label: 'Group', value: descriptor?.groupLabel ?? '—'),
        _MetaRow(
          label: 'Duplicates',
          value: WorkflowNodeTemplates.allowsDuplicates(node.componentId)
              ? 'Allowed'
              : 'Unique',
        ),
      ],
    );
  }
}

class _EdgeBody extends StatelessWidget {
  const _EdgeBody({
    required this.controller,
    required this.label,
    required this.labelFocus,
    required this.issues,
  });

  final WorkflowCanvasController controller;
  final TextEditingController label;
  final FocusNode labelFocus;
  final List<String> issues;

  @override
  Widget build(BuildContext context) {
    final edge = controller.selectedEdge!;
    WorkflowNode? findNode(String id) {
      for (final n in controller.nodes) {
        if (n.id == id) return n;
      }
      return null;
    }

    final fromNode = findNode(edge.fromNodeId);
    final toNode = findNode(edge.toNodeId);

    String nodeLabel(String id, WorkflowNode? node) {
      if (node == null) return id;
      final custom = WorkflowNodeTemplates.displayNameOf(node.props);
      if (custom != null) return custom;
      return ComponentRegistry.find(node.componentId)?.label ?? id;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      children: [
        Text(
          'Properties',
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 2),
        Text(
          'Edge',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        Text(
          '${nodeLabel(edge.fromNodeId, fromNode)} → ${nodeLabel(edge.toNodeId, toNode)}',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: label,
          focusNode: labelFocus,
          decoration: const InputDecoration(
            labelText: 'Label',
            hintText: 'Optional branch / condition label',
            border: OutlineInputBorder(),
            isDense: true,
          ),
          onChanged: controller.setEdgeLabel,
        ),
        if (issues.isNotEmpty) ...[
          const SizedBox(height: 12),
          _ValidationBlock(issues: issues),
        ],
        const SizedBox(height: 16),
        const Divider(height: 1),
        const SizedBox(height: 12),
        Text(
          'Metadata',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 8),
        _MetaRow(label: 'Edge id', value: edge.id),
        _MetaRow(label: 'From', value: edge.fromNodeId),
        _MetaRow(label: 'To', value: edge.toNodeId),
      ],
    );
  }
}

class _ValidationBlock extends StatelessWidget {
  const _ValidationBlock({required this.issues});

  final List<String> issues;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.errorContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colorScheme.error.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Validation',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onErrorContainer,
                  ),
            ),
            const SizedBox(height: 4),
            for (final issue in issues)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  '• $issue',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: colorScheme.onErrorContainer,
                      ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 88,
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: muted,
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
