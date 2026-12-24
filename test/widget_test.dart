import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/main.dart';

import 'dart:convert';

void main() {
  test('GST and rounding', () {
    final line = <String, dynamic>{
      'quantity': 3,
      'unitPricePaise': 10000,
      'rate': 5,
      'inclusive': false,
    };
    expect(total([line]), 31500);
    line['inclusive'] = true;
    expect(total([line]), 30000);
    expect(tax(line), 1429);
    line['unitPricePaise'] = 10150;
    expect(total([line]), 30500);
  });
  testWidgets('show native staff login without session', (t) async {
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (c) async => jsonEncode({'user': {}}),
    );
    await t.pumpWidget(const Resto());
    await t.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
  });
  testWidgets('cached menu works when offline', (t) async {
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (c) async => jsonEncode({
        'user': {
          'id': 'qa',
          'entitlements': ['pos'],
          'permissions': ['create_order'],
        },
        'online': false,
        'menu': [
          {'id': 'x', 'name': 'Tea', 'basePricePaise': 10000, 'gstRate': 5},
        ],
      }),
    );
    await t.pumpWidget(const Resto());
    await t.pumpAndSettle();
    await t.tap(find.text('Tea'));
    await t.pumpAndSettle();
    expect(find.textContaining('₹105.00'), findsOneWidget);
  });
}
