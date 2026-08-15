import 'package:flutter/material.dart';

import '../../models/configuration/configuration_sections.dart';
import '../../studio/component_registry.dart';
import '../../studio/dashboard_canvas_controller.dart';

/// Context-aware properties inspector for the selected Dashboard Builder cell.
///
/// Edits the Studio draft (title override, visibility, geometry). Persistence
/// is owned by Studio Save → [ConfigurationService].
class DashboardBuilderInspector extends StatefulWidget {
  const DashboardBuilderInspector({
    super.key,
    required this.controller,
  });

  final DashboardCanvasController controller;

  @override
  State<DashboardBuilderInspector> createState() =>
      _DashboardBuilderInspectorState();
}

class _DashboardBuilderInspectorState extends State<DashboardBuilderInspector> {
  late final TextEditingController _title;
  late final FocusNode _titleFocus;
  String? _boundComponentId;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController();
    _titleFocus = FocusNode();
    widget.controller.addListener(_syncFromSelection);
    _syncFromSelection();
  }

  @override
  void didUpdateWidget(covariant DashboardBuilderInspector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_syncFromSelection);
      widget.controller.addListener(_syncFromSelection);
      _syncFromSelection();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncFromSelection);
    _titleFocus.dispose();
    _title.dispose();
    super.dispose();
  }

  void _syncFromSelection() {
    final selected = widget.controller.selected;
    final id = selected?.componentId;
    final next = selected?.titleOverride ?? '';
    final selectionChanged = id != _boundComponentId;
    _boundComponentId = id;

    // Preserve caret while typing; sync on selection change or external reset.
    if (selectionChanged || (!_titleFocus.hasFocus && _title.text != next)) {
      if (_title.text != next) {
        _title.value = TextEditingValue(
          text: next,
          selection: TextSelection.collapsed(offset: next.length),
        );
      }
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final selected = widget.controller.selected;
        final colorScheme = Theme.of(context).colorScheme;

        return DecoratedBox(
          decoration: BoxDecoration(
            color: colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colorScheme.outlineVariant),
          ),
          child: selected == null
              ? _EmptyState(colorScheme: colorScheme)
              : _InspectorBody(
                  selected: selected,
                  titleController: _title,
                  titleFocus: _titleFocus,
                  onTitleChanged: widget.controller.setTitleOverride,
                  onVisible: widget.controller.setVisible,
                  onMove: (x, y) =>
                      widget.controller.moveSelected(toX: x, toY: y),
                  onResize: (w, h) =>
                      widget.controller.resizeSelected(width: w, height: h),
                  onResetLayout: widget.controller.resetSelectedLayout,
                  draftMetadata: widget.controller.draft.metadata,
                ),
        );
      },
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.colorScheme});

  final ColorScheme colorScheme;

  @override
  Widget build(BuildContext context) {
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
          Text(
            'Select a canvas component to edit title, visibility, size, and position.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }
}

class _InspectorBody extends StatelessWidget {
  const _InspectorBody({
    required this.selected,
    required this.titleController,
    required this.titleFocus,
    required this.onTitleChanged,
    required this.onVisible,
    required this.onMove,
    required this.onResize,
    required this.onResetLayout,
    required this.draftMetadata,
  });

  final DashboardComponentLayout selected;
  final TextEditingController titleController;
  final FocusNode titleFocus;
  final ValueChanged<String?> onTitleChanged;
  final ValueChanged<bool> onVisible;
  final void Function(int x, int y) onMove;
  final void Function(int w, int h) onResize;
  final VoidCallback onResetLayout;
  final Map<String, dynamic> draftMetadata;

  @override
  Widget build(BuildContext context) {
    final descriptor = ComponentRegistry.find(selected.componentId);
    final defaultLabel = descriptor?.label ?? selected.componentId;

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
          defaultLabel,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        Text(
          selected.componentId,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 14),
        Text(
          'Title override',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: titleController,
          focusNode: titleFocus,
          onChanged: onTitleChanged,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            isDense: true,
            hintText: defaultLabel,
            border: const OutlineInputBorder(),
            suffixIcon: titleController.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear override',
                    icon: const Icon(Icons.clear, size: 16),
                    onPressed: () {
                      titleController.clear();
                      onTitleChanged(null);
                    },
                  ),
          ),
        ),
        const SizedBox(height: 14),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: const Text('Visible'),
          subtitle: Text(
            selected.visible ? 'Shown in live preview' : 'Hidden from preview',
            style: Theme.of(context).textTheme.labelSmall,
          ),
          value: selected.visible,
          onChanged: onVisible,
        ),
        const SizedBox(height: 8),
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
              child: _IntField(
                label: 'X',
                value: selected.x,
                min: 0,
                max: 11,
                onChanged: (v) => onMove(v, selected.y),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _IntField(
                label: 'Y',
                value: selected.y,
                min: 0,
                max: 48,
                onChanged: (v) => onMove(selected.x, v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'Size',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: _IntField(
                label: 'Width',
                value: selected.width,
                min: 1,
                max: 12,
                onChanged: (v) => onResize(v, selected.height),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _IntField(
                label: 'Height',
                value: selected.height,
                min: 1,
                max: 24,
                onChanged: (v) => onResize(selected.width, v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: onResetLayout,
          icon: const Icon(Icons.restart_alt, size: 18),
          label: const Text('Reset to default layout'),
        ),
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
        _MetaRow(label: 'Registry ID', value: selected.componentId),
        _MetaRow(
          label: 'Category',
          value: descriptor?.category ?? '—',
        ),
        _MetaRow(
          label: 'Group',
          value: descriptor?.groupLabel ?? '—',
        ),
        _MetaRow(
          label: 'Default label',
          value: defaultLabel,
        ),
        _MetaRow(
          label: 'Description',
          value: (descriptor?.description?.trim().isNotEmpty ?? false)
              ? descriptor!.description!
              : '—',
        ),
        _MetaRow(
          label: 'Grid cell',
          value:
              '(${selected.x}, ${selected.y}) · ${selected.width}×${selected.height}',
        ),
        if (draftMetadata.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'Draft section metadata',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 4),
          for (final entry in draftMetadata.entries)
            _MetaRow(label: entry.key, value: '${entry.value}'),
        ],
      ],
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
            width: 96,
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: muted,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _IntField extends StatelessWidget {
  const _IntField({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: InputDecoration(
        isDense: true,
        labelText: label,
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '$value',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 28, height: 28),
            onPressed: value <= min ? null : () => onChanged(value - 1),
            icon: const Icon(Icons.remove, size: 16),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 28, height: 28),
            onPressed: value >= max ? null : () => onChanged(value + 1),
            icon: const Icon(Icons.add, size: 16),
          ),
        ],
      ),
    );
  }
}
