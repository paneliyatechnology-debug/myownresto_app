import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/data/pos_client.dart';

void main() {
  test('same filters share a read while distinct outlets and ordered arrays stay separate', () {
    expect(
      readKey('orders?limit=10&view=history'),
      readKey('orders?view=history&limit=10'),
    );
    expect(readKey('tables?outletId=A'), isNot(readKey('tables?outletId=B')));
    expect(readKey('data?id=2&id=1'), isNot(readKey('data?id=1&id=2')));
  });
}
