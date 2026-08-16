import 'package:flutter/material.dart';

import '../../../models/billing/payment_method.dart';
import '../../../models/reports/sales_report.dart';
import '../../../models/sale.dart';
import '../dashboard/dashboard_panel.dart';

/// Date range + payment method filters.
class ReportFiltersPanel extends StatelessWidget {
  const ReportFiltersPanel({
    super.key,
    required this.filter,
    required this.customEnabled,
    required this.onFilterChanged,
  });

  final ReportFilter filter;
  final bool customEnabled;
  final ValueChanged<ReportFilter> onFilterChanged;

  @override
  Widget build(BuildContext context) {
    final method = filter.paymentMethod;

    return DashboardPanel(
      title: 'Filters',
      child: Wrap(
        spacing: 16,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _DateField(
            label: 'From',
            date: filter.fromDate,
            enabled: customEnabled,
            onPick: (d) => onFilterChanged(filter.copyWith(fromDate: d)),
          ),
          _DateField(
            label: 'To',
            date: filter.toDate,
            enabled: customEnabled,
            onPick: (d) => onFilterChanged(filter.copyWith(toDate: d)),
          ),
          SizedBox(
            width: 180,
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Payment Method',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String?>(
                  isExpanded: true,
                  value: method,
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('All'),
                    ),
                    for (final m in PaymentMethod.values)
                      DropdownMenuItem<String?>(
                        value: m.name,
                        child: Text(m.label),
                      ),
                  ],
                  onChanged: (value) {
                    if (value == null) {
                      onFilterChanged(
                        filter.copyWith(clearPaymentMethod: true),
                      );
                    } else {
                      onFilterChanged(filter.copyWith(paymentMethod: value));
                    }
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.date,
    required this.enabled,
    required this.onPick,
  });

  final String label;
  final DateTime date;
  final bool enabled;
  final ValueChanged<DateTime> onPick;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 160,
      child: OutlinedButton(
        onPressed: enabled
            ? () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: date,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now().add(const Duration(days: 1)),
                );
                if (picked != null) onPick(picked);
              }
            : null,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            '$label: ${Sale.formatPaidDate(date)}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ),
    );
  }
}
