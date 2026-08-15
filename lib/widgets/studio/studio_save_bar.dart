import 'package:flutter/material.dart';

/// Sticky save / discard bar for Studio drafts.
class StudioSaveBar extends StatelessWidget {
  const StudioSaveBar({
    super.key,
    required this.dirty,
    required this.saving,
    required this.onSave,
    required this.onDiscard,
  });

  final bool dirty;
  final bool saving;
  final VoidCallback onSave;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Material(
      elevation: 2,
      color: colorScheme.surfaceContainerHigh,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              Icon(
                dirty ? Icons.circle : Icons.check_circle_outline,
                size: 12,
                color: dirty ? colorScheme.tertiary : colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Text(
                dirty ? 'Unsaved changes' : 'All changes saved',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const Spacer(),
              TextButton(
                onPressed: dirty && !saving ? onDiscard : null,
                child: const Text('Discard'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: dirty && !saving ? onSave : null,
                child: saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
