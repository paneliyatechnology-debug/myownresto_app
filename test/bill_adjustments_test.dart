import 'package:flutter_test/flutter_test.dart';

import '../lib/features/billing/pricing.dart';

void main() {
  test('discount precedes GST and service, with packaging added last', () {
    final totals = BillTotals.from(
      [
        {'unitPricePaise': 10000, 'quantity': 2, 'rate': 5, 'inclusive': false},
      ],
      discount: 2000,
      serviceRate: 10,
      charge: 300,
    );
    expect(totals.gst, 900);
    expect(totals.service, 1800);
    expect(totals.payable, 21000);
  });

  test('inclusive GST stays inside discounted price', () {
    final totals = BillTotals.from(
      [
        {'unitPricePaise': 11500, 'quantity': 1, 'rate': 5, 'inclusive': true},
      ],
      discount: 1000,
      serviceRate: 10,
    );
    expect(totals.gst, 500);
    expect(totals.payable, 11600);
    expect(totals.rounding, 50);
  });
}
