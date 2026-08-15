import 'package:flutter/material.dart';

/// Studio left-nav destinations (active + coming soon).
enum StudioSection {
  restaurant,
  brand,
  features,
  terminology,
  waiter,
  counter,
  fleet,
  printers,
  quikot,
  dashboardBuilder,
  receiptBuilder,
  workflowBuilder,
  roleBuilder,
  release,
  automation,
}

extension StudioSectionX on StudioSection {
  String get label {
    switch (this) {
      case StudioSection.restaurant:
        return 'Restaurant';
      case StudioSection.brand:
        return 'Brand';
      case StudioSection.features:
        return 'Features';
      case StudioSection.terminology:
        return 'Terminology';
      case StudioSection.waiter:
        return 'Waiter';
      case StudioSection.counter:
        return 'Counter';
      case StudioSection.fleet:
        return 'Device Fleet';
      case StudioSection.printers:
        return 'Printers';
      case StudioSection.quikot:
        return 'QuiKOT';
      case StudioSection.dashboardBuilder:
        return 'Dashboard Builder';
      case StudioSection.receiptBuilder:
        return 'Receipt Builder';
      case StudioSection.workflowBuilder:
        return 'Workflow Builder';
      case StudioSection.roleBuilder:
        return 'Role Builder';
      case StudioSection.release:
        return 'Release';
      case StudioSection.automation:
        return 'Automation';
    }
  }

  IconData get icon {
    switch (this) {
      case StudioSection.restaurant:
        return Icons.storefront_outlined;
      case StudioSection.brand:
        return Icons.palette_outlined;
      case StudioSection.features:
        return Icons.toggle_on_outlined;
      case StudioSection.terminology:
        return Icons.translate_outlined;
      case StudioSection.waiter:
        return Icons.room_service_outlined;
      case StudioSection.counter:
        return Icons.point_of_sale_outlined;
      case StudioSection.fleet:
        return Icons.devices_other_outlined;
      case StudioSection.printers:
        return Icons.print_outlined;
      case StudioSection.quikot:
        return Icons.developer_board_outlined;
      case StudioSection.dashboardBuilder:
        return Icons.dashboard_customize_outlined;
      case StudioSection.receiptBuilder:
        return Icons.receipt_outlined;
      case StudioSection.workflowBuilder:
        return Icons.account_tree_outlined;
      case StudioSection.roleBuilder:
        return Icons.badge_outlined;
      case StudioSection.release:
        return Icons.verified_outlined;
      case StudioSection.automation:
        return Icons.bolt_outlined;
    }
  }

  bool get isComingSoon {
    switch (this) {
      case StudioSection.automation:
        return true;
      case StudioSection.release:
      case StudioSection.roleBuilder:
      case StudioSection.fleet:
      case StudioSection.workflowBuilder:
      case StudioSection.receiptBuilder:
      case StudioSection.dashboardBuilder:
      case StudioSection.printers:
      case StudioSection.quikot:
      case StudioSection.restaurant:
      case StudioSection.brand:
      case StudioSection.features:
      case StudioSection.terminology:
      case StudioSection.waiter:
      case StudioSection.counter:
        return false;
    }
  }

  static const activeSections = [
    StudioSection.restaurant,
    StudioSection.brand,
    StudioSection.features,
    StudioSection.terminology,
    StudioSection.waiter,
    StudioSection.counter,
    StudioSection.fleet,
    StudioSection.printers,
    StudioSection.quikot,
    StudioSection.dashboardBuilder,
    StudioSection.receiptBuilder,
    StudioSection.workflowBuilder,
    StudioSection.roleBuilder,
    StudioSection.release,
  ];

  static const comingSoonSections = [
    StudioSection.automation,
  ];
}
