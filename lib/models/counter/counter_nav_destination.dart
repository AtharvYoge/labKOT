import 'package:flutter/material.dart';

/// Navigation destinations for the LabKOT Counter desktop shell.
enum CounterNavDestination {
  dashboard,
  billing,
  sales,
  reports,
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
      case CounterNavDestination.settings:
        return Icons.settings;
    }
  }
}
