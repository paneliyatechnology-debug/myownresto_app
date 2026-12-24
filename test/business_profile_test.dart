import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/business_profile.dart';

void main() {
  test('dine_in defaults match Hotel / Restaurant', () {
    final p = BusinessProfile.from({});
    expect(p.type, 'dine_in');
    expect(p.typeLabel, 'Hotel / Restaurant');
    expect(p.tables, isTrue);
    expect(p.kitchen, isTrue);
    expect(p.retail, isFalse);
    expect(p.pickupLabel, 'Takeaway');
    expect(p.modes, ['dine_in', 'takeout', 'delivery']);
    expect(p.allowsRoute('Tables'), isTrue);
    expect(p.allowsRoute('Kitchen'), isTrue);
    expect(p.label('Menu'), 'Menu');
  });

  test('shop hides Tables & Kitchen and uses retail labels', () {
    final p = BusinessProfile.from({'outletType': 'shop'});
    expect(p.retail, isTrue);
    expect(p.tables, isFalse);
    expect(p.kitchen, isFalse);
    expect(p.pickupLabel, 'Counter sale');
    expect(p.modes, ['takeout', 'delivery']);
    expect(p.allowsRoute('Tables'), isFalse);
    expect(p.allowsRoute('Kitchen'), isFalse);
    expect(p.label('Billing'), 'Counter POS');
    expect(p.label('Menu'), 'Products');
    expect(p.label('Orders'), 'Sales & bills');
  });

  test('cloud_kitchen defaults to delivery and Pickup label', () {
    final p = BusinessProfile.from({'outletType': 'cloud_kitchen'});
    expect(p.tables, isFalse);
    expect(p.kitchen, isTrue);
    expect(p.firstMode, 'delivery');
    expect(p.pickupLabel, 'Pickup');
    expect(p.allowsRoute('Tables'), isFalse);
    expect(p.allowsRoute('Kitchen'), isTrue);
  });

  test('bakery keeps Kitchen as Production and respects settings overrides', () {
    final p = BusinessProfile.from(
      {'outletType': 'bakery'},
      settings: {'enableDelivery': false},
    );
    expect(p.tables, isFalse);
    expect(p.kitchen, isTrue);
    expect(p.modes, ['takeout']);
    expect(p.label('Kitchen'), 'Production');
    expect(p.label('Menu'), 'Bakery items');
  });

  test('cafe enables tables and respects enableDineIn=false', () {
    final p1 = BusinessProfile.from({'outletType': 'cafe'});
    expect(p1.tables, isTrue);
    expect(p1.label('Tables'), 'Café floor');
    final p2 = BusinessProfile.from(
      {'outletType': 'cafe'},
      settings: {'enableDineIn': false},
    );
    expect(p2.tables, isFalse);
    expect(p2.allowsRoute('Tables'), isFalse);
  });
}
