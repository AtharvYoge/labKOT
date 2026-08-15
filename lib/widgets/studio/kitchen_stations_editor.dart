import 'package:flutter/material.dart';

import '../../models/configuration/configuration_sections.dart';
import '../../studio/workflow_canvas_controller.dart';

/// Studio editor for [WorkflowConfiguration.kitchenStations].
///
/// Catalog lives in workflow metadata; printers assign via [SavedPrinter.stationId].
class KitchenStationsEditor extends StatelessWidget {
  const KitchenStationsEditor({
    super.key,
    required this.controller,
  });

  final WorkflowCanvasController controller;

  Future<void> _editStation(
    BuildContext context, {
    KitchenStation? existing,
  }) async {
    final idController = TextEditingController(text: existing?.id ?? '');
    final labelController = TextEditingController(text: existing?.label ?? '');
    final result = await showDialog<KitchenStation>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(existing == null ? 'Add kitchen station' : 'Edit station'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: idController,
              autofocus: existing == null,
              enabled: existing == null,
              decoration: const InputDecoration(
                labelText: 'Station id',
                hintText: 'e.g. grill',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: labelController,
              autofocus: existing != null,
              decoration: const InputDecoration(
                labelText: 'Display label',
                hintText: 'e.g. Grill',
              ),
              onSubmitted: (_) {
                Navigator.pop(
                  context,
                  KitchenStation(
                    id: idController.text,
                    label: labelController.text,
                  ),
                );
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              context,
              KitchenStation(
                id: existing?.id ?? idController.text,
                label: labelController.text,
              ),
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    idController.dispose();
    labelController.dispose();
    if (result == null) return;
    controller.upsertKitchenStation(result);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stations = controller.kitchenStations;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Kitchen stations',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Add station',
                  onPressed: () => _editStation(context),
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            Text(
              'Catalog for printer / QuiKOT assignment. Print routing still '
              'uses category filters on each kitchen printer.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            if (stations.isEmpty)
              Text(
                'No stations yet. Add grill, bar, pass, etc.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final station in stations)
                    InputChip(
                      label: Text('${station.label} (${station.id})'),
                      onPressed: () =>
                          _editStation(context, existing: station),
                      onDeleted: () =>
                          controller.removeKitchenStation(station.id),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
