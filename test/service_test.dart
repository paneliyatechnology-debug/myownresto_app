import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/main.dart';

void main() {
  test('Charges are added once before final rounding', () {
    final totals = BillTotals.from([
      {'quantity': 1, 'unitPricePaise': 10000, 'inclusive': false, 'rate': 5},
    ], charge: 1250);
    expect(totals.gst, 500);
    expect(totals.payable, 11800);
    expect(totals.rounding, 50);
  });

  for (final size in const [Size(320, 568), Size(390, 844), Size(1024, 768)]) {
    testWidgets('Dine-in, takeaway, delivery and offline charge $size', (
      t,
    ) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      addTearDown(t.view.reset);
      final saved = <RowData>[];
      final data = {
        'online': false,
        'user': {
          'id': 'staff',
          'role': 'owner',
          'permissions': ['create_order', 'settle_bill'],
          'entitlements': ['pos', 'tables'],
        },
        'menu': [
          {'id': 'dish', 'name': 'Tea', 'basePricePaise': 10000, 'gstRate': 5},
        ],
        'tables': [
          for (final id in ['T1', 'T2', 'T3'])
            {
              'id': id,
              'code': id,
              'capacity': 4,
              'status': id == 'T3' ? 'reserved' : 'free',
            },
        ],
      };
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        if (call.method == 'save') {
          saved.add(jsonDecode(call.arguments)['bill']);
          return jsonEncode({'pending': 1, 'online': false});
        }
        return jsonEncode(data);
      });
      await t.pumpWidget(const Resto());
      await t.pumpAndSettle();
      final app = t.state<StationState>(find.byType(Station));
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }

      Finder by(String id) => find.byKey(ValueKey(id));
      await tap(by('service:dine_in'));
      expect(t.widget<InkWell>(by('table:T3')).onTap, isNull);
      await tap(by('table:T1'));
      expect(app.table?['id'], 'T1');
      await tap(by('service:dine_in'));
      await tap(by('table:T2'));
      expect(app.table?['id'], 'T2');
      await tap(by('service:takeout'));
      await tap(find.text('₹20'));
      await tap(find.text('Apply charge'));
      expect(app.mode, 'takeout');
      expect(app.table, isNull);
      await tap(find.text('Tea').first);
      expect(app.billTotals.payable, 12500);
      await tap(by('service:delivery'));
      await tap(find.text('No charge'));
      await tap(find.text('Cancel'));
      expect(app.mode, 'takeout');
      expect(app.orderFee, 2000);
      await tap(by('service:delivery'));
      await tap(find.text('No charge'));
      await tap(find.text('Confirm'));
      expect(app.mode, 'delivery');
      expect(app.orderFee, 0);
      await tap(find.text('Review bill'));
      await tap(find.text('Add delivery charge'));
      await t.enterText(find.byType(TextField).last, '-1');
      await tap(find.text('Apply charge'));
      expect(find.text('Apply charge'), findsOneWidget);
      await t.enterText(find.byType(TextField).last, '12.50');
      await tap(find.text('Apply charge'));
      expect(app.orderFee, 1250);
      await tap(find.text('Settle bill'));
      await tap(find.text('Cash'));
      await tap(find.text('Confirm'));
      expect(saved.single['total'], 11800);
      expect(saved.single['orderType'], 'delivery');
      expect(saved.single.containsKey('tableId'), false);
      expect(saved.single['deliveryChargePaise'], 1250);
      expect(app.orderFee, 0);
      expect(app.cart, isEmpty);
    });
  }
  testWidgets(
    'Live floor uses one light read, sends additions to the chosen order only',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);
      final calls = <String>[];
      final data = {
        'online': true,
        'user': {
          'id': 'waiter',
          'role': 'waiter',
          'permissions': ['create_order'],
          'entitlements': ['pos', 'tables'],
          'settingsOverrides': {'enableDelivery': false},
        },
        'menu': [
          {'id': 'dish', 'name': 'Chai', 'basePricePaise': 2000, 'gstRate': 5},
        ],
      };
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        if (call.method == 'api') {
          final path = jsonDecode(call.arguments)['path'] as String;
          calls.add(path);
          if (path == 'tables/live?view=pos')
            return jsonEncode({
              'areas': [
                {'id': 'a', 'name': 'Patio'},
              ],
              'tables': [
                {
                  'id': 't1',
                  'areaId': 'a',
                  'code': 'T1',
                  'status': 'occupied',
                  'activeOrderId': 'running',
                  'activeOrder': {'status': 'kot_sent', 'totalPaise': 12600},
                },
                {
                  'id': 't2',
                  'code': 'T2',
                  'status': 'occupied',
                  'activeOrderId': 'done',
                  'activeOrder': {'status': 'billed'},
                },
                {
                  'id': 't3',
                  'code': 'T3',
                  'status': 'free',
                  'mergedIntoTableId': 't1',
                },
              ],
            });
          return '{}';
        }
        if (call.method == 'save')
          fail('A running table may not create another order');
        return jsonEncode(data);
      });
      await t.pumpWidget(const Resto());
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('service:delivery')), findsNothing);
      await t.tap(find.byKey(const ValueKey('service:dine_in')));
      await t.pumpAndSettle();
      expect(find.text('Patio'), findsOneWidget);
      for (final id in ['t2', 't3']) {
        expect(
          t.widget<InkWell>(find.byKey(ValueKey('table:$id'))).onTap,
          isNull,
        );
      }
      await t.tap(find.byKey(const ValueKey('table:t1')));
      await t.pumpAndSettle();
      await t.tap(find.text('Chai'));
      await t.pumpAndSettle();
      await t.tap(find.text('Review bill'));
      await t.pumpAndSettle();
      expect(find.text('Settle bill'), findsNothing);
      await t.tap(find.text('Send KOT'));
      await t.pumpAndSettle();
      await t.tap(find.text('Confirm'));
      await t.pumpAndSettle();
      expect(calls.first, 'tables/live?view=pos');
      expect(calls.where((path) => path.endsWith('view=pos')).length, 1);
      expect(
        calls,
        containsAllInOrder(['orders/running/items/add', 'orders/running/kot']),
      );
      expect(t.takeException(), isNull);
    },
  );
}
