import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Scoped Enter / numpad-Enter handler for the billing payment surface.
///
/// Forwards the key press to [onSubmit] — the existing payment action — and
/// never implements payment itself. The key is ignored when:
/// - [onSubmit] is null (nothing valid to submit right now),
/// - the primary focus is inside an [EditableText] (fields keep their Enter),
/// - a previous submit is still in flight (no double submission).
class EnterSubmitShortcut extends StatefulWidget {
  const EnterSubmitShortcut({super.key, this.onSubmit, required this.child});

  /// Existing submit action (e.g. confirm-and-pay). Null disables the keys.
  final Future<void> Function()? onSubmit;

  final Widget child;

  /// True when the primary focus sits inside an [EditableText].
  ///
  /// The focused node of a [TextField] attaches to a [Focus] widget nested in
  /// [EditableText], so a plain `widget is EditableText` check never matches —
  /// walk up to the [EditableTextState] instead.
  static bool isTypingInEditableField() {
    final focusContext = FocusManager.instance.primaryFocus?.context;
    if (focusContext == null) return false;
    if (focusContext.widget is EditableText) return true;
    return focusContext.findAncestorStateOfType<EditableTextState>() != null;
  }

  @override
  State<EnterSubmitShortcut> createState() => _EnterSubmitShortcutState();
}

class _EnterSubmitShortcutState extends State<EnterSubmitShortcut> {
  /// Reentrancy latch only — no UI reads it, so no setState.
  bool _submitInFlight = false;

  Future<void> _handleEnter() async {
    final onSubmit = widget.onSubmit;
    if (onSubmit == null ||
        _submitInFlight ||
        EnterSubmitShortcut.isTypingInEditableField()) {
      return;
    }
    _submitInFlight = true;
    try {
      await onSubmit();
    } finally {
      _submitInFlight = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter): _handleEnter,
        const SingleActivator(LogicalKeyboardKey.numpadEnter): _handleEnter,
      },
      child: widget.child,
    );
  }
}
