import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/main.dart';

void main() {
  testWidgets(
    'closed app opens a notification on top of waiter billing without KDS permission',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 568);
      addTearDown(t.view.reset);
      const id = 'aaaa0000-0000-0000-0000-000000000001';
      final reads = <String>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        c,
      ) async {
        if (c.method == 'consumeTicket') {
          expect(jsonDecode(c.arguments)['scope'], 'tenant:main:waiter');
          return jsonEncode({'id': id});
        }
        if (c.method == 'api') {
          final path = jsonDecode(c.arguments)['path'] as String;
          if (path.startsWith('waiter/')) {
            reads.add(path);
            return jsonEncode({
              'id': id,
              'kotNumber': 'KOT-123',
              'tableCode': 'T9',
              'orderNumber': 'TEST',
              'kitchenStation': 'main',
              'status': 'ready',
              'items': [
                {'itemName': 'Mineral Water', 'quantity': 1},
              ],
            });
          }
          return '[]';
        }
        if (c.method == 'history') return '[]';
        if (c.method != 'state') return '{}';
        return jsonEncode({
          'online': false,
          'user': {
            'id': 'waiter',
            'tenantId': 'tenant',
            'outletId': 'main',
            'role': 'waiter',
            'name': 'Waiter',
            'permissions': ['create_order'],
            'entitlements': ['pos'],
          },
        });
      });
      await t.pumpWidget(const Resto());
      await t.pumpAndSettle();
      expect(reads, ['waiter/tickets/$id']);
      expect(find.text('T9 · KOT-123'), findsOneWidget);
      expect(find.text('Mark served'), findsOneWidget);
      await t.tap(find.text('Close'));
      await t.pumpAndSettle();
      expect(find.byType(ReadyTicketSheet), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets('ready notification serves just the selected ticket once', (
    tester,
  ) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      final data = jsonDecode(call.arguments);
      calls.add('${data["method"]} ${data["path"]}');
      return jsonEncode({
        'id': 'abc',
        'tableCode': 'T4',
        'kotNumber': 'KOT-123',
        'orderNumber': 'ORD-456',
        'kitchenStation': 'main',
        'items': [
          {'quantity': 1, 'itemName': 'Tea'},
        ],
        'status': calls.length == 1 ? 'ready' : 'served',
      });
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ReadyTicketSheet(
            client: PosClient('tenant:outlet:waiter'),
            id: 'abc',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('T4 · KOT-123'), findsOneWidget);
    expect(find.text('Tea'), findsOneWidget);
    await tester.tap(find.text('Mark served'));
    await tester.pumpAndSettle();
    expect(find.text('Already served'), findsOneWidget);
    expect(calls, [
      'GET waiter/tickets/abc',
      'PATCH waiter/tickets/abc/served',
    ]);
  });
}
