import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/main.dart';

void main() {
  test('invalid entries cannot close a staff form', () {
    for (final value in [' ', '-3', '1e4', 'NaN', '0.001', 'Infinity', '0']) {
      expect(operationFieldError('amount', value), isNotNull);
    }
    expect(operationFieldError('cash', '0'), isNull);
    expect(operationFieldError('amount', ' 12.75 '), isNull);
    expect(operationFieldError('qty', '1e999'), isNotNull);
    expect(operationFieldError('partySize', '2.5'), isNotNull);
    expect(operationFieldError('time', '2027-02-29 15:00'), isNotNull);
    expect(operationFieldError('time', '2028-02-29 15:00'), isNull);
  });
}
