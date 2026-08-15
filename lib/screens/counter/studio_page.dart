import 'dart:convert';

import 'package:flutter/material.dart';

import '../../models/configuration/configuration_snapshot.dart';
import '../../services/configuration/configuration_service.dart';
import '../../studio/studio_section.dart';
import '../../studio/studio_validators.dart';
import '../../widgets/studio/dashboard_builder_panel.dart';
import '../../widgets/studio/device_fleet_panel.dart';
import '../../widgets/studio/printers_panel.dart';
import '../../widgets/studio/quikot_panel.dart';
import '../../widgets/studio/receipt_builder_panel.dart';
import '../../widgets/studio/release_panel.dart';
import '../../widgets/studio/staff_access_panel.dart';
import '../../widgets/studio/studio_editors.dart';
import '../../widgets/studio/studio_preview_panel.dart';
import '../../widgets/studio/studio_save_bar.dart';
import '../../widgets/studio/studio_sidebar.dart';
import '../../widgets/studio/workflow_builder_panel.dart';

/// LabKOT Studio — restaurant operating system builder (foundation).
class StudioPage extends StatefulWidget {
  const StudioPage({super.key});

  @override
  State<StudioPage> createState() => _StudioPageState();
}

class _StudioPageState extends State<StudioPage> {
  final ConfigurationService _config = ConfigurationService.instance;

  StudioSection _section = StudioSection.restaurant;
  late ConfigurationSnapshot _baseline;
  late ConfigurationSnapshot _draft;
  int _editorEpoch = 0;
  bool _saving = false;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    _baseline = _config.snapshot;
    _draft = _clone(_baseline);
    _config.addListener(_onConfigChanged);
  }

  @override
  void dispose() {
    _config.removeListener(_onConfigChanged);
    super.dispose();
  }

  void _onConfigChanged() {
    if (!mounted) return;
    // External version bump (another master path) — only rebase if clean.
    if (!_isDirty) {
      setState(() {
        _baseline = _config.snapshot;
        _draft = _clone(_baseline);
        _editorEpoch++;
      });
    }
  }

  ConfigurationSnapshot _clone(ConfigurationSnapshot source) {
    return ConfigurationSnapshot.fromJson(
      jsonDecode(jsonEncode(source.toJson())) as Map<String, dynamic>,
    );
  }

  bool get _isDirty {
    return jsonEncode(_draft.toJson()) != jsonEncode(_baseline.toJson());
  }

  bool get _canSave {
    if (!_isDirty) return false;
    if (StudioValidators.required(_draft.restaurant.name, label: 'Name') !=
        null) {
      return false;
    }
    if (StudioValidators.taxPercent(_draft.restaurant.taxPercent.toString()) !=
        null) {
      return false;
    }
    if (StudioValidators.email(_draft.restaurant.email) != null) return false;
    if (StudioValidators.phone(_draft.restaurant.phone) != null) return false;
    if (StudioValidators.website(_draft.restaurant.website) != null) {
      return false;
    }
    if (StudioValidators.gst(_draft.restaurant.gstNumber) != null) return false;
    if (!StudioValidators.parseHexColor(_draft.branding.primaryBrandColor)
        .isValid) {
      return false;
    }
    if (!StudioValidators.parseHexColor(_draft.branding.secondaryColor)
        .isValid) {
      return false;
    }
    return true;
  }

  Future<void> _save() async {
    if (!_canSave) {
      setState(() => _saveError = 'Fix validation errors before saving.');
      return;
    }
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      final saved = await _config.commitSnapshot(_draft);
      if (!mounted) return;
      setState(() {
        _baseline = saved;
        _draft = _clone(saved);
        _editorEpoch++;
        _saving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Saved · configuration v${saved.configurationVersion}',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError = e.toString();
      });
    }
  }

  void _discard() {
    setState(() {
      _draft = _clone(_baseline);
      _editorEpoch++;
      _saveError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1200;
    final isSurfaceBuilder = _section == StudioSection.dashboardBuilder ||
        _section == StudioSection.receiptBuilder ||
        _section == StudioSection.workflowBuilder;
    // Builders have their own live Runtime preview.
    final showPreview =
        MediaQuery.sizeOf(context).width >= 1000 && !isSurfaceBuilder;

    return Column(
      children: [
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StudioSidebar(
                selected: _section,
                onSelect: (StudioSection s) => setState(() => _section = s),
              ),
              Expanded(
                flex: wide ? 3 : 2,
                child: KeyedSubtree(
                  key: ValueKey('studio-editor-$_editorEpoch-$_section'),
                  child: _buildEditor(),
                ),
              ),
              if (showPreview)
                Expanded(
                  flex: 2,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      border: Border(
                        left: BorderSide(
                          color: Theme.of(context).colorScheme.outlineVariant,
                        ),
                      ),
                    ),
                    child: StudioPreviewPanel(
                      baseline: _baseline,
                      draft: _draft,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (_saveError != null)
          Material(
            color: Theme.of(context).colorScheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                _saveError!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onErrorContainer,
                ),
              ),
            ),
          ),
        StudioSaveBar(
          dirty: _isDirty,
          saving: _saving,
          onSave: _save,
          onDiscard: _discard,
        ),
      ],
    );
  }

  Widget _buildEditor() {
    switch (_section) {
      case StudioSection.restaurant:
        return RestaurantProfileEditor(
          value: _draft.restaurant,
          onChanged: (v) => setState(
            () => _draft = _draft.copyWith(restaurant: v),
          ),
        );
      case StudioSection.brand:
        return BrandingEditor(
          branding: _draft.branding,
          restaurant: _draft.restaurant,
          onBrandingChanged: (v) => setState(
            () => _draft = _draft.copyWith(branding: v),
          ),
          onRestaurantChanged: (v) => setState(
            () => _draft = _draft.copyWith(restaurant: v),
          ),
        );
      case StudioSection.features:
        return FeaturesEditor(
          value: _draft.features,
          onChanged: (v) => setState(
            () => _draft = _draft.copyWith(features: v),
          ),
        );
      case StudioSection.terminology:
        return TerminologyEditor(
          value: _draft.entities,
          onChanged: (v) => setState(
            () => _draft = _draft.copyWith(entities: v),
          ),
        );
      case StudioSection.waiter:
        return WaiterSettingsEditor(
          value: _draft.waiter,
          onChanged: (v) => setState(
            () => _draft = _draft.copyWith(waiter: v),
          ),
        );
      case StudioSection.counter:
        return CounterSettingsEditor(
          value: _draft.counter,
          onChanged: (v) => setState(
            () => _draft = _draft.copyWith(counter: v),
          ),
        );
      case StudioSection.fleet:
        return DeviceFleetPanel(
          onOpenSection: (section) => setState(() => _section = section),
        );
      case StudioSection.printers:
        return PrintersPanel(
          value: _draft.printers,
          kitchenStations: _draft.workflow.kitchenStations,
          onChanged: (v) => setState(
            () => _draft = _draft.copyWith(printers: v),
          ),
        );
      case StudioSection.quikot:
        return QuikotPanel(
          value: _draft.quikot,
          kitchenStations: _draft.workflow.kitchenStations,
          onChanged: (v) => setState(
            () => _draft = _draft.copyWith(quikot: v),
          ),
        );
      case StudioSection.dashboardBuilder:
        return DashboardBuilderPanel(
          sourceDashboard: _baseline.dashboard,
          previewSnapshot: _draft,
          onDraftChanged: (dashboard) {
            if (_draft.dashboard == dashboard) return;
            setState(() => _draft = _draft.copyWith(dashboard: dashboard));
          },
        );
      case StudioSection.receiptBuilder:
        return ReceiptBuilderPanel(
          sourceReceipt: _baseline.receipt,
          previewSnapshot: _draft,
          onDraftChanged: (receipt) {
            if (_draft.receipt == receipt) return;
            setState(() => _draft = _draft.copyWith(receipt: receipt));
          },
        );
      case StudioSection.workflowBuilder:
        return WorkflowBuilderPanel(
          sourceWorkflow: _baseline.workflow,
          previewSnapshot: _draft,
          onDraftChanged: (workflow) {
            if (_draft.workflow == workflow) return;
            setState(() => _draft = _draft.copyWith(workflow: workflow));
          },
        );
      case StudioSection.roleBuilder:
        return const StaffAccessPanel();
      case StudioSection.release:
        return const ReleasePanel();
      default:
        return const Center(child: Text('Coming soon'));
    }
  }
}
