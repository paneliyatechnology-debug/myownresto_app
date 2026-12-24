import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/main.dart';

void main() {
  test('Only simultaneous matching reads share work', () async {
    final pool = RequestPool(), gate = Completer<int>();
    var count = 0;
    Future<int> get() {
      count++;
      return gate.future;
    }

    final a = pool.read('A', get), b = pool.read('A', get);
    pool.read('B', get);
    expect(count, 2);
    gate.complete(1);
    expect(await a, await b);
    await pool.read('A', get);
    expect(count, 3);
  });
  for (final size in [
    const Size(320, 568),
    const Size(360, 740),
    const Size(412, 920),
    const Size(720, 360),
    const Size(1280, 800),
    const Size(800, 1024),
    const Size(844, 390),
  ]) {
    testWidgets('Navigation and local search at $size', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      addTearDown(t.view.reset);
      final calls = <String>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        c,
      ) async {
        if (c.method == 'api') {
          calls.add(jsonDecode(c.arguments)['path']);
          return '[]';
        }
        return jsonEncode({
          'user': {
            'id': 'x',
            'name': 'Mira',
            'role': 'waiter',
            'entitlements': ['pos', 'orders'],
            'permissions': ['create_order', 'settle_bill'],
          },
          'online': true,
          'menu': [
            {
              'id': 'a',
              'name': 'Iced tea',
              'basePricePaise': 12000,
              'gstRate': 5,
            },
          ],
        });
      });
      await t.pumpWidget(const Resto());
      await t.pumpAndSettle();
      final app = t.state<StationState>(find.byType(Station));
      expect(find.text('Iced tea'), findsOneWidget);
      app.open('Apps');
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'Order');
      await t.pumpAndSettle();
      expect(find.text('Staff'), findsNothing);
      expect(calls, isEmpty);
      app.open('Orders');
      await t.pumpAndSettle();
      app.open('Orders');
      await t.pumpAndSettle();
      expect(calls.length, 1);
      await t.pump(const Duration(seconds: 15));
      await t.pumpAndSettle();
      expect(calls.length, 2);
      app.open('Apps');
      await t.pumpAndSettle();
      await t.pump(const Duration(seconds: 30));
      expect(calls.length, 2);
      expect(t.takeException(), isNull);
    });
  }
}
