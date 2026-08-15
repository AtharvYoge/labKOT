import 'package:flutter/material.dart';

import '../../models/restaurant_table.dart';
import '../../models/table_status.dart';
import '../../services/configuration/configuration_service.dart';

/// Reusable queue sheet for fast waiter actions (one-tap operational flow).
class OperationalQueueSheet extends StatelessWidget {
  const OperationalQueueSheet({
    super.key,
    required this.title,
    required this.emptyMessage,
    required this.tables,
    required this.actionLabel,
    required this.onTableAction,
  });

  final String title;
  final String emptyMessage;
  final List<RestaurantTable> tables;
  final String actionLabel;
  final ValueChanged<RestaurantTable> onTableAction;

  static Future<void> show(
    BuildContext context, {
    required String title,
    required String emptyMessage,
    required List<RestaurantTable> tables,
    required String actionLabel,
    required ValueChanged<RestaurantTable> onTableAction,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      builder: (_) => OperationalQueueSheet(
        title: title,
        emptyMessage: emptyMessage,
        tables: tables,
        actionLabel: actionLabel,
        onTableAction: onTableAction,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 12),
            if (tables.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(emptyMessage),
              )
            else
              ...tables.map(
                (table) => Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: table.status.color,
                      child: Text(
                        '${table.number}',
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                    title: Text(
                      '${ConfigurationService.instance.entities.label('table')} ${table.number}',
                    ),
                    subtitle: Text(table.status.label),
                    trailing: FilledButton(
                      onPressed: () => onTableAction(table),
                      child: Text(actionLabel),
                    ),
                  ),
                ),
              ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }
}
