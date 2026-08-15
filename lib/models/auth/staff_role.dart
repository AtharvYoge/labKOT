/// Staff roles for optional PIN auth (independent of NetworkRole).
enum StaffRole {
  owner,
  manager,
  cashier,
  waiter,
  kitchen,
  viewer,
}

extension StaffRoleX on StaffRole {
  String get storageValue => name;

  String get label {
    switch (this) {
      case StaffRole.owner:
        return 'Owner';
      case StaffRole.manager:
        return 'Manager';
      case StaffRole.cashier:
        return 'Cashier';
      case StaffRole.waiter:
        return 'Waiter';
      case StaffRole.kitchen:
        return 'Kitchen';
      case StaffRole.viewer:
        return 'Viewer';
    }
  }

  static StaffRole fromStorage(String? raw) {
    final value = raw?.trim().toLowerCase();
    for (final role in StaffRole.values) {
      if (role.name == value) return role;
    }
    return StaffRole.viewer;
  }
}

/// Discrete permissions enforced at shells / HTTP / Studio when staffAuth is on.
enum StaffPermission {
  viewDashboard,
  viewBilling,
  completePayment,
  voidCancel,
  viewSales,
  viewReports,
  studioRead,
  studioWrite,
  manageStaff,
  configWrite,
  kitchenStatus,
  createOrder,
  deliverFood,
  requestBill,
  viewOwnerAnalytics,
  viewFloor,
}

/// Fixed role → permission matrix (Role Builder can refine later).
abstract final class StaffPermissionCatalog {
  static const Map<StaffRole, Set<StaffPermission>> _matrix = {
    StaffRole.owner: {
      StaffPermission.viewDashboard,
      StaffPermission.viewBilling,
      StaffPermission.completePayment,
      StaffPermission.voidCancel,
      StaffPermission.viewSales,
      StaffPermission.viewReports,
      StaffPermission.studioRead,
      StaffPermission.studioWrite,
      StaffPermission.manageStaff,
      StaffPermission.configWrite,
      StaffPermission.kitchenStatus,
      StaffPermission.createOrder,
      StaffPermission.deliverFood,
      StaffPermission.requestBill,
      StaffPermission.viewOwnerAnalytics,
      StaffPermission.viewFloor,
    },
    StaffRole.manager: {
      StaffPermission.viewDashboard,
      StaffPermission.viewBilling,
      StaffPermission.completePayment,
      StaffPermission.voidCancel,
      StaffPermission.viewSales,
      StaffPermission.viewReports,
      StaffPermission.studioRead,
      StaffPermission.studioWrite,
      StaffPermission.manageStaff,
      StaffPermission.configWrite,
      StaffPermission.kitchenStatus,
      StaffPermission.createOrder,
      StaffPermission.deliverFood,
      StaffPermission.requestBill,
      StaffPermission.viewOwnerAnalytics,
      StaffPermission.viewFloor,
    },
    StaffRole.cashier: {
      StaffPermission.viewDashboard,
      StaffPermission.viewBilling,
      StaffPermission.completePayment,
      StaffPermission.viewSales,
      StaffPermission.viewReports,
    },
    StaffRole.waiter: {
      StaffPermission.viewFloor,
      StaffPermission.createOrder,
      StaffPermission.deliverFood,
      StaffPermission.requestBill,
    },
    StaffRole.kitchen: {
      StaffPermission.kitchenStatus,
    },
    StaffRole.viewer: {
      StaffPermission.viewDashboard,
      StaffPermission.viewSales,
      StaffPermission.viewReports,
      StaffPermission.viewOwnerAnalytics,
    },
  };

  static bool allows(StaffRole role, StaffPermission permission) {
    return _matrix[role]?.contains(permission) ?? false;
  }

  static Set<StaffPermission> permissionsFor(StaffRole role) {
    return Set.unmodifiable(_matrix[role] ?? const {});
  }
}
