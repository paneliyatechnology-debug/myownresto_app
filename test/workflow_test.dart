import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/main.dart';

void main() {
  for (final size in [
    const Size(320, 568),
    const Size(768, 1024),
    const Size(1280, 800),
  ]) {
    testWidgets('Waiter review, kitchen clock and role limits $size', (
      t,
    ) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      addTearDown(t.view.reset);
      final calls = <Map<String, dynamic>>[];
      final model = {
        'online': true,
        'user': {
          'id': 'w',
          'role': 'waiter',
          'entitlements': ['pos', 'kds'],
          'permissions': ['create_order', 'update_kds'],
        },
        'menu': [
          {'id': 'a', 'name': 'Chai', 'basePricePaise': 2000, 'gstRate': 5},
        ],
      };
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        c,
      ) async {
        if (c.method != 'api') return jsonEncode(model);
        final data = jsonDecode(c.arguments) as Map<String, dynamic>;
        calls.add(data);
        if (data['path'] == 'kds/kots')
          return jsonEncode([
            {
              'id': 't',
              'kotNumber': 'KOT-10',
              'kitchenStation': 'Main',
              'tableCode': 'T1',
              'createdAt': DateTime.now()
                  .subtract(const Duration(minutes: 3))
                  .toIso8601String(),
              'status': 'preparing',
              'items': [
                {'orderItemId': 'line', 'quantity': 2, 'itemName': 'Chai'},
              ],
            },
          ]);
        return '{}';
      });
      await t.pumpWidget(const Resto());
      await t.pumpAndSettle();
      final app = t.state<StationState>(find.byType(Station));
      expect(find.text('Reports'), findsNothing);
      await t.tap(find.text('Chai'));
      await t.pumpAndSettle();
      await t.tap(find.text('Review bill'));
      await t.pumpAndSettle();
      expect(find.text('Settle bill'), findsNothing);
      await t.tap(find.byTooltip('Increase'));
      await t.pumpAndSettle();
      expect(total(app.cart.values), 4200);
      await t.enterText(find.byType(TextField), 'Less sugar');
      app.open('Kitchen');
      await t.pumpAndSettle();
      expect(find.byType(TicketAge), findsOneWidget);
      await t.pump(const Duration(seconds: 3));
      expect(calls.length, 1);
      await t.tap(find.text('Mark ready'));
      await t.pumpAndSettle();
      expect(calls[1]['method'], 'PATCH');
      expect(calls[1]['path'], 'kds/kots/t/status');
      expect(calls[1]['body'], {'status': 'ready'});
      expect(app.cart.values.single['notes'], 'Less sugar');
      app.open('Billing');
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }
}
