part of 'main.dart';

String? loginIdentifier(String input) {
  final v = input.trim();
  if (v.contains('@')) {
    if (v.length > 254 ||
        v.contains('..') ||
        !RegExp(
          r'^[^@\s.][^@\s]*[^@\s.]@[^@\s.]+(?:\.[^@\s.]+)+$|^[^@\s.]@[^@\s.]+(?:\.[^@\s.]+)+$',
        ).hasMatch(v))
      return null;
    return v.toLowerCase();
  }
  final digits = v.replaceAll(RegExp(r'[\s()-]'), '');
  return RegExp(r'^\+?[1-9]\d{7,14}$').hasMatch(digits) ? digits : null;
}

String? operationFieldError(String field, String? raw) {
  final value = raw?.trim() ?? '';
  if (field == 'email')
    return value.isEmpty ||
            value.contains('@') && loginIdentifier(value) != null
        ? null
        : 'Enter a valid email address';
  if (value.isEmpty) return 'Required';
  if (const {'amount', 'cash', 'cost'}.contains(field)) {
    try {
      if (paise(value) == 0 && field == 'amount')
        return 'Enter an amount above zero';
    } on FormatException catch (error) {
      return error.message;
    }
  }
  if (field == 'qty' &&
      (!RegExp(r'^\d+(\.\d+)?$').hasMatch(value) ||
          double.tryParse(value)?.isFinite != true))
    return 'Enter a valid quantity';
  if (field == 'partySize' && !RegExp(r'^[1-9]\d*$').hasMatch(value))
    return 'Enter a positive whole number';
  if (field == 'time') {
    final parsed = DateTime.tryParse('${value}Z');
    if (parsed == null ||
        parsed.toIso8601String().substring(0, 16).replaceFirst('T', ' ') !=
            value) {
      return 'Use a valid date and time in YYYY-MM-DD HH:MM';
    }
  }
  return null;
}

extension Operations on StationState {
  Future<void> signOut() async {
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
        pin.clear();
        phone.clear();
      });
  }

  Future<void> form(
    String title,
    Map<String, String> fields,
    Future<void> Function(Map<String, String>) send,
  ) async {
    final values = <String, String>{};
    final key = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Form(
          key: key,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final f in fields.entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: TextFormField(
                      validator: (text) {
                        if (fields.containsKey('partySize')) {
                          final v = text?.trim() ?? '';
                          if (f.key == 'specialInstructions') return null;
                          if (f.key == 'phone' &&
                              !RegExp(
                                r'^\+?\d{7,15}$',
                              ).hasMatch(v.replaceAll(RegExp(r'[\s()-]'), '')))
                            return 'Enter a valid phone number';
                          if (f.key == 'partySize' &&
                              (int.tryParse(v) ?? 0) > 1000)
                            return 'Maximum 1000 guests';
                          if (f.key == 'time' &&
                              DateTime.tryParse(
                                    '${v.replaceAll(" ", "T")}:00+05:30',
                                  )?.isAfter(DateTime.now()) ==
                                  false)
                            return 'Choose a future time (IST)';
                        }
                        return operationFieldError(f.key, text);
                      },
                      obscureText: f.key == 'pin',
                      decoration: InputDecoration(labelText: f.value),
                      onChanged: (s) => values[f.key] = s.trim(),
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (ModalRoute.of(c)?.isCurrent == true &&
                  key.currentState!.validate()) {
                Navigator.pop(c, true);
              }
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

  Widget settings() => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 780),
      child: ListView(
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
            icon: locked
                ? Icons.lock_clock_outlined
                : Icons.person_outline_rounded,
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              ['MyOwnResto', state['version']].whereType<String>().join(' · '),
              style: const TextStyle(fontSize: 12, color: muted),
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
                setting(
                  Icons.credit_card,
                  gatewayPage,
                  () => open(gatewayPage),
                ),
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
              secondary: Icon(
                dim ? Icons.dark_mode_rounded : Icons.light_mode_outlined,
                color: accentInk,
              ),
              title: const Text('Dark mode'),
              subtitle: const Text('Full dark theme across the entire app'),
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
          setting(Icons.logout, 'Sign out', signOut),
        ],
      ),
    ),
  );
  Widget operations() {
    if (page == 'Settings') return settings();
    if (page == 'Apps') return apps();
    final list = filtered(currentRows)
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
      if (can('view_reports') &&
          ['Orders', 'Dashboard', 'Sales analysis'].contains(page))
        Spotlight(
          'Settled sales',
          money(sum),
          '${list.length} orders displayed',
        ),

      if (page == 'Orders' && !fullHistory && currentRows.length >= 100)
        block([
          const Text('Showing the latest 100 orders.'),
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
      if ([
        'Bookings',
        'Online orders',
        'Online menu',
        'QR codes',
      ].contains(page))
        deskControls(),
      if (page == 'Expenses')
        action(
          'Add expense',
          () => form(
            'Add cash expense',
            {'category': 'Category', 'amount': 'Amount in ₹'},
            (v) => mutate('expenses', {
              'category': v['category'],
              'amountPaise': paise(v['amount']),
            }),
          ),
        ),
      if (page == 'Staff')
        action('Add staff member', () async {
          final role = await pick('Choose role', {
            'waiter': 'Waiter',
            'kitchen': 'Kitchen',
            if (user['role'] == 'owner')
              'qr_display': 'QR Display · Screen only',
            'cashier': 'Cashier',
            if (user['role'] == 'owner') 'manager': 'Manager',
          });
          if (role != null)
            await form(
              'New staff',
              {
                'name': 'Name',
                'phone': 'Phone',
                'email': 'Login email (optional)',
                'pin': 'Staff PIN',
              },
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
              await mutate('inventory/ingredients', {
                'name': v['name'],
                'unit': v['unit'],
                'costPerUnitPaise': paise(v['cost']),
                'openingQty': double.parse(v['qty']!),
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
      if (page != 'Reports' &&
          page != gatewayPage &&
          records != null &&
          currentRows.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: TextFormField(
            key: ValueKey(page),
            initialValue: filter,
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
    return LayoutBuilder(
      builder: (context, constraints) {
        final singlePanel = [
          'Reports',
          'Printers',
          'Sync',
          'Plans',
          'Billing details',
          'My plan',
          gatewayPage,
          'AI assistant',
          'Kiosk',
          'Extended cloud sync',
        ].contains(page);
        final maxW = singlePanel
            ? (page == 'Reports' || page == 'Plans' ? 1080.0 : 820.0)
            : double.infinity;
        final effectiveWidth = constraints.maxWidth.clamp(0.0, maxW);
        final columns = singlePanel
            ? 1
            : ((effectiveWidth - 8) /
                      (312 *
                          (MediaQuery.textScalerOf(context).scale(14) / 14)
                              .clamp(1.0, 1.6)))
                  .floor()
                  .clamp(1, 4);
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxW),
            child: RefreshIndicator(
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
            ),
          ),
        );
      },
    );
  }

  Future<void> booking(bool reserve) => form(
    reserve ? 'Reservation' : 'Walk-in',
    {
      'guestName': 'Guest name',
      'phone': 'Phone',
      'partySize': 'Guests',
      'specialInstructions': 'Guest notes (optional)',
      if (reserve) 'time': 'YYYY-MM-DD HH:MM · IST',
    },
    (v) => mutate(reserve ? 'reservations' : 'waitlist', {
      'guestName': v['guestName'],
      'phone': v['phone'],
      'partySize': int.tryParse(v['partySize']!),
      'specialInstructions': v['specialInstructions'] ?? '',
      if (reserve) 'reservedAt': '${v["time"]!.replaceAll(" ", "T")}:00+05:30',
    }),
  );
  Future<void> cashShift([String? id]) => form(
    id == null ? 'Open shift' : 'Close shift',
    {'cash': 'Cash in ₹'},
    (v) async {
      await mutate(id == null ? 'shifts/open' : 'shifts/$id/close', {
        (id == null ? 'openingPaise' : 'actualPaise'): paise(v['cash']),
      });
    },
  );
  Widget record(RowData r) {
    if (page == 'Reports' && r.containsKey('grossSalesPaise'))
      return SalesOverview(
        SalesSummary(r),
        activeTab: reportTab,
        onTab: (t) => change(() => reportTab = t),
        quickReports: [
          for (final entry in <(String, IconData)>[
            ('Sales analysis', Icons.insights_rounded),
            ('GST', Icons.percent_rounded),
            ('Expenses', Icons.wallet_outlined),
            ('Consolidated sales', Icons.domain_outlined),
            ('Trial balance', Icons.balance_outlined),
            ('Financial statements', Icons.article_outlined),
            ('Cash sessions', Icons.point_of_sale_outlined),
            ('Reconciliation', Icons.fact_check_outlined),
          ])
            if (mayOpen(user, entry.$1))
              (entry.$1, entry.$2, () => open(entry.$1)),
        ],
      );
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
            setService('dine_in', selected: r);
            open('Billing');
          }),
        if (billing && s == 'free')
          action('Select', () {
            if (cart.isNotEmpty) {
              toast('Finish your current bill first');
              return;
            }
            setService('dine_in', selected: r);
            open('Billing');
          }),
      ], color: s == 'free' ? (nightView ? darkSurfaceAlt : mint) : panel);
    if (page == 'Orders' || page == 'Dashboard') return order(r);
    if (page == 'Kitchen') return kitchenTicket(r);
    if (page == 'Bookings') return guestCard(r);
    if (page == 'QR codes') return deskQr(r);
    if (page == 'Online menu') return deskMenu(r);
    if (page == 'Menu')
      return block([
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: SizedBox.square(dimension: 58, child: photo(r)),
          title: Text('$label'),
          subtitle: Text(money(price(r))),
          value: r['isAvailable'] == true,
          onChanged: busy
              ? null
              : (v) => mutate('menu/items/$id/availability', {
                  'isAvailable': v,
                }, method: 'PATCH'),
        ),
        const Divider(),
        ...dishActions(r),
      ]);
    if (page == 'Online orders') return webOrder(r);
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
      if (page == 'Billing details' && r['buyer'] is! RowData)
        const Text('Add billing details to personalise your invoices.')
      else
        ...details(page == 'Billing details' ? r['buyer'] : r),
    ]);
  }

  Widget order(RowData r) {
    final id = r['id'], due = (r['totalPaise'] ?? 0) - (r['paidPaise'] ?? 0);
    final rawStatus = (r['status'] ?? 'open').toString();
    final status = pretty(rawStatus);
    final settled = rawStatus == 'settled';
    final voided = rawStatus == 'void';
    final statusBg = settled
        ? (nightView ? const Color(0xff193b2c) : mint)
        : voided
        ? (nightView ? const Color(0xff3f1d1d) : const Color(0xfffce1df))
        : (nightView ? const Color(0xff3b2d18) : const Color(0xffffead8));
    final statusFg = settled
        ? (nightView ? const Color(0xff7ee2a8) : ink)
        : voided
        ? (nightView ? const Color(0xffff8a80) : const Color(0xffb42318))
        : (nightView ? apricot : rust);
    final paymentMode = r['paymentMode']?.toString();
    final orderType = [
      pretty(r['orderType'] ?? ''),
      r['tableCode'],
    ].whereType<String>().where((s) => s.isNotEmpty).join(' · ');
    return block([
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: statusBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              settled
                  ? Icons.check_circle_outline_rounded
                  : voided
                  ? Icons.block_rounded
                  : Icons.receipt_long_rounded,
              size: 19,
              color: statusFg,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${r["orderNumber"]}',
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  displayValue('createdAt', r['createdAt'] ?? ''),
                  style: const TextStyle(color: muted, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                money(r['totalPaise'] ?? 0),
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: voided ? captionInk : accentInk,
                  decoration: voided ? TextDecoration.lineThrough : null,
                ),
              ),
              if (due > 0 && !voided)
                Text(
                  'Due ${money(due)}',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: nightView ? apricot : rust,
                  ),
                )
              else if (settled)
                Text(
                  'Paid',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: nightView ? const Color(0xff7ee2a8) : jade,
                  ),
                ),
            ],
          ),
        ],
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Container(
            decoration: BoxDecoration(
              color: statusBg,
              borderRadius: BorderRadius.circular(20),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: statusFg,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  status,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: statusFg,
                  ),
                ),
              ],
            ),
          ),
          if (orderType.isNotEmpty)
            Container(
              decoration: BoxDecoration(
                color: subPanel,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: lineColor),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              child: Text(
                orderType,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: labelInk,
                ),
              ),
            ),
          if (paymentMode != null && paymentMode.isNotEmpty)
            Container(
              decoration: BoxDecoration(
                color: subPanel,
                borderRadius: BorderRadius.circular(20),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              child: Text(
                paymentMode == 'upi' ? 'UPI' : pretty(paymentMode),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: captionInk,
                ),
              ),
            ),
        ],
      ),
      const Padding(
        padding: EdgeInsets.only(top: 6),
        child: Divider(height: 1),
      ),
      ExpansionTile(
        key: PageStorageKey(('actions', scope, id)),
        tilePadding: EdgeInsets.zero,
        dense: true,
        minTileHeight: 38,
        title: const Row(
          children: [
            Icon(Icons.tune_rounded, size: 15, color: jade),
            SizedBox(width: 6),
            Text(
              'Bill & actions',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
            ),
          ],
        ),
        children: [
          LayoutBuilder(
            builder: (context, box) {
              final buttons = <Widget>[
                ...orderActions(r),
                if (can('settle_bill') && r['status'] != 'void')
                  action(
                    'Download bill PDF',
                    () => saveInvoice(r),
                    light: true,
                    compact: true,
                    icon: Icons.picture_as_pdf_outlined,
                  ),
                if (can('settle_bill'))
                  action(
                    'Print bill',
                    () => printBill(r),
                    light: true,
                    compact: true,
                    icon: Icons.print_outlined,
                  ),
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
                  compact: true,
                  icon: Icons.list_alt_rounded,
                ),
                if (billing && ['open', 'kot_sent'].contains(r['status']))
                  action(
                    'Send pending KOT',
                    () => mutate('orders/$id/kot', {}, key: 'kot-${stamp()}'),
                    light: true,
                    compact: true,
                    icon: Icons.soup_kitchen_outlined,
                  ),
              ];
              final count =
                  (box.maxWidth /
                          (128 *
                              MediaQuery.textScalerOf(context).scale(13) /
                              13))
                      .floor()
                      .clamp(2, 4);
              return Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final button in buttons)
                    SizedBox(
                      width: (box.maxWidth - 6 * (count - 1)) / count,
                      child: button,
                    ),
                ],
              );
            },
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
