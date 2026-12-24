import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/data.dart';
import 'package:mobile/data/pos_client.dart';
import 'package:mobile/data/records_repository.dart';
import 'package:mobile/features/billing/cart.dart';
import 'package:mobile/features/billing/pricing.dart';

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('GST per line and one final rounding for a mixed bill', () {
    final totals = BillTotals.from([
      {'unitPricePaise': 10500, 'quantity': 2, 'inclusive': true, 'rate': 5},
      {'unitPricePaise': 1010, 'quantity': 1, 'inclusive': false, 'rate': 5},
    ]);
    expect(totals.subtotal, 21010);
    expect(totals.gst, 1051);
    expect(totals.rounding, 39);
    expect(totals.payable, 22100);
  });

  test('Cart merges matching variants, retaining extras and kitchen notes', () {
    final cart = <String, RowData>{};
    const dish = <String, dynamic>{
      'id': 'd',
      'name': 'Pizza',
      'basePricePaise': 8000,
    };
    for (final size in ['S', 'S', 'L']) {
      addDish(
        cart,
        dish,
        variant: {'name': size, 'pricePaise': 10000},
        extras: const [
          {'name': 'Cheese', 'pricePaise': 500},
        ],
      );
    }
    expect(cart.length, 2);
    cart.values.first['notes'] = 'No chilli';
    expect(orderItems(cart.values).first, {
      'itemId': 'd',
      'quantity': 2,
      'unitPricePaise': 10500,
      'variantName': 'S',
      'notes': 'Cheese · No chilli',
    });
    expect(total(cart.values), 31500);
  });

  test(
    'Only concurrent reads share a request, writes separate fresh reads',
    () async {
      final client = PosClient('tenant:outlet:staff');
      final gate = Completer<String>();
      final methods = <String>[];
      messenger.setMockMethodCallHandler(channel, (event) async {
        final body = jsonDecode(event.arguments);
        expect(body['scope'], client.scope);
        methods.add(body['method']);
        return gate.future;
      });
      final calls = [
        client.api('orders'),
        client.api('orders'),
        client.api('orders', method: 'POST'),
        client.api('orders', method: 'POST'),
        client.api('orders'),
      ];
      gate.complete('[]');
      await Future.wait(calls);
      expect(methods, ['GET', 'POST', 'POST', 'GET']);
    },
  );
  test('A late response cannot reach a new session', () async {
    final gate = Completer<String>();
    messenger.setMockMethodCallHandler(channel, (_) => gate.future);
    final client = PosClient('old');
    final response = client.api('orders');
    client.close();
    gate.complete('[]');
    await expectLater(response, throwsStateError);
    await expectLater(client.api('orders'), throwsStateError);
  });

  Future<List<RowData>> fetch(
    String page,
    Future<dynamic> Function(String) api, {
    bool Function()? stale,
    RowData state = const {},
  }) =>
      RecordsRepository(
        api: api,
        call: (_, [data = const {}]) async => fail('Unexpected native request'),
      ).fetch(
        page,
        user: const {},
        state: state,
        fullHistory: true,
        stale: stale ?? () => false,
      );

  test('Offline tables only read the cached snapshot', () async {
    final tables = [
      {'id': 'T1'},
    ];
    expect(
      await fetch(
        'Tables',
        (_) async => fail('Unexpected API request'),
        state: {'online': false, 'tables': tables},
      ),
      tables,
    );
  });

  test('An abandoned full history stops after the in-flight page', () async {
    var calls = 0;
    final result = await fetch('Orders', (_) async {
      calls++;
      return List.generate(100, (i) => {'id': i.toString()});
    }, stale: () => calls > 0);
    expect(calls, 1);
    expect(result, isEmpty);
  });

  test('A repeated payment page stops the request loop', () async {
    var calls = 0;
    await expectLater(
      fetch('Payments', (_) async {
        expect(++calls, lessThan(3));
        return {
          'more': true,
          'items': [
            {'id': 'payment'},
          ],
        };
      }),
      throwsStateError,
    );
    expect(calls, 2);
  });
}
