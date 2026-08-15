import 'package:flutter/material.dart';

import '../dashboard/dashboard_panel.dart';

enum ReportExportKind { csv, excel, pdf }

/// Local export actions (disabled when report is empty).
class ReportExportActions extends StatelessWidget {
  const ReportExportActions({
    super.key,
    required this.enabled,
    required this.busy,
    required this.onExport,
  });

  final bool enabled;
  final bool busy;
  final ValueChanged<ReportExportKind> onExport;

  @override
  Widget build(BuildContext context) {
    return DashboardPanel(
      title: 'Export',
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          FilledButton.icon(
            onPressed: enabled && !busy
                ? () => onExport(ReportExportKind.csv)
                : null,
            icon: const Icon(Icons.table_rows_outlined, size: 18),
            label: const Text('CSV'),
          ),
          FilledButton.tonalIcon(
            onPressed: enabled && !busy
                ? () => onExport(ReportExportKind.excel)
                : null,
            icon: const Icon(Icons.grid_on_outlined, size: 18),
            label: const Text('Excel'),
          ),
          OutlinedButton.icon(
            onPressed: enabled && !busy
                ? () => onExport(ReportExportKind.pdf)
                : null,
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
            label: const Text('PDF'),
          ),
          if (busy)
            const Padding(
              padding: EdgeInsets.only(left: 8),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
        ],
      ),
    );
  }
}
