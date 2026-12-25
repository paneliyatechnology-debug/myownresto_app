import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/main.dart';

void main() {
  testWidgets('Bill stays accessible while browsing a long menu', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async => jsonEncode({
        'online': false,
        'user': {
          'id': 'qa',
          'role': 'owner',
          'permissions': ['create_order'],
          'entitlements': ['pos'],
        },
        'menu': [
          for (var i = 0; i < 36; i++)
            {
              'id': 'dish$i',
              'name': 'Dish $i',
              'basePricePaise': 10000,
              'gstRate': 5,
            },
        ],
      }),
    );
    await t.pumpWidget(const Resto());
    await t.pumpAndSettle();
    await t.tap(find.text('Dish 0').first);
    await t.pumpAndSettle();
    await t.drag(find.byType(GridView).first, const Offset(0, -900));
    await t.pumpAndSettle();
    expect(find.text('Dish 0').hitTestable(), findsNothing);
    expect(find.text('Review bill').hitTestable(), findsOneWidget);
    await t.tap(find.text('Review bill'));
    await t.pumpAndSettle();
    expect(find.text('Dish 0').hitTestable(), findsWidgets);
    expect(t.takeException(), isNull);
  });
}
