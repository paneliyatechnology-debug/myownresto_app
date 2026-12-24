import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/main.dart';

const report = <String, dynamic>{
  'orderCount': 20,
  'voidCount': 5,
  'grossSalesPaise': 2976100,
  'netProfitPaise': 2784350,
  'totalGstPaise': 141750,
  'byPaymentMode': {
    'cash': 2202300,
    'upi': 661500,
    'card': 215300,
    'wallet': 0,
  },
};
void main() {
  test('Export and payment chart use the same INR values', () {
    final values = reportGrid([report]);
    expect(values, contains(equals(['Payments (INR)', 'Cash', 22023.0])));
    expect(values, contains(equals(['Payments (INR)', 'UPI', 6615.0])));
    expect(values, contains(equals(['Sales (INR)', 'Total GST', 1417.5])));
  });
  for (final size in [
    const Size(320, 568),
    const Size(412, 915),
    const Size(812, 375),
    const Size(1024, 768),
    const Size(1440, 900),
  ]) {
    testWidgets('Report and expanded order at $size', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      addTearDown(t.view.reset);
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (_) async => jsonEncode({
          'online': false,
          'user': {
            'id': 'qa',
            'role': 'owner',
            'permissions': ['view_reports', 'settle_bill', 'refund'],
            'entitlements': ['reports', 'orders'],
          },
        }),
      );
      await t.pumpWidget(const Resto());
      await t.pumpAndSettle();
      final app = t.state<StationState>(find.byType(Station));
      app.change(() {
        app.page = 'Reports';
        app.records = [report];
      });
      await t.pumpAndSettle();
      expect(find.text('Payment mix'), findsOneWidget);
      expect(find.text('₹22023.00'), findsOneWidget);
      app.change(() {
        app.page = 'Orders';
        app.records = [
          {
            'id': 'o',
            'orderNumber': 'ORD-123456',
            'orderType': 'dine_in',
            'status': 'settled',
            'totalPaise': 194300,
            'paidPaise': 194300,
            'createdAt': '2026-12-24T12:42:00Z',
          },
        ];
      });
      await t.pumpAndSettle();
      final actions = find.text('Bill & actions');
      await t.ensureVisible(actions);
      await t.pumpAndSettle();
      await t.tap(actions);
      await t.pumpAndSettle();
      expect(find.text('Download bill PDF'), findsOneWidget);
    });
  }
}
