import 'package:flutter/material.dart';

import '../../models/configuration/configuration_sections.dart';
import '../../models/configuration/configuration_snapshot.dart';
import '../../studio/studio_validators.dart';

/// Shared dense field chrome for Studio forms.
class StudioField extends StatelessWidget {
  const StudioField({
    super.key,
    required this.label,
    required this.child,
    this.error,
  });

  final String label;
  final Widget child;
  final String? error;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(height: 6),
          child,
          if (error != null) ...[
            const SizedBox(height: 4),
            Text(
              error!,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Theme.of(context).colorScheme.error,
                  ),
            ),
          ],
        ],
      ),
    );
  }
}

InputDecoration _decoration(BuildContext context, {String? hint}) {
  return InputDecoration(
    isDense: true,
    hintText: hint,
    border: const OutlineInputBorder(),
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
  );
}

class RestaurantProfileEditor extends StatelessWidget {
  const RestaurantProfileEditor({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final RestaurantConfiguration value;
  final ValueChanged<RestaurantConfiguration> onChanged;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Restaurant Profile',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 4),
        Text(
          'Identity, compliance, and invoice defaults.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 16),
        _text(
          context,
          'Restaurant Name',
          value.name,
          (v) => onChanged(value.copyWith(name: v)),
          error: StudioValidators.required(value.name, label: 'Name'),
        ),
        _text(
          context,
          'Address',
          value.address,
          (v) => onChanged(value.copyWith(address: v)),
          maxLines: 2,
        ),
        Row(
          children: [
            Expanded(
              child: _text(
                context,
                'GST Number',
                value.gstNumber,
                (v) => onChanged(value.copyWith(gstNumber: v)),
                error: StudioValidators.gst(value.gstNumber),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _text(
                context,
                'FSSAI Number',
                value.fssaiNumber,
                (v) => onChanged(value.copyWith(fssaiNumber: v)),
              ),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: _text(
                context,
                'Phone',
                value.phone,
                (v) => onChanged(value.copyWith(phone: v)),
                error: StudioValidators.phone(value.phone),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _text(
                context,
                'Email',
                value.email,
                (v) => onChanged(value.copyWith(email: v)),
                error: StudioValidators.email(value.email),
              ),
            ),
          ],
        ),
        _text(
          context,
          'Website',
          value.website,
          (v) => onChanged(value.copyWith(website: v)),
          error: StudioValidators.website(value.website),
        ),
        Row(
          children: [
            Expanded(
              child: _text(
                context,
                'Currency',
                value.currencyCode,
                (v) => onChanged(value.copyWith(currencyCode: v.toUpperCase())),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _text(
                context,
                'Timezone',
                value.timezone,
                (v) => onChanged(value.copyWith(timezone: v)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _text(
                context,
                'Tax %',
                value.taxPercent.toString(),
                (v) {
                  final n = double.tryParse(v);
                  if (n != null) onChanged(value.copyWith(taxPercent: n));
                },
                error: StudioValidators.taxPercent(value.taxPercent.toString()),
                keyboard: TextInputType.number,
              ),
            ),
          ],
        ),
        _text(
          context,
          'Business Hours (JSON)',
          value.businessHoursJson,
          (v) => onChanged(value.copyWith(businessHoursJson: v)),
          maxLines: 2,
          hint: '{"mon":{"open":"10:00","close":"23:00"}}',
        ),
        Row(
          children: [
            Expanded(
              child: _text(
                context,
                'Invoice Prefix',
                value.invoicePrefix,
                (v) => onChanged(value.copyWith(invoicePrefix: v)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _text(
                context,
                'Invoice Footer',
                value.invoiceFooter,
                (v) => onChanged(value.copyWith(invoiceFooter: v)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Payment Block',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 4),
        Text(
          'Used by Receipt Builder Payment Block (UPI URI or uploaded QR).',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 12),
        _text(
          context,
          'UPI VPA (pa)',
          value.upiPa ?? '',
          (v) => onChanged(
            value.copyWith(
              upiPa: v.trim(),
              clearUpiPa: v.trim().isEmpty,
            ),
          ),
          hint: 'merchant@upi',
        ),
        _text(
          context,
          'UPI Payee Name (pn)',
          value.upiPn ?? '',
          (v) => onChanged(
            value.copyWith(
              upiPn: v.trim(),
              clearUpiPn: v.trim().isEmpty,
            ),
          ),
        ),
        _text(
          context,
          'Payment URI override',
          value.paymentUri ?? '',
          (v) => onChanged(
            value.copyWith(
              paymentUri: v.trim(),
              clearPaymentUri: v.trim().isEmpty,
            ),
          ),
          hint: 'upi://pay?pa=… or https://…',
        ),
        StudioField(
          label: 'Payment QR asset',
          child: OutlinedButton.icon(
            onPressed: () {
              onChanged(
                value.copyWith(
                  paymentQrBase64: value.paymentQrBase64 == null
                      ? 'placeholder-qr'
                      : null,
                  clearPaymentQr: value.paymentQrBase64 != null,
                ),
              );
            },
            icon: Icon(
              value.paymentQrBase64 == null
                  ? Icons.qr_code_2_outlined
                  : Icons.check_circle_outline,
            ),
            label: Text(
              value.paymentQrBase64 == null
                  ? 'Set QR asset placeholder'
                  : 'Clear QR asset placeholder',
            ),
          ),
        ),
      ],
    );
  }

  Widget _text(
    BuildContext context,
    String label,
    String value,
    ValueChanged<String> onChanged, {
    String? error,
    int maxLines = 1,
    String? hint,
    TextInputType? keyboard,
  }) {
    return StudioField(
      label: label,
      error: error,
      child: TextFormField(
        initialValue: value,
        maxLines: maxLines,
        keyboardType: keyboard,
        decoration: _decoration(context, hint: hint),
        onChanged: onChanged,
      ),
    );
  }
}

class BrandingEditor extends StatelessWidget {
  const BrandingEditor({
    super.key,
    required this.branding,
    required this.restaurant,
    required this.onBrandingChanged,
    required this.onRestaurantChanged,
  });

  final BrandingConfiguration branding;
  final RestaurantConfiguration restaurant;
  final ValueChanged<BrandingConfiguration> onBrandingChanged;
  final ValueChanged<RestaurantConfiguration> onRestaurantChanged;

  @override
  Widget build(BuildContext context) {
    final primaryError =
        StudioValidators.parseHexColor(branding.primaryBrandColor).error;
    final secondaryError =
        StudioValidators.parseHexColor(branding.secondaryColor).error;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Branding',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 4),
        Text(
          'Colors, theme, and display name.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 16),
        StudioField(
          label: 'App Name',
          child: TextFormField(
            initialValue: branding.appName,
            decoration: _decoration(
              context,
              hint: 'Optional — defaults to restaurant name',
            ),
            onChanged: (v) => onBrandingChanged(branding.copyWith(appName: v)),
          ),
        ),
        StudioField(
          label: 'Logo',
          child: OutlinedButton.icon(
            onPressed: () {
              // Placeholder until file picker / assets pipeline in a later sprint.
              onRestaurantChanged(
                restaurant.copyWith(
                  logoBase64: restaurant.logoBase64 == null ? 'placeholder' : null,
                  clearLogo: restaurant.logoBase64 != null,
                ),
              );
            },
            icon: Icon(
              restaurant.logoBase64 == null
                  ? Icons.add_photo_alternate_outlined
                  : Icons.check_circle_outline,
            ),
            label: Text(
              restaurant.logoBase64 == null
                  ? 'Set logo placeholder'
                  : 'Clear logo placeholder',
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: StudioField(
                label: 'Primary Color',
                error: primaryError,
                child: TextFormField(
                  initialValue: branding.primaryBrandColor,
                  decoration: _decoration(context, hint: '#0D9488'),
                  onChanged: (v) =>
                      onBrandingChanged(branding.copyWith(primaryBrandColor: v)),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StudioField(
                label: 'Secondary Color',
                error: secondaryError,
                child: TextFormField(
                  initialValue: branding.secondaryColor,
                  decoration: _decoration(context, hint: '#134E4A'),
                  onChanged: (v) =>
                      onBrandingChanged(branding.copyWith(secondaryColor: v)),
                ),
              ),
            ),
          ],
        ),
        StudioField(
          label: 'Theme',
          child: SegmentedButton<AppThemeMode>(
            segments: const [
              ButtonSegment(value: AppThemeMode.light, label: Text('Light')),
              ButtonSegment(value: AppThemeMode.dark, label: Text('Dark')),
              ButtonSegment(value: AppThemeMode.system, label: Text('System')),
            ],
            selected: {branding.themeMode},
            onSelectionChanged: (s) =>
                onBrandingChanged(branding.copyWith(themeMode: s.first)),
          ),
        ),
      ],
    );
  }
}

class FeaturesEditor extends StatelessWidget {
  const FeaturesEditor({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final FeatureConfiguration value;
  final ValueChanged<FeatureConfiguration> onChanged;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Feature Toggles',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 4),
        Text(
          'Enable modules without shipping new app builds.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 12),
        for (final key in FeatureConfiguration.knownKeys)
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: Text(
              FeatureConfiguration.displayLabels[key] ?? key,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            subtitle: Text(key, style: Theme.of(context).textTheme.labelSmall),
            value: value.isEnabled(key),
            onChanged: (enabled) => onChanged(value.withFlag(key, enabled)),
          ),
      ],
    );
  }
}

class TerminologyEditor extends StatelessWidget {
  const TerminologyEditor({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final EntityConfiguration value;
  final ValueChanged<EntityConfiguration> onChanged;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Terminology',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 4),
        Text(
          'Rename entities for your venue. Apps will adopt labels over time.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 16),
        for (final key in EntityConfiguration.knownKeys)
          StudioField(
            label: key[0].toUpperCase() + key.substring(1),
            child: TextFormField(
              initialValue: value.label(key),
              decoration: _decoration(context),
              onChanged: (v) => onChanged(value.withLabel(key, v)),
            ),
          ),
      ],
    );
  }
}

class WaiterSettingsEditor extends StatelessWidget {
  const WaiterSettingsEditor({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final WaiterConfiguration value;
  final ValueChanged<WaiterConfiguration> onChanged;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Waiter Settings',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 16),
        StudioField(
          label: 'Grid Columns',
          child: Slider(
            value: value.gridColumns.toDouble().clamp(2, 5),
            min: 2,
            max: 5,
            divisions: 3,
            label: '${value.gridColumns}',
            onChanged: (v) =>
                onChanged(value.copyWith(gridColumns: v.round())),
          ),
        ),
        StudioField(
          label: 'Button Size',
          child: DropdownButtonFormField<String>(
            initialValue: value.buttonSize,
            decoration: _decoration(context),
            items: const [
              DropdownMenuItem(value: 'small', child: Text('Small')),
              DropdownMenuItem(value: 'medium', child: Text('Medium')),
              DropdownMenuItem(value: 'large', child: Text('Large')),
            ],
            onChanged: (v) {
              if (v != null) onChanged(value.copyWith(buttonSize: v));
            },
          ),
        ),
        StudioField(
          label: 'Menu Density',
          child: DropdownButtonFormField<String>(
            initialValue: value.menuDensity,
            decoration: _decoration(context),
            items: const [
              DropdownMenuItem(value: 'compact', child: Text('Compact')),
              DropdownMenuItem(
                value: 'comfortable',
                child: Text('Comfortable'),
              ),
              DropdownMenuItem(value: 'spacious', child: Text('Spacious')),
            ],
            onChanged: (v) {
              if (v != null) onChanged(value.copyWith(menuDensity: v));
            },
          ),
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Compact Mode'),
          value: value.compactMode,
          onChanged: (v) => onChanged(value.copyWith(compactMode: v)),
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Quick Bill Button'),
          value: value.quickBillButton,
          onChanged: (v) => onChanged(value.copyWith(quickBillButton: v)),
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Notification Sound'),
          value: value.notificationSound,
          onChanged: (v) => onChanged(value.copyWith(notificationSound: v)),
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Notification Vibration'),
          value: value.notificationVibration,
          onChanged: (v) =>
              onChanged(value.copyWith(notificationVibration: v)),
        ),
      ],
    );
  }
}

class CounterSettingsEditor extends StatelessWidget {
  const CounterSettingsEditor({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final CounterConfiguration value;
  final ValueChanged<CounterConfiguration> onChanged;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Counter Settings',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 16),
        StudioField(
          label: 'Default Landing Page',
          child: DropdownButtonFormField<String>(
            initialValue: value.defaultPage,
            decoration: _decoration(context),
            items: const [
              DropdownMenuItem(value: 'dashboard', child: Text('Dashboard')),
              DropdownMenuItem(value: 'billing', child: Text('Billing')),
              DropdownMenuItem(value: 'sales', child: Text('Sales')),
              DropdownMenuItem(value: 'reports', child: Text('Reports')),
              DropdownMenuItem(value: 'studio', child: Text('Studio')),
            ],
            onChanged: (v) {
              if (v != null) onChanged(value.copyWith(defaultPage: v));
            },
          ),
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Compact Sidebar'),
          value: value.compactMode || value.sidebarStyle == 'compact',
          onChanged: (v) => onChanged(
            value.copyWith(
              compactMode: v,
              sidebarStyle: v ? 'compact' : 'expanded',
            ),
          ),
        ),
        StudioField(
          label: 'Dashboard Density',
          child: DropdownButtonFormField<String>(
            initialValue: value.dashboardDensity,
            decoration: _decoration(context),
            items: const [
              DropdownMenuItem(value: 'compact', child: Text('Compact')),
              DropdownMenuItem(
                value: 'comfortable',
                child: Text('Comfortable'),
              ),
              DropdownMenuItem(value: 'spacious', child: Text('Spacious')),
            ],
            onChanged: (v) {
              if (v != null) onChanged(value.copyWith(dashboardDensity: v));
            },
          ),
        ),
        StudioField(
          label: 'Desktop Density',
          child: DropdownButtonFormField<String>(
            initialValue: value.desktopDensity,
            decoration: _decoration(context),
            items: const [
              DropdownMenuItem(value: 'compact', child: Text('Compact')),
              DropdownMenuItem(
                value: 'comfortable',
                child: Text('Comfortable'),
              ),
              DropdownMenuItem(value: 'spacious', child: Text('Spacious')),
            ],
            onChanged: (v) {
              if (v != null) onChanged(value.copyWith(desktopDensity: v));
            },
          ),
        ),
        StudioField(
          label: 'Theme Preference',
          child: DropdownButtonFormField<String>(
            initialValue: value.themePreference,
            decoration: _decoration(context),
            items: const [
              DropdownMenuItem(value: 'light', child: Text('Light')),
              DropdownMenuItem(value: 'dark', child: Text('Dark')),
              DropdownMenuItem(value: 'system', child: Text('System')),
            ],
            onChanged: (v) {
              if (v != null) onChanged(value.copyWith(themePreference: v));
            },
          ),
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Keyboard Shortcuts Enabled'),
          value: value.keyboardShortcutsEnabled,
          onChanged: (v) =>
              onChanged(value.copyWith(keyboardShortcutsEnabled: v)),
        ),
      ],
    );
  }
}

/// Utility: compare JSON maps for dirty detection.
bool configurationSnapshotsEqual(
  ConfigurationSnapshot a,
  ConfigurationSnapshot b,
) {
  return a.toJson().toString() == b.toJson().toString();
}
