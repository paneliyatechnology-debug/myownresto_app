import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/main.dart';

void main() {
  test(
    'A menu or outlet restriction wins over price and happy hour settings',
    () {
      final now = DateTime(2026, 12, 21, 12);
      for (final base in [true, false]) {
        for (final outlet in [true, false]) {
          final item = <String, dynamic>{
            'isAvailable': base,
            'outletOverride': {'isAvailable': outlet, 'pricePaise': 9900},
            'happyHourRules': [
              {
                'isActive': true,
                'daysOfWeek': '1',
                'startTime': '11:00',
                'endTime': '13:00',
                'promoPricePaise': 8900,
              },
            ],
          };
          final dish = effectiveDish(item, now);
          expect(dish['isAvailable'], base && outlet);
          expect(price(dish), 8900);
          for (final mode in ['dine_in', 'takeout', 'delivery']) {
            expect(sellable(item, mode), base && outlet);
          }
        }
      }
      expect(
        sellable({'isAvailable': true, 'takeawayAvailable': false}, 'takeout'),
        false,
      );
    },
  );
  testWidgets(
    'Menu switch updates Billing and survives sync without extra catalogue reads',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);
      final item = <String, dynamic>{
        'id': 'chai',
        'name': 'Chai',
        'basePricePaise': 1500,
        'isAvailable': true,
        'outletOverride': {'pricePaise': 1800, 'isAvailable': true},
        'gstRate': 5,
      };
      final calls = <String>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        c,
      ) async {
        final args = jsonDecode(c.arguments);
        if (c.method == 'api') {
          calls.add(args['path']);
          if (args['path'] == 'menu/items') return jsonEncode([item]);
          if (args['path'] == 'menu/items/bulk') {
            item['isAvailable'] = args['body']['action'] == 'enable';
            return '{"affected":1}';
          }
          expect(args['path'], 'menu/items/chai/availability');
          expect(args['method'], 'PATCH');
          item['isAvailable'] = args['body']['isAvailable'];
          return jsonEncode({'id': 'chai', 'isAvailable': item['isAvailable']});
        }
        if (c.method == 'catalog') fail('Unexpected menu refresh');
        return jsonEncode({
          'online': false,
          'menu': [item],
          'user': {
            'id': 'qa',
            'role': 'owner',
            'entitlements': ['pos', 'menu'],
            'permissions': ['create_order', 'edit_menu'],
          },
        });
      });
      await t.pumpWidget(const Resto());
      await t.pumpAndSettle();
      final app = t.state<StationState>(find.byType(Station));
      expect(find.text('Chai'), findsOneWidget);
      app.open('Menu');
      await t.pumpAndSettle();
      final toggle = find.byType(SwitchListTile);
      await t.ensureVisible(toggle);
      await t.tap(toggle);
      await t.pumpAndSettle();
      expect(t.widget<SwitchListTile>(toggle).value, false);
      expect(calls, ['menu/items', 'menu/items/chai/availability']);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(app.page, 'Billing');
      expect(find.text('Chai'), findsNothing);
      await app.sync();
      await t.pumpAndSettle();
      expect(find.text('Chai'), findsNothing);
      for (final operation in ['enable', 'disable']) {
        app.open('Menu');
        await t.pumpAndSettle();
        await app.mutate('menu/items/bulk', {
          'itemIds': ['chai'],
          'action': operation,
        });
        app.goBack();
        await t.pumpAndSettle();
        expect(
          find.text('Chai'),
          operation == 'enable' ? findsOneWidget : findsNothing,
        );
      }
      expect(t.takeException(), isNull);
    },
  );
}
