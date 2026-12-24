import 'data.dart';

const businessTypes = <String, String>{
  'dine_in': 'Hotel / Restaurant',
  'qsr': 'Quick service / Counter',
  'food_truck': 'Food truck / Tempo',
  'shop': 'Retail shop',
  'cloud_kitchen': 'Cloud kitchen',
  'cafe': 'Café with seating',
  'bakery': 'Bakery',
  'other': 'Other / Full service',
};

const _shortNames = <String, String>{
  'qsr': 'Counter',
  'cafe': 'Café',
  'food_truck': 'Truck',
  'bakery': 'Bakery',
  'shop': 'Store',
  'cloud_kitchen': 'Kitchen',
  'dine_in': 'Restaurant',
  'other': 'Business',
};

/// Mirrors the website's `serviceProfile` + `businessView` logic so the app
/// adapts order modes, visible modules, and terminology to each outlet type.
final class BusinessProfile {
  const BusinessProfile({
    required this.type,
    required this.tables,
    required this.kitchen,
    required this.pickupLabel,
    required this.modes,
    required this.firstMode,
  });

  final String type;
  final bool tables;
  final bool kitchen;
  final String pickupLabel;
  final List<String> modes;
  final String firstMode;

  bool get retail => type == 'shop';
  String get name => _shortNames[type] ?? 'Business';
  String get typeLabel => businessTypes[type] ?? 'Hotel / Restaurant';

  factory BusinessProfile.from(
    RowData user, {
    String? outletType,
    RowData? settings,
  }) {
    final raw = (outletType ?? user['outletType'])?.toString().trim();
    final type = businessTypes.containsKey(raw) ? raw! : 'dine_in';
    final s = settings ?? (user['settingsOverrides'] is Map ? user['settingsOverrides'] as RowData : const {});
    final tables =
        const {'dine_in', 'cafe', 'other'}.contains(type) &&
        s['enableDineIn'] != false;
    final kitchen = type != 'shop';
    final pickupLabel = type == 'shop'
        ? 'Counter sale'
        : type == 'cloud_kitchen'
        ? 'Pickup'
        : 'Takeaway';
    final modes = <String>[
      if (tables) 'dine_in',
      if (s['enableTakeaway'] != false) 'takeout',
      if (s['enableDelivery'] != false) 'delivery',
    ];
    if (modes.isEmpty) modes.add('takeout');
    final firstMode = type == 'cloud_kitchen' && modes.contains('delivery')
        ? 'delivery'
        : modes.first;
    return BusinessProfile(
      type: type,
      tables: tables,
      kitchen: kitchen,
      pickupLabel: pickupLabel,
      modes: modes,
      firstMode: firstMode,
    );
  }

  /// Hides modules that do not apply to the outlet's business type.
  bool allowsRoute(String route) {
    if (route == 'Tables' && !tables) return false;
    if (route == 'Kitchen' && !kitchen) return false;
    return true;
  }

  String modeLabel(String mode) => switch (mode) {
    'dine_in' => 'Dine-in',
    'takeout' => pickupLabel,
    'delivery' => 'Delivery',
    _ => mode,
  };

  /// Mirrors the website's `businessView` route labels for non-standard types.
  String label(String route, [String? fallback]) {
    final base = fallback ?? route;
    if (type == 'dine_in') return base;
    if (retail) {
      return switch (route) {
        'Billing' => 'Counter POS',
        'Orders' => 'Sales & bills',
        'Menu' => 'Products',
        'Ingredients' => 'Stock & items',
        'Reports' => 'Sales & stock',
        'Online orders' => 'Online store',
        'Staff' => 'Store team',
        'Settings' => 'Store settings',
        _ => base,
      };
    }
    return switch (route) {
      'Billing' => '$name POS',
      'Orders' => '$name orders',
      'Menu' => type == 'bakery' ? 'Bakery items' : base,
      'Kitchen' => type == 'bakery' ? 'Production' : base,
      'Tables' => tables ? '$name floor' : base,
      'Staff' => '$name team',
      'Settings' => '$name settings',
      _ => base,
    };
  }
}
