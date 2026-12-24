import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/main.dart';

import 'dart:convert';
import 'dart:io';

import 'package:excel/excel.dart';

void main() {
  test('Each route requires its licence and an eligible task', () {
    for (final e in routes.entries) {
      final f = e.value.$1;
      final u = <String, dynamic>{
        'id': 'x',
        'role': 'owner',
        'entitlements': [f],
      };
      expect(mayOpen(u, e.key), true, reason: e.key);
      u['role'] = 'waiter';
      u['permissions'] = [];
      expect(mayOpen(u, e.key), false, reason: e.key);
      u['permissions'] = [
        ...e.value.$2.split(' '),
        'view_reports',
        'manage_outlets',
      ];
      expect(
        mayOpen(u, e.key),
        f != 'subscription' && e.key != gatewayPage,
        reason: e.key,
      );
      u['entitlements'] = [];
      expect(mayOpen(u, e.key), false, reason: e.key);
    }
    expect(mayOpen({}, 'Sync'), false);
  });
  test('Sales total excludes tests and voids', () {
    final grid = reportGrid([
      for (final status in ['settled', 'void', 'test'])
        {
          'status': status,
          'orderNumber': 'A',
          'totalPaise': 10125,
          'paymentMode': status == 'test' ? 'test' : 'live',
        },
    ]);
    expect(grid.last[6], 101.25);
  });
  test(
    'Nested entries preserve amounts without exposing technical credentials',
    () {
      final fields = fieldsOf({
        'lines': [
          {'account': 'Cash', 'creditPaise': 553, 'token': 'a', 'pin': '1'},
        ],
      }).toList();
      expect(fields.length, 2);
      expect(fields.last.value, '₹5.53');
      expect(paise('300.25'), 30025);
      expect(() => paise('0.005'), throwsFormatException);
    },
  );
  testWidgets('Export valid PDF and readable numeric Excel cells', (t) async {
    await t.runAsync(() async {
      final grid = reportGrid([
        {'orderNumber': 'QA-01', 'totalPaise': 12000},
      ]);
      final pdf = await document('Orders', grid, true);
      expect(ascii.decode(pdf.take(4).toList()), '%PDF');
      final sheet = Excel.decodeBytes(await document('Orders', grid, false))
          .tables
          .values
          .first;
      expect(num.parse(sheet.rows[1][6]!.value.toString()), 120);
    });
  });
  final fixture = Platform.environment['QA_RESPONSES'];
  if (fixture != null)
    testWidgets('Render every module with isolated server responses', (
      t,
    ) async {
      final data = jsonDecode(File(fixture).readAsStringSync());
      final state = {'user': data['access'], 'online': true};
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        c,
      ) async {
        final path = jsonDecode(c.arguments)['path'];
        if (c.method == 'api') {
          if (data[path] == null) throw StateError('Unexpected $path');
          return jsonEncode(data[path]);
        }
        return jsonEncode(state);
      });
      await t.pumpWidget(const Resto());
      await t.pumpAndSettle();
      final app = t.state<StationState>(find.byType(Station));
      for (final name in routes.keys) {
        app.open(name);
        await t.pumpAndSettle();
        expect(app.page, name);
        expect(app.error, isEmpty, reason: name);
        expect(app.records, isNotNull, reason: name);
        expect(t.takeException(), isNull, reason: name);
      }
    });
  if (fixture != null)
    for (final role in ['manager', 'waiter', 'cashier', 'kitchen']) {
      testWidgets('$role menu, allowed screens and forbidden navigation', (
        t,
      ) async {
        final data = jsonDecode(File(fixture).readAsStringSync());
        final matrix = rows(data['permissions/matrix'])
            .firstWhere((r) => r['role'] == role);
        final user = <String, dynamic>{...data['access'], ...matrix};
        final state = {
          'user': user,
          'online': true,
          'origin': 'https://example.org',
        };
        t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
          c,
        ) async {
          final p = jsonDecode(c.arguments)['path'];
          if (c.method == 'api') {
            if (!data.containsKey(p)) throw StateError('Unexpected $p');
            return jsonEncode(data[p]);
          }
          return jsonEncode(state);
        });
        await t.pumpWidget(const Resto());
        await t.pumpAndSettle();
        final app = t.state<StationState>(find.byType(Station));
        expect(app.page, role == 'kitchen' ? 'Kitchen' : 'Billing');
        for (final name in routes.keys) {
          app.open('Apps');
          app.open(name);
          await t.pumpAndSettle();
          if (mayOpen(user, name)) {
            expect(app.page, name);
            expect(app.error, isEmpty, reason: '$role $name');
            expect(app.records, isNotNull);
          } else {
            expect(app.page, 'Apps', reason: '$role $name');
          }
          expect(t.takeException(), isNull, reason: name);
        }
        expect(mayOpen(user, 'Payments'), false);
        if (role != 'manager') {
          for (final name in [
            'Roles',
            'Staff',
            'Reports',
            'Ingredients',
            'Journals',
          ]) {
            expect(mayOpen(user, name), false);
          }
        }
      });
    }
}
