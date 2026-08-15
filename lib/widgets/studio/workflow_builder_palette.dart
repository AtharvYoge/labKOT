import 'package:flutter/material.dart';

import '../../studio/component_registry.dart';
import '../../studio/workflow_canvas_controller.dart';
import '../../studio/workflow_node_templates.dart';
import '../../studio/workflow_palette_query.dart';

/// Searchable, category-grouped action palette for the Workflow Builder.
///
/// Drag or tap-add places a templated node on the draft canvas. Unique
/// templates (`workflow.start` / `workflow.end`) enforce duplicate rules.
class WorkflowBuilderPalette extends StatefulWidget {
  const WorkflowBuilderPalette({
    super.key,
    required this.controller,
    this.horizontal = false,
  });

  final WorkflowCanvasController controller;
  final bool horizontal;

  @override
  State<WorkflowBuilderPalette> createState() => _WorkflowBuilderPaletteState();
}

class _WorkflowBuilderPaletteState extends State<WorkflowBuilderPalette> {
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final groups = WorkflowPaletteQuery.searchableGroups(
          query: _search.text,
        );
        final placedUnique = widget.controller.placedUniqueIds;

        Widget item(StudioComponentDescriptor descriptor) {
          final uniquePlaced = placedUnique.contains(descriptor.id);
          final allowsDup =
              WorkflowNodeTemplates.allowsDuplicates(descriptor.id);
          return _PaletteItem(
            item: descriptor,
            uniquePlaced: uniquePlaced,
            allowsDuplicates: allowsDup,
            onAdd: () => widget.controller.addNode(descriptor.id),
            onRemove: () =>
                widget.controller.removeByComponentId(descriptor.id),
          );
        }

        if (widget.horizontal) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                child: _SearchField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              Expanded(
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  children: [
                    for (final entry in groups.entries)
                      for (final descriptor in entry.value)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: item(descriptor),
                        ),
                    if (groups.isEmpty)
                      Center(
                        child: Text(
                          'No actions match',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Actions',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Registry · templates · Save to apply',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color:
                              Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 8),
                  _SearchField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                  ),
                ],
              ),
            ),
            Expanded(
              child: groups.isEmpty
                  ? Center(
                      child: Text(
                        'No actions match “${_search.text.trim()}”',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      children: [
                        for (final entry in groups.entries) ...[
                          Padding(
                            padding: const EdgeInsets.only(top: 8, bottom: 6),
                            child: Text(
                              entry.key.toUpperCase(),
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    letterSpacing: 0.8,
                                    fontWeight: FontWeight.w800,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                            ),
                          ),
                          for (final descriptor in entry.value)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: item(descriptor),
                            ),
                        ],
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onChanged,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        isDense: true,
        hintText: 'Search actions',
        prefixIcon: const Icon(Icons.search, size: 18),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear',
                icon: const Icon(Icons.clear, size: 16),
                onPressed: () {
                  controller.clear();
                  onChanged('');
                },
              ),
        border: const OutlineInputBorder(),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      ),
    );
  }
}

class _PaletteItem extends StatelessWidget {
  const _PaletteItem({
    required this.item,
    required this.uniquePlaced,
    required this.allowsDuplicates,
    required this.onAdd,
    required this.onRemove,
  });

  final StudioComponentDescriptor item;
  final bool uniquePlaced;
  final bool allowsDuplicates;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final chip = _PaletteChip(
      label: item.label,
      subtitle: item.id,
      description: item.description,
      uniquePlaced: uniquePlaced,
      allowsDuplicates: allowsDuplicates,
      onAdd: uniquePlaced ? null : onAdd,
      onRemove: uniquePlaced ? onRemove : null,
    );

    if (uniquePlaced) {
      // Duplicate prevention: no drag while the unique node is on canvas.
      return chip;
    }

    return Draggable<String>(
      data: item.id,
      feedback: Material(
        elevation: 6,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text(item.label),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.35, child: chip),
      child: chip,
    );
  }
}

class _PaletteChip extends StatelessWidget {
  const _PaletteChip({
    required this.label,
    required this.subtitle,
    required this.uniquePlaced,
    required this.allowsDuplicates,
    this.description,
    this.onAdd,
    this.onRemove,
  });

  final String label;
  final String subtitle;
  final String? description;
  final bool uniquePlaced;
  final bool allowsDuplicates;
  final VoidCallback? onAdd;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final status = uniquePlaced
        ? 'On canvas'
        : allowsDuplicates
            ? 'Add anytime'
            : 'Available';

    return Container(
      width: 200,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color:
              uniquePlaced ? colorScheme.primary : colorScheme.outlineVariant,
        ),
        color: uniquePlaced
            ? colorScheme.primaryContainer.withValues(alpha: 0.35)
            : colorScheme.surface,
      ),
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
            subtitle,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
          ),
          if (description != null && description!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              description!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  status,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: uniquePlaced
                            ? colorScheme.primary
                            : colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
              if (onAdd != null)
                IconButton(
                  tooltip: 'Add to canvas',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 28,
                    height: 28,
                  ),
                  onPressed: onAdd,
                  icon: const Icon(Icons.add_circle_outline, size: 18),
                ),
              if (onRemove != null)
                IconButton(
                  tooltip: 'Remove from canvas',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 28,
                    height: 28,
                  ),
                  onPressed: onRemove,
                  icon: const Icon(Icons.remove_circle_outline, size: 18),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
