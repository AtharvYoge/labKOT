import 'package:flutter/material.dart';

import '../../models/configuration/configuration_sections.dart';
import '../../studio/component_registry.dart';
import '../../studio/receipt_canvas_controller.dart';
import '../../studio/receipt_section_ids.dart';

/// Context-aware inspector for the selected receipt block.
class ReceiptBuilderInspector extends StatelessWidget {
  const ReceiptBuilderInspector({
    super.key,
    required this.controller,
  });

  final ReceiptCanvasController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final colorScheme = Theme.of(context).colorScheme;
        final section = controller.selectedSection;

        return DecoratedBox(
          decoration: BoxDecoration(
            color: colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colorScheme.outlineVariant),
          ),
          child: section == null
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Properties',
                        style:
                            Theme.of(context).textTheme.labelLarge?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Select a receipt block to edit visibility and order.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                )
              : _Body(controller: controller, section: section),
        );
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.controller, required this.section});

  final ReceiptCanvasController controller;
  final String section;

  @override
  Widget build(BuildContext context) {
    final key = ReceiptSectionIds.toConfigKey(section);
    final registryId = ReceiptSectionIds.toRegistryId(key);
    final descriptor = ComponentRegistry.find(registryId);
    final index = controller.selectedIndex ?? 0;
    final visible = controller.isSectionVisible(key);
    final canMoveUp = index > 0;
    final canMoveDown = index < controller.sections.length - 1;
    final isPayment = key == 'qr';

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      children: [
        Text(
          'Properties',
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 2),
        Text(
          descriptor?.label ?? key,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        Text(
          registryId,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 14),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: const Text('Visible'),
          subtitle: Text(
            ReceiptSectionIds.hasVisibilityFlag(key)
                ? 'Maps to ReceiptConfiguration show* flag'
                : 'Hidden removes this block from the receipt',
            style: Theme.of(context).textTheme.labelSmall,
          ),
          value: visible,
          onChanged: controller.setSectionVisible,
        ),
        if (isPayment) ...[
          const SizedBox(height: 12),
          _PaymentQrEditor(controller: controller),
        ],
        const SizedBox(height: 8),
        Text(
          'Order',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: canMoveUp
                    ? () => controller.moveSelected(toIndex: index - 1)
                    : null,
                icon: const Icon(Icons.arrow_upward, size: 16),
                label: const Text('Up'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: canMoveDown
                    ? () => controller.moveSelected(toIndex: index + 1)
                    : null,
                icon: const Icon(Icons.arrow_downward, size: 16),
                label: const Text('Down'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: controller.resetSelectedLayout,
          icon: const Icon(Icons.restart_alt, size: 18),
          label: const Text('Reset to default layout'),
        ),
        const SizedBox(height: 16),
        const Divider(height: 1),
        const SizedBox(height: 12),
        Text(
          'Metadata',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 8),
        _MetaRow(label: 'Registry ID', value: registryId),
        _MetaRow(label: 'Config key', value: key),
        _MetaRow(label: 'Category', value: descriptor?.category ?? '—'),
        _MetaRow(
          label: 'Description',
          value: (descriptor?.description?.trim().isNotEmpty ?? false)
              ? descriptor!.description!
              : '—',
        ),
        _MetaRow(
          label: 'Position',
          value: '${index + 1} of ${controller.sections.length}',
        ),
      ],
    );
  }
}

class _PaymentQrEditor extends StatelessWidget {
  const _PaymentQrEditor({required this.controller});

  final ReceiptCanvasController controller;

  @override
  Widget build(BuildContext context) {
    final payment = controller.draft.paymentQr;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Payment Block',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 4),
        Text(
          'VPA / uploaded QR live under Studio → Restaurant. '
          'These options control how the block renders on the receipt.',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 10),
        SegmentedButton<PaymentQrMode>(
          segments: const [
            ButtonSegment(
              value: PaymentQrMode.uri,
              label: Text('URI'),
              icon: Icon(Icons.link, size: 16),
            ),
            ButtonSegment(
              value: PaymentQrMode.asset,
              label: Text('Asset'),
              icon: Icon(Icons.image_outlined, size: 16),
            ),
          ],
          selected: {payment.mode},
          onSelectionChanged: (set) {
            if (set.isEmpty) return;
            controller.updatePaymentQr(payment.copyWith(mode: set.first));
          },
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: const Text('Include bill amount'),
          subtitle: const Text('Appends am= on generated UPI URIs'),
          value: payment.includeAmount,
          onChanged: (v) =>
              controller.updatePaymentQr(payment.copyWith(includeAmount: v)),
        ),
        TextFormField(
          initialValue: payment.currencyCode,
          decoration: const InputDecoration(
            labelText: 'Currency (cu)',
            isDense: true,
          ),
          onChanged: (v) => controller.updatePaymentQr(
            payment.copyWith(currencyCode: v.trim().isEmpty ? 'INR' : v.trim()),
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          initialValue: payment.note ?? '',
          decoration: const InputDecoration(
            labelText: 'Note (tn)',
            hintText: 'Optional — order id used when empty',
            isDense: true,
          ),
          onChanged: (v) => controller.updatePaymentQr(
            payment.copyWith(
              note: v.trim(),
              clearNote: v.trim().isEmpty,
            ),
          ),
        ),
      ],
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: muted,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
          Expanded(
            child: Text(value, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}
