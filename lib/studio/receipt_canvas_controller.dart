import 'package:flutter/foundation.dart';

import '../models/configuration/configuration_sections.dart';
import 'receipt_section_ids.dart';

/// In-memory Receipt Builder draft — persisted only via Studio Save →
/// [ConfigurationService].
///
/// Edits [ReceiptConfiguration.sections] order and show* visibility flags.
class ReceiptCanvasController extends ChangeNotifier {
  ReceiptCanvasController(
    ReceiptConfiguration source, {
    ReceiptConfiguration? draft,
  }) : _source = _clone(source),
       _draft = _clone(draft ?? source);

  ReceiptConfiguration _source;
  ReceiptConfiguration _draft;
  int? _selectedIndex;

  ReceiptConfiguration get draft => _draft;
  ReceiptConfiguration get source => _source;
  List<String> get sections => _draft.sections;
  int? get selectedIndex => _selectedIndex;

  bool get isDirty => _draft != _source;

  /// Config keys already on the draft receipt (duplicate prevention).
  Set<String> get placedKeys => {
    for (final s in _draft.sections) ReceiptSectionIds.toConfigKey(s),
  };

  String? get selectedSection {
    final i = _selectedIndex;
    if (i == null || i < 0 || i >= _draft.sections.length) return null;
    return _draft.sections[i];
  }

  bool containsSection(String registryOrShort) {
    final key = ReceiptSectionIds.toConfigKey(registryOrShort);
    if (key.isEmpty) return false;
    return placedKeys.contains(key);
  }

  bool canAdd(String registryOrShort) {
    final key = ReceiptSectionIds.toConfigKey(registryOrShort);
    return key.isNotEmpty && !containsSection(key);
  }

  void select(int? index) {
    if (index != null && (index < 0 || index >= _draft.sections.length)) {
      index = null;
    }
    if (_selectedIndex == index) return;
    _selectedIndex = index;
    notifyListeners();
  }

  void selectByKey(String registryOrShort) {
    final key = ReceiptSectionIds.toConfigKey(registryOrShort);
    final i = _draft.sections.indexWhere(
      (s) => ReceiptSectionIds.toConfigKey(s) == key,
    );
    select(i >= 0 ? i : null);
  }

  void reset(ReceiptConfiguration source) {
    _source = _clone(source);
    _draft = _clone(source);
    _selectedIndex = null;
    notifyListeners();
  }

  /// Replaces the in-memory draft only (keeps [source] for dirty / Reset).
  ///
  /// Used by Receipt Templates — Studio Save still owns persistence.
  void applyDraft(ReceiptConfiguration configuration) {
    _draft = _clone(configuration);
    _selectedIndex = null;
    notifyListeners();
  }

  /// Adds a registry / short section at the end (enables matching show* flag).
  bool addSection(String registryOrShort) {
    final key = ReceiptSectionIds.toConfigKey(registryOrShort);
    if (!canAdd(key)) return false;
    final next = List<String>.from(_draft.sections)..add(key);
    _draft = _withVisibility(_draft.copyWith(sections: next), key, true);
    _selectedIndex = next.length - 1;
    notifyListeners();
    return true;
  }

  bool removeByKey(String registryOrShort) {
    final key = ReceiptSectionIds.toConfigKey(registryOrShort);
    final i = _draft.sections.indexWhere(
      (s) => ReceiptSectionIds.toConfigKey(s) == key,
    );
    if (i < 0) return false;
    removeAt(i);
    return true;
  }

  void removeSelected() {
    final i = _selectedIndex;
    if (i == null) return;
    removeAt(i);
  }

  void removeAt(int index) {
    if (index < 0 || index >= _draft.sections.length) return;
    final key = ReceiptSectionIds.toConfigKey(_draft.sections[index]);
    final next = List<String>.from(_draft.sections)..removeAt(index);
    _draft = _withVisibility(_draft.copyWith(sections: next), key, false);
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

  void moveSelected({required int toIndex}) {
    final i = _selectedIndex;
    if (i == null) return;
    if (toIndex < 0 || toIndex >= _draft.sections.length) return;
    if (toIndex == i) return;
    final next = List<String>.from(_draft.sections);
    final item = next.removeAt(i);
    next.insert(toIndex, item);
    _draft = _draft.copyWith(sections: next);
    _selectedIndex = toIndex;
    notifyListeners();
  }

  /// Reorders after [ReorderableListView.onReorderItem] has already adjusted
  /// [newIndex] for the removed item.
  void reorder(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _draft.sections.length) return;
    if (newIndex < 0 || newIndex >= _draft.sections.length) return;
    if (oldIndex == newIndex) return;
    final next = List<String>.from(_draft.sections);
    final item = next.removeAt(oldIndex);
    next.insert(newIndex, item);
    _draft = _draft.copyWith(sections: next);
    if (_selectedIndex == oldIndex) {
      _selectedIndex = newIndex;
    } else if (_selectedIndex != null) {
      final s = _selectedIndex!;
      if (oldIndex < s && newIndex >= s) {
        _selectedIndex = s - 1;
      } else if (oldIndex > s && newIndex <= s) {
        _selectedIndex = s + 1;
      }
    }
    notifyListeners();
  }

  /// Toggles show* for flaggable blocks; for others, remove/re-add in place.
  void setSectionVisible(bool visible) {
    final i = _selectedIndex;
    if (i == null) return;
    final key = ReceiptSectionIds.toConfigKey(_draft.sections[i]);
    if (ReceiptSectionIds.hasVisibilityFlag(key)) {
      _draft = _withVisibility(_draft, key, visible);
      notifyListeners();
      return;
    }
    // Non-flag sections: hiding removes them from the ordered list.
    if (!visible) {
      removeAt(i);
    }
  }

  bool isSectionVisible(String registryOrShort) {
    final key = ReceiptSectionIds.toConfigKey(registryOrShort);
    switch (key) {
      case 'logo':
        return _draft.showLogo;
      case 'address':
        return _draft.showAddress;
      case 'gst':
        return _draft.showGst;
      case 'qr':
        return _draft.showQr;
      case 'footer':
        return _draft.showFooter;
      default:
        return containsSection(key);
    }
  }

  /// Restores selected section order/visibility from baseline / defaults.
  void resetSelectedLayout() {
    final i = _selectedIndex;
    if (i == null) return;
    final key = ReceiptSectionIds.toConfigKey(_draft.sections[i]);
    final baselineSections = _source.sections.isNotEmpty
        ? _source.sections
        : ReceiptConfiguration.defaults().sections;
    final baselineIndex = baselineSections.indexWhere(
      (s) => ReceiptSectionIds.toConfigKey(s) == key,
    );
    if (baselineIndex < 0) {
      // Not in baseline — drop from draft.
      removeAt(i);
      return;
    }
    final next = List<String>.from(_draft.sections)..removeAt(i);
    final insertAt = baselineIndex.clamp(0, next.length);
    next.insert(
      insertAt,
      ReceiptSectionIds.toConfigKey(baselineSections[baselineIndex]),
    );
    var draft = _draft.copyWith(sections: next);
    draft = _withVisibility(
      draft,
      key,
      _visibilityFrom(_source, key) ??
          _visibilityFrom(ReceiptConfiguration.defaults(), key) ??
          true,
    );
    _draft = draft;
    _selectedIndex = insertAt;
    notifyListeners();
  }

  static bool? _visibilityFrom(ReceiptConfiguration config, String key) {
    switch (ReceiptSectionIds.toConfigKey(key)) {
      case 'logo':
        return config.showLogo;
      case 'address':
        return config.showAddress;
      case 'gst':
        return config.showGst;
      case 'qr':
        return config.showQr;
      case 'footer':
        return config.showFooter;
      default:
        return null;
    }
  }

  static ReceiptConfiguration _withVisibility(
    ReceiptConfiguration config,
    String key,
    bool visible,
  ) {
    switch (ReceiptSectionIds.toConfigKey(key)) {
      case 'logo':
        return config.copyWith(showLogo: visible);
      case 'address':
        return config.copyWith(showAddress: visible);
      case 'gst':
        return config.copyWith(showGst: visible);
      case 'qr':
        return config.copyWith(showQr: visible);
      case 'footer':
        return config.copyWith(showFooter: visible);
      default:
        return config;
    }
  }

  static ReceiptConfiguration _clone(ReceiptConfiguration source) {
    return ReceiptConfiguration(
      sections: List<String>.from(source.sections),
      showLogo: source.showLogo,
      showAddress: source.showAddress,
      showGst: source.showGst,
      showQr: source.showQr,
      showFooter: source.showFooter,
      paymentQr: source.paymentQr,
      copyProfiles: List<ReceiptCopyProfile>.from(source.copyProfiles),
      headerLabel: source.headerLabel,
      includePrices: source.includePrices,
      includePaymentMethod: source.includePaymentMethod,
      includeItems: source.includeItems,
    );
  }

  /// Updates Payment Block options on the draft (Studio Save persists).
  void updatePaymentQr(PaymentQrConfig config) {
    if (_draft.paymentQr == config) return;
    _draft = _draft.copyWith(paymentQr: config);
    notifyListeners();
  }
}
