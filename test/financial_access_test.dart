import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/access_policy.dart';

void main() {
  for (final role in ['waiter', 'kitchen', 'cashier']) {
    test('$role needs a financial grant for dashboard and reports', () {
      final user = <String, dynamic>{
        'id': 'staff',
        'role': role,
        'permissions': role == 'kitchen'
            ? ['update_kds']
            : ['create_order', if (role == 'cashier') 'settle_bill'],
        'entitlements': [
          'home',
          'reports',
          'orders',
          'pos',
          'kds',
          'expenses',
          'accounting',
        ],
      };
      for (final name in [
        'Dashboard',
        'Reports',
        'GST',
        'Expenses',
        'Accounts',
      ]) {
        expect(mayOpen(user, name), isFalse);
      }
      expect(mayOpen(user, 'Orders'), role == 'cashier');
      expect(mayOpen(user, role == 'kitchen' ? 'Kitchen' : 'Billing'), isTrue);
      user['permissions'] = ['view_reports'];
      expect(mayOpen(user, 'Dashboard'), isTrue);
      expect(mayOpen(user, 'Reports'), isTrue);
      user['entitlements'] = ['pos'];
      expect(mayOpen(user, 'Dashboard'), isFalse);
      expect(mayOpen(user, 'Reports'), isFalse);
    });
  }
}
