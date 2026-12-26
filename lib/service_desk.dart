part of 'main.dart';

DateTime? deskTime(dynamic stamp) => DateTime.tryParse('$stamp')?.toUtc();
String deskStamp(dynamic stamp) {
  final t = deskTime(stamp)?.add(const Duration(hours: 5, minutes: 30));
  return t == null ? '' : '${t.toString().substring(0, 16)} IST';
}

String deskStatus(RowData r) =>
    r['onlineStatus'] == 'ready' && r['served'] == true
    ? 'served'
    : '${r['onlineStatus']}';
bool deskCash(RowData r) =>
    ['cash_at_outlet', 'pay_at_pickup'].contains(r['paymentMethod']) &&
    ['pending', 'accepted', 'preparing', 'ready'].contains(r['onlineStatus']) &&
    !(r['scheduledAt'] != null && r['onlineStatus'] == 'pending') &&
    !['confirmed', 'refund_review', 'refunded'].contains(r['paymentStatus']);
bool deskAccept(RowData r, DateTime now) {
  final start = deskTime(r['scheduledAt']);
  if (start == null) return r['scheduledAt'] == null;
  return (r['partySize'] == null || !now.isBefore(start)) &&
      now.isBefore(start.add(Duration(minutes: r['slotMinutes'] ?? 90)));
}

bool deskSeat(RowData r, DateTime now) {
  if (r['online'] == true || r['tableCode'] == null) return false;
  final start = deskTime(r['reservedAt']);
  if (start == null) return r['status'] == 'notified';
  return ['confirmed', 'pending'].contains(r['status']) &&
      !now.isBefore(start) &&
      now.isBefore(
        start.add(Duration(minutes: r['expectedDurationMinutes'] ?? 90)),
      );
}

String deskSvg(String url) {
  final q = CodePainter(url).qr;
  final n = q.moduleCount + 8;
  final path = StringBuffer();
  for (int y = 0; y < q.moduleCount; y++) {
    for (int x = 0; x < q.moduleCount; x++) {
      if (q.isDark(y, x)) path.write('M${x + 4} ${y + 4}h1v1h-1z');
    }
  }
  return '<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 $n $n" shape-rendering="crispEdges"><rect width="100%" height="100%" fill="white"/><path d="$path"/></svg>';
}

extension ServiceDesk on StationState {
  Widget deskButtons(List<Widget> buttons) =>
      Wrap(spacing: 6, runSpacing: 6, children: buttons);
  void deskOpen(String name, String search) {
    open(name);
    if (page == name) change(() => filter = search);
  }

  Future<void> publicPage(String path) => guard(() async {
    await call('guestLink', {'path': path});
  });
  Widget deskControls() {
    if (page == 'Bookings') {
      return block([
        deskButtons([
          for (final h in [false, true])
            action(h ? 'History' : 'Active', () async {
              if (h == fullHistory) return;
              change(() {
                fullHistory = h;
                records = null;
                selectedType = 'All';
                filter = '';
              });
              await load(page);
            }, light: h != fullHistory),
          if (!fullHistory) ...[
            action('Add guest', () => booking(false), light: true),
            action('Reserve', () => booking(true), light: true),
          ],
        ]),
        deskButtons([
          for (final type in ['All', 'Waitlist', 'Reservations'])
            action(
              '$type · ${currentRows.where((r) => type == 'All' || (r['reservedAt'] == null) == (type == 'Waitlist')).length}',
              () => change(() => selectedType = type),
              compact: true,
              light: selectedType != type,
            ),
        ]),
      ]);
    }
    final data = currentRows.where(
      (r) => selectedType == 'All' || r['source'] == selectedType,
    );
    return block([
      deskButtons([
        for (final name in ['Online orders', 'QR codes', 'Online menu'])
          if (mayOpen(user, name))
            action(name, () => open(name), light: page != name, compact: true),
        action(
          'Public menu',
          () => publicPage('/menu/${user["outletId"]}'),
          light: true,
          compact: true,
        ),
      ]),
      if (page == 'Online orders') ...[
        deskButtons([
          for (final v in {
            'All',
            ...currentRows.map((r) => '${r["source"]}'),
            selectedType,
          })
            action(
              pretty(v),
              () => change(() {
                selectedType = v;
                selectedStatus = 'All';
              }),
              light: selectedType != v,
              compact: true,
            ),
        ]),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final s in {
                'All',
                'pending',
                'preparing',
                'ready',
                ...data.map(deskStatus),
                selectedStatus,
              })
                Padding(
                  padding: const EdgeInsets.only(right: 5),
                  child: action(
                    '${pretty(s)} · ${data.where((r) => s == "All" || deskStatus(r) == s).length}',
                    () => change(() => selectedStatus = s),
                    light: selectedStatus != s,
                    compact: true,
                  ),
                ),
            ],
          ),
        ),
      ],
      if (page == 'QR codes' && can('edit_menu'))
        deskButtons([
          action('New QR', createDeskQr),
          if (business.tables)
            action(
              'Generate table codes',
              () => mutate('qr-codes/tables', {}),
              light: true,
            ),
          if (currentRows.any((r) => r['status'] == 'active'))
            action('Print sheet', printDeskCodes, light: true),
        ]),
    ]);
  }

  Widget guestCard(RowData r) {
    final now = DateTime.now(), start = deskTime(r['reservedAt']);
    final status = r['status'],
        phone = '${r["phone"]}',
        name = '${r["guestName"]}';
    final url = '${start == null ? "waitlist" : "reservations"}/${r["id"]}';
    Future<void> move(String s) async {
      if (await confirm(
        '${pretty(s)}?',
        '$name · ${r["tableCode"] ?? phone}',
      )) {
        await mutate(url, {
          'status': s,
          if (s == 'seated' && r['assignedTableId'] != null)
            'tableId': r['assignedTableId'],
        }, method: 'PATCH');
      }
    }

    return block([
      heading('$name · ${r["partySize"]} guests'),
      Text(
        [
          if (r['token'] != null) r['token'],
          pretty('$status'),
          if (r['tableCode'] != null) 'Table ${r["tableCode"]}',
        ].join(' · '),
      ),
      Text(deskStamp(r['reservedAt'] ?? r['createdAt'])),
      if ('${r["specialInstructions"] ?? ""}'.isNotEmpty)
        Text(r['specialInstructions']),
      deskButtons([
        action(
          phone,
          () => publicPage('tel:$phone'),
          light: true,
          compact: true,
          icon: Icons.phone_outlined,
        ),
        if (!fullHistory &&
            ['waiting', 'notified', 'confirmed', 'pending'].contains(status))
          if (r['online'] == true) ...[
            if (mayOpen(user, 'Online orders'))
              action('Online order', () => deskOpen('Online orders', phone))
            else
              const Text('Check in from Online orders'),
          ] else ...[
            if (status == 'waiting' && start == null)
              action('Match table', () => mutate('$url/match-table', {})),
            if (deskSeat(r, now))
              action(
                start == null ? 'Seat guest' : 'Check in',
                () => move('seated'),
              ),
            if (start == null && status == 'notified')
              action('Return to queue', () => move('waiting'), light: true),
            if (start == null ? status == 'notified' : !now.isBefore(start))
              action('No show', () => move('no_show'), light: true),
            action('Cancel entry', () => move('cancelled'), light: true),
          ],
      ]),
    ]);
  }

  Widget webOrder(RowData r) {
    final s = r['onlineStatus'],
        paid = r['paymentStatus'] == 'confirmed',
        kot = r['kotCreated'] == true;
    final id = r['id'],
        number = '${r["orderNumber"]}',
        total = money(r['totalPaise'] ?? 0);
    final phone = '${r["customerPhone"] ?? ""}';
    Future<void> step(String next) async {
      if (next != 'rejected' || await confirm('Reject order?', number))
        await mutate('online-orders/$id/status', {'status': next});
    }

    return block([
      heading('$number · $total'),
      Text(
        [
          pretty(deskStatus(r)),
          pretty('${r["orderType"]}'),
          if (r['tableCode'] != null) 'Table ${r["tableCode"]}',
          if (r['partySize'] != null) '${r["partySize"]} guests',
        ].join(' · '),
      ),
      Text('${r["customerName"] ?? "Guest"} · $phone'),
      Text(deskStamp(r['scheduledAt'] ?? r['createdAt'])),
      if ("${r["customerNotes"] ?? ""}".isNotEmpty) Text(r["customerNotes"]),
      if (r['deliveryAddress'] != null) Text('${r["deliveryAddress"]}'),
      const Divider(),
      for (final item in rows(r['itemsSnapshot'] ?? r['items'])) ...[
        Row(
          children: [
            Expanded(
              child: Text(
                '${item["quantity"]} × ${item["itemName"] ?? item["name"]}',
              ),
            ),
            if (item['lineTotalPaise'] != null)
              Text(money(item['lineTotalPaise'])),
          ],
        ),
        if (item['variantName'] != null) Text('${item["variantName"]}'),
        for (final a in rows(item['addons'])) Text('+ ${a["name"]}'),
        if (item['notes'] != null) Text('${item["notes"]}'),
      ],
      const Divider(),
      Text(
        '${pretty('${r["paymentMethod"]}')} · ${pretty('${r["paymentStatus"]}')}',
      ),
      if (r['paymentStatus'] == 'refund_review' ||
          s == 'payment_failed' && paid)
        const Text('Check the gateway payment before any refund.'),
      if (r['testPaymentVerified'] == true) const Text('Test payment only'),
      deskButtons([
        if (s == 'pending') ...[
          if (deskAccept(r, DateTime.now()))
            action(
              r['partySize'] != null
                  ? 'Check in & KOT'
                  : business.kitchen
                  ? 'Accept & KOT'
                  : 'Accept',
              () => step('accepted'),
            )
          else
            const Text('Outside check-in window'),
          if (!paid) action('Reject', () => step('rejected'), light: true),
        ],
        if (s == 'accepted') action('Start preparing', () => step('preparing')),
        if (kot && ['preparing', 'ready'].contains(s) && r['served'] != true)
          if (mayOpen(user, 'Kitchen'))
            action('Kitchen tickets', () => deskOpen('Kitchen', number))
          else
            const Text('Update in Kitchen Display'),
        if (!kot && s == 'preparing') action('Mark ready', () => step('ready')),
        if (!kot && s == 'ready' && paid)
          action('Complete order', () => step('completed')),
        if ((can('settle_bill') || user['role'] == 'owner') && deskCash(r))
          action('Confirm cash', () async {
            if (await confirm(
              'Cash received?',
              '$number · Confirm receipt of $total in cash.',
            ))
              await mutate('online-orders/$id/confirm-payment', {});
          }),
        if (r['trackingToken'] != null)
          action(
            'Track',
            () => publicPage(
              '/track/${r["orderId"]}?token=${Uri.encodeComponent(r["trackingToken"])}',
            ),
            light: true,
          ),
        if (phone.isNotEmpty)
          action('Call', () => publicPage('tel:$phone'), light: true),
      ]),
    ]);
  }

  String codeUrl(RowData r) => '${state["origin"]}/qr/${r["qrToken"]}';
  Future<void> createDeskQr() async {
    final type = await pick<String>('New QR', {
      if (business.tables) 'table_ordering': 'Table ordering',
      'outlet_menu': 'Outlet menu',
      'takeaway': 'Takeaway',
      'pickup': 'Pickup',
      'campaign': 'Campaign',
    });
    if (type == null || !mounted) return;
    String? table;
    if (type == 'table_ordering') {
      try {
        final data = await api('tables');
        if (!mounted) return;
        table = await pick<String>('Choose table', {
          for (final t in rows(data['tables']))
            t['id']: '${t["code"]} · ${t["name"]}',
        });
        if (table == null) return;
      } catch (e) {
        failed(e);
        return;
      }
    }
    if (!mounted) return;
    await form(
      'Create QR',
      {'label': 'Label'},
      (v) => mutate('qr-codes', {
        'outletId': user['outletId'],
        'qrType': type,
        'label': v['label'],
        if (table != null) 'tableId': table,
      }),
    );
  }

  Future<void> printDeskCodes() => guard(() async {
    final doc = pw.Document();
    final codes = currentRows.where((r) => r['status'] == 'active').toList();
    for (final group in codes.slices(6)) {
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (_) => pw.Wrap(
            children: [
              for (final r in group)
                pw.SizedBox(
                  width: 225,
                  height: 225,
                  child: pw.Column(
                    children: [
                      pw.BarcodeWidget(
                        barcode: pw.Barcode.qrCode(),
                        data: codeUrl(r),
                        width: 167,
                        height: 167,
                      ),
                      pw.SizedBox(height: 12),
                      pw.Text('${r["tableCode"] ?? r["label"]}', maxLines: 1),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
    }
    final bytes = await doc.save();
    await Printing.layoutPdf(onLayout: (_) => bytes);
  });
  Widget deskQr(RowData r) {
    final active = r['status'] == 'active',
        url = codeUrl(r),
        path = 'qr-codes/${r["id"]}';
    return block([
      heading('${r["label"]} · ${r["status"]}'),
      Text('${pretty(r["qrType"])} ${r["tableCode"] ?? ""}'),
      if (active)
        Center(
          child: ColoredBox(
            color: Colors.white,
            child: CustomPaint(
              size: const Size.square(185),
              painter: CodePainter(url),
            ),
          ),
        ),
      deskButtons([
        if (active) ...[
          action('Open QR', () => publicPage('/qr/${r["qrToken"]}')),
          action(
            'Save SVG',
            () => guard(() async {
              await call('export', {
                'name': 'QR-${r["id"]}.svg',
                'mime': 'image/svg+xml',
                'bytes': base64Encode(utf8.encode(deskSvg(url))),
              });
            }),
            light: true,
          ),
          action('Copy link', () async {
            await Clipboard.setData(ClipboardData(text: url));
            toast('Link copied');
          }, light: true),
        ],
        if (can('edit_menu')) ...[
          action(
            active ? 'Deactivate' : 'Activate',
            () => mutate(path, {
              'status': active ? 'inactive' : 'active',
            }, method: 'PATCH'),
            light: true,
          ),
          action('Regenerate', () async {
            if (await confirm(
              'Replace QR?',
              'Previously printed codes will stop working.',
            ))
              await mutate(path, {'regenerate': true}, method: 'PATCH');
          }, light: true),
        ],
      ]),
    ]);
  }

  Widget deskMenu(RowData r) => block([
    heading('${r["displayName"] ?? "Online menu"}'),
    Text('${r["openingHoursText"] ?? ""} · ${r["estimatedPrepMinutes"]} min'),
    if (can('edit_menu'))
      action('Menu settings & booking hours', () async {
        final result = await showDialog<RowData>(
          context: context,
          builder: (_) => DeskSettings(r),
        );
        if (result != null && mounted)
          await mutate('online-menu/settings', result, method: 'PATCH');
      }),
    for (final k in [
      'onlineOrderingEnabled',
      'qrOrderingEnabled',
      if (business.tables) 'dineInEnabled',
      'takeawayEnabled',
      'pickupEnabled',
      'deliveryEnabled',
      'guestCheckoutEnabled',
      'allowCancelBeforePreparing',
    ])
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(pretty(k)),
        value: r[k] == true,
        onChanged: busy || !can('edit_menu')
            ? null
            : (v) => mutate('online-menu/settings', {k: v}, method: 'PATCH'),
      ),
  ]);
}

class DeskSettings extends StatefulWidget {
  const DeskSettings(this.data, {super.key});
  final RowData data;
  @override
  State<DeskSettings> createState() => _DeskSettingsState();
}

class _DeskSettingsState extends State<DeskSettings> {
  final form = GlobalKey<FormState>();
  static const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const fields = [
    'displayName',
    'outletSlug',
    'locationText',
    'openingHoursText',
    'brandColor',
    'estimatedPrepMinutes',
    'slotMinutes',
  ];
  late final policy = widget.data['bookingPolicy'] ?? {};
  late final values = <String, dynamic>{
    ...widget.data,
    'slotMinutes': policy['slotMinutes'] ?? 90,
  };
  late bool advance = policy['advance'] == true;
  late List week = jsonDecode(
    jsonEncode(
      policy['week'] ??
          List.generate(
            7,
            (_) => [
              {'open': '00:00', 'close': '00:00'},
            ],
          ),
    ),
  );
  Future<void> edit(Map shift, String field) async {
    final parts = shift[field].split(':');
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.parse(parts[0]),
        minute: int.parse(parts[1]),
      ),
    );
    if (t != null && mounted)
      setState(
        () => shift[field] =
            '${t.hour.toString().padLeft(2, "0")}:${t.minute.toString().padLeft(2, "0")}',
      );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Online menu'),
    content: SingleChildScrollView(
      child: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final k in fields)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TextFormField(
                  initialValue: '${values[k] ?? ""}',
                  decoration: InputDecoration(
                    labelText: k == 'slotMinutes'
                        ? 'Table duration (min)'
                        : pretty(k),
                  ),
                  onChanged: (s) => values[k] = s.trim(),
                  validator: (s) {
                    final v = s?.trim() ?? '';
                    if (k.endsWith('Minutes')) {
                      final n = int.tryParse(v);
                      final slot = k == 'slotMinutes';
                      if (n == null ||
                          n < (slot ? 15 : 0) ||
                          n > (slot ? 480 : 1440))
                        return slot ? '15–480 minutes' : '0–1440 minutes';
                    }
                    if (k == 'brandColor' &&
                        !RegExp(r'^#[a-fA-F0-9]{6}$').hasMatch(v))
                      return 'Use #123456';
                    if (['displayName', 'outletSlug'].contains(k) && v.isEmpty)
                      return 'Required';
                    return null;
                  },
                ),
              ),
            const Text('Booking hours · IST'),
            Wrap(
              children: [
                for (final open in ['10:00', '00:00'])
                  TextButton(
                    onPressed: () => setState(
                      () => week = List.generate(
                        7,
                        (_) => [
                          {
                            'open': open,
                            'close': open == '00:00' ? open : '23:00',
                          },
                        ],
                      ),
                    ),
                    child: Text(
                      open == '00:00'
                          ? '24 hours daily'
                          : '10 AM – 11 PM daily',
                    ),
                  ),
              ],
            ),
            for (int i = 0; i < 7; i++)
              Column(
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(days[i]),
                    value: week[i].isNotEmpty,
                    onChanged: (on) => setState(
                      () => week[i] = on
                          ? [
                              {'open': '10:00', 'close': '23:00'},
                            ]
                          : [],
                    ),
                  ),
                  for (final shift in week[i])
                    Wrap(
                      children: [
                        for (final field in ['open', 'close'])
                          TextButton(
                            onPressed: () => edit(shift, field),
                            child: Text('$field ${shift[field]}'),
                          ),
                      ],
                    ),
                  if (week[i].isNotEmpty)
                    TextButton(
                      onPressed: () => setState(() {
                        if (week[i].length == 1) {
                          week[i] = [
                            {'open': '10:00', 'close': '15:00'},
                            {'open': '18:00', 'close': '23:00'},
                          ];
                        } else {
                          week[i].removeLast();
                        }
                      }),
                      child: Text(
                        week[i].length == 1 ? 'Split day' : 'Remove shift',
                      ),
                    ),
                ],
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Offer advance payment'),
              value: advance,
              onChanged: (v) => setState(() => advance = v),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (!form.currentState!.validate()) return;
          Navigator.pop(context, <String, dynamic>{
            for (final k in fields)
              if (!k.endsWith('Minutes')) k: values[k] ?? '',
            'estimatedPrepMinutes': int.parse(
              '${values["estimatedPrepMinutes"]}',
            ),
            'bookingPolicy': {
              'slotMinutes': int.parse('${values["slotMinutes"]}'),
              'advance': advance,
              'week': week,
            },
          });
        },
        child: const Text('Save'),
      ),
    ],
  );
}
