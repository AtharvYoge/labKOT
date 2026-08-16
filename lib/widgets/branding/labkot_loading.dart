import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../release/app_release_info.dart';

/// Static LabKOT wordmark used on launch and connection screens.
class LabkotMark extends StatelessWidget {
  const LabkotMark({super.key, this.fontSize = 32, this.t = 1});

  final double fontSize;
  final double t;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final barWidth = 28 + (28 * t);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Opacity(
          opacity: 0.72 + (0.28 * t),
          child: Text(
            AppReleaseInfo.productName,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              letterSpacing: fontSize >= 30 ? 6.4 : 4.8,
              height: 1.05,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: 56,
          height: 2,
          child: Align(
            alignment: Alignment.center,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(
                  alpha: 0.35 + (0.55 * t),
                ),
                borderRadius: BorderRadius.circular(2),
              ),
              child: SizedBox(width: barWidth, height: 2),
            ),
          ),
        ),
      ],
    );
  }
}

/// Shared LabKOT launch / wait animation for Counter, Waiter, and Kitchen.
///
/// Calm opacity + underline pulse only — no spinners, clouds, or IPs.
class LabkotLoading extends StatefulWidget {
  const LabkotLoading({
    super.key,
    this.caption,
    this.style = LabkotLoadingStyle.screen,
  });

  /// Full-screen branded wait (app launch and Counter connect).
  const LabkotLoading.screen({super.key, this.caption})
    : style = LabkotLoadingStyle.screen;

  /// Compact mark for connection cards and boot overlays.
  const LabkotLoading.compact({super.key, this.caption})
    : style = LabkotLoadingStyle.compact;

  /// Tiny bar for buttons and search affordances.
  const LabkotLoading.inline({super.key})
    : caption = null,
      style = LabkotLoadingStyle.inline;

  final String? caption;
  final LabkotLoadingStyle style;

  @override
  State<LabkotLoading> createState() => _LabkotLoadingState();
}

enum LabkotLoadingStyle { screen, compact, inline }

class _LabkotLoadingState extends State<LabkotLoading>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _pulse;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
    _pulse = CurvedAnimation(parent: _controller, curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (widget.style == LabkotLoadingStyle.inline) {
      return Semantics(
        label: 'Loading',
        child: AnimatedBuilder(
          animation: _pulse,
          builder: (context, _) =>
              _InlineBar(t: _pulse.value, color: theme.colorScheme.primary),
        ),
      );
    }

    final screen = widget.style == LabkotLoadingStyle.screen;
    final markSize = screen ? 32.0 : 24.0;
    final caption = widget.caption?.trim();
    final body = AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LabkotMark(t: _pulse.value, fontSize: markSize),
            if (caption != null && caption.isNotEmpty) ...[
              SizedBox(height: screen ? 28 : 18),
              Text(
                caption,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  letterSpacing: 0.2,
                  height: 1.35,
                ),
              ),
            ],
          ],
        );
      },
    );

    if (!screen) return body;

    return Semantics(
      label: caption == null || caption.isEmpty
          ? 'Loading ${AppReleaseInfo.productName}'
          : caption,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: body,
            ),
          ),
        ),
      ),
    );
  }
}

class _InlineBar extends StatelessWidget {
  const _InlineBar({required this.t, required this.color});

  final double t;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 22,
      height: 18,
      child: Center(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.35 + (0.55 * t)),
            borderRadius: BorderRadius.circular(2),
          ),
          child: SizedBox(width: 10 + (12 * t), height: 2),
        ),
      ),
    );
  }
}

/// Waits on a boot [future] with the shared LabKOT mark, then shows [child].
class LabkotBootGate extends StatelessWidget {
  const LabkotBootGate({
    super.key,
    required this.future,
    required this.child,
    this.caption = 'Starting LabKOT',
  });

  final Future<void> future;
  final Widget child;
  final String caption;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return LabkotLoading.screen(caption: caption);
        }
        if (snapshot.hasError) {
          final detail = kDebugMode ? '\n${snapshot.error}' : '';
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Could not start LabKOT.$detail',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }
        return child;
      },
    );
  }
}
