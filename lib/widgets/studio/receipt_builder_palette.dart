import 'package:flutter/material.dart';

import '../../studio/component_registry.dart';
import '../../studio/receipt_canvas_controller.dart';
import '../../studio/receipt_palette_query.dart';
import '../../studio/receipt_section_ids.dart';

/// Searchable Component Registry palette for the Receipt Builder.
class ReceiptBuilderPalette extends StatefulWidget {
  const ReceiptBuilderPalette({
    super.key,
    required this.controller,
    this.horizontal = false,
  });

  final ReceiptCanvasController controller;
  final bool horizontal;

  @override
  State<ReceiptBuilderPalette> createState() => _ReceiptBuilderPaletteState();
}

class _ReceiptBuilderPaletteState extends State<ReceiptBuilderPalette> {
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
        final groups = ReceiptPaletteQuery.searchableGroups(
          query: _search.text,
        );
        final placed = widget.controller.placedKeys;

        Widget chip(StudioComponentDescriptor item) {
          final key = ReceiptSectionIds.toConfigKey(item.id);
          final onCanvas = placed.contains(key);
          return _PaletteChip(
            label: item.label,
            subtitle: item.id,
            description: item.description,
            placed: onCanvas,
            onAdd: onCanvas
                ? null
                : () => widget.controller.addSection(item.id),
            onRemove: onCanvas
                ? () => widget.controller.removeByKey(item.id)
                : null,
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
                      for (final item in entry.value)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: chip(item),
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
                    'Blocks',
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
                        'No blocks match',
                        style: Theme.of(context).textTheme.bodySmall,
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
                              child: chip(item),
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
        hintText: 'Search blocks',
        prefixIcon: const Icon(Icons.search, size: 18),
        border: const OutlineInputBorder(),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      ),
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
                  placed ? 'On receipt' : 'Available',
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
                  tooltip: 'Add to receipt',
                  visualDensity: VisualDensity.compact,
                  onPressed: onAdd,
                  icon: const Icon(Icons.add_circle_outline, size: 18),
                ),
              if (onRemove != null)
                IconButton(
                  tooltip: 'Remove from receipt',
                  visualDensity: VisualDensity.compact,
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
