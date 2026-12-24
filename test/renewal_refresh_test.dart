import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/main.dart';

void main() {
  test('check only pending mandate and stop on activation, timeout or workspace change', () async {
    var calls = 0;
    Future<String> run(String initial, String next, {bool here = true}) =>
        settleMandateStatus(
          initial,
          () async {
            calls++;
            return next;
          },
          stillHere: () => here,
          delay: (_) async {},
        );
    expect(await run('active', 'created'), 'active');
    expect(await run('created', 'active', here: false), 'created');
    expect(calls, 0);
    expect(await run('created', 'active'), 'active');
    expect(calls, 1);
    expect(await run('created', 'created'), 'created');
    expect(calls, 3);
  });
}
