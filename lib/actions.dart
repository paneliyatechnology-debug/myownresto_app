part of 'main.dart';

int paise(String? text) {
  if (text == null || !RegExp(r'^\d{1,7}(\.\d{1,2})?$').hasMatch(text))
    throw const FormatException('Enter rupees with up to two decimal places');
  return (double.parse(text) * 100).round();
}

num quantity(String? value) {
  final n = num.tryParse(value ?? '');
  if (n == null || !n.isFinite || n <= 0 || n > 10000000)
    throw const FormatException('Enter a positive quantity');
  return n;
}

extension Additional on StationState {
  bool editable(RowData r) =>
      user['id'] != r['id'] &&
      r['role'] != 'owner' &&
      (user['role'] == 'owner' || r['role'] != 'manager');
  Future<List<RowData>> lookup(String path, {String? key}) async {
    var result = <RowData>[];
    await guard(() async {
      final value = await api(path);
      result = rows(key == null ? value : value[key]);
    });
    return result;
  }

  Future<RowData?> choose(String title, List<RowData> data) async {
    if (data.isEmpty) {
      toast('No options available · $title');
      return null;
    }
    return pick<RowData>(title, {
      for (final r in data)
        r: [
          r['code'],
          r['name'] ?? r['label'] ?? r['method'] ?? r['id'],
          r['unit'],
          if (r['amountPaise'] != null) money(r['amountPaise']),
        ].whereType<String>().join(' · '),
    });
  }

  Future<void> ask(String path, Map<String, String> fields, String title) =>
      form(
        title,
        fields,
        (v) => guard(() async {
          final data = await api(path, method: 'POST', body: v);
          if (!mounted) return;
          await showDialog<void>(
            context: context,
            builder: (c) => AlertDialog(
              title: Text(title),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: details(data is RowData ? data : {'result': data}),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(c),
                  child: const Text('Done'),
                ),
              ],
            ),
          );
        }),
      );
  Future<void> stockDocument(String kind) async {
    final purchase = kind == 'Purchase orders', transfer = kind == 'Transfers';
    final target = await choose(
      purchase
          ? 'Supplier'
          : transfer
          ? 'Destination'
          : 'Dish',
      (await lookup(
        purchase
            ? 'suppliers'
            : transfer
            ? 'outlets'
            : 'menu/items',
      )).where((r) => !transfer || r['id'] != user['outletId']).toList(),
    );
    if (target == null) return;
    final ingredients = await lookup('inventory/ingredients');
    final items = <RowData>[], labels = <String>[];
    while (true) {
      final line = await choose('Ingredient', ingredients);
      if (line == null) return;
      var added = false;
      await form(
        line['name'],
        {
          'qty': 'Quantity (${line["unit"]})',
          if (purchase) 'cost': 'Unit cost (₹)',
        },
        (v) async {
          final n = quantity(v['qty']);
          final cost = purchase ? paise(v['cost']) : 0;
          if (purchase && n * cost != (n * cost).round())
            throw const FormatException('Use whole paise for each line total');
          items.add({
            'ingredientId': line['id'],
            (transfer ? 'requestedQty' : 'quantity'): n,
            if (purchase) 'unitCostPaise': cost,
          });
          labels.add(
            '${line["name"]} × $n ${line["unit"]}${purchase ? " · ${money(n * cost)}" : ""}',
          );
          added = true;
        },
      );
      if (!added) return;
      ingredients.remove(line);
      if (ingredients.isEmpty) break;
      final next = await pick('${items.length} lines', {
        'more': 'Add ingredient',
        'done': 'Review',
      });
      if (next == null) return;
      if (next == 'done') break;
    }
    if (!await confirm('$kind · ${target["name"]}', labels.join('\n'))) return;
    if (purchase) {
      await mutate('purchase-orders', {
        'supplierId': target['id'],
        'items': items,
      });
    } else if (transfer) {
      await mutate('multi-outlet/transfers', {
        'sourceOutletId': user['outletId'],
        'destinationOutletId': target['id'],
        'lines': items,
      });
    } else {
      await form(
        'Save or replace recipe',
        {'portionSize': 'Portion size', 'instructions': 'Preparation'},
        (v) =>
            mutate('recipes', {...v, 'itemId': target['id'], 'items': items}),
      );
    }
  }

  Future<void> journal() async {
    final accounts = await lookup('accounting/accounts');
    final debit = await choose('Debit account', accounts);
    if (debit == null) return;
    accounts.remove(debit);
    final credit = await choose('Credit account', accounts);
    if (credit == null) return;
    await form(
      '${debit["code"]} Dr · ${credit["code"]} Cr',
      {'description': 'Description', 'value': 'Amount (₹)'},
      (v) async {
        final n = paise(v['value']);
        if (n == 0) return toast('Enter a positive amount');
        await mutate('accounting/journals', {
          'idempotencyKey': 'mobile-${stamp()}',
          'sourceType': 'manual',
          'description': v['description'],
          'lines': [
            {'accountCode': debit['code'], 'debitPaise': n, 'creditPaise': 0},
            {'accountCode': credit['code'], 'debitPaise': 0, 'creditPaise': n},
          ],
        });
      },
    );
  }

  Future<void> amount(
    String title,
    String path,
    String field, {
    RowData extra = const {},
    bool reason = false,
    bool zero = false,
  }) => form(title, {'amount': 'Amount (₹)', if (reason) 'reason': 'Reason'}, (
    v,
  ) async {
    final n = paise(v['amount']);
    if (n == 0 && !zero) return toast('Enter an amount above zero');
    await mutate(path, {
      ...extra,
      field: n,
      if (reason) 'varianceReason': v['reason'],
    });
  });
  List<Widget> tools(List<RowData> list) => [
    if (rows(records).isNotEmpty &&
        [
          'Orders',
          'Sales analysis',
          'Reports',
          'GST',
          'Ingredients',
          'Stock movements',
          'Purchase orders',
          'Expenses',
          'Shifts',
          'Journals',
          'Accounts',
          'Outlet ledger',
          'Trial balance',
          'Financial statements',
          'Cash sessions',
          'Receivables',
          'Reconciliation',
          'Consolidated sales',
          'Payments',
          'Plan history',
          'Activity',
          'Transfers',
          'Customers',
        ].contains(page))
      reportBar(list),
    if (page == 'Ingredients')
      block([
        heading('${list.where((r) => r["lowStock"] == true).length} low stock'),
        Text(
          '${list.length} ingredients · ${money(list.fold<num>(0, (a, r) => a + (num.tryParse("${r["balance"]}") ?? 0) * (r["costPerUnitPaise"] ?? 0)))} on hand',
        ),
      ], color: mint),
    if (['Purchase orders', 'Recipes', 'Transfers'].contains(page))
      action(
        {
              'Recipes': 'Create or update recipe',
              'Transfers': 'New transfer',
            }[page] ??
            'New purchase order',
        () => stockDocument(page),
      ),
    if (page == 'Recipes' && allowed('ai', 'view_reports'))
      action(
        'Suggest recipe',
        () => ask('recipes/ai-suggest', {
          'dishName': 'Dish',
          'portionSize': 'Portion',
        }, 'Recipe suggestion'),
        light: true,
      ),
    if (page == 'Journals') action('Post journal', journal),
    if (page == 'Cash sessions' &&
        !rows(records).any((r) => r['status'] == 'open'))
      action(
        'Open cash session',
        () => amount(
          'Opening cash',
          'accounting/cash-sessions/open',
          'openingCashPaise',
          zero: true,
        ),
      ),
    if (page == 'Receivables' && mayOpen(user, 'Customers'))
      action('Record credit', () async {
        final c = await choose('Customer', await lookup('customers'));
        if (c != null)
          await amount(
            c['name'],
            'accounting/receivables',
            'amountPaise',
            extra: {
              'customerId': c['id'],
              'customerName': c['name'],
              'idempotencyKey': 'credit-${stamp()}',
            },
          );
      }),
    if (page == 'Customers')
      action(
        'Add customer',
        () => form('New customer', {
          'name': 'Name',
          'phone': 'Phone',
        }, (v) => mutate('customers', v)),
      ),
    if (page == 'Tasks')
      action(
        'Add task',
        () => form('Task', {'title': 'Task title'}, (v) => mutate('tasks', v)),
      ),
    if (page == 'Outlets')
      action(
        'New outlet',
        () => form('Outlet', {
          'name': 'Name',
          'code': 'Code',
          'address': 'Address',
        }, (v) => mutate('outlets', v)),
      ),
    if (page == 'AI assistant')
      action(
        'Ask a question',
        () =>
            ask('ai/assistant', {'question': 'Your question'}, 'AI assistant'),
      ),
    if (page == 'QR codes' && can('edit_menu'))
      action('Generate table codes', () => mutate('qr-codes/tables', {})),
    if (page == 'Tables' && can('manage_outlets')) ...[
      action(
        'New area',
        () => form('Area', {
          'name': 'Area name',
        }, (v) => mutate('tables/areas', v)),
      ),
      action('Add table', () async {
        final area = await choose(
          'Area',
          await lookup('tables/live', key: 'areas'),
        );
        if (area != null)
          await form(
            'Add table',
            {'name': 'Name', 'code': 'Code', 'capacity': 'Seats'},
            (v) => mutate('tables', {
              ...v,
              'areaId': area['id'],
              'capacity': int.parse(v['capacity']!),
            }),
          );
      }, light: true),
    ],
    if (page == 'Coupons')
      action('New coupon', () async {
        final kind = await pick('Discount', {
          'percent': 'Percentage',
          'flat': 'Flat amount',
        });
        if (kind != null)
          await form(
            'New coupon',
            {
              'code': 'Code',
              'discount': kind == 'percent' ? 'Discount %' : 'Discount ₹',
              'min': 'Minimum bill ₹',
              'limit': 'Usage limit',
            },
            (v) => mutate('adstudio/coupons', {
              'code': v['code'],
              'discountType': kind,
              'discountValue': kind == 'percent'
                  ? int.parse(v['discount']!)
                  : paise(v['discount']),
              'minBillPaise': paise(v['min']),
              'usageLimit': int.parse(v['limit']!),
            }),
          );
      }),
    if (page == 'Campaigns')
      action('New campaign', () async {
        final kind = await pick('Channel', {
          'whatsapp': 'WhatsApp',
          'sms': 'SMS',
          'email': 'Email',
        });
        if (kind != null)
          await form('Create campaign', {
            'name': 'Campaign name',
            'segment': 'Segment',
            'messageText': 'Message',
          }, (v) => mutate('adstudio/campaigns', {...v, 'channel': kind}));
      }),
  ];
  List<Widget> rowActions(RowData r) {
    final id = r['id'], s = r['status'];
    final next = {
      'draft': 'submit',
      'submitted': 'approve',
      'approved': 'dispatch',
      'dispatched': 'receive',
      'received': 'reconcile',
    }[s];
    return [
      if (page == 'Staff' && editable(r))
        Wrap(
          spacing: 5,
          children: [
            action(
              'Edit staff',
              () => form('Update ${r["name"]}', {
                'name': 'Name',
                'phone': 'Phone',
              }, (v) => mutate('staff/$id', v, method: 'PATCH')),
              light: true,
            ),
            action(
              'Change PIN',
              () => form('Change PIN', {
                'pin': 'New PIN',
              }, (v) => mutate('staff/$id', v, method: 'PATCH')),
              light: true,
            ),
            action('Change role', () async {
              final role = await pick('Role', {
                'waiter': 'Waiter',
                'cashier': 'Cashier',
                'kitchen': 'Kitchen',
                if (user['role'] == 'owner') 'manager': 'Manager',
              });
              if (role != null &&
                  await confirm('Change role?', '${r["name"]} → $role'))
                await mutate('staff/$id', {'role': role}, method: 'PATCH');
            }, light: true),
          ],
        ),
      if (page == 'Ingredients')
        action('Adjust stock', () async {
          final k = await pick('Stock movement', {
            'purchase': 'Purchase',
            'wastage': 'Wastage',
            'adjustment': 'Adjust up or down',
          });
          if (k != null)
            await form(
              '${r["name"]} · $k',
              {
                'qty': k == 'adjustment' ? 'Signed change (+/−)' : 'Quantity',
                'reason': 'Reason',
              },
              (v) async {
                final n = k == 'adjustment'
                    ? num.parse(v['qty']!)
                    : quantity(v['qty']);
                if (!n.isFinite || n == 0) return toast('Invalid quantity');
                await mutate('inventory/movements', {
                  'ingredientId': id,
                  'movementType': k,
                  'deltaQty': k == 'wastage' ? -n : n,
                  'reason': v['reason'],
                });
              },
            );
        }, light: true),
      if (page == 'Purchase orders' && s == 'ordered')
        action('Receive goods', () async {
          if (await confirm(
            'Receive purchase?',
            'Add ${r["poNumber"]} to stock?',
          ))
            await mutate('purchase-orders/$id/receive', {});
        }),
      if (page == 'Shifts' && s == 'open')
        for (final k in ['cash_in', 'cash_out'])
          action(
            pretty(k),
            () => amount(
              pretty(k),
              'shifts/$id/movement',
              'amountPaise',
              extra: {'type': k},
            ),
            light: true,
          ),
      if (page == 'Journals' && s == 'posted')
        action(
          'Reverse entry',
          () => form('Reverse journal', {
            'reason': 'Reason',
          }, (v) => mutate('accounting/journals/$id/reverse', v)),
          light: true,
        ),
      if (page == 'Cash sessions' && s == 'open')
        action(
          'Close session',
          () => amount(
            'Counted cash',
            'accounting/cash-sessions/$id/close',
            'actualCashPaise',
            reason: true,
            zero: true,
          ),
        ),
      if (page == 'Receivables' &&
          !['void', 'paid', 'closed', 'cancelled'].contains(s))
        action('Collect payment', () async {
          final m = await payment();
          if (m != null)
            await amount(
              'Collect $m',
              'accounting/receivables/$id/collect',
              'amountPaise',
              extra: {'method': m, 'idempotencyKey': 'collect-${stamp()}'},
            );
        }),
      if (page == 'Customers') ...[
        action(
          'View ledger',
          () => guard(() async {
            final data = await api('customers/$id/ledger');
            if (mounted)
              await showDialog<void>(
                context: context,
                builder: (c) => AlertDialog(
                  title: Text(r['name']),
                  content: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: details({'ledger': data}),
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(c),
                      child: const Text('Close'),
                    ),
                  ],
                ),
              );
          }),
          light: true,
        ),
        for (final kind in ['wallet', 'loyalty'])
          action(
            pretty(kind),
            () => form(
              'Adjust $kind',
              {
                'delta': kind == 'wallet'
                    ? 'Change in ₹ (+/-)'
                    : 'Points (+/-)',
                'reason': 'Reason',
              },
              (v) async {
                final value = v['delta']!;
                await mutate('customers/$id/$kind', {
                  'reason': v['reason'],
                  if (kind == 'wallet')
                    'deltaPaise':
                        (value.startsWith('-') ? -1 : 1) *
                        paise(value.replaceFirst(RegExp('^[+-]'), ''))
                  else
                    'deltaPoints': int.parse(value),
                });
              },
            ),
            light: true,
          ),
      ],
      if (page == 'Tasks')
        action(
          'Toggle completion',
          () => mutate('tasks/$id/toggle', {}, method: 'PATCH'),
        ),
      if (page == 'Transfers' && next != null)
        action(pretty(next), () async {
          if (await confirm(
            '${pretty(next)} transfer?',
            recordTitle(r, 'Stock transfer'),
          ))
            await mutate('multi-outlet/transfers/$id/$next', {});
        }),
      if (page == 'Online menu' && can('edit_menu'))
        for (final k in r.keys.where((k) => r[k] is bool))
          SwitchListTile(
            title: Text(pretty(k)),
            value: r[k],
            onChanged: busy
                ? null
                : (v) =>
                      mutate('online-menu/settings', {k: v}, method: 'PATCH'),
          ),
      if (page == 'QR codes') ...[
        if (s == 'active' && r['qrToken'] != null)
          Center(
            child: CustomPaint(
              size: const Size.square(190),
              painter: CodePainter('${state["origin"]}/qr/${r["qrToken"]}'),
            ),
          ),
        if (can('edit_menu'))
          action(
            s == 'active' ? 'Disable QR' : 'Activate QR',
            () => mutate('qr-codes/$id', {
              'status': s == 'active' ? 'inactive' : 'active',
            }, method: 'PATCH'),
          ),
      ],
    ];
  }

  List<Widget> orderActions(RowData r) {
    if (page != 'Orders') return [];
    final id = r['id'], s = r['status'];
    final due = (r['totalPaise'] ?? 0) - (r['paidPaise'] ?? 0);
    return [
      if (!['void', 'settled'].contains(s))
        Wrap(
          spacing: 6,
          children: [
            if (can('void_bill') && (r['paidPaise'] ?? 0) == 0)
              action(
                'Void bill',
                () => form('Void ${r["orderNumber"]}', {
                  'reason': 'Reason',
                }, (v) => mutate('orders/$id/void', v)),
                light: true,
              ),
            if (can('settle_bill') && due > 1)
              action('Split payment', () async {
                final first = await payment();
                if (first == null) return;
                final second = await payment();
                if (second == null) return;
                await form('$first + $second', {'value': 'First payment ₹'}, (
                  v,
                ) async {
                  final n = paise(v['value']);
                  if (n <= 0 || n >= due)
                    return toast('Enter less than the balance due');
                  if (!await confirm(
                    'Confirm payment?',
                    '$first ${money(n)} + $second ${money(due - n)}',
                  ))
                    return;
                  final key = 'split-$id-$due';
                  await mutate('payments/settle', {
                    'orderId': id,
                    'splits': [
                      {
                        'method': first,
                        'amountPaise': n,
                        'idempotencyKey': '$key-1',
                      },
                      {
                        'method': second,
                        'amountPaise': due - n,
                        'idempotencyKey': '$key-2',
                      },
                    ],
                  }, key: key);
                });
              }, light: true),
          ],
        ),
      if (can('refund') && s == 'settled')
        action('Refund', () async {
          final p = await choose('Payment', await lookup('payments/order/$id'));
          if (p != null)
            await form('Refund', {'value': 'Amount ₹'}, (v) async {
              final n = paise(v['value']);
              if (n > 0 && await confirm('Confirm refund?', money(n)))
                await mutate('payments/${p["id"]}/refund', {'amountPaise': n});
            });
        }, light: true),
    ];
  }
}

class CodePainter extends CustomPainter {
  final QrImage qr;
  CodePainter(String url)
    : qr = QrImage(
        QrCode.fromData(data: url, errorCorrectLevel: QrErrorCorrectLevel.M),
      );
  @override
  void paint(Canvas c, Size s) {
    final unit = s.width / (qr.moduleCount + 8);
    final p = Paint()..isAntiAlias = false;
    for (int y = 0; y < qr.moduleCount; y++) {
      for (int x = 0; x < qr.moduleCount; x++) {
        if (qr.isDark(y, x))
          c.drawRect(
            Rect.fromLTWH((x + 4) * unit, (y + 4) * unit, unit, unit),
            p,
          );
      }
    }
  }

  @override
  bool shouldRepaint(CodePainter old) => true;
}
