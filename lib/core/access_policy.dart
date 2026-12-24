import 'data.dart';

const gatewayPath = 'payments/razorpay/settings';
const gatewayPage = 'Razorpay settings';
bool gatewayAllowed(RowData u) =>
    u['role'] == 'owner' && u['entitlements']?.contains('settings') == true;

const moreRoutes = <String, (String, String, String)>{
  'Stock movements': ('inventory', 'manage_stock', 'inventory/movements'),
  'Cash sessions': ('accounting', 'view_reports', 'accounting/cash-sessions'),
  'Outlet ledger': ('accounting', 'view_reports', 'accounting/outlet-ledger'),
  'Trial balance': (
    'accounting',
    'view_reports',
    'accounting/reports/trial-balance',
  ),
  'Financial statements': (
    'accounting',
    'view_reports',
    'accounting/reports/statements',
  ),
  'Receivables': ('accounting', 'settle_bill', 'accounting/receivables'),
  'Reconciliation': (
    'accounting',
    'view_reports',
    'accounting/receivables/reconcile',
  ),
  'Sales analysis': (
    'reports',
    'view_reports',
    'orders?view=report&limit=100&customers=1',
  ),
  'Hierarchy': ('multi_outlet', 'manage_outlets', 'multi-outlet/hierarchy'),
  'Consolidated sales': (
    'multi_outlet',
    'view_reports',
    'multi-outlet/reports/consolidated',
  ),
  'Transfer activity': (
    'multi_outlet',
    'manage_outlets',
    'multi-outlet/audit-logs',
  ),
  'Activity': ('settings', 'view_audit_logs', 'audit-logs'),
  'Online menu': ('online_orders', 'edit_menu', 'online-menu/settings'),
  'Tasks': ('staff', 'manage_staff', 'tasks'),
  'Extended cloud sync': ('cloud_backup', 'manage_devices', ''),
  gatewayPage: ('settings', 'owner_only', gatewayPath),
  'Printers': ('settings', 'manage_devices', 'kds/printers'),
  'AI assistant': ('ai', 'view_reports', ''),
  'My plan': ('subscription', '', 'saas/subscription'),
  'Billing details': ('subscription', '', 'saas/buyer'),
  'Plans': ('subscription', '', 'saas/plans'),
};
bool permits(RowData u, String feature, String permissions) {
  if (feature == 'subscription') return u['role'] == 'owner';
  if (u['entitlements']?.contains(feature) != true) return false;
  return u['role'] == 'owner' ||
      permissions.split(' ').any((p) => u['permissions']?.contains(p) == true);
}

bool mayOpen(RowData u, String name) {
  if (u['id'] == null) return false;
  if (name == gatewayPage) return gatewayAllowed(u);
  if (name == 'Sync' || name == 'Settings' || name == 'Apps') return true;
  if (name == 'Billing' || name == 'Review bill')
    return permits(u, 'pos', 'create_order');
  final r = routes[name];
  if (r == null || !permits(u, r.$1, r.$2)) return false;
  if (name == 'Receivables' && !permits(u, 'accounting', 'view_reports'))
    return false;
  if (name == 'Consolidated sales' &&
      !permits(u, 'multi_outlet', 'manage_outlets'))
    return false;
  return true;
}

const localPages = {'Apps', 'Billing', 'Review bill', 'Settings'};
const routes = <String, (String, String, String)>{
  ...moreRoutes,
  'Dashboard': (
    'home',
    'view_reports create_order settle_bill',
    'orders?view=dashboard',
  ),
  'Orders': (
    'orders',
    'view_reports settle_bill',
    'orders?view=history&limit=100',
  ),
  'Kitchen': ('kds', 'update_kds', 'kds/kots'),
  'Tables': ('tables', 'manage_outlets edit_menu create_order', 'tables/live'),
  'Bookings': ('bookings', 'manage_bookings', 'waitlist/board'),
  'Online orders': (
    'online_orders',
    'create_order settle_bill',
    'online-orders?view=queue',
  ),
  'QR codes': ('online_orders', 'edit_menu', 'qr-codes'),
  'Menu': ('menu', 'edit_menu', 'menu/items'),
  'Ingredients': ('inventory', 'manage_stock', 'inventory/ingredients'),
  'Purchase orders': ('inventory', 'manage_stock', 'purchase-orders'),
  'Suppliers': ('inventory', 'manage_stock', 'suppliers'),
  'Shifts': ('inventory', 'manage_stock', 'shifts'),
  'Recipes': ('inventory', 'manage_stock', 'recipes'),
  'Customers': ('loyalty', 'view_reports', 'customers'),
  'Reports': ('reports', 'view_reports', 'reports/summary'),
  'GST': ('reports', 'view_reports', 'reports/gst'),
  'Accounts': ('accounting', 'view_reports', 'accounting/accounts'),
  'Journals': ('accounting', 'view_reports', 'accounting/journals'),
  'Expenses': ('expenses', 'view_reports', 'expenses'),
  'Outlets': ('multi_outlet', 'manage_outlets', 'outlets'),
  'Transfers': ('multi_outlet', 'manage_outlets', 'multi-outlet/transfers'),
  'Aggregator orders': (
    'aggregators',
    'create_order',
    'growth/aggregator/orders',
  ),
  'Coupons': ('adstudio', 'view_reports', 'adstudio/coupons'),
  'Campaigns': ('adstudio', 'view_reports', 'adstudio/campaigns'),
  'Kiosk': ('kiosk', 'manage_devices', 'kiosk/config'),
  'Staff': ('staff', 'manage_staff', 'staff'),
  'Roles': ('roles', 'manage_staff', 'permissions/matrix'),
  'Plan history': ('subscription', '', 'saas/history?view=plans'),
  'Payments': ('subscription', '', 'saas/history?view=payments'),
};
