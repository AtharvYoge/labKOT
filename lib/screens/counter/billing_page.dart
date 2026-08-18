import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/billing/payment_method.dart';
import '../../models/billing/table_check.dart';
import '../../models/order_model.dart';
import '../../models/printing/kitchen_print_job.dart';
import '../../models/restaurant_table.dart';
import '../../providers/order_provider.dart';
import '../../services/billing/billing_workflow_service.dart';
import '../../services/configuration/configuration_service.dart';
import '../../services/order_service.dart';
import '../../widgets/counter/billing/bill_detail_panel.dart';
import '../../widgets/counter/billing/enter_submit_shortcut.dart';
import '../../widgets/counter/billing/pending_bill_list.dart';
import '../../widgets/counter/pending_total_bar.dart';

/// Desktop-first billing workspace for LabKOT Counter.
///
/// Two-pane layout on wide screens; stacked master-detail under 900px.
/// Uses [BillingWorkflowService] for payment and production receipt delivery.
class BillingPage extends StatefulWidget {
  const BillingPage({super.key});

  static const double wideBreakpoint = 900;
  static const double largeQueueWidth = 340;
  static const double normalQueueWidth = 280;
  static double get gstRate => ConfigurationService.instance.taxRate;

  @override
  State<BillingPage> createState() => _BillingPageState();
}

class _BillingPageState extends State<BillingPage> {
  final FocusNode _focusNode = FocusNode();
  int? _selectedTableNumber;
  PaymentMethod _paymentMethod = PaymentMethod.cash;
  bool _isPaying = false;
  bool _isPrinting = false;
  bool _showDetailOnNarrow = false;
  Timer? _elapsedTimer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _elapsedTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!mounted) return;
      setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _elapsedTimer?.cancel();
    _focusNode.dispose();
    super.dispose();
  }

  bool get _isTypingInField => EnterSubmitShortcut.isTypingInEditableField();

  List<({RestaurantTable table, OrderModel order, TableCheck check})>
  _buildEntries(OrderService orderService) {
    final entries =
        <({RestaurantTable table, OrderModel order, TableCheck check})>[];
    for (final table in orderService.billingTables) {
      final check = orderService.tableCheckFor(table.number);
      if (check == null) continue;
      entries.add((table: table, order: check.billingView, check: check));
    }
    entries.sort((a, b) {
      final aTime = a.check.billRequestedAt ?? a.check.openedAt;
      final bTime = b.check.billRequestedAt ?? b.check.openedAt;
      return aTime.compareTo(bTime);
    });
    return entries;
  }

  int? _resolveSelection(
    List<({RestaurantTable table, OrderModel order, TableCheck check})> entries,
  ) {
    if (entries.isEmpty) return null;
    final stillThere = entries.any(
      (e) => e.table.number == _selectedTableNumber,
    );
    if (stillThere) return _selectedTableNumber;
    return entries.first.table.number;
  }

  void _selectTable(int tableNumber, {required bool narrow}) {
    setState(() {
      _selectedTableNumber = tableNumber;
      if (narrow) _showDetailOnNarrow = true;
    });
  }

  void _moveSelection(
    List<({RestaurantTable table, OrderModel order, TableCheck check})> entries,
    int delta,
  ) {
    if (entries.isEmpty || _isTypingInField) return;
    final currentIndex = entries.indexWhere(
      (e) => e.table.number == _selectedTableNumber,
    );
    final nextIndex = (currentIndex < 0 ? 0 : currentIndex + delta).clamp(
      0,
      entries.length - 1,
    );
    setState(() {
      _selectedTableNumber = entries[nextIndex].table.number;
      _showDetailOnNarrow = true;
    });
  }

  Future<void> _printSelected(
    BuildContext context, {
    required RestaurantTable table,
    required OrderModel order,
  }) async {
    if (_isTypingInField || _isPaying || _isPrinting) return;
    setState(() => _isPrinting = true);
    try {
      final entries = await BillingWorkflowService.printReceipt(
        table: table,
        order: order,
        paymentMethod: _paymentMethod,
        gstRate: BillingPage.gstRate,
        openCashDrawer: false,
      );
      if (!context.mounted) return;
      final printed = [
        for (final entry in entries)
          if (entry.status == KitchenPrintJobStatus.printed) entry,
      ];
      final failed = [
        for (final entry in entries)
          if (entry.status != KitchenPrintJobStatus.printed) entry,
      ];
      if (printed.isEmpty && failed.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No receipt printer configured.')),
        );
        return;
      }
      if (failed.isNotEmpty && printed.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              failed.first.lastError ?? 'Could not print the bill.',
            ),
          ),
        );
        return;
      }
      final printerName =
          printed.first.printerDisplayName ??
          printed.first.printerId ??
          'printer';
      final copyLabel = printed.length == 1
          ? 'Printed to $printerName'
          : 'Printed ${printed.length} copies';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(copyLabel),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is StateError ? e.message : 'Could not print the bill.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isPrinting = false);
    }
  }

  Future<void> _confirmAndPay(
    BuildContext context, {
    required OrderService orderService,
    required RestaurantTable table,
    required TableCheck check,
  }) async {
    if (_isTypingInField || _isPaying || _isPrinting) return;
    if (!BillingWorkflowService.canMarkPaid(table.status)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This table is not ready for payment.')),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Confirm payment'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Table ${table.number}'
                '${check.roundCount > 1 ? ' · ${check.roundCount} rounds' : ''}',
              ),
              const SizedBox(height: 8),
              Text(
                'Grand Total: ${check.formattedFinalTotal(rate: BillingPage.gstRate)}',
                style: Theme.of(
                  dialogContext,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text('Payment: ${_paymentMethod.label}'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              // Enter / numpad Enter confirm via the default ActivateIntent;
              // Escape still cancels through the dialog barrier.
              autofocus: true,
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Confirm Paid'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;

    setState(() => _isPaying = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await BillingWorkflowService.markPaid(
        orderService,
        table.number,
        paymentMethod: _paymentMethod.name,
      );
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Table ${table.number} paid via ${_paymentMethod.label}. Table is now Available.',
          ),
        ),
      );
      setState(() {
        _showDetailOnNarrow = false;
        _paymentMethod = PaymentMethod.cash;
      });
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Payment could not be completed. $e')),
      );
    } finally {
      if (mounted) setState(() => _isPaying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final orderService = OrderProvider.of(context);

    return ListenableBuilder(
      listenable: orderService,
      builder: (context, _) {
        final entries = _buildEntries(orderService);
        final selectedNumber = _resolveSelection(entries);
        if (selectedNumber != _selectedTableNumber) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            setState(() {
              _selectedTableNumber = selectedNumber;
              if (selectedNumber == null) _showDetailOnNarrow = false;
            });
          });
        }

        ({RestaurantTable table, OrderModel order, TableCheck check})?
        selectedEntry;
        for (final entry in entries) {
          if (entry.table.number == selectedNumber) {
            selectedEntry = entry;
            break;
          }
        }

        final pendingTotal = entries.fold<double>(
          0,
          (sum, e) => sum + e.check.finalTotal(rate: BillingPage.gstRate),
        );

        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                _moveSelection(entries, 1),
            const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                _moveSelection(entries, -1),
            const SingleActivator(LogicalKeyboardKey.f2): () {
              final entry = selectedEntry;
              if (entry == null) return;
              _printSelected(context, table: entry.table, order: entry.order);
            },
            const SingleActivator(LogicalKeyboardKey.f3): () {
              final entry = selectedEntry;
              if (entry == null) return;
              _confirmAndPay(
                context,
                orderService: orderService,
                table: entry.table,
                check: entry.check,
              );
            },
            const SingleActivator(LogicalKeyboardKey.escape): () {
              if (_isTypingInField) return;
              if (Navigator.of(context).canPop()) {
                // Prefer closing dialogs; BillingPage itself rarely pops.
              }
              setState(() => _showDetailOnNarrow = false);
            },
          },
          // Enter / numpad Enter = Mark Paid for the selected bill, scoped to
          // this billing surface. Delegates to the same _confirmAndPay used by
          // the Mark Paid button and F3 — no separate payment path.
          child: EnterSubmitShortcut(
            onSubmit: () async {
              final entry = selectedEntry;
              if (entry == null) return;
              await _confirmAndPay(
                context,
                orderService: orderService,
                table: entry.table,
                check: entry.check,
              );
            },
            child: Focus(
              focusNode: _focusNode,
              autofocus: true,
              child: Column(
                children: [
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final wide =
                            constraints.maxWidth >= BillingPage.wideBreakpoint;
                        final queueWidth = constraints.maxWidth >= 1200
                            ? BillingPage.largeQueueWidth
                            : BillingPage.normalQueueWidth;

                        final list = ColoredBox(
                          color: Theme.of(
                            context,
                          ).colorScheme.surfaceContainerLow,
                          child: PendingBillList(
                            entries: [
                              for (final e in entries)
                                (table: e.table, order: e.order),
                            ],
                            selectedTableNumber: selectedNumber,
                            gstRate: BillingPage.gstRate,
                            now: _now,
                            onSelect: (n) => _selectTable(n, narrow: !wide),
                          ),
                        );

                        final detail = BillDetailPanel(
                          table: selectedEntry?.table,
                          order: selectedEntry?.order,
                          paymentMethod: _paymentMethod,
                          gstRate: BillingPage.gstRate,
                          isPaying: _isPaying || _isPrinting,
                          showBack: !wide && _showDetailOnNarrow,
                          onBack: () =>
                              setState(() => _showDetailOnNarrow = false),
                          onPaymentMethodChanged: (method) {
                            setState(() => _paymentMethod = method);
                          },
                          onPrint: () {
                            final entry = selectedEntry;
                            if (entry == null) return;
                            _printSelected(
                              context,
                              table: entry.table,
                              order: entry.order,
                            );
                          },
                          onMarkPaid: () {
                            final entry = selectedEntry;
                            if (entry == null) return;
                            _confirmAndPay(
                              context,
                              orderService: orderService,
                              table: entry.table,
                              check: entry.check,
                            );
                          },
                        );

                        if (wide) {
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SizedBox(width: queueWidth, child: list),
                              VerticalDivider(
                                width: 1,
                                color: Theme.of(
                                  context,
                                ).colorScheme.outlineVariant,
                              ),
                              Expanded(child: detail),
                            ],
                          );
                        }

                        // Narrow: master-detail stack.
                        if (_showDetailOnNarrow && selectedEntry != null) {
                          return detail;
                        }
                        return list;
                      },
                    ),
                  ),
                  PendingTotalBar(
                    pendingCount: entries.length,
                    totalAmount: pendingTotal,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
