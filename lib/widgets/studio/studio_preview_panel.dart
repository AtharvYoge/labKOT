import 'package:flutter/material.dart';

import '../../models/configuration/configuration_snapshot.dart';

/// Side-by-side current vs draft preview (does not rebuild live apps).
class StudioPreviewPanel extends StatelessWidget {
  const StudioPreviewPanel({
    super.key,
    required this.baseline,
    required this.draft,
  });

  final ConfigurationSnapshot baseline;
  final ConfigurationSnapshot draft;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Live Preview',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 4),
        Text(
          'Preview only — running apps update after Save.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: Row(
            children: [
              Expanded(
                child: _PreviewCard(
                  title: 'Current',
                  snapshot: baseline,
                  muted: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _PreviewCard(
                  title: 'New',
                  snapshot: draft,
                  muted: false,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({
    required this.title,
    required this.snapshot,
    required this.muted,
  });

  final String title;
  final ConfigurationSnapshot snapshot;
  final bool muted;

  Color _parse(String hex, Color fallback) {
    var h = hex.trim();
    if (h.startsWith('#')) h = h.substring(1);
    if (h.length != 6) return fallback;
    final n = int.tryParse(h, radix: 16);
    if (n == null) return fallback;
    return Color(0xFF000000 | n);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final primary = _parse(
      snapshot.branding.primaryBrandColor,
      colorScheme.primary,
    );
    final secondary = _parse(
      snapshot.branding.secondaryColor,
      colorScheme.secondary,
    );
    final appName = snapshot.branding.appName.trim().isEmpty
        ? snapshot.restaurant.name
        : snapshot.branding.appName;
    final tableLabel = snapshot.entities.label('table');
    final waiterLabel = snapshot.entities.label('waiter');
    final opacity = muted ? 0.72 : 1.0;

    return Opacity(
      opacity: opacity,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colorScheme.outlineVariant),
          color: colorScheme.surface,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 10),
            Container(
              height: 72,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                gradient: LinearGradient(
                  colors: [primary, secondary],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    appName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    snapshot.branding.themeMode.name.toUpperCase(),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _chip(context, '$tableLabel 1'),
            const SizedBox(height: 6),
            _chip(context, '$waiterLabel · Floor'),
            const SizedBox(height: 6),
            Text(
              'Tax ${snapshot.restaurant.taxPercent.toStringAsFixed(1)}% · '
              '${snapshot.restaurant.currencyCode}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const Spacer(),
            Text(
              snapshot.restaurant.invoiceFooter,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(BuildContext context, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text, style: Theme.of(context).textTheme.labelMedium),
    );
  }
}
