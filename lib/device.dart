part of 'main.dart';

extension DeviceTools on StationState {
  Future<void> configureKiosk(RowData r) async {
    final languages = List<String>.from(r['languages']);
    final selected = List<String>.from(r['selectedLanguages'] ?? languages);
    int seconds = r['idleTimeoutSeconds'];
    final save = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, refresh) => AlertDialog(
          title: const Text('Kiosk on this device'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  initialValue: '$seconds',
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Timeout (15–900 seconds)',
                  ),
                  onChanged: (v) =>
                      refresh(() => seconds = int.tryParse(v) ?? 0),
                ),
                for (final l in languages)
                  CheckboxListTile(
                    title: Text(l),
                    value: selected.contains(l),
                    onChanged: (yes) => refresh(() {
                      if (yes == true) {
                        selected.add(l);
                      } else {
                        selected.remove(l);
                      }
                    }),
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
              onPressed: selected.isEmpty || seconds < 15 || seconds > 900
                  ? null
                  : () => Navigator.pop(c, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (save == true)
      await guard(() async {
        await call('kiosk', {
          'config': {
            'idleTimeoutSeconds': seconds,
            'selectedLanguages': selected,
          },
        });
        await load(page);
      });
  }

  Future<void> editBuyer(RowData r) async {
    final code = await pick<String>(
      'Place of supply',
      Map<String, String>.from(r['states']),
    );
    if (code == null) return;
    final registered = await pick('Tax registration', {
      true: 'GST registered',
      false: 'Unregistered',
    });
    if (registered == null) return;
    await form(
      'Billing details',
      {
        'name': 'Legal name',
        'address': 'Billing address',
        if (registered) 'gstin': 'GSTIN',
      },
      (v) => mutate('saas/buyer', {
        'name': v['name'],
        'address': v['address'],
        'state': code,
        'gstin': v['gstin']?.toUpperCase() ?? '',
      }, method: 'PATCH'),
    );
  }

  List<Widget> deviceActions(RowData r) {
    final id = r['id'], s = r['status'];
    final bridge =
        r['rawPayload'] is Map && r['rawPayload']['mode'] == 'bridge';
    final base = bridge ? 'swiggy/orders/$id' : 'growth/aggregator/$id';
    const transitions = {
      'new': ['accept', 'rejected'],
      'pending': ['accept', 'rejected'],
      'accepted': ['preparing'],
      'preparing': ['ready'],
      'ready': ['picked_up'],
      'picked_up': ['delivered'],
    };
    return [
      if (page == 'Kiosk') ...[
        action('Configure device', () => configureKiosk(r)),
        action(
          'Export kiosk JSON',
          () => guard(() async {
            final data = {
              ...r,
              'languages': r['selectedLanguages'] ?? r['languages'],
            }..remove('selectedLanguages');
            await call('export', {
              'name': 'kiosk-config.json',
              'mime': 'application/json',
              'bytes': base64Encode(utf8.encode(jsonEncode(data))),
            });
          }),
          light: true,
        ),
      ],
      if (page == 'Billing details')
        action('Edit billing details', () => editBuyer(r)),
      if (page == 'Purchase orders')
        action(
          'Download purchase order PDF',
          () => saveInvoice(r, purchase: true),
        ),
      if (page == 'Hierarchy')
        for (final k in ['organizations', 'brands', 'terminals'])
          action(
            'Add ${k.substring(0, k.length - 1)}',
            () => form(
              pretty(k),
              {
                'name': 'Name',
                if (k == 'terminals')
                  'terminalCode': 'Terminal code'
                else
                  'code': 'Code',
              },
              (v) => mutate('multi-outlet/$k', {
                ...v,
                if (k == 'terminals') 'outletId': user['outletId'],
              }),
            ),
            light: true,
          ),
      if (page == 'Aggregator orders')
        for (final step in transitions[s] ?? <String>[])
          action(pretty(step), () async {
            if (!await confirm(
              '${pretty(step)}?',
              recordTitle(r, 'Channel order'),
            ))
              return;
            if (step == 'accept') {
              await mutate('$base/accept', {});
            } else {
              await mutate('$base/status', {'status': step}, method: 'PATCH');
            }
          }),
      if (page == 'Tables' &&
          billing &&
          r['activeOrderId'] != null &&
          s != 'billed')
        action('Merge tables', () async {
          final other = await choose(
            'Move bill to',
            rows(records)
                .where(
                  (t) =>
                      t['id'] != id &&
                      t['status'] != 'billed' &&
                      t['activeOrderId'] != null,
                )
                .toList(),
          );
          if (other != null &&
              await confirm('Merge bills?', '${r["name"]} → ${other["name"]}'))
            await mutate('tables/merge', {
              'sourceTableId': id,
              'targetTableId': other['id'],
            });
        }, light: true),
      if (page == 'Online orders')
        for (final step
            in const {
                  'pending': ['rejected'],
                  'preparing': ['ready'],
                  'ready': ['completed'],
                }[r['onlineStatus']] ??
                <String>[])
          action(pretty(step), () async {
            if (await confirm('Mark $step?', recordTitle(r, 'Online order')))
              await mutate('online-orders/$id/status', {'status': step});
          }),
      if (page == 'Orders' && ['open', 'kot_sent'].contains(s))
        Wrap(
          spacing: 6,
          children: [
            if (can('settle_bill'))
              action('Mark billed', () async {
                if (await confirm('Mark billed?', recordTitle(r, 'Bill')))
                  await mutate('orders/$id/bill', {});
              }, light: true),
            if (can('give_discount'))
              action('Discount', () async {
                final type = await pick('Discount type', {
                  'percent': 'Percent',
                  'flat': 'Amount',
                  'none': 'Remove discount',
                });
                if (type == null) return;
                if (type == 'none') {
                  await mutate('orders/$id/discount', {
                    'discountType': 'none',
                    'discountValue': 0,
                  }, method: 'PATCH');
                  return;
                }
                await form(
                  'Apply discount',
                  {'amount': type == 'flat' ? 'Amount ₹' : 'Percent'},
                  (v) => mutate('orders/$id/discount', {
                    'discountType': type,
                    'discountValue': type == 'flat'
                        ? paise(v['amount'])
                        : int.parse(v['amount']!),
                  }, method: 'PATCH'),
                );
              }, light: true),
          ],
        ),
    ];
  }
}
