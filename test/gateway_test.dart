import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/main.dart';

void main() {
  test(
    'owner needs outlet settings, other roles cannot manage credentials',
    () {
      final u = <String, dynamic>{
        'id': 'user',
        'role': 'owner',
        'permissions': ['manage_devices', 'manage_staff', 'owner_only'],
        'entitlements': ['settings'],
      };
      expect(mayOpen(u, gatewayPage), true);
      for (final role in ['manager', 'cashier', 'waiter', 'kitchen']) {
        expect(mayOpen({...u, 'role': role}, gatewayPage), false);
      }
      expect(mayOpen({...u, 'entitlements': []}, gatewayPage), false);
    },
  );
  testWidgets(
    'secrets hidden, mismatched key rejected and fields reset when changing mode',
    (t) async {
      await t.pumpWidget(
        const MaterialApp(home: Scaffold(body: GatewayForm(live: false))),
      );
      final fields = find.byType(TextFormField);
      expect(
        t
            .widgetList<EditableText>(find.byType(EditableText))
            .where((e) => e.obscureText)
            .length,
        2,
      );
      await t.enterText(fields.at(0), 'rzp_live_sample');
      await t.enterText(fields.at(1), 'dummy-key');
      await t.enterText(fields.at(2), 'dummy-hook');
      await t.tap(find.text('Verify & save'));
      await t.pumpAndSettle();
      expect(find.text('Enter a matching key ID'), findsOneWidget);
      await t.tap(find.text('Live'));
      await t.pumpAndSettle();
      expect(
        t
            .widgetList<EditableText>(find.byType(EditableText))
            .every((e) => e.controller.text.isEmpty),
        true,
      );
    },
  );
  testWidgets(
    'owner verifies and enables outlet account without returning secrets',
    (t) async {
      bool enabled = false;
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        c,
      ) async {
        if (c.method != 'api')
          return jsonEncode({
            'user': {
              'id': 'u',
              'role': 'owner',
              'entitlements': ['settings'],
              'permissions': [],
            },
            'online': true,
          });
        final p = jsonDecode(c.arguments);
        if (p['path'] == '$gatewayPath/enabled') enabled = p['body']['enabled'];
        return jsonEncode({
          'configured': true,
          'enabled': enabled,
          'mode': 'test',
          'keyId': 'rzp_test_example',
          'lastVerifiedAt': '2026-12-23T12:30:00Z',
        });
      });
      await t.pumpWidget(const Resto());
      await t.pumpAndSettle();
      t.state<StationState>(find.byType(Station)).open(gatewayPage);
      await t.pumpAndSettle();
      expect(find.textContaining('rzp_test_example'), findsNothing);
      await t.tap(find.text('Test connection'));
      await t.pumpAndSettle();
      await t.tap(find.text('Enable online payments'));
      await t.pumpAndSettle();
      await t.tap(find.text('Confirm'));
      await t.pumpAndSettle();
      expect(enabled, true);
      expect(find.text('Disable online payments'), findsOneWidget);
    },
  );
}
