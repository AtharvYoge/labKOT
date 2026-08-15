import 'package:flutter/material.dart';

import '../../models/sale.dart';
import '../../models/sale_item.dart';
import '../../models/sales/sales_analytics.dart';
import '../../providers/order_provider.dart';
import '../../services/database/sale_repository.dart';
import '../../services/order_service.dart';
import '../../widgets/counter/sales/sales_calendar.dart';
import '../../widgets/counter/sales/sales_daily_summary.dart';
import '../../widgets/counter/sales/sales_header.dart';
import '../../widgets/counter/sales/sales_kpi_row.dart';
import '../../widgets/counter/sales/sales_payment_breakdown.dart';
import '../../widgets/counter/sales/sales_transaction_list.dart';

/// Owner-facing sales workspace backed by the immutable financial ledger.
class SalesPage extends StatefulWidget {
  const SalesPage({super.key, this.saleRepository});

  /// Optional inject for tests.
  final SaleRepository? saleRepository;

  @override
  State<SalesPage> createState() => _SalesPageState();
}

class _SalesPageState extends State<SalesPage> {
  late final SaleRepository _sales =
      widget.saleRepository ?? SaleRepository();

  OrderService? _orderService;

  late DateTime _visibleMonth;
  late DateTime _selectedDate;

  DailySalesSummary _todaySummary = DailySalesSummary.empty('');
  DailySalesSummary _daySummary = DailySalesSummary.empty('');
  Map<int, CalendarDayStats> _calendar = {};
  List<Sale> _transactions = [];
  List<PaymentBreakdownRow> _breakdown = [];

  String? _expandedSaleId;
  List<SaleItem>? _expandedItems;
  bool _loadingDetail = false;
  bool _loading = true;
  String? _error;

  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
    _visibleMonth = DateTime(now.year, now.month);
    _todaySummary = DailySalesSummary.empty(salesPaidDateKey(_selectedDate));
    _daySummary = _todaySummary;
    WidgetsBinding.instance.addPostFrameCallback((_) => _reloadAll());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final service = OrderProvider.maybeOf(context);
    if (!identical(_orderService, service)) {
      _orderService?.removeListener(_onOperationalChange);
      _orderService = service;
      _orderService?.addListener(_onOperationalChange);
    }
  }

  @override
  void dispose() {
    _orderService?.removeListener(_onOperationalChange);
    super.dispose();
  }

  void _onOperationalChange() {
    // Payments clear operational orders — refresh ledger views.
    _reloadAll();
  }

  Future<void> _reloadAll() async {
    final gen = ++_loadGeneration;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await Future.wait([
        _loadToday(),
        _loadMonth(),
        _loadSelectedDay(),
      ]);
      if (!mounted || gen != _loadGeneration) return;
      setState(() => _loading = false);
    } catch (e) {
      if (!mounted || gen != _loadGeneration) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _loadToday() async {
    final today = salesPaidDateKey(DateTime.now());
    final summary = await _sales.fetchDailySummary(today);
    if (!mounted) return;
    setState(() => _todaySummary = summary);
  }

  Future<void> _loadMonth() async {
    final calendar = await _sales.fetchMonthlyCalendar(
      year: _visibleMonth.year,
      month: _visibleMonth.month,
    );
    if (!mounted) return;
    setState(() => _calendar = calendar);
  }

  Future<void> _loadSelectedDay() async {
    final key = salesPaidDateKey(_selectedDate);
    final results = await Future.wait([
      _sales.fetchDailySummary(key),
      _sales.fetchSaleHeadersForDate(key),
      _sales.fetchPaymentBreakdown(key),
    ]);
    if (!mounted) return;
    setState(() {
      _daySummary = results[0] as DailySalesSummary;
      _transactions = results[1] as List<Sale>;
      _breakdown = results[2] as List<PaymentBreakdownRow>;
      _expandedSaleId = null;
      _expandedItems = null;
      _loadingDetail = false;
    });
  }

  Future<void> _selectDay(DateTime date) async {
    setState(() {
      _selectedDate = DateTime(date.year, date.month, date.day);
      _visibleMonth = DateTime(date.year, date.month);
    });
    await Future.wait([_loadMonth(), _loadSelectedDay()]);
  }

  Future<void> _shiftMonth(int delta) async {
    setState(() {
      _visibleMonth =
          DateTime(_visibleMonth.year, _visibleMonth.month + delta);
    });
    await _loadMonth();
  }

  Future<void> _goToday() async {
    final now = DateTime.now();
    await _selectDay(DateTime(now.year, now.month, now.day));
    await _loadToday();
  }

  Future<void> _toggleExpand(String saleId) async {
    if (_expandedSaleId == saleId) {
      setState(() {
        _expandedSaleId = null;
        _expandedItems = null;
        _loadingDetail = false;
      });
      return;
    }

    setState(() {
      _expandedSaleId = saleId;
      _expandedItems = null;
      _loadingDetail = true;
    });
    final sale = await _sales.fetchSaleById(saleId);
    if (!mounted) return;
    if (_expandedSaleId != saleId) return;
    setState(() {
      _expandedItems = sale?.items ?? const [];
      _loadingDetail = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 1200;
        final medium = constraints.maxWidth >= 900;
        final kpiColumns = wide
            ? 4
            : medium
                ? 2
                : 1;

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              sliver: SliverToBoxAdapter(
                child: SalesHeader(
                  visibleMonth: _visibleMonth,
                  onPreviousMonth: () => _shiftMonth(-1),
                  onNextMonth: () => _shiftMonth(1),
                  onToday: _goToday,
                ),
              ),
            ),
            if (_error != null)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverToBoxAdapter(
                  child: Text(
                    'Could not load sales: $_error',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              sliver: SliverToBoxAdapter(
                child: SalesKpiRow(
                  revenue: _todaySummary.revenue,
                  orderCount: _todaySummary.orderCount,
                  averageBill: _todaySummary.averageBill,
                  highestBill: _todaySummary.highestBill,
                  columns: kpiColumns,
                ),
              ),
            ),
            if (_loading)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                ),
              )
            else ...[
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                sliver: SliverToBoxAdapter(
                  child: wide || medium
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: wide ? 3 : 2,
                              child: SalesCalendar(
                                visibleMonth: _visibleMonth,
                                selectedDate: _selectedDate,
                                dayStats: _calendar,
                                onSelectDay: _selectDay,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: wide ? 2 : 2,
                              child: SalesDailySummary(
                                summary: _daySummary,
                                selectedDate: _selectedDate,
                              ),
                            ),
                          ],
                        )
                      : Column(
                          children: [
                            SalesCalendar(
                              visibleMonth: _visibleMonth,
                              selectedDate: _selectedDate,
                              dayStats: _calendar,
                              onSelectDay: _selectDay,
                            ),
                            const SizedBox(height: 12),
                            SalesDailySummary(
                              summary: _daySummary,
                              selectedDate: _selectedDate,
                            ),
                          ],
                        ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                sliver: SliverToBoxAdapter(
                  child: wide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 3,
                              child: SalesTransactionList(
                                sales: _transactions,
                                expandedSaleId: _expandedSaleId,
                                expandedItems: _expandedItems,
                                loadingDetail: _loadingDetail,
                                onToggleExpand: _toggleExpand,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: SalesPaymentBreakdown(rows: _breakdown),
                            ),
                          ],
                        )
                      : Column(
                          children: [
                            SalesTransactionList(
                              sales: _transactions,
                              expandedSaleId: _expandedSaleId,
                              expandedItems: _expandedItems,
                              loadingDetail: _loadingDetail,
                              onToggleExpand: _toggleExpand,
                            ),
                            const SizedBox(height: 12),
                            SalesPaymentBreakdown(rows: _breakdown),
                          ],
                        ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
