import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/main.dart';

void main() {
  Future<StationState> setup(WidgetTester t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 760);
    addTearDown(t.view.reset);
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (c) async => jsonEncode({
        'online': false,
        'user': {
          'id': 'u',
          'role': 'owner',
          'permissions': [
            'view_reports',
            'create_order',
            'manage_staff',
            'settle_bill',
          ],
          'entitlements': routes.values.map((v) => v.$1).toSet().toList()
            ..add('pos'),
        },
      }),
    );
    await t.pumpWidget(const Resto());
    await t.pumpAndSettle();
    return t.state<StationState>(find.byType(Station));
  }

  testWidgets('Narrow screen can render every route with empty records', (
    t,
  ) async {
    final app = await setup(t);
    for (final name in {...routes.keys, ...localPages, 'Sync'}) {
      app.change(() {
        app.page = name;
        app.records = <RowData>[];
      });
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: name);
      expect(find.byType(ErrorWidget), findsNothing, reason: name);
    }
  });
  for (final name in ['Roles', 'Plans', 'Orders', 'Reports']) {
    testWidgets('$name keeps a separate scroll offset and expansion state', (
      t,
    ) async {
      final app = await setup(t);
      app.change(() {
        app.page = name;
        app.records = <RowData>[
          for (int i = 0; i < 38; i++)
            {
              'id': 'id$i',
              'role': 'team$i',
              'orderNumber': 'ORD$i',
              'orderType': 'takeout',
              'status': 'settled',
              'totalPaise': 3700,
              'paidPaise': 3700,
              'createdAt': '2026-10-21T11:00:00Z',
              'name': 'Plan $i',
              'planCode': 'test$i',
              'features': ['orders', 'pos'],
              '_subscription': {'planCode': 'free'},
            },
        ];
      });
      await t.pumpAndSettle();
      final list = find.byKey(PageStorageKey(name));
      await t.drag(list, const Offset(0, -1450));
      await t.pumpAndSettle();
      await t.drag(list, const Offset(0, 1500));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.byType(ErrorWidget), findsNothing);
      final tiles = find.byType(ExpansionTile);
      expect(tiles, findsWidgets);
      await t.ensureVisible(tiles.first);
      await t.pumpAndSettle();
      await t.tap(tiles.first);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }
}
