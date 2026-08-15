import 'package:flutter/material.dart';

import '../../../utils/date_time_formatter.dart';

/// Compact greeting + live overview header for the operations dashboard.
class DashboardHeader extends StatelessWidget {
  const DashboardHeader({
    super.key,
    required this.now,
    required this.systemOnline,
    this.titleOverride,
    this.subtitleOverride,
    this.statusOnlineLabel = 'Live operations',
    this.statusOfflineLabel = 'Check system',
  });

  final DateTime now;
  final bool systemOnline;

  /// Replaces the default "Restaurant Overview" title when set.
  final String? titleOverride;

  /// Optional line under the title (e.g. owner remote mode).
  final String? subtitleOverride;

  final String statusOnlineLabel;
  final String statusOfflineLabel;

  String get _greeting {
    final hour = now.hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  String get _dateLabel {
    const weekdays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    // DateTime.weekday: Mon=1 … Sun=7
    final weekday = weekdays[now.weekday - 1];
    final month = months[now.month - 1];
    return '$weekday, ${now.day} $month ${now.year}';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _greeting,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 2),
              Text(
                titleOverride ?? 'Restaurant Overview',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              if (subtitleOverride != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitleOverride!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
              const SizedBox(height: 4),
              Text(
                '$_dateLabel · ${DateTimeFormatter.to12HourTime(now)}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: systemOnline
                ? Colors.green.withValues(alpha: 0.12)
                : Colors.orange.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                systemOnline ? Icons.check_circle : Icons.warning_amber,
                size: 16,
                color: systemOnline ? Colors.green.shade700 : Colors.orange.shade800,
              ),
              const SizedBox(width: 6),
              Text(
                systemOnline ? statusOnlineLabel : statusOfflineLabel,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: systemOnline
                          ? Colors.green.shade800
                          : Colors.orange.shade900,
                    ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
