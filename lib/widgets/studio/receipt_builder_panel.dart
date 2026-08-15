import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../models/configuration/configuration_sections.dart';
import '../../models/configuration/configuration_snapshot.dart';
import '../../runtime/runtime.dart';
import '../../studio/receipt_canvas_controller.dart';
import '../../studio/receipt_templates.dart';
import 'receipt_builder_canvas.dart';
import 'receipt_builder_inspector.dart';
import 'receipt_builder_palette.dart';

/// Studio Receipt Builder — ordered blocks + live [ReceiptRuntime] preview.
///
/// Draft changes flow via [onDraftChanged]. Persistence is owned by Studio Save
/// → [ConfigurationService]. Reset restores the last-saved [sourceReceipt].
/// Templates apply presets into the draft only (preview via Live Preview).
class ReceiptBuilderPanel extends StatefulWidget {
  const ReceiptBuilderPanel({
    super.key,
    required this.sourceReceipt,
    required this.previewSnapshot,
    this.onDraftChanged,
  });

  final ReceiptConfiguration sourceReceipt;
  final ConfigurationSnapshot previewSnapshot;
  final ValueChanged<ReceiptConfiguration>? onDraftChanged;

  @override
  State<ReceiptBuilderPanel> createState() => _ReceiptBuilderPanelState();
}

class _ReceiptBuilderPanelState extends State<ReceiptBuilderPanel> {
  late final ReceiptCanvasController _controller;

  @override
  void initState() {
    super.initState();
    RuntimeBootstrap.ensureInitialized();
    _controller = ReceiptCanvasController(
      widget.sourceReceipt,
      draft: widget.previewSnapshot.receipt,
    );
    _controller.addListener(_emitDraft);
  }

  @override
  void didUpdateWidget(covariant ReceiptBuilderPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Do not auto-reset on parent rebuild — preserve in-memory edits.
    // Baseline identity changes after Save / Discard (parent remounts via key).
  }

  @override
  void dispose() {
    _controller.removeListener(_emitDraft);
    _controller.dispose();
    super.dispose();
  }

  void _emitDraft() {
    widget.onDraftChanged?.call(_controller.draft);
  }

  void _applyTemplate(ReceiptTemplate template) {
    _controller.applyDraft(template.configuration);
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1100;

    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final selected = _controller.selectedSection;
        final matched = ReceiptTemplates.matching(_controller.draft);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(
              dirty: _controller.isDirty,
              matchedTemplateLabel: matched?.label,
              onApplyTemplate: _applyTemplate,
              onReset: () => _controller.reset(widget.sourceReceipt),
              onRemove:
                  selected == null ? null : _controller.removeSelected,
            ),
            const Divider(height: 1),
            Expanded(
              child: wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          width: 232,
                          child: ReceiptBuilderPalette(
                            controller: _controller,
                          ),
                        ),
                        const VerticalDivider(width: 1),
                        Expanded(flex: 3, child: _canvasPane()),
                        const VerticalDivider(width: 1),
                        SizedBox(
                          width: 280,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: ReceiptBuilderInspector(
                              controller: _controller,
                            ),
                          ),
                        ),
                        const VerticalDivider(width: 1),
                        Expanded(flex: 2, child: _livePreview()),
                      ],
                    )
                  : ListView(
                      padding: const EdgeInsets.all(12),
                      children: [
                        SizedBox(
                          height: 168,
                          child: ReceiptBuilderPalette(
                            controller: _controller,
                            horizontal: true,
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(height: 280, child: _canvasPane()),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 320,
                          child: ReceiptBuilderInspector(
                            controller: _controller,
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(height: 360, child: _livePreview()),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _canvasPane() {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Canvas · ordered blocks · Save to apply',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 8),
          Expanded(child: ReceiptBuilderCanvas(controller: _controller)),
        ],
      ),
    );
  }

  Widget _livePreview() {
    final snapshot = widget.previewSnapshot.copyWith(
      receipt: _controller.draft,
    );
    final renderContext = RenderContext(
      snapshot: snapshot,
      theme: Theme.of(context),
      screenSize: const Size(400, 800),
      platform: defaultTargetPlatform,
      extra: const {
        'receiptItems': 'Tea x1  ₹40.00\nSoup x2  ₹200.00',
        'receiptTotals': 'Subtotal: ₹240.00\nTOTAL: ₹252.00',
      },
    );
    final blocks = RuntimeBootstrap.engine.receipt.build(
      renderContext,
      _controller.draft,
    );

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Live Preview',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            'ReceiptRuntime.build · Studio only',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
                color: Theme.of(context).colorScheme.surface,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: blocks.isEmpty
                    ? Center(
                        child: Text(
                          'No visible blocks',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          for (var i = 0; i < blocks.length; i++) ...[
                            if (i > 0) const Divider(height: 16),
                            blocks[i],
                          ],
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.dirty,
    required this.onApplyTemplate,
    required this.onReset,
    this.matchedTemplateLabel,
    this.onRemove,
  });

  final bool dirty;
  final String? matchedTemplateLabel;
  final ValueChanged<ReceiptTemplate> onApplyTemplate;
  final VoidCallback onReset;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final subtitle = dirty
        ? (matchedTemplateLabel != null
            ? 'Draft: $matchedTemplateLabel — Studio Save to persist, Reset to last saved'
            : 'Unsaved receipt — use Studio Save, or Reset to last saved')
        : (matchedTemplateLabel != null
            ? '$matchedTemplateLabel · edit blocks · Studio Save persists'
            : 'Templates · palette · reorder · Studio Save persists');

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Receipt Builder',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          ),
          PopupMenuButton<ReceiptTemplate>(
            tooltip: 'Apply a receipt template to the draft',
            onSelected: onApplyTemplate,
            itemBuilder: (context) {
              return [
                for (final template in ReceiptTemplates.all)
                  PopupMenuItem<ReceiptTemplate>(
                    value: template,
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(template.label),
                      subtitle: template.description == null
                          ? null
                          : Text(template.description!),
                      trailing: matchedTemplateLabel == template.label
                          ? Icon(
                              Icons.check,
                              size: 18,
                              color: colorScheme.primary,
                            )
                          : null,
                    ),
                  ),
              ];
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.dashboard_customize_outlined,
                    size: 18,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Templates',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  Icon(
                    Icons.arrow_drop_down,
                    size: 18,
                    color: colorScheme.primary,
                  ),
                ],
              ),
            ),
          ),
          if (onRemove != null)
            TextButton.icon(
              onPressed: onRemove,
              icon: const Icon(Icons.delete_outline, size: 18),
              label: const Text('Remove'),
            ),
          OutlinedButton.icon(
            onPressed: dirty ? onReset : null,
            icon: const Icon(Icons.restart_alt, size: 18),
            label: const Text('Reset'),
          ),
        ],
      ),
    );
  }
}
