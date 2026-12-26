import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/main.dart';

void main() {
  testWidgets('Menu preview waits for explicit confirmation', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 790);
    addTearDown(t.view.reset);
    final messenger = t.binding.defaultBinaryMessenger;
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    int writes = 0;
    bool? available;
    messenger.setMockMethodCallHandler(channel, (c) async {
      if (c.method == 'api') {
        final args = jsonDecode(c.arguments);
        if (args['path'] == 'ai/assistant')
          return jsonEncode({
            'answer': 'Disable Dosa?',
            'proposal': {
              'name': 'Dosa',
              'id': 'd',
              'outletId': 'test',
              'isAvailable': false,
            },
          });
        if (args['path'] == 'menu/items/d/availability') {
          available = args["body"]["isAvailable"];
          writes++;
        }
        return '{}';
      }
      return jsonEncode({
        'online': false,
        'user': {
          'id': 'u',
          'role': 'owner',
          'outletId': 'test',
          'permissions': ['create_order', 'edit_menu', 'view_reports'],
          'entitlements': ['ai', 'menu', 'reports', 'pos'],
        },
        'menu': [],
      });
    });
    await t.pumpWidget(const Resto());
    await t.pumpAndSettle();
    final app = t.state<StationState>(find.byType(Station));
    app.open('AI assistant');
    await t.pumpAndSettle();
    for (final label in ['Cancel', 'Disable item']) {
      final future = app.askResto('Disable Dosa');
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(writes, 0);
      await t.tap(find.text(label));
      await t.pumpAndSettle();
      await future;
    }
    expect(writes, 1);
    expect(available, false);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Order draft lets staff edit qty, pick table, create POS order and send KOT', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 790);
    addTearDown(t.view.reset);
    final messenger = t.binding.defaultBinaryMessenger;
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    Map<String, dynamic>? confirmedBody;
    int confirmCalls = 0;

    messenger.setMockMethodCallHandler(channel, (c) async {
      if (c.method == 'api') {
        final args = jsonDecode(c.arguments);
        final path = args['path'];
        if (path == 'ai/assistant') {
          return jsonEncode({
            'intent': 'order',
            'draft': true,
            'answer': 'DRAFT · Main\nDosa × 2',
            'orderDraft': {
              'outletId': 'o-1',
              'estimatedTotalPaise': 21000,
              'items': [
                {
                  'itemId': 'item-1',
                  'name': 'Dosa',
                  'quantity': 2,
                  'unitPricePaise': 10000,
                  'gstRate': 5,
                  'gstMode': 'exclusive',
                },
              ],
            },
          });
        }
        if (path == 'tables/live?view=pos') {
          return jsonEncode({
            'areas': [
              {'id': 'a-1', 'name': 'Hall'},
            ],
            'tables': [
              {
                'id': 'tbl-3',
                'areaId': 'a-1',
                'code': 'T3',
                'name': 'Table 3',
                'capacity': 4,
                'status': 'free',
                'activeOrderId': null,
                'mergedIntoTableId': null,
              },
              {
                'id': 'tbl-5',
                'areaId': 'a-1',
                'code': 'T5',
                'name': 'Table 5',
                'capacity': 4,
                'status': 'running',
                'activeOrderId': 'ord-5',
                'mergedIntoTableId': null,
                'activeOrder': {'id': 'ord-5', 'status': 'kot_sent', 'totalPaise': 15000},
              },
            ],
          });
        }
        if (path == 'ai/orders/confirm') {
          confirmCalls++;
          confirmedBody = Map<String, dynamic>.from(args['body']);
          return jsonEncode({
            'mode': confirmedBody!['expectedOrderId'] == null ? 'created' : 'appended',
            'deduplicated': false,
            'order': {
              'id': 'ord-99',
              'orderNumber': 'ORD-99',
              'status': 'kot_sent',
              'totalPaise': 31500,
              'tableId': confirmedBody!['tableId'],
            },
            'table': {'id': 'tbl-3', 'code': 'T3', 'name': 'Table 3'},
            'kots': [
              {'id': 'k-1', 'kotNumber': 'KOT-99-MAI', 'kitchenStation': 'main', 'status': 'preparing'},
            ],
            'answer': 'Order ORD-99 created for Table T3 and sent to kitchen (KOT-99-MAI).',
          });
        }
        return '{}';
      }
      return jsonEncode({
        'online': true,
        'user': {
          'id': 'u',
          'role': 'owner',
          'outletId': 'o-1',
          'permissions': ['create_order', 'view_reports', 'update_kds'],
          'entitlements': ['ai', 'reports', 'pos', 'tables', 'kds'],
        },
        'menu': [],
        'tables': [],
      });
    });

    await t.pumpWidget(const Resto());
    await t.pumpAndSettle();
    final app = t.state<StationState>(find.byType(Station));
    app.open('AI assistant');
    await t.pumpAndSettle();

    await t.enterText(find.byType(TextField), 'Order 2 Dosa');
    await t.tap(find.byTooltip('Send'));
    await t.pumpAndSettle();

    expect(find.text('ORDER DRAFT'), findsOneWidget);
    expect(find.text('Dosa'), findsOneWidget);
    expect(find.text('Select table'), findsOneWidget);

    await t.tap(find.byTooltip('Increase Dosa'));
    await t.pumpAndSettle();
    expect(find.text('3'), findsOneWidget);
    expect(find.text('₹315.00'), findsWidgets);

    await t.tap(find.text('Select table'));
    await t.pumpAndSettle();
    expect(find.text('T3'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('table:tbl-3')));
    await t.pumpAndSettle();

    expect(find.textContaining('Table T3 · New order'), findsOneWidget);
    final confirmBtn = find.text('Confirm & Send KOT');
    await t.scrollUntilVisible(
      confirmBtn,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.ensureVisible(confirmBtn);
    await t.pumpAndSettle();
    await t.tap(confirmBtn);
    await t.pumpAndSettle();

    expect(confirmCalls, 1);
    expect(confirmedBody!['tableId'], 'tbl-3');
    expect(confirmedBody!['outletId'], 'o-1');
    expect(confirmedBody!['expectedOrderId'], isNull);
    expect(confirmedBody!['items'], [{'itemId': 'item-1', 'quantity': 3}]);
    expect(find.text('Order created & KOT sent'), findsAtLeastNWidgets(1));
    expect(find.text('ORD-99'), findsOneWidget);
    expect(find.text('Table T3'), findsOneWidget);
    expect(find.text('KOT-99-MAI · main'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Order draft sends expectedOrderId for running table and blocks offline', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 790);
    addTearDown(t.view.reset);
    final messenger = t.binding.defaultBinaryMessenger;
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    bool online = false;
    Map<String, dynamic>? confirmedBody;

    messenger.setMockMethodCallHandler(channel, (c) async {
      if (c.method == 'api') {
        final args = jsonDecode(c.arguments);
        if (args['path'] == 'ai/assistant') {
          return jsonEncode({
            'intent': 'order',
            'draft': true,
            'answer': 'DRAFT',
            'orderDraft': {
              'outletId': 'o-1',
              'estimatedTotalPaise': 10500,
              'items': [
                {
                  'itemId': 'item-1',
                  'name': 'Dosa',
                  'quantity': 1,
                  'unitPricePaise': 10000,
                  'gstRate': 5,
                  'gstMode': 'exclusive',
                },
              ],
            },
          });
        }
        if (args['path'] == 'tables/live?view=pos') {
          return jsonEncode({
            'tables': [
              {
                'id': 'tbl-5',
                'code': 'T5',
                'name': 'Table 5',
                'capacity': 4,
                'status': 'running',
                'activeOrderId': 'ord-5',
                'mergedIntoTableId': null,
                'activeOrder': {'id': 'ord-5', 'status': 'kot_sent', 'totalPaise': 15000},
              },
            ],
          });
        }
        if (args['path'] == 'ai/orders/confirm') {
          confirmedBody = Map<String, dynamic>.from(args['body']);
          return jsonEncode({
            'mode': 'appended',
            'deduplicated': false,
            'order': {'id': 'ord-5', 'orderNumber': 'ORD-5', 'status': 'kot_sent', 'totalPaise': 25500, 'tableId': 'tbl-5'},
            'table': {'id': 'tbl-5', 'code': 'T5', 'name': 'Table 5'},
            'kots': [{'id': 'k-2', 'kotNumber': 'KOT-6-MAI', 'kitchenStation': 'main', 'status': 'preparing'}],
            'answer': 'Items added to ORD-5 for Table T5 and sent to kitchen (KOT-6-MAI).',
          });
        }
        return '{}';
      }
      return jsonEncode({
        'online': online,
        'user': {
          'id': 'u',
          'role': 'owner',
          'outletId': 'o-1',
          'permissions': ['create_order', 'view_reports'],
          'entitlements': ['ai', 'reports', 'pos', 'tables'],
        },
        'menu': [],
        'tables': [],
      });
    });

    await t.pumpWidget(const Resto());
    await t.pumpAndSettle();
    final app = t.state<StationState>(find.byType(Station));
    app.open('AI assistant');
    await t.pumpAndSettle();

    await t.enterText(find.byType(TextField), 'Order 1 Dosa');
    await t.tap(find.byTooltip('Send'));
    await t.pumpAndSettle();

    expect(find.text('Reconnect to select a table and send KOT.'), findsOneWidget);

    online = true;
    app.change(() => app.state['online'] = true);
    await t.pumpAndSettle();

    await t.tap(find.text('Select table'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('table:tbl-5')));
    await t.pumpAndSettle();
    final btn = find.text('Add to table & Send KOT');
    await t.ensureVisible(btn);
    await t.tap(btn);
    await t.pumpAndSettle();

    expect(confirmedBody!['expectedOrderId'], 'ord-5');
    expect(find.text('Added to running order & KOT sent'), findsAtLeastNWidgets(1));
    expect(find.text('KOT-6-MAI · main'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Order draft auto-preselects suggestedTableId from natural AI response', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 790);
    addTearDown(t.view.reset);
    final messenger = t.binding.defaultBinaryMessenger;
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    Map<String, dynamic>? confirmedBody;

    messenger.setMockMethodCallHandler(channel, (c) async {
      if (c.method == 'api') {
        final args = jsonDecode(c.arguments);
        final path = args['path'];
        if (path == 'ai/assistant') {
          return jsonEncode({
            'intent': 'order',
            'provider': 'gemini',
            'toolsUsed': ['search_menu', 'create_order_draft'],
            'draft': true,
            'answer': 'T3 mate draft ready che. Confirm & Send KOT par tap karo.',
            'orderDraft': {
              'outletId': 'o-1',
              'suggestedTableId': 'tbl-3',
              'suggestedTableCode': 'T3',
              'estimatedTotalPaise': 21000,
              'items': [
                {
                  'itemId': 'item-1',
                  'name': 'Masala Dosa',
                  'quantity': 2,
                  'unitPricePaise': 10000,
                  'gstRate': 5,
                  'gstMode': 'exclusive',
                },
              ],
            },
          });
        }
        if (path == 'tables/live?view=pos') {
          return jsonEncode({
            'tables': [
              {
                'id': 'tbl-3',
                'code': 'T3',
                'name': 'Table 3',
                'capacity': 4,
                'status': 'free',
                'activeOrderId': null,
                'mergedIntoTableId': null,
              },
            ],
          });
        }
        if (path == 'ai/orders/confirm') {
          confirmedBody = Map<String, dynamic>.from(args['body']);
          return jsonEncode({
            'mode': 'created',
            'deduplicated': false,
            'order': {'id': 'ord-1', 'orderNumber': 'ORD-1', 'status': 'kot_sent', 'totalPaise': 21000, 'tableId': 'tbl-3'},
            'table': {'id': 'tbl-3', 'code': 'T3', 'name': 'Table 3'},
            'kots': [{'id': 'k-1', 'kotNumber': 'KOT-1-SOU', 'kitchenStation': 'south', 'status': 'preparing'}],
            'answer': 'Order ORD-1 created for Table T3 and sent to kitchen (KOT-1-SOU).',
          });
        }
        return '{}';
      }
      return jsonEncode({
        'online': true,
        'user': {
          'id': 'u',
          'role': 'owner',
          'outletId': 'o-1',
          'permissions': ['create_order', 'view_reports', 'update_kds'],
          'entitlements': ['ai', 'reports', 'pos', 'tables', 'kds'],
        },
        'menu': [],
        'tables': [],
      });
    });

    await t.pumpWidget(const Resto());
    await t.pumpAndSettle();
    final app = t.state<StationState>(find.byType(Station));
    app.open('AI assistant');
    await t.pumpAndSettle();

    await t.enterText(find.byType(TextField), 'T3 par 2 masala dosa mokli do');
    await t.tap(find.byTooltip('Send'));
    await t.pumpAndSettle();

    expect(find.text('Gemini AI · Current outlet'), findsOneWidget);
    expect(find.textContaining('Table T3 · New order'), findsOneWidget);
    await t.scrollUntilVisible(
      find.textContaining('Checked live: menu, order draft'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Checked live: menu, order draft'), findsOneWidget);

    final confirmBtn = find.text('Confirm & Send KOT');
    await t.scrollUntilVisible(
      confirmBtn,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.ensureVisible(confirmBtn);
    await t.pumpAndSettle();
    await t.tap(confirmBtn);
    await t.pumpAndSettle();

    expect(confirmedBody!['tableId'], 'tbl-3');
    expect(find.text('ORD-1'), findsOneWidget);
    expect(find.text('KOT-1-SOU · south'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Chat history sheet shows 30-day policy and loads past conversation', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 790);
    addTearDown(t.view.reset);
    final messenger = t.binding.defaultBinaryMessenger;
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    String? sentConvId;

    messenger.setMockMethodCallHandler(channel, (c) async {
      if (c.method == 'api') {
        final args = jsonDecode(c.arguments);
        final path = args['path'];
        if (path == 'ai/conversations') {
          return jsonEncode({
            'retentionDays': 30,
            'retentionNotice': 'Chat history is automatically compressed and retained for 30 days (1 month).',
            'conversations': [
              {
                'id': 'conv-1',
                'title': 'Sales check yesterday',
                'messageCount': 2,
                'compressed': true,
                'createdAt': DateTime.now().toIso8601String(),
                'updatedAt': DateTime.now().toIso8601String(),
                'expiresAt': DateTime.now().add(const Duration(days: 28)).toIso8601String(),
              },
            ],
          });
        }
        if (path == 'ai/conversations/conv-1') {
          return jsonEncode({
            'retentionDays': 30,
            'retentionNotice': 'Chat history is automatically compressed and retained for 30 days (1 month).',
            'conversation': {
              'id': 'conv-1',
              'title': 'Sales check yesterday',
              'createdAt': DateTime.now().toIso8601String(),
              'updatedAt': DateTime.now().toIso8601String(),
              'expiresAt': DateTime.now().add(const Duration(days: 28)).toIso8601String(),
            },
            'messages': [
              {'id': 'm1', 'role': 'user', 'content': 'Yesterday sales?', 'compressed': false, 'metadata': {}},
              {'id': 'm2', 'role': 'assistant', 'content': 'Yesterday gross sales were ₹4,200.00.', 'compressed': true, 'metadata': {'provider': 'gemini'}},
            ],
          });
        }
        if (path == 'ai/assistant') {
          sentConvId = args['body']['conversationId'];
          return jsonEncode({
            'provider': 'gemini',
            'conversationId': 'conv-1',
            'answer': 'Average bill was ₹350.00.',
          });
        }
        return '{}';
      }
      return jsonEncode({
        'online': true,
        'user': {
          'id': 'u',
          'role': 'owner',
          'outletId': 'o-1',
          'permissions': ['create_order', 'view_reports'],
          'entitlements': ['ai', 'reports', 'pos'],
        },
        'menu': [],
        'tables': [],
      });
    });

    await t.pumpWidget(const Resto());
    await t.pumpAndSettle();
    final app = t.state<StationState>(find.byType(Station));
    app.open('AI assistant');
    await t.pumpAndSettle();

    expect(find.textContaining('30-Day Retention Policy'), findsOneWidget);
    await t.tap(find.byTooltip('Chat history'));
    await t.pumpAndSettle();

    expect(find.text('Sales check yesterday'), findsOneWidget);
    expect(find.text('Compressed'), findsOneWidget);
    expect(find.textContaining('28d left'), findsOneWidget);

    await t.tap(find.text('Sales check yesterday'));
    await t.pumpAndSettle();

    expect(find.text('Yesterday sales?'), findsOneWidget);
    expect(find.text('Yesterday gross sales were ₹4,200.00.'), findsOneWidget);

    await t.enterText(find.byType(TextField), 'Average bill?');
    await t.tap(find.byTooltip('Send'));
    await t.pumpAndSettle();

    expect(sentConvId, 'conv-1');
    expect(find.text('Average bill was ₹350.00.'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
}
