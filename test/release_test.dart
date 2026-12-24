import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/main.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

void main() {
  const order = {
    'keyId': 'rzp_test_qa',
    'mode': 'test',
    'currency': 'INR',
    'razorpayOrderId': 'order_qa',
    'amount': 49900,
    'attemptId': 'attempt1',
  };
  const recurring = {
    'keyId': 'rzp_test_qa',
    'mode': 'test',
    'subscriptionId': 'sub_qa',
    'amount': 49900,
  };
  test('reject changed price, mode, currency and duplicate mandate', () {
    expect(() => verifyQuote(order, 'test', 49901, false), throwsStateError);
    expect(() => verifyQuote(order, 'live', 49900, false), throwsStateError);
    expect(
      () => verifyQuote({...order, 'currency': 'USD'}, 'test', 49900, false),
      throwsStateError,
    );
    expect(
      () => verifyQuote(recurring, 'test', 49900, true, resume: 'other'),
      throwsStateError,
    );
    expect(
      () => verification(
        order,
        PaymentSuccessResponse('pay', 'other', 'sig', {}),
        false,
      ),
      throwsStateError,
    );
  });
  for (final mandate in [false, true]) {
    testWidgets(
      'Razorpay channel to server verification · recurring $mandate',
      (t) async {
        final quote = mandate ? recurring : order;
        t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('razorpay_flutter'),
          (c) async {
            if (c.method != 'open') return null;
            expect(
              c.arguments[mandate ? 'subscription_id' : 'order_id'],
              mandate ? 'sub_qa' : 'order_qa',
            );
            return {
              'type': 0,
              'data': {
                'razorpay_payment_id': 'pay',
                'razorpay_signature': 'sig',
                if (mandate)
                  'razorpay_subscription_id': 'sub_qa'
                else
                  'razorpay_order_id': 'order_qa',
              },
            };
          },
        );
        final response = await razorpaySheet(
          verifyQuote(quote, 'test', 49900, mandate),
        );
        final request = verification(quote, response, mandate);
        expect(
          request.$1,
          mandate ? 'saas/renewal/verify' : 'saas/checkout/attempt1/verify',
        );
        expect(request.$2['paymentId'], 'pay');
      },
    );
  }
  testWidgets('cancelled checkout does not trigger verification', (t) async {
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('razorpay_flutter'),
      (c) async => c.method == 'open'
          ? {
              'type': 1,
              'data': {'code': 2, 'message': 'Cancelled'},
            }
          : null,
    );
    await expectLater(
      razorpaySheet(verifyQuote(order, 'test', 49900, false)),
      throwsStateError,
    );
  });
  test('restricted financial and configuration routes', () {
    final staff = {
      'id': 'u',
      'role': 'manager',
      'permissions': ['edit_menu'],
      'entitlements': ['menu', 'settings'],
    };
    expect(mayOpen(staff, 'Plans'), false);
    expect(mayOpen(staff, 'Menu'), true);
    expect(mayOpen(staff, 'Printers'), false);
    expect(
      mayOpen({
        ...staff,
        'permissions': ['manage_devices'],
      }, 'Printers'),
      true,
    );
  });
  testWidgets('expired owner can see quotes and cannot open billing', (
    t,
  ) async {
    final user = {
      'id': 'u',
      'role': 'owner',
      'entitlements': ['pos'],
      'planCode': 'pro',
    };
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      c,
    ) async {
      if (c.method == 'api') {
        final path = jsonDecode(c.arguments)['path'];
        if (path == 'saas/plans')
          return jsonEncode({
            'mode': 'test',
            'plans': [
              {
                'name': 'Pro',
                'planCode': 'pro',
                'prices': {'monthly': 49900, 'yearly': 499000},
              },
            ],
          });
        if (path == 'saas/subscription')
          return jsonEncode({
            'status': 'expired',
            'paymentRequired': true,
            'planCode': 'pro',
          });
      }
      return jsonEncode({'user': user, 'locked': true, 'online': true});
    });
    await t.pumpWidget(const Resto());
    await t.pumpAndSettle();
    await t.tap(find.text('Plans & auto-renewal'));
    await t.pumpAndSettle();
    expect(find.textContaining('Razorpay · test'), findsOneWidget);
    expect(find.textContaining('4990.00'), findsOneWidget);
    expect(find.text('Pay once'), findsNWidgets(2));
    expect(find.text('Billing'), findsNothing);
  });
  test('happy hours, cross-midnight and outlet price', () {
    final item = {
      'basePricePaise': 15000,
      'outletOverride': {'pricePaise': 12000, 'isAvailable': true},
      'happyHourRules': [
        {
          'isActive': true,
          'daysOfWeek': '1',
          'startTime': '22:00',
          'endTime': '02:00',
          'promoPricePaise': 10000,
        },
      ],
    };
    expect(price(effectiveDish(item, DateTime(2026, 12, 22, 1))), 10000);
    expect(price(effectiveDish(item, DateTime(2026, 12, 22, 2))), 12000);
  });
  testWidgets('paper sizes and receipt rendering', (t) async {
    await t.runAsync(() async {
      for (final p in papers.keys) {
        final pdf = await printFile(
          {'paper': p, 'width': 88, 'height': 100},
          ['Table 3', '2 × Tea', '₹105.00'],
        );
        expect(ascii.decode(pdf.take(4).toList()), '%PDF');
      }
    });
    expect(
      () => paperFormat({'paper': 'Custom', 'width': 0, 'height': 10}),
      throwsFormatException,
    );
  });
  testWidgets('dish editor keeps prices and options on simple edit', (t) async {
    RowData? value;
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) => Scaffold(
            body: TextButton(
              onPressed: () async {
                value = await Navigator.push(
                  c,
                  MaterialPageRoute(
                    builder: (_) => const DishEditor(
                      [
                        {'id': 'c', 'name': 'Snacks'},
                      ],
                      {
                        'name': 'Tea',
                        'categoryId': 'c',
                        'basePricePaise': 1500,
                        'variants': [
                          {'name': 'Cup', 'pricePaise': 1500},
                        ],
                      },
                    ),
                  ),
                );
              },
              child: const Text('Edit'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Edit'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField).first, 'Masala tea');
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pumpAndSettle();
    await t.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, -1900),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Save dish'));
    await t.pumpAndSettle();
    expect(value?['basePricePaise'], 1500);
    expect(value?['name'], 'Masala tea');
    expect(value?.containsKey('variants'), false);
  });
}
