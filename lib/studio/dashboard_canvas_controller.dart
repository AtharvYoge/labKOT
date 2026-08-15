import 'package:flutter/foundation.dart';

import '../models/configuration/configuration_sections.dart';
import 'dashboard_grid_math.dart';

/// In-memory Dashboard Builder draft — persisted only via Studio Save →
/// [ConfigurationService] (not written directly from this controller).
///
/// Edits [DashboardComponentLayout] fields: titleOverride, x, y, width, height,
/// visible. Reset restores the selected cell (or full draft) to [source].
class DashboardCanvasController extends ChangeNotifier {
  DashboardCanvasController(
    DashboardConfiguration source, {
    DashboardConfiguration? draft,
  })  : _source = _clone(source),
        _draft = _clone(draft ?? source);

  DashboardConfiguration _source;
  DashboardConfiguration _draft;
  int? _selectedIndex;

  DashboardConfiguration get draft => _draft;
  DashboardConfiguration get source => _source;
  List<DashboardComponentLayout> get layout => _draft.layout;
  int? get selectedIndex => _selectedIndex;

  /// True when the in-memory draft differs from the last-saved baseline.
  bool get isDirty => _draft != _source;

  /// Component IDs already on the draft canvas (duplicate prevention).
  Set<String> get placedIds => {
        for (final c in _draft.layout) c.componentId,
      };

  DashboardComponentLayout? get selected {
    final i = _selectedIndex;
    if (i == null || i < 0 || i >= _draft.layout.length) return null;
    return _draft.layout[i];
  }

  bool containsComponent(String componentId) {
    final id = componentId.trim();
    if (id.isEmpty) return false;
    return _draft.layout.any((c) => c.componentId == id);
  }

  bool canAdd(String componentId) {
    final id = componentId.trim();
    return id.isNotEmpty && !containsComponent(id);
  }

  void select(int? index) {
    if (index != null && (index < 0 || index >= _draft.layout.length)) {
      index = null;
    }
    if (_selectedIndex == index) return;
    _selectedIndex = index;
    notifyListeners();
  }

  void selectById(String componentId) {
    final i = _draft.layout.indexWhere((c) => c.componentId == componentId);
    select(i >= 0 ? i : null);
  }

  /// Reloads canvas draft from [source] (e.g. live configuration).
  void reset(DashboardConfiguration source) {
    _source = _clone(source);
    _draft = _clone(source);
    _selectedIndex = null;
    notifyListeners();
  }

  void setVisible(bool visible) {
    final i = _selectedIndex;
    if (i == null) return;
    _replace(i, _draft.layout[i].copyWith(visible: visible));
  }

  /// Sets / clears the Studio title override for the selected component.
  void setTitleOverride(String? title) {
    final i = _selectedIndex;
    if (i == null) return;
    final trimmed = title?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      _replace(i, _draft.layout[i].copyWith(clearTitleOverride: true));
      return;
    }
    _replace(i, _draft.layout[i].copyWith(titleOverride: trimmed));
  }

  void moveSelected({required int toX, required int toY}) {
    final i = _selectedIndex;
    if (i == null) return;
    final current = _draft.layout[i];
    _replace(
      i,
      DashboardGridMath.clamp(current.copyWith(x: toX, y: toY)),
    );
  }

  void resizeSelected({required int width, required int height}) {
    final i = _selectedIndex;
    if (i == null) return;
    final current = _draft.layout[i];
    _replace(
      i,
      DashboardGridMath.clamp(
        current.copyWith(width: width, height: height),
      ),
    );
  }

  /// Restores the selected component to its baseline / default placement.
  ///
  /// Prefers the matching cell from the source snapshot, then
  /// [DashboardConfiguration.defaults], else a 4×2 visible block at (0, 0).
  /// Restores baseline [DashboardComponentLayout.titleOverride] when present.
  void resetSelectedLayout() {
    final i = _selectedIndex;
    if (i == null) return;
    final id = _draft.layout[i].componentId;
    final baseline = _layoutForId(_source.layout, id) ??
        _layoutForId(DashboardConfiguration.defaults().layout, id) ??
        const DashboardComponentLayout(
          componentId: '_',
          x: 0,
          y: 0,
          width: 4,
          height: 2,
          visible: true,
        );
    _replace(
      i,
      DashboardGridMath.clamp(
        DashboardComponentLayout(
          componentId: id,
          x: baseline.x,
          y: baseline.y,
          width: baseline.width,
          height: baseline.height,
          visible: baseline.visible,
          titleOverride: baseline.titleOverride,
        ),
      ),
    );
  }

  /// Adds a registry component at the first open slot (default 4×2).
  ///
  /// Returns `false` when [componentId] is empty or already on the canvas
  /// (duplicate prevention in the draft; persist via Studio Save).
  bool addComponent(String componentId, {int width = 4, int height = 2}) {
    final id = componentId.trim();
    if (!canAdd(id)) return false;
    final slot = DashboardGridMath.findOpenSlot(
      layout: _draft.layout,
      width: width,
      height: height,
    );
    final next = List<DashboardComponentLayout>.from(_draft.layout)
      ..add(
        DashboardGridMath.clamp(
          DashboardComponentLayout(
            componentId: id,
            x: slot.x,
            y: slot.y,
            width: width,
            height: height,
            visible: true,
          ),
        ),
      );
    _draft = _draft.copyWith(layout: next);
    _selectedIndex = next.length - 1;
    notifyListeners();
    return true;
  }

  void removeSelected() {
    final i = _selectedIndex;
    if (i == null) return;
    removeAt(i);
  }

  /// Removes a placed component by registry id (palette / canvas).
  bool removeById(String componentId) {
    final i = _draft.layout.indexWhere((c) => c.componentId == componentId);
    if (i < 0) return false;
    removeAt(i);
    return true;
  }

  void removeAt(int index) {
    if (index < 0 || index >= _draft.layout.length) return;
    final next = List<DashboardComponentLayout>.from(_draft.layout)
      ..removeAt(index);
    _draft = _draft.copyWith(layout: next);
    if (_selectedIndex == null) {
      notifyListeners();
      return;
    }
    if (_selectedIndex == index) {
      _selectedIndex = null;
    } else if (_selectedIndex! > index) {
      _selectedIndex = _selectedIndex! - 1;
    }
    notifyListeners();
  }

  void _replace(int index, DashboardComponentLayout item) {
    final next = List<DashboardComponentLayout>.from(_draft.layout);
    next[index] = item;
    _draft = _draft.copyWith(layout: next);
    notifyListeners();
  }

  static DashboardComponentLayout? _layoutForId(
    List<DashboardComponentLayout> layout,
    String componentId,
  ) {
    for (final item in layout) {
      if (item.componentId == componentId) return item;
    }
    return null;
  }

  static DashboardConfiguration _clone(DashboardConfiguration source) {
    return DashboardConfiguration(
      version: source.version,
      layout: [
        for (final item in source.layout)
          DashboardComponentLayout(
            componentId: item.componentId,
            x: item.x,
            y: item.y,
            width: item.width,
            height: item.height,
            visible: item.visible,
            titleOverride: item.titleOverride,
          ),
      ],
      metadata: Map<String, dynamic>.from(source.metadata),
    );
  }
}
