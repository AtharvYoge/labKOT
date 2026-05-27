import 'package:flutter/material.dart';

import '../../models/order_item.dart';
import '../../providers/order_provider.dart';

/// Bottom sheet to review items, add notes, and send order to kitchen.
class OrderReviewSheet extends StatefulWidget {
  const OrderReviewSheet({
    super.key,
    required this.tableNumber,
    required this.summaryLines,
    required this.orderLines,
    required this.onSent,
  });

  final int tableNumber;
  final List<String> summaryLines;
  final List<OrderItem> orderLines;
  final VoidCallback onSent;

  @override
  State<OrderReviewSheet> createState() => _OrderReviewSheetState();
}

class _OrderReviewSheetState extends State<OrderReviewSheet> {
  late final TextEditingController _notesController;

  @override
  void initState() {
    super.initState();
    _notesController = TextEditingController();
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  void _sendToKitchen() {
    OrderProvider.of(context).addOrder(
      tableNumber: widget.tableNumber,
      items: widget.orderLines,
      notes: _notesController.text,
    );
    widget.onSent();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Table ${widget.tableNumber} — Order',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 16),
            ...widget.summaryLines.map(
              (line) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(line),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _notesController,
              decoration: const InputDecoration(
                labelText: 'Notes (optional)',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _sendToKitchen,
              icon: const Icon(Icons.send),
              label: const Text('Send to Kitchen'),
            ),
            const SizedBox(height: 8),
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
