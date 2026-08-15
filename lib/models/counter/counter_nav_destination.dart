import 'package:flutter/material.dart';

import '../auth/staff_role.dart';
import '../configuration/configuration_sections.dart';

/// Navigation destinations for the LabKOT Counter desktop shell.
enum CounterNavDestination {
  dashboard,
  billing,
  sales,
  reports,
  studio,
  settings,
}

extension CounterNavDestinationX on CounterNavDestination {
  String get label {
    switch (this) {
      case CounterNavDestination.dashboard:
        return 'Dashboard';
      case CounterNavDestination.billing:
        return 'Billing';
      case CounterNavDestination.sales:
        return 'Sales';
      case CounterNavDestination.reports:
        return 'Reports';
      case CounterNavDestination.studio:
        return 'Studio';
      case CounterNavDestination.settings:
        return 'Settings';
    }
  }

  String get title {
    switch (this) {
      case CounterNavDestination.dashboard:
        return 'Dashboard';
      case CounterNavDestination.billing:
        return 'Billing Queue';
      case CounterNavDestination.sales:
        return 'Sales Overview';
      case CounterNavDestination.reports:
        return 'Reports';
      case CounterNavDestination.studio:
        return 'LabKOT Studio';
      case CounterNavDestination.settings:
        return 'Settings';
    }
  }

  IconData get icon {
    switch (this) {
      case CounterNavDestination.dashboard:
        return Icons.dashboard_outlined;
      case CounterNavDestination.billing:
        return Icons.receipt_long_outlined;
      case CounterNavDestination.sales:
        return Icons.point_of_sale_outlined;
      case CounterNavDestination.reports:
        return Icons.analytics_outlined;
      case CounterNavDestination.studio:
        return Icons.auto_fix_high_outlined;
      case CounterNavDestination.settings:
        return Icons.settings_outlined;
    }
  }

  IconData get selectedIcon {
    switch (this) {
      case CounterNavDestination.dashboard:
        return Icons.dashboard;
      case CounterNavDestination.billing:
        return Icons.receipt_long;
      case CounterNavDestination.sales:
        return Icons.point_of_sale;
      case CounterNavDestination.reports:
        return Icons.analytics;
      case CounterNavDestination.studio:
        return Icons.auto_fix_high;
      case CounterNavDestination.settings:
        return Icons.settings;
    }
  }

  /// Feature flag that gates this destination, if any.
  String? get featureKey {
    switch (this) {
      case CounterNavDestination.sales:
        return 'salesModule';
      case CounterNavDestination.reports:
        return 'reportsModule';
      case CounterNavDestination.dashboard:
      case CounterNavDestination.billing:
      case CounterNavDestination.studio:
      case CounterNavDestination.settings:
        return null;
    }
  }

  /// Staff permission required when `staffAuth` is on (null = always allowed).
  StaffPermission? get requiredPermission {
    switch (this) {
      case CounterNavDestination.dashboard:
        return StaffPermission.viewDashboard;
      case CounterNavDestination.billing:
        return StaffPermission.viewBilling;
      case CounterNavDestination.sales:
        return StaffPermission.viewSales;
      case CounterNavDestination.reports:
        return StaffPermission.viewReports;
      case CounterNavDestination.studio:
        return StaffPermission.studioRead;
      case CounterNavDestination.settings:
        return null;
    }
  }

  bool isEnabled(
    FeatureConfiguration features, {
    bool Function(StaffPermission permission)? allowsPermission,
  }) {
    final key = featureKey;
    if (key != null && !features.isEnabled(key)) return false;
    final permission = requiredPermission;
    if (permission != null && allowsPermission != null) {
      return allowsPermission(permission);
    }
    return true;
  }

  /// Visible destinations for the current feature + optional staff session.
  static List<CounterNavDestination> visibleFor(
    FeatureConfiguration features, {
    bool Function(StaffPermission permission)? allowsPermission,
  }) {
    return CounterNavDestination.values
        .where(
          (d) => d.isEnabled(features, allowsPermission: allowsPermission),
        )
        .toList();
  }
}
