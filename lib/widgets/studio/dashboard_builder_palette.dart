import 'package:flutter/material.dart';

import '../../studio/component_registry.dart';
import '../../studio/dashboard_canvas_controller.dart';
import '../../studio/dashboard_palette_query.dart';

/// Searchable, category-grouped Component Registry palette for the Dashboard Builder.
///
/// Drag or tap-add places a component on the draft canvas. Already-placed IDs are
/// blocked (duplicate prevention) and can be removed back to the palette.
class DashboardBuilderPalette extends StatefulWidget {
  const DashboardBuilderPalette({
    super.key,
    required this.controller,
    this.horizontal = false,
  });

  final DashboardCanvasController controller;
  final bool horizontal;

  @override
  State<DashboardBuilderPalette> createState() =>
      _DashboardBuilderPaletteState();
}

class _DashboardBuilderPaletteState extends State<DashboardBuilderPalette> {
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
        final groups = DashboardPaletteQuery.searchableGroups(
          query: _search.text,
        );
        final placed = widget.controller.placedIds;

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
                    for (final entry in groups.entries) ...[
                      for (final item in entry.value)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: _PaletteItem(
                            item: item,
                            placed: placed.contains(item.id),
                            onAdd: () =>
                                widget.controller.addComponent(item.id),
                            onRemove: () =>
                                widget.controller.removeById(item.id),
                          ),
                        ),
                    ],
                    if (groups.isEmpty)
                      Center(
                        child: Text(
                          'No components match',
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
                    'Components',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'From Component Registry · Save to apply',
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
                        'No components match “${_search.text.trim()}”',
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
                          for (final item in entry.value)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: _PaletteItem(
                                item: item,
                                placed: placed.contains(item.id),
                                onAdd: () =>
                                    widget.controller.addComponent(item.id),
                                onRemove: () =>
                                    widget.controller.removeById(item.id),
                              ),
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
        hintText: 'Search components',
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
    required this.placed,
    required this.onAdd,
    required this.onRemove,
  });

  final StudioComponentDescriptor item;
  final bool placed;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final chip = _PaletteChip(
      label: item.label,
      subtitle: item.id,
      description: item.description,
      placed: placed,
      onAdd: placed ? null : onAdd,
      onRemove: placed ? onRemove : null,
    );

    if (placed) {
      // Duplicate prevention: no drag while already on canvas.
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
    required this.placed,
    this.description,
    this.onAdd,
    this.onRemove,
  });

  final String label;
  final String subtitle;
  final String? description;
  final bool placed;
  final VoidCallback? onAdd;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: 200,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: placed ? colorScheme.primary : colorScheme.outlineVariant,
        ),
        color: placed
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
                  placed ? 'On canvas' : 'Available',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: placed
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
