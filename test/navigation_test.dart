import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/main.dart';

void main() {
  Future<StationState> start(WidgetTester t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 740);
    addTearDown(t.view.reset);
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      c,
    ) async {
      if (c.method == 'api') {
        final path = jsonDecode(c.arguments)['path'] as String;
        if (path.startsWith('saas/') || path.contains('kiosk')) return '{}';
        return '[]';
      }
      if (c.method == 'history') return '[]';
      if (['paper', 'kiosk'].contains(c.method)) return '{}';
      return jsonEncode({
        'online': false,
        'user': {
          'id': 'qa',
          'role': 'owner',
          'name': 'Test',
          'permissions': ['create_order', 'settle_bill', 'view_reports'],
          'entitlements': routes.values.map((r) => r.$1).toSet().toList()
            ..add('pos'),
        },
      });
    });
    await t.pumpWidget(const Resto());
    await t.pumpAndSettle();
    final app = t.state<StationState>(find.byType(Station));
    await t.tap(find.text('More'));
    await t.pumpAndSettle();
    expect(app.page, 'Apps');
    return app;
  }

  testWidgets(
    'System and header Back return one step, preserving directory search',
    (t) async {
      final app = await start(t);
      await t.enterText(find.byType(TextField), 'Settings');
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('module:Settings')));
      await t.pumpAndSettle();
      app.open('Sync');
      await t.pumpAndSettle();
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(app.page, 'Settings');
      await t.tap(find.byTooltip('Back'));
      await t.pumpAndSettle();
      expect(app.page, 'Apps');
      expect(app.filter, 'Settings');
      expect(
        t.widget<EditableText>(find.byType(EditableText)).controller.text,
        'Settings',
      );
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(app.page, 'Billing');
      expect(find.byTooltip('Back'), findsNothing);
    },
  );
  testWidgets('All eligible More rows open their own page and return to More', (
    t,
  ) async {
    final app = await start(t);
    for (final name in {...routes.keys, 'Settings', 'Sync'}) {
      if (!app.business.allowsRoute(name) || !mayOpen(app.user, name)) continue;
      await t.enterText(find.byType(TextField), name);
      await t.pumpAndSettle();
      final row = find.byKey(ValueKey('module:$name'));
      expect(row, findsOneWidget, reason: name);
      await t.ensureVisible(row);
      await t.pumpAndSettle();
      await t.tap(row);
      await t.pumpAndSettle();
      expect(app.page, name);
      expect(app.error, isEmpty, reason: name);
      expect(t.takeException(), isNull, reason: name);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(app.page, 'Apps', reason: name);
    }
  });
  testWidgets('Directory handles short and wide displays and revoked access', (
    t,
  ) async {
    final app = await start(t);
    for (final size in const [
      Size(320, 568),
      Size(740, 360),
      Size(768, 1024),
      Size(1280, 800),
    ]) {
      t.view.physicalSize = size;
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Inventory'));
      await t.pumpAndSettle();
      await t.tap(find.text('Inventory'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('module:Ingredients')));
      await t.pumpAndSettle();
      expect(app.page, 'Ingredients');
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(app.appGroup, 'Inventory');
      expect(t.takeException(), isNull);
    }
    app.open('Ingredients');
    await t.pumpAndSettle();
    app.open('Settings');
    await t.pumpAndSettle();
    app.apply({
      ...app.state,
      'user': {
        ...app.user,
        'role': 'waiter',
        'entitlements': ['pos'],
        'permissions': ['create_order'],
      },
    });
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(app.page, 'Apps');
    expect(find.byKey(const ValueKey('module:Ingredients')), findsNothing);
    expect(find.byKey(const ValueKey('module:Staff')), findsNothing);
  });
}
