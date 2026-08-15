import 'package:flutter/material.dart';

import '../../../models/sale.dart';
import '../../../models/sale_item.dart';
import '../../../utils/currency_formatter.dart';
import '../../../utils/date_time_formatter.dart';
import '../../../utils/payment_method_label.dart';
import '../dashboard/dashboard_panel.dart';

/// Immutable transaction history table for a selected day.
class SalesTransactionList extends StatelessWidget {
  const SalesTransactionList({
    super.key,
    required this.sales,
    required this.expandedSaleId,
    required this.expandedItems,
    required this.onToggleExpand,
    required this.loadingDetail,
  });

  final List<Sale> sales;
  final String? expandedSaleId;
  final List<SaleItem>? expandedItems;
  final ValueChanged<String> onToggleExpand;
  final bool loadingDetail;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return DashboardPanel(
      title: 'Transactions',
      trailing: Text(
        '${sales.length}',
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
      ),
      child: sales.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: Text(
                  'No sales recorded.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                ),
              ),
            )
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 640),
                child: Column(
                  children: [
                    _header(context),
                    const Divider(height: 1),
                    for (final sale in sales) ...[
                      _SaleRow(
                        sale: sale,
                        expanded: sale.saleId == expandedSaleId,
                        items:
                            sale.saleId == expandedSaleId ? expandedItems : null,
                        loadingDetail:
                            sale.saleId == expandedSaleId && loadingDetail,
                        onTap: () => onToggleExpand(sale.saleId),
                      ),
                      const Divider(height: 1),
                    ],
                  ],
                ),
              ),
            ),
    );
  }

  Widget _header(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w700,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          SizedBox(width: 72, child: Text('Time', style: style)),
          SizedBox(width: 56, child: Text('Table', style: style)),
          Expanded(child: Text('Payment', style: style)),
          SizedBox(
            width: 96,
            child: Text('Subtotal', style: style, textAlign: TextAlign.right),
          ),
          SizedBox(
            width: 80,
            child: Text('Tax', style: style, textAlign: TextAlign.right),
          ),
          SizedBox(
            width: 100,
            child: Text('Total', style: style, textAlign: TextAlign.right),
          ),
          SizedBox(
            width: 48,
            child: Text('Items', style: style, textAlign: TextAlign.right),
          ),
          const SizedBox(width: 28),
        ],
      ),
    );
  }
}

class _SaleRow extends StatelessWidget {
  const _SaleRow({
    required this.sale,
    required this.expanded,
    required this.items,
    required this.loadingDetail,
    required this.onTap,
  });

  final Sale sale;
  final bool expanded;
  final List<SaleItem>? items;
  final bool loadingDetail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final body = Theme.of(context).textTheme.bodySmall;

    return Column(
      children: [
        InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                SizedBox(
                  width: 72,
                  child: Text(
                    DateTimeFormatter.to12HourTime(sale.paidAt),
                    style: body,
                  ),
                ),
                SizedBox(
                  width: 56,
                  child: Text('${sale.tableNumber}', style: body),
                ),
                Expanded(
                  child: Text(
                    paymentMethodLabel(sale.paymentMethod),
                    style: body,
                  ),
                ),
                SizedBox(
                  width: 96,
                  child: Text(
                    CurrencyFormatter.format(sale.subtotal),
                    style: body,
                    textAlign: TextAlign.right,
                  ),
                ),
                SizedBox(
                  width: 80,
                  child: Text(
                    CurrencyFormatter.format(sale.taxAmount),
                    style: body,
                    textAlign: TextAlign.right,
                  ),
                ),
                SizedBox(
                  width: 100,
                  child: Text(
                    CurrencyFormatter.format(sale.grandTotal),
                    style: body?.copyWith(fontWeight: FontWeight.w700),
                    textAlign: TextAlign.right,
                  ),
                ),
                SizedBox(
                  width: 48,
                  child: Text(
                    '${sale.itemCount}',
                    style: body,
                    textAlign: TextAlign.right,
                  ),
                ),
                SizedBox(
                  width: 28,
                  child: Icon(
                    expanded ? Icons.expand_less : Icons.expand_more,
                    size: 18,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (expanded)
          Container(
            width: double.infinity,
            color: colorScheme.surfaceContainerLow,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: loadingDetail
                ? const Padding(
                    padding: EdgeInsets.all(8),
                    child: Center(
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  )
                : _SaleDetail(items: items ?? const [], sale: sale),
          ),
      ],
    );
  }
}

class _SaleDetail extends StatelessWidget {
  const _SaleDetail({required this.items, required this.sale});

  final List<SaleItem> items;
  final Sale sale;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    if (items.isEmpty) {
      return Text(
        'No line items.',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    item.name,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                Text(
                  '${item.quantity} × ${CurrencyFormatter.format(item.unitPrice)}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(width: 16),
                SizedBox(
                  width: 88,
                  child: Text(
                    CurrencyFormatter.format(item.lineTotal),
                    textAlign: TextAlign.right,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
              ],
            ),
          ),
        const Divider(height: 16),
        Row(
          children: [
            const Spacer(),
            Text(
              'Tax  ${CurrencyFormatter.format(sale.taxAmount)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(width: 20),
            Text(
              'Total  ${CurrencyFormatter.format(sale.grandTotal)}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
          ],
        ),
      ],
    );
  }
}
