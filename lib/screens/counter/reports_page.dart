import 'package:flutter/material.dart';

import '../../models/reports/sales_report.dart';
import '../../models/sale.dart';
import '../../services/reports/csv_report_exporter.dart';
import '../../services/reports/excel_report_exporter.dart';
import '../../services/reports/pdf_report_exporter.dart';
import '../../services/reports/report_file_saver.dart';
import '../../services/reports/report_service.dart';
import '../../widgets/counter/reports/report_export_actions.dart';
import '../../widgets/counter/reports/report_filters_panel.dart';
import '../../widgets/counter/reports/report_preview_panel.dart';
import '../../widgets/counter/reports/report_transaction_table.dart';
import '../../widgets/counter/reports/reports_header.dart';

/// Counter reporting & local export workspace (ledger-backed).
class ReportsPage extends StatefulWidget {
  const ReportsPage({
    super.key,
    this.reportService,
    this.fileSaver,
  });

  final ReportService? reportService;
  final ReportFileSaver? fileSaver;

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  late final ReportService _reports =
      widget.reportService ?? ReportService();
  late final ReportFileSaver _saver =
      widget.fileSaver ?? const ReportFileSaver();

  QuickReportPreset _preset = QuickReportPreset.todayClosing;
  late ReportFilter _filter;
  SalesReport? _report;
  bool _loading = true;
  bool _exporting = false;
  bool _sortAscending = true;
  String? _error;
  int _loadGen = 0;

  @override
  void initState() {
    super.initState();
    _filter = ReportFilter.fromPreset(_preset);
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  Future<void> _reload() async {
    final gen = ++_loadGen;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final report = await _reports.buildReport(
        filter: _filter,
        preset: _preset,
      );
      if (!mounted || gen != _loadGen) return;
      setState(() {
        _report = report;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || gen != _loadGen) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _selectPreset(QuickReportPreset preset) async {
    setState(() {
      _preset = preset;
      final method = _filter.paymentMethod;
      _filter = ReportFilter.fromPreset(preset, paymentMethod: method);
    });
    await _reload();
  }

  Future<void> _onFilterChanged(ReportFilter filter) async {
    setState(() {
      _filter = filter;
      if (_preset != QuickReportPreset.custom) {
        final base = ReportFilter.fromPreset(_preset);
        final datesChanged = Sale.formatPaidDate(filter.fromDate) !=
                Sale.formatPaidDate(base.fromDate) ||
            Sale.formatPaidDate(filter.toDate) !=
                Sale.formatPaidDate(base.toDate);
        if (datesChanged) _preset = QuickReportPreset.custom;
      }
    });
    await _reload();
  }

  Future<void> _export(ReportExportKind kind) async {
    final report = _report;
    if (report == null || report.isEmpty) {
      _toast('No sales found for selected period.');
      return;
    }

    setState(() => _exporting = true);
    try {
      final stamp = '${report.summary.fromDate}_to_${report.summary.toDate}';
      late final List<int> bytes;
      late final String fileName;
      switch (kind) {
        case ReportExportKind.csv:
          bytes = const CsvReportExporter().buildBytes(report);
          fileName = 'labkot_report_$stamp.csv';
        case ReportExportKind.excel:
          bytes = const ExcelReportExporter().buildBytes(report);
          fileName = 'labkot_report_$stamp.xlsx';
        case ReportExportKind.pdf:
          bytes = await const PdfReportExporter().buildBytes(report);
          fileName = 'labkot_report_$stamp.pdf';
      }
      final file = await _saver.saveBytes(bytes: bytes, fileName: fileName);
      if (!mounted) return;
      _toast('Saved ${file.path}');
    } catch (e) {
      if (!mounted) return;
      _toast(e.toString().replaceFirst('Bad state: ', ''));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1200;
    final customEnabled = _preset == QuickReportPreset.custom;

    return CustomScrollView(
      slivers: [
        const SliverPadding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
          sliver: SliverToBoxAdapter(child: ReportsHeader()),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          sliver: SliverToBoxAdapter(
            child: QuickReportCards(
              selected: _preset,
              onSelect: _selectPreset,
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          sliver: SliverToBoxAdapter(
            child: ReportFiltersPanel(
              filter: _filter,
              customEnabled: customEnabled,
              onFilterChanged: _onFilterChanged,
            ),
          ),
        ),
        if (_error != null)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverToBoxAdapter(
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ),
        if (_loading)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(32),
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
              child: wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 2,
                          child: ReportPreviewPanel(report: _report),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ReportExportActions(
                            enabled: _report != null && !_report!.isEmpty,
                            busy: _exporting,
                            onExport: _export,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        ReportPreviewPanel(report: _report),
                        const SizedBox(height: 12),
                        ReportExportActions(
                          enabled: _report != null && !_report!.isEmpty,
                          busy: _exporting,
                          onExport: _export,
                        ),
                      ],
                    ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            sliver: SliverToBoxAdapter(
              child: ReportTransactionTable(
                sales: _report?.transactions ?? const [],
                ascending: _sortAscending,
                onToggleSort: () {
                  setState(() => _sortAscending = !_sortAscending);
                },
              ),
            ),
          ),
        ],
      ],
    );
  }
}
