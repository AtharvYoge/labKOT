import 'package:flutter/material.dart';

import '../../studio/studio_section.dart';

/// Studio inner navigation rail.
class StudioSidebar extends StatelessWidget {
  const StudioSidebar({
    super.key,
    required this.selected,
    required this.onSelect,
  });

  final StudioSection selected;
  final ValueChanged<StudioSection> onSelect;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      width: 220,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        border: Border(right: BorderSide(color: colorScheme.outlineVariant)),
      ),
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 12),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Text(
              'STUDIO',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
          for (final section in StudioSectionX.activeSections)
            _NavTile(
              section: section,
              selected: section == selected,
              onTap: () => onSelect(section),
            ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              'COMING SOON',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    letterSpacing: 1.0,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                  ),
            ),
          ),
          for (final section in StudioSectionX.comingSoonSections)
            _NavTile(
              section: section,
              selected: false,
              enabled: false,
              onTap: () {},
            ),
        ],
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.section,
    required this.selected,
    required this.onTap,
    this.enabled = true,
  });

  final StudioSection section;
  final bool selected;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final fg = !enabled
        ? colorScheme.onSurfaceVariant.withValues(alpha: 0.45)
        : selected
            ? colorScheme.onSecondaryContainer
            : colorScheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Material(
        color: selected ? colorScheme.secondaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(section.icon, size: 18, color: fg),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    section.label,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: fg,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                        ),
                  ),
                ),
                if (!enabled)
                  Text(
                    'Soon',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: fg,
                          fontSize: 10,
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
