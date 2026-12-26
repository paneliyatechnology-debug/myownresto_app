import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/main.dart';

void main() {
  test('Reservation window and online check-in guard', () {
    final t = DateTime.utc(2026, 1, 1, 12);
    final guest = {
      'tableCode': 'T3',
      'status': 'confirmed',
      'reservedAt': t.toIso8601String(),
      'expectedDurationMinutes': 45,
    };
    expect(deskSeat(guest, t), isTrue);
    expect(deskSeat(guest, t.subtract(const Duration(seconds: 1))), isFalse);
    expect(deskSeat(guest, t.add(const Duration(minutes: 45))), isFalse);
    expect(deskSeat({...guest, 'online': true}, t), isFalse);
    expect(deskStamp(t), '2026-01-01 17:30 IST');
    expect(
      deskAccept({
        'scheduledAt': t.toIso8601String(),
        'partySize': 2,
      }, t.subtract(const Duration(minutes: 1))),
      isFalse,
    );
  });
  test('No repeat, gateway or scheduled cash confirmation', () {
    final order = {
      'onlineStatus': 'pending',
      'paymentMethod': 'cash_at_outlet',
      'paymentStatus': 'pending',
    };
    expect(deskCash(order), isTrue);
    expect(deskCash({...order, 'paymentStatus': 'confirmed'}), isFalse);
    expect(deskCash({...order, 'paymentMethod': 'online_gateway'}), isFalse);
    expect(deskCash({...order, 'scheduledAt': '2027-01-08'}), isFalse);
    expect(deskSvg('https://example.org/qr/1'), contains('<path'));
  });
  for (final width in [360, 800]) {
    testWidgets('Service desk at $width', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(width.toDouble(), 1100);
      addTearDown(t.view.reset);
      final paths = <String>[];
      final messenger = t.binding.defaultBinaryMessenger;
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      messenger.setMockMethodCallHandler(channel, (c) async {
        if (c.method == 'api') {
          final path = jsonDecode(c.arguments)['path'];
          paths.add(path);
          if (path.startsWith('waitlist/board'))
            return jsonEncode({
              'queue': [
                {
                  'guestName': 'Ravi',
                  'status': 'waiting',
                  'partySize': 2,
                  'id': 'abc',
                  'phone': '9000000000',
                },
              ],
              'bookings': [],
            });
          if (path == 'qr-codes')
            return jsonEncode([
              {
                'id': '1',
                'label': 'Terrace',
                'qrType': 'takeaway',
                'qrToken': 'qa',
                'status': 'active',
              },
            ]);
          if (path == 'online-menu/settings')
            return jsonEncode({
              'displayName': 'QA Cafe',
              'brandColor': '#102030',
              'estimatedPrepMinutes': 15,
              'outletSlug': 'qa',
            });
          return jsonEncode([
            {
              'id': 'a',
              'orderNumber': 'ONL-20',
              'customerName': 'Test',
              'paymentMethod': 'cash_at_outlet',
              'paymentStatus': 'pending',
              'orderType': 'dine_in',
              'onlineStatus': 'pending',
              'source': 'qr_menu',
              'totalPaise': 20000,
              'itemsSnapshot': [
                {
                  'itemName': 'Test dish',
                  'quantity': 2,
                  'addons': [
                    {'name': 'Mint'},
                  ],
                },
              ],
            },
          ]);
        }
        return jsonEncode({
          'online': false,
          'origin': 'https://example.org',
          'user': {
            'id': 'qa',
            'outletId': 'o',
            'role': 'owner',
            'permissions': [
              'create_order',
              'manage_bookings',
              'edit_menu',
              'settle_bill',
            ],
            'entitlements': ['pos', 'online_orders', 'bookings'],
          },
          'menu': [],
        });
      });
      await t.pumpWidget(const Resto());
      await t.pumpAndSettle();
      final app = t.state<StationState>(find.byType(Station));
      app.open('Online orders');
      await t.pumpAndSettle();
      expect(find.textContaining('Test dish'), findsOneWidget);
      expect(find.text('+ Mint'), findsOneWidget);
      expect(find.text('Confirm cash'), findsOneWidget);
      Future<void> tap(String label) async {
        final f = find.text(label).first;
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap('Confirm cash');
      await tap('Cancel');
      expect(paths, isNot(contains('online-orders/a/confirm-payment')));
      await tap('Confirm cash');
      await tap('Confirm');
      expect(
        paths.where((p) => p == 'online-orders/a/confirm-payment'),
        hasLength(1),
      );
      app.open('Bookings');
      await t.pumpAndSettle();
      expect(find.text('Match table'), findsOneWidget);
      await tap('Match table');
      expect(paths, contains('waitlist/abc/match-table'));
      await t.tap(find.text('History').first);
      await t.pumpAndSettle();
      expect(paths, contains('waitlist/board?history=1'));
      expect(find.text('Match table'), findsNothing);
      app.open('QR codes');
      await t.pumpAndSettle();
      expect(find.text('Save SVG'), findsOneWidget);
      await tap('Deactivate');
      expect(paths, contains('qr-codes/1'));
      app.open('Online menu');
      await t.pumpAndSettle();
      await t.tap(find.text('Menu settings & booking hours'));
      await t.pumpAndSettle();
      expect(find.text('Booking hours · IST'), findsOneWidget);
      await tap('Split day');
      expect(find.text('Remove shift'), findsOneWidget);
      await tap('Save');
      expect(paths.where((p) => p == 'online-menu/settings').length, 3);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }
}
