import 'package:flutter/material.dart';

import '../../../services/configuration/configuration_service.dart';

/// Print + Mark Paid action row. Mark Paid is the dominant control.
class BillingActionBar extends StatelessWidget {
  const BillingActionBar({
    super.key,
    required this.onPrint,
    required this.onMarkPaid,
    this.printEnabled = true,
    this.payEnabled = true,
    this.isPaying = false,
  });

  final VoidCallback onPrint;
  final VoidCallback onMarkPaid;
  final bool printEnabled;
  final bool payEnabled;
  final bool isPaying;

  @override
  Widget build(BuildContext context) {
    final billLabel = ConfigurationService.instance.entities.label('bill');
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked = constraints.maxWidth < 420;
        final printButton = OutlinedButton.icon(
          onPressed: printEnabled && !isPaying ? onPrint : null,
          icon: const Icon(Icons.print_outlined),
          label: Text('Print $billLabel'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 48),
            padding: const EdgeInsets.symmetric(horizontal: 18),
          ),
        );
        final payButton = FilledButton.icon(
          onPressed: payEnabled && !isPaying ? onMarkPaid : null,
          icon: isPaying
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.check_circle_outline),
          label: Text(isPaying ? 'Processing…' : 'Mark Paid'),
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 48),
            padding: const EdgeInsets.symmetric(horizontal: 22),
          ),
        );

        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              payButton,
              const SizedBox(height: 10),
              printButton,
            ],
          );
        }

        return Row(
          children: [
            Expanded(child: printButton),
            const SizedBox(width: 12),
            Expanded(flex: 2, child: payButton),
          ],
        );
      },
    );
  }
}
