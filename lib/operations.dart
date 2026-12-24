part of 'main.dart';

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

extension Operations on StationState {
  Future<void> load(String name, {bool poll = false}) async {
    if (!mayOpen(user, name) ||
        page != name ||
        (locked && !ownerBilling(user, name)))
      return;
    final ticket = ++generation;
    final before = scope;
    loading = true;
    try {
      final result = name == 'Sync'
          ? rows(await call('history'))
          : await fetchRows(name);
      if (ticket != generation || scope != before || !mounted) return;
      if (poll && error.isEmpty && jsonEncode(records) == jsonEncode(result)) {
        quietPolls = (quietPolls + 1).clamp(0, 2);
        return;
      }
      quietPolls = 0;
      if (mounted &&
          ticket == generation &&
          before == scope &&
          mayOpen(user, name))
        change(() {
          records = result;
          error = '';
        });
    } catch (e) {
      if (mounted && ticket == generation) {
        if (poll) quietPolls = (quietPolls + 1).clamp(0, 2);
        failed(e);
      }
    } finally {
      if (ticket == generation) loading = false;
    }
  }

  Future<void> mutate(
    String path,
    RowData payload, {
    String method = 'POST',
    String? key,
  }) => guard(() async {
    if (!mayOpen(user, page) || (locked && !ownerBilling(user, page))) return;
    await api(path, method: method, body: payload, key: key);
    if (path.startsWith('menu/')) {
      await refreshCatalog();
    } else {
      await load(page);
    }
    toast('Saved');
  });
  Future<void> form(
    String title,
    Map<String, String> fields,
    Future<void> Function(Map<String, String>) send,
  ) async {
    final values = <String, String>{};
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final f in fields.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: TextField(
                    obscureText: f.key == 'pin',
                    decoration: InputDecoration(labelText: f.value),
                    onChanged: (s) => values[f.key] = s.trim(),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (fields.keys.every((k) => values[k]?.isNotEmpty == true))
                Navigator.pop(c, true);
              else
                toast('Complete all fields');
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      try {
        await send(values);
      } on FormatException catch (e) {
        toast(
          e.message == 'Invalid radix-10 number'
              ? 'Enter a valid number'
              : e.message,
        );
      }
    }
  }

  Widget settings() => ListView(
    padding: const EdgeInsets.all(12),
    children: [
      Spotlight(
        locked ? 'Licence needs renewal' : 'My workspace',
        user['name'] ?? 'Workspace',
        [
          user['role'],
          user['planCode'],
          user['status'],
          if (user['expiresAt'] != null)
            'Expires ' + user['expiresAt'].toString().split('T').first,
        ].whereType<String>().map(pretty).join('  ·  '),
        icon: locked ? Icons.lock_clock_outlined : Icons.person_outline_rounded,
      ),
      const Padding(
        padding: EdgeInsets.only(bottom: 8),
        child: Text(
          'MyOwnResto · 2.7.1',
          style: TextStyle(fontSize: 12, color: muted),
        ),
      ),
      if (user['role'] == 'owner' || mayOpen(user, 'Printers') && !locked)
        block([
          if (user['role'] == 'owner')
            setting(
              Icons.layers_outlined,
              'Plans & auto-renewal',
              () => open('Plans'),
            ),
          if (mayOpen(user, 'Payments'))
            setting(
              Icons.receipt_long_outlined,
              'Plan invoices & payments',
              () => open('Payments'),
            ),
          if (mayOpen(user, gatewayPage) && !locked)
            setting(Icons.credit_card, gatewayPage, () => open(gatewayPage)),
          if (mayOpen(user, 'Printers') && !locked)
            setting(
              Icons.print_outlined,
              'Printer configuration',
              () => open('Printers'),
            ),
        ]),
      block([
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.dark_mode_outlined),
          title: const Text('Night shift'),
          subtitle: const Text('Dark surfaces for billing and kitchen'),
          value: dim,
          onChanged: (v) => change(() => dim = v),
        ),
        if (!locked) ...[
          setting(
            Icons.notifications_outlined,
            state['push'] == true
                ? 'Turn off device alerts'
                : 'Enable device alerts',
            () => guard(() async {
              if (state['push'] == true) {
                apply(await call('disable'));
              } else {
                await call('alerts');
              }
            }),
          ),
          if (state['push'] == true)
            setting(
              Icons.send_outlined,
              'Send test notification',
              () => guard(() async {
                await call('test');
                toast('Test scheduled. Close the app to verify.');
              }),
            ),
          setting(
            Icons.cloud_sync_outlined,
            'Offline bills  ·  $pending pending',
            () => open('Sync'),
          ),
        ],
        setting(Icons.refresh, 'Refresh access', () => sync(manual: true)),
      ]),
      setting(Icons.logout, 'Sign out', () async {
        if (pending > 0 || cart.isNotEmpty) {
          toast('Finish and sync your orders before signing out');
          return;
        }
        if (await confirm(
          'Sign out?',
          'You will need the server to sign in again.',
        ))
          guard(() async {
            timer?.cancel();
            apply(await call('logout'));
            table = null;
            typeReset();
            pin.clear();
            phone.clear();
          });
      }),
    ],
  );
  void typeReset() {
    mode = 'takeout';
    query = '';
    records = null;
  }

  Widget operations() {
    if (page == 'Settings') return settings();
    if (page == 'Apps') return apps();
    final list = filtered(rows(records))
        .where(
          (r) =>
              filter.isEmpty ||
              r.entries.any(
                (e) =>
                    e.key != 'imageUrl' &&
                    e.value.toString().toLowerCase().contains(
                      filter.toLowerCase(),
                    ),
              ),
        )
        .toList();
    final sum = list
        .where((o) => o['status'] == 'settled' && o['paymentMode'] != 'test')
        .fold<num>(0, (a, o) => a + (o['totalPaise'] ?? 0));
    final controls = <Widget>[
      if (['Orders', 'Dashboard', 'Sales analysis'].contains(page))
        Spotlight(
          'Settled sales',
          money(sum),
          '${list.length} orders displayed',
        ),

      if (page == 'Orders' && !fullHistory && rows(records).length >= 100)
        block([
          const Text('Filters and downloads cover the latest 100 orders.'),
          action(
            'Load full history',
            () => guard(() async {
              fullHistory = true;
              await load('Orders');
              if (error.isNotEmpty) change(() => fullHistory = false);
            }),
            light: true,
          ),
        ]),
      if (page == 'Kitchen' && records != null) kitchenFilters(),
      ...tools(list),
      if (page == 'My plan' || page == 'Billing details')
        action('Plans & auto-renewal', () => open('Plans')),
      if (page == 'Menu') ...menuTools(),
      if (page == 'Extended cloud sync')
        action('Upload bills and refresh menu', () async {
          await sync(manual: true);
          await load(page);
        }),
      if (page == 'Sync')
        action('Sync now   ·   $pending pending', () => sync(manual: true)),
      if (page == 'Bookings')
        Row(
          children: [
            Expanded(child: action('Add guest', () => booking(false))),
            const SizedBox(width: 8),
            Expanded(
              child: action('Reserve', () => booking(true), light: true),
            ),
          ],
        ),
      if (page == 'Expenses')
        action(
          'Add expense',
          () => form(
            'Add cash expense',
            {'category': 'Category', 'amount': 'Amount in ₹'},
            (v) => mutate('expenses', {
              'category': v['category'],
              'amountPaise': ((double.tryParse(v['amount']!) ?? 0) * 100)
                  .round(),
            }),
          ),
        ),
      if (page == 'Staff')
        action('Add staff member', () async {
          final role = await pick('Choose role', {
            'waiter': 'Waiter',
            'kitchen': 'Kitchen',
            'cashier': 'Cashier',
            if (user['role'] == 'owner') 'manager': 'Manager',
          });
          if (role != null)
            await form(
              'New staff',
              {'name': 'Name', 'phone': 'Phone', 'pin': 'Staff PIN'},
              (v) => mutate('staff', {
                ...v,
                'role': role,
                'outletId': user['outletId'],
              }),
            );
        }),
      if (page == 'Ingredients')
        action(
          'Add ingredient',
          () => form(
            'New ingredient',
            {
              'name': 'Name',
              'unit': 'Unit',
              'cost': 'Cost per unit in ₹',
              'qty': 'Opening quantity',
            },
            (v) async {
              final cost = double.tryParse(v['cost']!),
                  qty = double.tryParse(v['qty']!);
              if (cost == null ||
                  qty == null ||
                  !cost.isFinite ||
                  !qty.isFinite ||
                  cost < 0 ||
                  qty < 0) {
                toast('Enter a valid cost and quantity');
                return;
              }
              await mutate('inventory/ingredients', {
                'name': v['name'],
                'unit': v['unit'],
                'costPerUnitPaise': (cost * 100).round(),
                'openingQty': qty,
              });
            },
          ),
        ),
      if (page == 'Suppliers')
        action(
          'Add supplier',
          () => form('Supplier', {
            'name': 'Name',
            'phone': 'Phone',
          }, (v) => mutate('suppliers', v)),
        ),
      if (page == 'Shifts') action('Open shift', () => cashShift()),
      if (page == 'Menu') action('Add dish', () => editDish()),
      if (page == 'Menu')
        action(
          'New category',
          () => form('Category', {
            'name': 'Name',
          }, (v) => mutate('menu/categories', v)),
        ),
      if (page != gatewayPage && records != null && rows(records).isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: TextFormField(
            key: ValueKey(page),
            decoration: InputDecoration(
              hintText: 'Search $page',
              prefixIcon: const Icon(Icons.search),
              isDense: true,
            ),
            onChanged: (s) => change(() => filter = s),
          ),
        ),
      if (records == null && error.isEmpty) ...[
        const LinearProgressIndicator(),
        if (page == 'Kitchen')
          for (int i = 0; i < 3; i++)
            Container(
              height: 132,
              margin: const EdgeInsets.only(top: 12),
              decoration: BoxDecoration(
                color: panel,
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Center(
                child: Icon(Icons.soup_kitchen_outlined, color: muted),
              ),
            ),
      ],
      if (records != null && list.isEmpty && page != 'AI assistant')
        Center(
          child: Text(
            page == 'Kitchen'
                ? 'No tickets match this view'
                : 'No matching records',
            style: TextStyle(color: labelInk),
          ),
        ),
    ];
    final columns =
        [
          'Orders',
          'Kitchen',
          'Tables',
          'Menu',
          'Bookings',
          'Online orders',
          'Dashboard',
        ].contains(page)
        ? ((MediaQuery.sizeOf(context).width -
                      (MediaQuery.sizeOf(context).width >= 600 ? 84 : 0)) /
                  320)
              .floor()
              .clamp(1, 4)
        : 1;
    return RefreshIndicator(
      onRefresh: () => load(page),
      child: ListView.builder(
        // Expansion panels and horizontal lists must have their own storage keys.
        // The vertical list stores a double here, not a panel's bool.
        key: PageStorageKey(page),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(10),
        itemCount: controls.length + (list.length / columns).ceil(),
        itemBuilder: (_, i) {
          if (i < controls.length) return controls[i];
          final start = (i - controls.length) * columns;
          if (columns == 1) return record(list[start]);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var n = 0; n < columns; n++) ...[
                if (n > 0) const SizedBox(width: 12),
                Expanded(
                  child: start + n < list.length
                      ? record(list[start + n])
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> booking(bool reserve) => form(
    reserve ? 'Reservation' : 'Walk-in',
    {
      'guestName': 'Guest name',
      'phone': 'Phone',
      'partySize': 'Guests',
      if (reserve) 'time': 'YYYY-MM-DD HH:MM · IST',
    },
    (v) => mutate(reserve ? 'reservations' : 'waitlist', {
      'guestName': v['guestName'],
      'phone': v['phone'],
      'partySize': int.tryParse(v['partySize']!),
      if (reserve) 'reservedAt': '${v["time"]!.replaceAll(" ", "T")}:00+05:30',
    }),
  );
  Future<void> cashShift([String? id]) => form(
    id == null ? 'Open shift' : 'Close shift',
    {'cash': 'Cash in ₹'},
    (v) async {
      final amount = double.tryParse(v['cash']!);
      if (amount == null || !amount.isFinite || amount < 0) {
        toast('Invalid amount');
        return;
      }
      await mutate(id == null ? 'shifts/open' : 'shifts/$id/close', {
        (id == null ? 'openingPaise' : 'actualPaise'): (amount * 100).round(),
      });
    },
  );
  Widget record(RowData r) {
    if (page == 'Payments') return paymentCard(r);
    if (page == gatewayPage) return gatewayPanel(r);
    if (page == 'Plans')
      return r['_header'] == true ? planHeader(r) : planCard(r);
    if (page == 'Printers') return printerPanel(r);
    final id = r['id'], s = r['status'];
    final label =
        r['orderNumber'] ??
        r['name'] ??
        r['guestName'] ??
        r['role'] ??
        r['category'] ??
        r['code'] ??
        r['label'] ??
        page;
    if (page == 'Roles') {
      final role = r['role'];
      final protected =
          role == 'owner' ||
          role == user['role'] ||
          (user['role'] != 'owner' && role == 'manager');
      return block([
        ExpansionTile(
          key: PageStorageKey(('role', scope, role)),
          title: Text(pretty('$role')),
          children: [
            if (user['role'] == 'owner' && role != 'owner')
              for (final f in (user['entitlements'] as List? ?? []))
                SwitchListTile(
                  title: Text('Menu · ' + pretty(f)),
                  value: r['restrictedMenus']?.contains(f) != true,
                  onChanged: (yes) async {
                    if (await confirm(
                      'Change menu access?',
                      '${yes ? "Show" : "Hide"} ${pretty(f)} for $role?',
                    ))
                      await mutate('permissions/menus', {
                        'role': role,
                        'feature': f,
                        'allowed': yes,
                      }, method: 'PATCH');
                  },
                ),
            for (final k in (user['permissions'] as List? ?? const []))
              SwitchListTile(
                title: Text(k.toString().replaceAll('_', ' ')),
                value: r['permissions']?.contains(k) == true,
                onChanged: protected
                    ? null
                    : (yes) async {
                        if (await confirm(
                          'Change permission?',
                          '${yes ? "Allow" : "Disable"} $k for $role?',
                        ))
                          await mutate('permissions/matrix', {
                            'role': role,
                            'permission': k,
                            'allowed': yes,
                          }, method: 'PATCH');
                      },
              ),
          ],
        ),
      ]);
    }
    if (page == 'Sync')
      return block([
        heading(
          '${money(r["total"])}   ·   ${r["method"] == "" ? "Held" : r["method"]}',
        ),
        Text(
          '${DateTime.fromMillisecondsSinceEpoch(r["time"])}'.split('.').first,
        ),
        for (final l in rows(r['lines']))
          Text('${l["quantity"]} × ${l["name"]}'),
        const Divider(),
        Text(
          r['stage'] == 3
              ? 'Synced'
              : 'Pending · ${["order", "KOT", "payment"][r["stage"]]}',
          style: const TextStyle(color: ink, fontWeight: FontWeight.bold),
        ),
        if (can('settle_bill') && r['stage'] != 3 && r['method'] != '')
          action('Download local bill PDF', () => saveInvoice(r), light: true),
        if (r['error'] != '')
          Text(r['error'], style: const TextStyle(color: rust)),
      ]);
    if (page == 'Tables')
      return block([
        Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: s == 'free' ? mint : const Color(0xffffe7ca),
              child: const Icon(Icons.table_restaurant_rounded, color: ink),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  heading('$label  ·  ${r["code"]}'),
                  Text(
                    '${r["capacity"]} seats',
                    style: const TextStyle(color: muted),
                  ),
                ],
              ),
            ),
            Chip(
              label: Text(pretty('$s')),
              backgroundColor: s == 'free' ? mint : paper,
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...deviceActions(r),
        if (r['activeOrder'] is RowData) order(r['activeOrder']),
        if (billing && r['activeOrderId'] != null && s != 'billed')
          action('Add items', () {
            if (cart.isNotEmpty) {
              toast('Finish your current bill first');
              return;
            }
            table = r;
            mode = 'dine_in';
            open('Billing');
          }),
        if (billing && s == 'free')
          action('Select', () {
            if (cart.isNotEmpty) {
              toast('Finish your current bill first');
              return;
            }
            table = r;
            mode = 'dine_in';
            open('Billing');
          }),
      ], color: s == 'free' ? mint : Colors.white);
    if (page == 'Orders' || page == 'Dashboard') return order(r);
    if (page == 'Kitchen') return kitchenTicket(r);
    if (page == 'Bookings') {
      final reservation = r['reservedAt'] != null;
      final url = '${reservation ? "reservations" : "waitlist"}/$id';
      void transition(String to) => mutate(url, {
        'status': to,
        if (to == 'seated' && r['assignedTableId'] != null)
          'tableId': r['assignedTableId'],
      }, method: 'PATCH');
      return block([
        heading('$label · ${r["partySize"]} guests'),
        Text('${r["phone"]}   ·   $s   ${r["tableCode"] ?? ""}'),
        if (reservation) Text('${r["reservedAt"]}'),
        if (r['online'] != true) ...[
          if (!reservation && s == 'waiting')
            action('Match table', () => mutate('$url/match-table', {})),
          if (r['tableCode'] != null)
            action('Check in', () => transition('seated')),
          if (!reservation && s == 'notified')
            action('Return to queue', () => transition('waiting'), light: true),
          action('Cancel entry', () async {
            if (await confirm('Cancel booking?', '$label'))
              transition('cancelled');
          }, light: true),
        ],
      ]);
    }
    if (page == 'Menu')
      return block([
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: SizedBox.square(dimension: 58, child: photo(r)),
          title: Text('$label'),
          subtitle: Text(money(price(r))),
          value: r['isAvailable'] == true,
          onChanged: (v) => mutate('menu/items/$id/availability', {
            'isAvailable': v,
          }, method: 'PATCH'),
        ),
        const Divider(),
        ...dishActions(r),
      ]);
    if (page == 'Online orders') {
      final phase = r['onlineStatus'];
      return block([
        ...deviceActions(r),
        heading('$label · $phase'),
        for (final l in rows(r['items']))
          Text('${l["quantity"]} × ${l["itemName"] ?? l["name"]}'),
        if (phase == 'pending' || phase == 'accepted')
          action(
            phase == 'pending' ? 'Accept' : 'Prepare',
            () => mutate('online-orders/$id/status', {
              'status': phase == 'pending' ? 'accepted' : 'preparing',
            }),
          ),
      ]);
    }
    return block([
      heading(recordTitle(r, label.toString())),
      ...rowActions(r),
      ...deviceActions(r),
      if (page == 'Shifts' && s == 'open')
        action('Close shift', () => cashShift(id)),
      if (page == 'Staff' && editable(r) && r['isActive'] is bool)
        action(r['isActive'] ? 'Deactivate' : 'Activate', () async {
          if (await confirm('Change staff access?', label.toString()))
            await mutate('staff/$id', {
              'isActive': !r['isActive'],
            }, method: 'PATCH');
        }),
      ...details(page == 'Billing details' ? r['buyer'] : r),
    ]);
  }

  Widget order(RowData r) {
    final id = r['id'], due = (r['totalPaise'] ?? 0) - (r['paidPaise'] ?? 0);
    final status = pretty(r['status'] ?? 'open');
    return block([
      Row(
        children: [
          Expanded(
            child: Text(
              '${r["orderNumber"]}',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
          ),
          heading(money(r['totalPaise'] ?? 0)),
        ],
      ),
      const SizedBox(height: 6),
      Wrap(
        spacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Chip(
            label: Text(status),
            backgroundColor: status == 'Settled'
                ? mint
                : const Color(0xffffead8),
            visualDensity: VisualDensity.compact,
          ),
          Text(
            [
              pretty(r['orderType'] ?? ''),
              r['tableCode'],
            ].whereType<String>().join(' · '),
          ),
        ],
      ),
      Text(
        displayValue('createdAt', r['createdAt'] ?? ''),
        style: const TextStyle(color: muted, fontSize: 12),
      ),
      ExpansionTile(
        key: PageStorageKey(('actions', scope, id)),
        tilePadding: EdgeInsets.zero,
        title: const Text('Bill & actions'),
        children: [
          ...orderActions(r),
          if (can('settle_bill') && r['status'] != 'void')
            action('Download bill PDF', () => saveInvoice(r), light: true),
          if (can('settle_bill'))
            action('Print bill', () => printBill(r), light: true),
          ...deviceActions(r),
          action(
            'View items',
            () => guard(() async {
              final data = await api('orders/$id/items');
              await pick('Order items', {
                for (final l in rows(data is List ? data : data['items']))
                  l: '${l["quantity"]} × ${l["itemName"]}',
              });
            }),
            light: true,
          ),
          if (billing && ['open', 'kot_sent'].contains(r['status']))
            action(
              'Send pending KOT',
              () => mutate('orders/$id/kot', {}, key: 'kot-${stamp()}'),
              light: true,
            ),
        ],
      ),
      if (can('settle_bill') &&
          due > 0 &&
          !['settled', 'void'].contains(r['status']))
        action('Settle ${money(due)}', () async {
          final m = await payment();
          if (m == null || !await confirm('Confirm $m received?', money(due)))
            return;
          final key = 'native-$id-${r["paidPaise"] ?? 0}-$due';
          await mutate('payments/capture', {
            'orderId': id,
            'method': m,
            'amountPaise': due,
            'idempotencyKey': key,
          }, key: key);
        }),
    ]);
  }
}
