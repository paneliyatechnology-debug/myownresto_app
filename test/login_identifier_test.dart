import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/main.dart';

void main() {
  test('Login email and phone variants', () {
    expect(loginIdentifier(' Staff+POS@Cafe.in '), 'staff+pos@cafe.in');
    expect(loginIdentifier('98765 43210'), '9876543210');
    expect(loginIdentifier('+91 (98765) 43210'), '+919876543210');
    for (final v in [
      '',
      'abc@',
      'no.dot@test',
      '987a',
      '++919876543210',
      'a..b@mail.com',
    ]) {
      expect(loginIdentifier(v), isNull);
    }
  });
}
