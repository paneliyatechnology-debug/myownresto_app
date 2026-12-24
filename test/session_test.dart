import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/main.dart';

void main() {
  testWidgets(
    'Offline save merges the queue patch and outlet change resets drafts',
    (tester) async {
      const user = {
        'id': 's',
        'tenantId': 'hotel',
        'outletId': 'A',
        'role': 'owner',
        'entitlements': ['pos'],
        'permissions': ['create_order', 'settle_bill'],
      };
      const tea = {
        'id': 'tea',
        'name': 'Tea',
        'basePricePaise': 2000,
        'gstRate': 5,
      };
      const initial = {
        'online': false,
        'user': user,
        'menu': [tea],
        'tables': [
          {'id': 'T1'},
        ],
      };
      final saved = <RowData>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (event) async {
        if (event.method == 'save') {
          final payload = jsonDecode(event.arguments);
          saved.add(payload);
          return jsonEncode({
            'pending': 1,
            'online': false,
            'user': user,
            'locked': false,
          });
        }
        return jsonEncode(initial);
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await tester.pumpWidget(const Resto());
      await tester.pumpAndSettle();
      final station = tester.state<StationState>(find.byType(Station));
      addDish(station.cart, tea);
      final saving = station.save('cash');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      await saving;
      expect(station.error, isEmpty);
      expect(saved.single['scope'], 'hotel:A:s');
      expect(saved.single['bill']['total'], 2100);
      expect(station.pending, 1);
      expect(station.cart, isEmpty);
      expect(station.state['menu'], initial['menu']);
      expect(station.state['tables'], initial['tables']);
      addDish(station.cart, tea);
      station.table = {'id': 'T1'};
      station.apply({
        ...initial,
        'user': {...user, 'outletId': 'B'},
      });
      await tester.pumpAndSettle();
      expect(station.table, isNull);
      expect(station.cart, isEmpty);
      expect(station.scope, 'hotel:B:s');
      station.failed(StateError('Long error ' * 300));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
