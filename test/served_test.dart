import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/main.dart';

void main() {
  testWidgets(
    'Scrolling long served tickets keeps print actions and recall usable',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(432, 964);
      addTearDown(t.view.reset);
      final calls = <String>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        c,
      ) async {
        if (c.method != 'api')
          return jsonEncode({
            'online': true,
            'user': {
              'id': 'chef',
              'role': 'owner',
              'entitlements': ['kds'],
            },
          });
        final path = jsonDecode(c.arguments)['path'] as String;
        calls.add(path);
        if (path != 'kds/kots') return '{}';
        return jsonEncode([
          for (var i = 0; i < 15; i++)
            {
              'id': 'k$i',
              'kotNumber': 'KOT-$i',
              'kitchenStation': 'main',
              'orderType': 'takeout',
              'status': 'served',
              'items': [
                for (final name in [
                  'Paneer Tikka',
                  'Veg Spring Rolls',
                  'Chilli Paneer',
                  'French Fries',
                  'Dal Tadka',
                  'Roasted Papad',
                ])
                  {'itemName': name, 'quantity': 2, 'struckOff': false},
              ],
            },
        ]);
      });
      await t.pumpWidget(const Resto());
      await t.pumpAndSettle();
      expect(find.textContaining('Roasted Papad'), findsWidgets);
      final list = find.byKey(const PageStorageKey('Kitchen'));
      await t.drag(list, const Offset(0, -540));
      await t.pumpAndSettle();
      expect(find.byType(ErrorWidget), findsNothing);
      final print = find.byTooltip('Ticket printing').hitTestable().first;
      await t.tap(print);
      await t.pumpAndSettle();
      expect(find.text('Print KOT'), findsOneWidget);
      expect(find.text('Queue reprint'), findsOneWidget);
      await t.tapAt(const Offset(10, 10));
      await t.pumpAndSettle();
      expect(calls, ['kds/kots']);
      final recall = find.text('Recall').hitTestable().first;
      await t.tap(recall);
      await t.pumpAndSettle();
      expect(calls.where((path) => path.endsWith('/recall')).length, 1);
      expect(t.takeException(), isNull);
    },
  );
}
