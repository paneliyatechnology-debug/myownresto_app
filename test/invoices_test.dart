import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final r = <String, dynamic>{
    'invoice': 'sample-01',
    'business': 'Garden Bistro',
    'date': '2026-12-24T04:30:00Z',
    'cycle': 'yearly',
    'amount': 499000,
    'plan': 'Pro',
    'payment': 'pay_sample',
    'test': true,
    'recurring': true,
  };
  for (final kind in ['receipt', 'gst', 'igst', 'bill', 'purchase']) {
    test('renders $kind with original amounts', () async {
      final plan = ['receipt', 'gst', 'igst'].contains(kind);
      final data = await invoicePdf(
        plan
            ? r
            : {
                'orderNumber': 'ORD-45',
                'poNumber': 'PO-45',
                'status': 'settled',
                'supplier': 'Garden',
                'totalPaise': 240000,
                'paidPaise': 240000,
                'items': List.generate(
                  80,
                  (i) => {
                    'ingredient': 'Coffee beans',
                    'itemName': 'Cold coffee with extra ice',
                    'unitCostPaise': 3000,
                    'unitPricePaise': 3000,
                    'quantity': 1,
                  },
                ),
              },
        purchase: kind == 'purchase',
        snapshot: plan
            ? {
                'issuer': {
                  'name': 'MyOwnResto',
                  'address': 'Demo Street',
                  'footer': 'Thank you',
                  'sac': '998314',
                },
                'buyerAddress': 'Market Street',
                if (kind != 'receipt')
                  'tax': {
                    'number': 'T2627/00000001',
                    'origin': '24 - Gujarat',
                    'place': kind == 'igst'
                        ? '27 - Maharashtra'
                        : '24 - Gujarat',
                    'net': 422881,
                    'parts': kind == 'igst'
                        ? [
                            {'label': 'IGST', 'rate': 1800, 'value': 76119},
                          ]
                        : [
                            {'label': 'CGST', 'rate': 900, 'value': 38059},
                            {'label': 'SGST', 'rate': 900, 'value': 38060},
                          ],
                  },
              }
            : null,
      );
      expect(String.fromCharCodes(data.take(4)), '%PDF');
      if (Platform.environment['INVOICE_QA'] != null)
        File('${Platform.environment["INVOICE_QA"]}/$kind.pdf')
            .writeAsBytesSync(data);
    });
  }
  test(
    'invoice filenames cannot contain paths',
    () => expect(pdfName('Plan', 'A/00001'), 'MyOwnResto-Plan-A-00001.pdf'),
  );
}
