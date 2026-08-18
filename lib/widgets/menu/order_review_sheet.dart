import 'package:flutter/material.dart';

import '../../models/order_item.dart';
import '../../providers/order_provider.dart';

/// Full-screen order review page for the waiter.
///
/// Presented as a fullscreenDialog route from MenuScreen. Uses a Scaffold so
/// the layout is always properly bounded (AppBar + Expanded body + fixed
/// bottom actions). No RenderFlex overflow is possible regardless of item
/// count, screen size, or keyboard state.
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
    return Scaffold(
      appBar: AppBar(
        title: Text('Table ${widget.tableNumber} — Order'),
        leading: const CloseButton(),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                itemCount: widget.summaryLines.length,
                itemBuilder: (context, index) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(widget.summaryLines[index]),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: TextField(
                controller: _notesController,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                  border: OutlineInputBorder(),
                ),
                maxLines: 2,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: FilledButton.icon(
                onPressed: _sendToKitchen,
                icon: const Icon(Icons.send),
                label: const Text('Send to Kitchen'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
