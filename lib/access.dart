part of 'main.dart';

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

extension Access on StationState {
  Future<void> recheck() async {
    if (!mounted ||
        checking ||
        (nextCheck?.isAfter(DateTime.now()) ?? false) ||
        !signed ||
        busy ||
        syncing ||
        state['online'] != true ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed)
      return;
    final before = scope;
    checking = true;
    try {
      final latest = await call('access');
      if (!mounted || scope != before) return;
      nextCheck = DateTime.now().add(const Duration(seconds: 30));
      final changed = jsonEncode(user) != jsonEncode(latest['user']);
      if (changed || latest['locked'] != state['locked']) {
        apply({...state, ...latest as RowData});
        if ((locked && !ownerBilling(user, page)) || !mayOpen(user, page)) {
          Navigator.of(context).popUntil((route) => route.isFirst);
          open(locked ? 'Settings' : landing);
        }
      }
    } catch (e) {
      if (e is PlatformException && e.code == '401' && scope == before)
        failed(e);
    } finally {
      checking = false;
    }
  }

  Future<List<RowData>> fetchRows(String name) async {
    final ticket = generation, session = scope;
    bool stale() => !mounted || ticket != generation || scope != session;
    if (name == 'AI assistant') return [];
    if (name == 'Extended cloud sync')
      return [
        {
          'name': 'This device',
          'unsyncedBills': pending,
          'cachedDishes': rows(state['menu']).length,
          'tables': rows(state['tables']).length,
        },
      ];
    if (name == 'Tables' && state['online'] == false)
      return rows(state['tables']);
    String path = routes[name]!.$3;
    if (['Reports', 'Cash sessions', 'Journals'].contains(name))
      path += '?outletId=${user["outletId"]}';
    if (['Orders', 'Sales analysis'].contains(name)) {
      final all = <String, RowData>{};
      for (int offset = 0; ; offset += 100) {
        final batch = rows(await api('$path&offset=$offset'));
        if (stale()) return [];
        final old = all.length;
        for (final r in batch) {
          all[r['id']] = r;
        }
        if ((name == 'Orders' && !fullHistory) ||
            batch.length < 100 ||
            all.length == old)
          break;
      }
      return all.values.toList();
    }
    if (['Payments', 'Plan history'].contains(name)) {
      final out = <RowData>[];
      for (int index = 0; ; index++) {
        final data = await api('$path&page=$index');
        if (stale()) return [];
        out.addAll(rows(data['items']));
        if (data['more'] != true) break;
      }
      return out;
    }
    final data = await api(path);
    if (stale()) return [];
    if (name == 'Tables' && data is Map && data['tables'] is List)
      state['tables'] = data['tables'];
    if (name == 'Kiosk') {
      final saved = await call('kiosk');
      return [
        {
          ...data as RowData,
          if (saved['idleTimeoutSeconds'] is int)
            'idleTimeoutSeconds': saved['idleTimeoutSeconds'],
          if (saved['selectedLanguages'] is List)
            'selectedLanguages': (saved['selectedLanguages'] as List)
                .where((v) => data['languages'].contains(v))
                .toList(),
        },
      ];
    }
    if (name == 'Plans') {
      final sub = await api('saas/subscription');
      return [
        {'_header': true, '_mode': data['mode'], '_subscription': sub},
        for (final p in rows(data['plans']))
          {...p, '_mode': data['mode'], '_subscription': sub},
      ];
    }
    if (name == 'Printers')
      return [
        {
          'routes': data,
          'KOT': await call('paper', {'kind': 'KOT'}),
          'Bill': await call('paper', {'kind': 'Bill'}),
        },
      ];
    if (data is List &&
        data.isNotEmpty &&
        ['Recipes', 'Stock movements', 'Purchase orders'].contains(name)) {
      final stock = {
        for (final i in rows(await api('inventory/ingredients')))
          i['id']: '${i["name"]} (${i["unit"]})',
      };
      final suppliers = name == 'Purchase orders'
          ? {for (final s in rows(await api('suppliers'))) s['id']: s['name']}
          : const {};
      final dishes = name == 'Recipes'
          ? {for (final d in rows(await api('menu/items'))) d['id']: d['name']}
          : const {};
      return [
        for (final r in rows(data))
          {
            ...r,
            if (name == 'Recipes')
              'name': dishes[r['itemId']] ?? 'Archived dish',
            if (name == 'Purchase orders')
              'supplier': suppliers[r['supplierId']] ?? 'Archived supplier',
            if (name == 'Stock movements')
              'name': stock[r['ingredientId']] ?? 'Archived ingredient',
            if (r['items'] is List)
              'items': [
                for (final line in rows(r['items']))
                  {
                    'ingredient':
                        stock[line['ingredientId']] ?? 'Archived ingredient',
                    ...line,
                  },
              ],
          },
      ];
    }

    if (data is List) return rows(data);
    if (name == 'Bookings')
      return [...rows(data['queue']), ...rows(data['bookings'])];
    if (name == 'Tables') return rows(data['tables']);
    if (name == 'Trial balance')
      return [
        {
          'name': 'Totals',
          'totalDebitPaise': data['totalDebitPaise'],
          'totalCreditPaise': data['totalCreditPaise'],
          'balanced': data['balanced'],
        },
        ...rows(data['rows']),
      ];
    if (name == 'Financial statements')
      return [
        for (final e in (data as RowData).entries)
          {'name': pretty(e.key), ...e.value as RowData},
      ];
    return [data as RowData];
  }
}
