import 'package:flutter/material.dart';

import '../../../models/sale.dart';
import '../../../models/sales/sales_analytics.dart';
import '../../../utils/currency_formatter.dart';
import '../dashboard/dashboard_panel.dart';

/// Month grid showing daily revenue from the sales ledger.
class SalesCalendar extends StatelessWidget {
  const SalesCalendar({
    super.key,
    required this.visibleMonth,
    required this.selectedDate,
    required this.dayStats,
    required this.onSelectDay,
  });

  final DateTime visibleMonth;
  final DateTime selectedDate;
  final Map<int, CalendarDayStats> dayStats;
  final ValueChanged<DateTime> onSelectDay;

  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final daysInMonth =
        DateTime(visibleMonth.year, visibleMonth.month + 1, 0).day;
    // Monday = 1 … Sunday = 7 → leading blanks for Mon-start grid.
    final firstWeekday =
        DateTime(visibleMonth.year, visibleMonth.month, 1).weekday;
    final leading = firstWeekday - 1;
    final totalCells = leading + daysInMonth;
    final rows = (totalCells / 7).ceil();

    return DashboardPanel(
      title: 'Calendar',
      child: Column(
        children: [
          Row(
            children: [
              for (final day in _weekdays)
                Expanded(
                  child: Text(
                    day,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurfaceVariant,
                        ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          for (var r = 0; r < rows; r++) ...[
            if (r > 0) const SizedBox(height: 4),
            SizedBox(
              height: 64,
              child: Row(
                children: [
                  for (var c = 0; c < 7; c++)
                    Expanded(
                      child: _buildCell(
                        context,
                        cellIndex: r * 7 + c,
                        leading: leading,
                        daysInMonth: daysInMonth,
                        todayDate: todayDate,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCell(
    BuildContext context, {
    required int cellIndex,
    required int leading,
    required int daysInMonth,
    required DateTime todayDate,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final dayNum = cellIndex - leading + 1;
    if (dayNum < 1 || dayNum > daysInMonth) {
      return const SizedBox.shrink();
    }

    final date = DateTime(visibleMonth.year, visibleMonth.month, dayNum);
    final isFuture = date.isAfter(todayDate);
    final isToday = date == todayDate;
    final isSelected = date.year == selectedDate.year &&
        date.month == selectedDate.month &&
        date.day == selectedDate.day;
    final stats = dayStats[dayNum];
    final hasSales = stats?.hasSales ?? false;

    Color borderColor = colorScheme.outlineVariant;
    Color bg = colorScheme.surfaceContainerLowest;
    if (isSelected) {
      borderColor = colorScheme.primary;
      bg = colorScheme.primaryContainer.withValues(alpha: 0.35);
    } else if (isToday) {
      borderColor = colorScheme.tertiary;
    }
    if (isFuture) {
      bg = colorScheme.surfaceContainerHighest.withValues(alpha: 0.35);
    }

    return Padding(
      padding: const EdgeInsets.all(2),
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: isFuture ? null : () => onSelectDay(date),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: borderColor,
                width: isSelected || isToday ? 1.5 : 1,
              ),
            ),
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$dayNum',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: isFuture
                            ? colorScheme.onSurfaceVariant
                                .withValues(alpha: 0.45)
                            : colorScheme.onSurface,
                      ),
                ),
                const Spacer(),
                if (!isFuture && hasSales) ...[
                  Text(
                    CurrencyFormatter.format(stats!.revenue),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          fontSize: 10,
                          color: colorScheme.onSurface,
                        ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${stats.orderCount}',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontSize: 9,
                          color: colorScheme.onSurfaceVariant,
                        ),
                  ),
                ] else if (!isFuture)
                  Text(
                    '—',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant
                              .withValues(alpha: 0.5),
                        ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Formats a [DateTime] as ledger `YYYY-MM-DD`.
String salesPaidDateKey(DateTime date) => Sale.formatPaidDate(date);
