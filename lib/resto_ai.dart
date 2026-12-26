part of 'main.dart';

extension RestoAI on StationState {
  Future<void> askResto(String q, {Map? preview, VoidCallback? applied}) =>
      guard(() async {
        final before = scope;
        if (q.length > 500) {
          toast('Use up to 500 characters');
          return;
        }
        final result =
            preview ??
            await api('ai/assistant', method: 'POST', body: {'question': q});
        if (!mounted || scope != before || page != 'AI assistant') return;
        final proposal = result['proposal'];
        final draft = result['draft'] == true;
        String edited = result['answer'];
        final follow = const {
          'sales': 'Sales',
          'discounts': 'Discounts',
          'average': 'Average bill',
          'voids': 'Void bills',
          'dishes': 'Top dishes',
        }[result['intent']];
        String? next;
        final canApply =
            proposal is Map &&
            proposal['outletId'] == user['outletId'] &&
            can('edit_menu') &&
            mayOpen(user, 'Menu');
        final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('MyOwnResto AI'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(q, style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 14),
                  if (draft)
                    TextFormField(
                      initialValue: edited,
                      minLines: 3,
                      maxLines: 10,
                      onChanged: (v) => edited = v,
                    )
                  else
                    Text(result['answer']),
                  if (follow != null)
                    Wrap(
                      children: [
                        for (final period in [
                          'Today',
                          'Yesterday',
                          'Last 7 days',
                        ])
                          TextButton(
                            onPressed: () {
                              next = '$follow $period';
                              Navigator.pop(c, false);
                            },
                            child: Text(period),
                          ),
                      ],
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(canApply ? 'Cancel' : 'Close'),
              ),
              if (draft)
                TextButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: const Text('Copy draft'),
                ),
              if (canApply)
                FilledButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: Text(
                    proposal['isAvailable'] == true
                        ? 'Enable item'
                        : 'Disable item',
                  ),
                ),
            ],
          ),
        );
        if (!mounted || scope != before || page != 'AI assistant') return;
        if (next != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && scope == before && page == 'AI assistant')
              askResto(next!);
          });
          return;
        }
        if (draft && ok == true) {
          await Clipboard.setData(ClipboardData(text: edited));
          if (mounted) toast('Draft copied. Nothing submitted.');
          return;
        }
        if (ok != true ||
            !canApply ||
            !mounted ||
            scope != before ||
            page != 'AI assistant' ||
            !can('edit_menu'))
          return;
        await api(
          'menu/items/${proposal["id"]}/availability',
          method: 'PATCH',
          body: {'isAvailable': proposal['isAvailable']},
        );
        if (!mounted || scope != before) return;
        _applyAvailability({
          proposal['id'] as String,
        }, proposal['isAvailable'] as bool);
        applied?.call();
        toast('Menu updated');
      });
}

class _DailyBriefing extends StatefulWidget {
  const _DailyBriefing({super.key, required this.identity, required this.run});
  final String identity;
  final Future<void> Function() run;
  @override
  State<_DailyBriefing> createState() => _DailyBriefingState();
}

class _DailyBriefingState extends State<_DailyBriefing> {
  bool enabled = false;
  String get id => 'ai.brief.${widget.identity}';
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final store = await SharedPreferences.getInstance();
      final active = store.getBool(id) ?? false;
      if (!mounted || !active) return;
      setState(() => enabled = true);
      final day = DateTime.now()
          .toUtc()
          .add(const Duration(minutes: 330))
          .toIso8601String()
          .substring(0, 10);
      if (store.getString('$id.day') == day || !mounted || !enabled) return;
      await widget.run();
      if (mounted) await store.setString('$id.day', day);
    } on Exception {
      // Local settings are optional on devices without persistent storage.
    }
  }

  @override
  Widget build(BuildContext context) => SwitchListTile.adaptive(
    contentPadding: EdgeInsets.zero,
    value: enabled,
    title: const Text('Daily briefing on first AI visit'),
    onChanged: (v) async {
      try {
        await (await SharedPreferences.getInstance()).setBool(id, v);
        if (mounted) setState(() => enabled = v);
      } on Exception {
        if (context.mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not save this preference.')),
          );
      }
    },
  );
}

const _aiToolLabels = <String, String>{
  'get_outlet_info': 'outlet',
  'get_sales_summary': 'sales',
  'get_dish_sales': 'dish sales',
  'get_expenses_summary': 'expenses',
  'get_recent_invoices': 'invoices',
  'get_tables_status': 'tables',
  'get_running_orders': 'running orders',
  'get_kitchen_status': 'kitchen KOTs',
  'get_online_orders': 'online orders',
  'search_menu': 'menu',
  'create_order_draft': 'order draft',
  'propose_menu_availability': 'menu update',
  'get_inventory_status': 'inventory',
  'get_recipe_details': 'recipe',
  'get_suppliers_and_purchase_orders': 'suppliers',
  'get_bookings_and_waitlist': 'bookings',
  'get_customers_summary': 'customers',
  'get_offers_and_campaigns': 'offers',
  'get_staff_and_tasks': 'staff & shifts',
};

int _lineEstimatePaise(RowData line) {
  final qty = (line['quantity'] as num?)?.toInt() ?? 1;
  final price = (line['unitPricePaise'] as num?)?.toInt() ?? 0;
  final gstRate = (line['gstRate'] as num?)?.toInt() ?? 0;
  final inclusive = line['gstMode'] == 'inclusive';
  final base = qty * price;
  final tax = ((base * gstRate) / (inclusive ? 100 + gstRate : 100)).round();
  return base + (inclusive ? 0 : tax);
}

int _lineTaxPaise(RowData line) {
  final qty = (line['quantity'] as num?)?.toInt() ?? 1;
  final price = (line['unitPricePaise'] as num?)?.toInt() ?? 0;
  final gstRate = (line['gstRate'] as num?)?.toInt() ?? 0;
  final inclusive = line['gstMode'] == 'inclusive';
  final base = qty * price;
  return ((base * gstRate) / (inclusive ? 100 + gstRate : 100)).round();
}

String _makeDraftClientId() {
  final rand = Random();
  final hex = List.generate(
    16,
    (_) => rand.nextInt(16).toRadixString(16),
  ).join();
  return 'mob-${DateTime.now().millisecondsSinceEpoch}-$hex';
}

class _OrderDraftCard extends StatefulWidget {
  const _OrderDraftCard({
    super.key,
    required this.station,
    required this.draft,
    this.conversationId,
    this.messageId,
    required this.onConfirmed,
    required this.onCancel,
  });
  final StationState station;
  final Map draft;
  final String? conversationId;
  final String? messageId;
  final ValueChanged<Map> onConfirmed;
  final VoidCallback onCancel;

  @override
  State<_OrderDraftCard> createState() => _OrderDraftCardState();
}

class _OrderDraftCardState extends State<_OrderDraftCard> {
  late final List<RowData> lines = [
    for (final item in rows(widget.draft['items'])) Map<String, dynamic>.from(item),
  ];
  late final String clientOrderId = _makeDraftClientId();
  RowData? selectedTable;
  bool loadingTables = false;
  bool submitting = false;
  String? errorMessage;

  StationState get app => widget.station;
  bool get online => app.state['online'] == true;
  bool get outletMatches => widget.draft['outletId'] == app.user['outletId'];
  int get estimateTotal =>
      lines.fold<int>(0, (sum, line) => sum + _lineEstimatePaise(line));
  String? get selectedActiveOrderId {
    final active = selectedTable?['activeOrderId'] ??
        (selectedTable?['activeOrder'] is Map
            ? selectedTable!['activeOrder']['id']
            : null);
    return active is String && active.isNotEmpty ? active : null;
  }

  @override
  void initState() {
    super.initState();
    final suggestedId = widget.draft['suggestedTableId'];
    if (suggestedId is String && suggestedId.isNotEmpty && online && outletMatches) {
      unawaited(_preselectTable(suggestedId));
    }
  }

  Future<void> _preselectTable(String suggestedId) async {
    final before = app.scope;
    setState(() => loadingTables = true);
    try {
      final tables = await _fetchLiveTables(before);
      if (!mounted || app.scope != before || selectedTable != null) return;
      final match = tables.firstWhereOrNull((t) => t['id'] == suggestedId);
      if (match != null &&
          match['mergedIntoTableId'] == null &&
          match['status'] != 'billed' &&
          match['activeOrder']?['status'] != 'billed') {
        setState(() => selectedTable = match);
      }
    } catch (_) {
      // User can still tap Select table manually.
    } finally {
      if (mounted) setState(() => loadingTables = false);
    }
  }

  Future<List<RowData>> _fetchLiveTables(String before) async {
    final live = await app.api('tables/live?view=pos');
    if (!mounted || app.scope != before) return [];
    final areas = <dynamic, dynamic>{
      if (live is Map)
        for (final area in rows(live['areas'])) area['id']: area['name'],
    };
    final tables = [
      for (final t in rows(live is List ? live : live['tables']))
        {
          ...t,
          if (areas[t['areaId']] != null) 'areaName': areas[t['areaId']],
        },
    ];
    app.state['tables'] = tables;
    return tables;
  }

  Future<void> pickTable() async {
    if (submitting || loadingTables) return;
    if (!online) {
      setState(() => errorMessage = 'Reconnect to select a table and send KOT.');
      return;
    }
    if (!outletMatches) {
      setState(
        () => errorMessage = 'Outlet changed. Create a new draft in this outlet.',
      );
      return;
    }
    final before = app.scope;
    setState(() {
      loadingTables = true;
      errorMessage = null;
    });
    List<RowData> tables = [];
    try {
      tables = await _fetchLiveTables(before);
      if (!mounted || app.scope != before) return;
    } catch (e) {
      if (!mounted || app.scope != before) return;
      setState(() {
        errorMessage = e is PlatformException
            ? e.message ?? 'Unable to load tables.'
            : 'Unable to load tables. Please retry.';
      });
      return;
    } finally {
      if (mounted) setState(() => loadingTables = false);
    }
    if (!mounted || app.scope != before) return;
    final picked = await showModalBottomSheet<RowData>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: app.panel,
      builder: (_) => _TableSheet(
        tables: tables,
        selected: selectedTable?['id'],
        online: online,
      ),
    );
    if (!mounted || app.scope != before || picked == null) return;
    setState(() {
      selectedTable = picked;
      errorMessage = null;
    });
  }

  Future<void> confirmOrder() async {
    if (submitting || lines.isEmpty || selectedTable == null) return;
    if (!online) {
      setState(() => errorMessage = 'Reconnect to confirm order and send KOT.');
      return;
    }
    if (!outletMatches) {
      setState(
        () => errorMessage = 'Outlet changed. Create a new draft in this outlet.',
      );
      return;
    }
    final tableId = selectedTable!['id'];
    if (tableId is! String || tableId.isEmpty) {
      setState(() => errorMessage = 'Select a valid table.');
      return;
    }
    final before = app.scope;
    setState(() {
      submitting = true;
      errorMessage = null;
    });
    try {
      final result = await app.api(
        'ai/orders/confirm',
        method: 'POST',
        body: {
          'clientOrderId': clientOrderId,
          'outletId': widget.draft['outletId'],
          'tableId': tableId,
          'expectedOrderId': selectedActiveOrderId,
          'items': [
            for (final line in lines)
              {
                'itemId': line['itemId'],
                'quantity': (line['quantity'] as num).toInt(),
              },
          ],
          if (widget.conversationId != null)
            'conversationId': widget.conversationId,
          if (widget.messageId != null) 'messageId': widget.messageId,
        },
      );
      if (!mounted || app.scope != before) return;
      if (result is Map) {
        widget.onConfirmed(result);
        app.toast(
          result['mode'] == 'appended'
              ? 'Added to running order & KOT sent'
              : 'Order created & KOT sent',
        );
      } else {
        setState(() => errorMessage = 'Unexpected server response. Check Orders.');
      }
    } catch (e) {
      if (!mounted || app.scope != before) return;
      setState(() {
        errorMessage = e is PlatformException
            ? e.message ?? 'Could not create order. Please retry.'
            : 'Could not connect. Please retry.';
      });
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  Future<void> copyDraft() async {
    final text = [
      'ORDER DRAFT',
      for (final line in lines)
        '${line['name']} × ${line['quantity']} @ ${money((line['unitPricePaise'] as num).toInt())} · GST ${money(_lineTaxPaise(line))}${line['gstMode'] == 'inclusive' ? ' included' : ' extra'}',
      'Estimate ${money(estimateTotal)} before extras and rounding.',
    ].join('\n');
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) app.toast('Draft copied.');
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final totalCount = lines.fold<int>(
      0,
      (sum, l) => sum + ((l['quantity'] as num?)?.toInt() ?? 0),
    );
    final runningOrder = selectedActiveOrderId != null;
    final tableLabel = selectedTable == null
        ? null
        : '${selectedTable!['code'] ?? selectedTable!['name']}';
    final disabled = submitting || !outletMatches;
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: ink,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  'ORDER DRAFT',
                  style: TextStyle(
                    color: apricot,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              Text(
                '$totalCount item(s)',
                style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (var idx = 0; idx < lines.length; idx++) ...[
            if (idx > 0) const Divider(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${lines[idx]['name']}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '${money((lines[idx]['unitPricePaise'] as num).toInt())} · GST ${lines[idx]['gstRate'] ?? 0}% (${lines[idx]['gstMode'] == 'inclusive' ? 'incl.' : 'excl.'})',
                        style: TextStyle(
                          fontSize: 12,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Decrease ${lines[idx]['name']}',
                      onPressed: disabled ||
                              ((lines[idx]['quantity'] as num).toInt() <= 1)
                          ? null
                          : () => setState(() {
                              errorMessage = null;
                              lines[idx]['quantity'] =
                                  (lines[idx]['quantity'] as num).toInt() - 1;
                            }),
                      icon: const Icon(Icons.remove_circle_outline, size: 20),
                    ),
                    Text(
                      '${lines[idx]['quantity']}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Increase ${lines[idx]['name']}',
                      onPressed: disabled ||
                              ((lines[idx]['quantity'] as num).toInt() >= 99)
                          ? null
                          : () => setState(() {
                              errorMessage = null;
                              lines[idx]['quantity'] =
                                  (lines[idx]['quantity'] as num).toInt() + 1;
                            }),
                      icon: const Icon(Icons.add_circle_outline, size: 20),
                    ),
                  ],
                ),
                if (lines.length > 1)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Remove ${lines[idx]['name']}',
                    onPressed: disabled
                        ? null
                        : () => setState(() {
                            errorMessage = null;
                            lines.removeAt(idx);
                          }),
                    icon: const Icon(Icons.delete_outline, size: 18),
                  ),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                money(_lineEstimatePaise(lines[idx])),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
          const Divider(height: 18),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Estimate (before extras & rounding)',
                  style: TextStyle(fontSize: 12),
                ),
              ),
              Text(
                money(estimateTotal),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          if (!outletMatches) ...[
            const SizedBox(height: 8),
            Text(
              'Outlet changed. Reopen AI in the original outlet or create a new draft.',
              style: TextStyle(fontSize: 12, color: colors.error),
            ),
          ],
          if (!online) ...[
            const SizedBox(height: 8),
            Text(
              'Reconnect to select a table and send KOT.',
              style: TextStyle(fontSize: 12, color: colors.error),
            ),
          ],
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: disabled || loadingTables || !online ? null : pickTable,
            icon: loadingTables
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.table_restaurant_rounded, size: 18),
            label: Text(
              tableLabel == null
                  ? 'Select table'
                  : runningOrder
                  ? 'Table $tableLabel · Running order (change)'
                  : 'Table $tableLabel · New order (change)',
            ),
          ),
          if (selectedTable != null) ...[
            const SizedBox(height: 6),
            Text(
              runningOrder
                  ? 'Adds items to Table $tableLabel running order and sends KOT.'
                  : 'Creates a new POS order on Table $tableLabel and sends KOT.',
              style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
            ),
          ],
          if (errorMessage != null) ...[
            const SizedBox(height: 8),
            Text(
              errorMessage!,
              style: TextStyle(fontSize: 12, color: colors.error),
            ),
          ],
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed:
                disabled || !online || selectedTable == null || lines.isEmpty
                ? null
                : confirmOrder,
            icon: submitting
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.print_outlined, size: 18),
            label: Text(
              submitting
                  ? 'Sending to POS & kitchen…'
                  : runningOrder
                  ? 'Add to table & Send KOT'
                  : 'Confirm & Send KOT',
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            children: [
              TextButton(
                onPressed: submitting ? null : widget.onCancel,
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: submitting ? null : copyDraft,
                child: const Text('Copy text'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ConfirmedOrderCard extends StatelessWidget {
  const _ConfirmedOrderCard({
    required this.station,
    required this.result,
  });
  final StationState station;
  final Map result;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final order = result['order'] is Map ? result['order'] as Map : const {};
    final table = result['table'] is Map ? result['table'] as Map : const {};
    final kots = rows(result['kots']);
    final appended = result['mode'] == 'appended';
    final totalPaise = (order['totalPaise'] as num?)?.toInt();
    final unprinted = result['unprintedStations'];
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.primaryContainer.withAlpha(110),
        border: Border.all(color: colors.primary.withAlpha(90)),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.check_circle_rounded, color: colors.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  appended
                      ? 'Added to running order & KOT sent'
                      : 'Order created & KOT sent',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text('${result['answer'] ?? ''}'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (order['orderNumber'] != null)
                Chip(label: Text('${order['orderNumber']}')),
              if (table['code'] != null)
                Chip(label: Text('Table ${table['code']}')),
              for (final k in kots)
                Chip(
                  label: Text('${k['kotNumber']} · ${k['kitchenStation']}'),
                ),
              if (totalPaise != null) Chip(label: Text(money(totalPaise))),
            ],
          ),
          if (unprinted is List && unprinted.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Auto-print unavailable for: ${unprinted.join(', ')}. Reprint from Kitchen.',
              style: TextStyle(fontSize: 12, color: colors.error),
            ),
          ],
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              if (mayOpen(station.user, 'Tables'))
                OutlinedButton.icon(
                  icon: const Icon(Icons.table_restaurant_rounded, size: 16),
                  onPressed: () => station.open('Tables'),
                  label: const Text('Open Tables'),
                ),
              if (mayOpen(station.user, 'Kitchen'))
                OutlinedButton.icon(
                  icon: const Icon(Icons.soup_kitchen_outlined, size: 16),
                  onPressed: () => station.open('Kitchen'),
                  label: const Text('Open Kitchen'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

const _aiRetentionNotice =
    'Chat history is automatically compressed to optimize storage and retained for 30 days (1 month). Conversations older than 1 month are permanently deleted and cannot be recovered.';

String _formatChatTime(dynamic raw) {
  final d = raw is String ? DateTime.tryParse(raw) : null;
  if (d == null) return '';
  final ist = d.toUtc().add(const Duration(minutes: 330));
  final hh = ist.hour.toString().padLeft(2, '0');
  final mm = ist.minute.toString().padLeft(2, '0');
  final dd = ist.day.toString().padLeft(2, '0');
  final mo = const [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ][ist.month - 1];
  return '$dd $mo, $hh:$mm';
}

({String label, bool urgent}) _expiryLabel(dynamic raw) {
  final d = raw is String ? DateTime.tryParse(raw) : null;
  if (d == null) return (label: '30d retention', urgent: false);
  final daysLeft = (d.toUtc().difference(DateTime.now().toUtc()).inHours / 24)
      .ceil();
  if (daysLeft <= 0) return (label: 'Expires today', urgent: true);
  if (daysLeft <= 3) return (label: 'Expires in ${daysLeft}d', urgent: true);
  return (label: '${daysLeft}d left', urgent: false);
}

class _Chat extends StatefulWidget {
  const _Chat({super.key, required this.station});
  final StationState station;
  @override
  State<_Chat> createState() => _ChatState();
}

class _ChatState extends State<_Chat> {
  final input = TextEditingController(), scroll = ScrollController();
  final turns = <({int id, String question, Map reply})>[];
  int _nextId = 1;
  String? topic;
  String? conversationId;
  String retentionNotice = _aiRetentionNotice;
  bool sending = false;
  bool loadingChat = false;
  StationState get app => widget.station;

  @override
  void dispose() {
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  void bottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && scroll.hasClients)
      scroll.jumpTo(scroll.position.maxScrollExtent);
  });

  List<Map<String, String>> _buildHistory() {
    final out = <Map<String, String>>[];
    final recent = turns.length > 6 ? turns.sublist(turns.length - 6) : turns;
    for (final t in recent) {
      out.add({
        'role': 'user',
        'text': t.question.length > 500
            ? t.question.substring(0, 500)
            : t.question,
      });
      final ans = t.reply['answer']?.toString() ?? '';
      if (ans.isNotEmpty) {
        out.add({
          'role': 'assistant',
          'text': ans.length > 750 ? ans.substring(0, 750) : ans,
        });
      }
    }
    return out;
  }

  Future<void> openHistory() async {
    if (sending || loadingChat) return;
    if (app.state['online'] != true) {
      app.toast('Reconnect to view saved 30-day chat history.');
      return;
    }
    final before = app.scope;
    dynamic data;
    try {
      data = await app.api('ai/conversations');
    } catch (e) {
      if (mounted && app.scope == before) {
        app.toast(
          e is PlatformException
              ? e.message ?? 'Unable to load chat history.'
              : 'Unable to load chat history.',
        );
      }
      return;
    }
    if (!mounted || app.scope != before) return;
    final notice = data is Map && data['retentionNotice'] is String
        ? data['retentionNotice'] as String
        : _aiRetentionNotice;
    if (mounted) setState(() => retentionNotice = notice);
    final items = rows(data is Map ? data['conversations'] : data);
    final action = await showModalBottomSheet<({String type, String id})>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: app.panel,
      builder: (_) => _HistorySheet(
        initialItems: items,
        activeId: conversationId,
        retentionNotice: notice,
        station: app,
      ),
    );
    if (!mounted || app.scope != before || action == null) return;
    if (action.type == 'deleted') {
      if (action.id == conversationId) {
        setState(() {
          conversationId = null;
          turns.clear();
          topic = null;
        });
      }
      return;
    }
    if (action.type == 'open') {
      await loadConversation(action.id);
    }
  }

  Future<void> loadConversation(String id) async {
    final before = app.scope;
    setState(() => loadingChat = true);
    try {
      final data = await app.api('ai/conversations/$id');
      if (!mounted || app.scope != before || data is! Map) return;
      final msgs = rows(data['messages']);
      final rebuilt = <({int id, String question, Map reply})>[];
      String pendingQ = '';
      for (final m in msgs) {
        if (m['role'] == 'user') {
          if (pendingQ.isNotEmpty) {
            rebuilt.add((
              id: _nextId++,
              question: pendingQ,
              reply: {'answer': 'No response saved.'},
            ));
          }
          pendingQ = '${m['content'] ?? ''}';
        } else {
          final meta = m['metadata'] is Map ? m['metadata'] as Map : const {};
          rebuilt.add((
            id: _nextId++,
            question: pendingQ.isEmpty ? 'Message' : pendingQ,
            reply: {
              'answer': '${m['content'] ?? ''}',
              'assistantMessageId': m['id'],
              'conversationId': data['conversation']?['id'] ?? id,
              'compressed': m['compressed'] == true,
              if (meta['intent'] != null) 'intent': meta['intent'],
              if (meta['provider'] != null) 'provider': meta['provider'],
              if (meta['model'] != null) 'model': meta['model'],
              if (meta['toolsUsed'] is List) 'toolsUsed': meta['toolsUsed'],
              if (meta['topic'] != null) 'topic': meta['topic'],
              if (meta['invoices'] is List) 'invoices': meta['invoices'],
              if (meta['confirmedOrder'] is Map)
                'confirmedOrder': meta['confirmedOrder'],
            },
          ));
          pendingQ = '';
        }
      }
      if (pendingQ.isNotEmpty) {
        rebuilt.add((
          id: _nextId++,
          question: pendingQ,
          reply: {'answer': 'No response saved.'},
        ));
      }
      setState(() {
        conversationId = '${data['conversation']?['id'] ?? id}';
        if (data['retentionNotice'] is String) {
          retentionNotice = data['retentionNotice'] as String;
        }
        turns
          ..clear()
          ..addAll(rebuilt);
        topic = turns.isNotEmpty
            ? turns.last.reply['topic'] as String?
            : null;
      });
      bottom();
    } catch (e) {
      if (mounted && app.scope == before) {
        app.toast(
          e is PlatformException
              ? e.message ??
                    'This chat is no longer available (expired after 30 days or deleted).'
              : 'Unable to load conversation.',
        );
      }
    } finally {
      if (mounted) setState(() => loadingChat = false);
    }
  }

  Future<void> send(String text, {bool scan = false}) async {
    final q = text.trim();
    if (sending || loadingChat || q.isEmpty || app.busy) return;
    final scope = app.scope;
    setState(() => sending = true);
    if (!scan) input.clear();
    try {
      final Map result = scan
          ? await app.call('aiFile')
          : await app.api(
              'ai/assistant',
              method: 'POST',
              body: {
                'question': q,
                'topic': topic,
                'history': _buildHistory(),
                if (conversationId != null) 'conversationId': conversationId,
              },
            );
      if (!mounted || app.scope != scope || result['answer'] == null) return;
      topic = result['topic'] as String?;
      if (result['conversationId'] is String &&
          (result['conversationId'] as String).isNotEmpty) {
        conversationId = result['conversationId'] as String;
      }
      if (result['retentionNotice'] is String) {
        retentionNotice = result['retentionNotice'] as String;
      }
      turns.add((id: _nextId++, question: q, reply: result));
    } catch (e) {
      if (!mounted || app.scope != scope) return;
      turns.add((
        id: _nextId++,
        question: q,
        reply: {
          'answer': e is PlatformException
              ? e.message ?? 'Request failed'
              : 'Unable to connect. Please retry.',
        },
      ));
    } finally {
      if (mounted) {
        if (turns.length > 30) turns.removeAt(0);
        setState(() => sending = false);
        bottom();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final canCreateOrder =
        app.can('create_order') && mayOpen(app.user, 'Billing');
    final lastProvider = turns.isNotEmpty ? turns.last.reply['provider'] : null;
    final subtitle = lastProvider == 'gemini'
        ? 'Gemini AI · Current outlet'
        : lastProvider == 'openai'
        ? 'OpenAI · Current outlet'
        : lastProvider == 'resto-local'
        ? 'Local fallback'
        : 'AI Copilot';
    final options = [
      'Shift briefing',
      'Sales & expenses today',
      'આજનું વેચાણ',
      'Compare sales',
      if (canCreateOrder) 'Order example',
      if (app.can('settle_bill') && mayOpen(app.user, 'Orders'))
        'Last 3 invoices',
      'Top dishes last 7 days',
      'Average bill yesterday',
      'Running orders',
      'Free tables for 4',
      'Show our menu items',
      if (mayOpen(app.user, 'Kitchen')) 'Late KOTs',
      if (mayOpen(app.user, 'Bookings')) 'Bookings & waitlist',
      if (mayOpen(app.user, 'Ingredients')) ...[
        'Low stock',
        'Supplier request',
      ],
      if (mayOpen(app.user, 'Coupons')) 'Active coupons & offers',
      if (mayOpen(app.user, 'Staff')) 'Staff & pending tasks',
      'Write a WhatsApp offer message',
    ];
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780),
        child: Column(
          children: [
            Row(
              children: [
                const SizedBox(width: 14),
                Icon(Icons.auto_awesome, color: colors.primary, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'MyOwnResto AI',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Chat history',
                  onPressed: sending || loadingChat ? null : openHistory,
                  icon: const Icon(Icons.history_rounded),
                ),
                IconButton(
                  tooltip: 'New chat',
                  onPressed: sending || loadingChat
                      ? null
                      : () => setState(() {
                          turns.clear();
                          conversationId = null;
                          topic = null;
                          input.clear();
                        }),
                  icon: const Icon(Icons.edit_square),
                ),
              ],
            ),
            Expanded(
              child: ListView(
                controller: scroll,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  if (loadingChat) const LinearProgressIndicator(),
                  if (turns.isEmpty && !loadingChat) ...[
                    const SizedBox(height: 18),
                    const Text(
                      'How can I help?',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'ગુજરાતી · English · Roman Gujarati · Hindi\nAsk anything about sales, tables, kitchen, stock, menu, or draft a table order.',
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colors.tertiaryContainer.withAlpha(110),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: colors.outlineVariant),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            size: 16,
                            color: colors.onTertiaryContainer,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '30-Day Retention Policy: $retentionNotice',
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.35,
                                color: colors.onTertiaryContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (final q in options)
                          ActionChip(
                            label: Text(q),
                            onPressed: sending ? null : () => send(q),
                          ),
                      ],
                    ),
                    _DailyBriefing(
                      key: ValueKey(app.scope),
                      identity: app.scope,
                      run: () => send('Shift briefing'),
                    ),
                    const Text(
                      'Try “T3 par 2 Masala Dosa order banavo” or “Aaje profit ketlo thayo?”\nScan a PDF (5 pages), JPEG or PNG up to 8 MB.',
                    ),
                  ],
                  for (final turn in turns) ...[
                    Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        margin: const EdgeInsets.only(
                          top: 15,
                          bottom: 14,
                          left: 34,
                        ),
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: colors.secondaryContainer,
                          borderRadius: BorderRadius.circular(19),
                        ),
                        child: Text(
                          turn.question,
                          style: TextStyle(color: colors.onSecondaryContainer),
                        ),
                      ),
                    ),
                    if (turn.reply['toolsUsed'] is List &&
                        (turn.reply['toolsUsed'] as List).isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          'Checked live: ${(turn.reply['toolsUsed'] as List).map((t) => _aiToolLabels['$t'] ?? '$t'.replaceAll('_', ' ')).join(', ')}',
                          style: TextStyle(
                            fontSize: 11,
                            color: colors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    if (turn.reply['confirmedOrder'] is Map)
                      _ConfirmedOrderCard(
                        station: app,
                        result: turn.reply['confirmedOrder'] as Map,
                      )
                    else if (turn == turns.last &&
                        canCreateOrder &&
                        turn.reply['draftCancelled'] != true &&
                        turn.reply['orderDraft'] is Map &&
                        (turn.reply['orderDraft'] as Map)['outletId'] ==
                            app.user['outletId'])
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (turn.reply['answer'] != null &&
                              !turn.reply['answer'].toString().startsWith('DRAFT ·'))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: SelectableText(
                                turn.reply['answer'].toString(),
                                style: const TextStyle(height: 1.5),
                              ),
                            ),
                          _OrderDraftCard(
                            key: ValueKey('order-draft-${turn.id}'),
                            station: app,
                            draft: turn.reply['orderDraft'] as Map,
                            conversationId:
                                (turn.reply['conversationId'] as String?) ??
                                conversationId,
                            messageId:
                                turn.reply['assistantMessageId'] as String?,
                            onCancel: () => setState(() {
                              turn.reply['draftCancelled'] = true;
                              turn.reply['draft'] = false;
                              turn.reply['answer'] =
                                  'Order draft cancelled. Nothing created.';
                            }),
                            onConfirmed: (res) {
                              setState(() {
                                turn.reply['confirmedOrder'] = res;
                                turn.reply['draft'] = false;
                                turn.reply['answer'] = res['answer'];
                              });
                              bottom();
                            },
                          ),
                        ],
                      )
                    else
                      SelectableText(
                        turn.reply['answer'].toString(),
                        style: const TextStyle(height: 1.55),
                      ),
                    if (turn == turns.last &&
                        !sending &&
                        turn.reply['suggestions'] is List &&
                        (turn.reply['suggestions'] as List).isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            for (final s in turn.reply['suggestions'] as List)
                              Builder(
                                builder: (_) {
                                  final str = '$s';
                                  final editable = RegExp(
                                    r'^(Order |Recipe |Task )',
                                    caseSensitive: false,
                                  ).hasMatch(str);
                                  return ActionChip(
                                    label: Text(
                                      editable ? '$str · edit' : str,
                                    ),
                                    onPressed: sending
                                        ? null
                                        : () {
                                            if (editable) {
                                              input.text = str;
                                              input.selection =
                                                  TextSelection.collapsed(
                                                    offset: input.text.length,
                                                  );
                                            } else {
                                              send(str);
                                            }
                                          },
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                    if (app.can('settle_bill') && mayOpen(app.user, 'Orders'))
                      for (final bill in rows(turn.reply['invoices']))
                        if (bill['outletId'] == app.user['outletId'] &&
                            bill['status'] == 'settled')
                          OutlinedButton.icon(
                            icon: const Icon(Icons.picture_as_pdf_outlined),
                            onPressed: app.busy || sending
                                ? null
                                : () => app.saveInvoice(bill),
                            label: Text('Download · ${bill["orderNumber"]}'),
                          ),
                    if (turn == turns.last &&
                        turn.reply['confirmedOrder'] == null &&
                        !(canCreateOrder &&
                            turn.reply['draftCancelled'] != true &&
                            turn.reply['orderDraft'] is Map &&
                            (turn.reply['orderDraft'] as Map)['outletId'] ==
                                app.user['outletId']) &&
                        (turn.reply['proposal'] != null ||
                            (turn.reply['draft'] == true &&
                                (turn.reply['provider'] == null ||
                                    turn.reply['provider'] == 'resto-local'))))
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton(
                          onPressed: sending
                              ? null
                              : () => app.askResto(
                                  turn.question,
                                  preview: turn.reply,
                                  applied: () {
                                    if (mounted)
                                      setState(() {
                                        turn.reply.remove('proposal');
                                        turn.reply['answer'] = 'Menu updated';
                                      });
                                  },
                                ),
                          child: Text(
                            turn.reply['draft'] == true
                                ? 'Edit draft'
                                : 'Review change',
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                  ],
                  if (sending) const LinearProgressIndicator(),
                ],
              ),
            ),
            Container(
              margin: const EdgeInsets.fromLTRB(10, 10, 10, 4),
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border.all(color: colors.outlineVariant),
                borderRadius: BorderRadius.circular(26),
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Scan PDF or image',
                    onPressed: sending
                        ? null
                        : () => send('Scan document', scan: true),
                    icon: const Icon(Icons.add),
                  ),
                  Expanded(
                    child: TextField(
                      controller: input,
                      maxLength: 500,
                      minLines: 1,
                      maxLines: 3,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (q) => send(q),
                      decoration: const InputDecoration(
                        hintText: 'Ask anything about your restaurant…',
                        counterText: '',
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  IconButton.filled(
                    tooltip: 'Send',
                    onPressed: sending ? null : () => send(input.text),
                    icon: const Icon(Icons.arrow_upward),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
              child: Text(
                'Chats are compressed & permanently removed after 30 days (1 month).',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: colors.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistorySheet extends StatefulWidget {
  const _HistorySheet({
    required this.initialItems,
    required this.activeId,
    required this.retentionNotice,
    required this.station,
  });
  final List<RowData> initialItems;
  final String? activeId;
  final String retentionNotice;
  final StationState station;

  @override
  State<_HistorySheet> createState() => _HistorySheetState();
}

class _HistorySheetState extends State<_HistorySheet> {
  late final List<RowData> items = [
    for (final r in widget.initialItems) Map<String, dynamic>.from(r),
  ];
  String? errorText;
  String? deletingId;

  Future<void> _delete(String id) async {
    setState(() {
      deletingId = id;
      errorText = null;
    });
    try {
      await widget.station.api('ai/conversations/$id', method: 'DELETE');
      if (!mounted) return;
      setState(() {
        items.removeWhere((r) => r['id'] == id);
      });
      if (id == widget.activeId) {
        Navigator.pop(context, (type: 'deleted', id: id));
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          errorText = e is PlatformException
              ? e.message ?? 'Could not delete conversation.'
              : 'Could not delete conversation.';
        });
      }
    } finally {
      if (mounted) setState(() => deletingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .68,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Chat history',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        Text(
                          'Past 30 days · Auto-compressed',
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colors.tertiaryContainer.withAlpha(110),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 16,
                      color: colors.onTertiaryContainer,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.retentionNotice,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          color: colors.onTertiaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (errorText != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                  errorText!,
                  style: TextStyle(fontSize: 12, color: colors.error),
                ),
              ),
            const SizedBox(height: 8),
            Expanded(
              child: items.isEmpty
                  ? Center(
                      child: Text(
                        'No saved conversations in the last 30 days.',
                        style: TextStyle(color: colors.onSurfaceVariant),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                      itemBuilder: (context, idx) {
                        final row = items[idx];
                        final id = '${row['id']}';
                        final active = id == widget.activeId;
                        final exp = _expiryLabel(row['expiresAt']);
                        final compressed = row['compressed'] == true;
                        final count = row['messageCount'] ?? 0;
                        return Material(
                          color: active
                              ? colors.primaryContainer.withAlpha(120)
                              : colors.surfaceContainerLow,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(
                              color: active
                                  ? colors.primary
                                  : colors.outlineVariant,
                            ),
                          ),
                          child: ListTile(
                            onTap: deletingId == id
                                ? null
                                : () => Navigator.pop(
                                    context,
                                    (type: 'open', id: id),
                                  ),
                            title: Text(
                              '${row['title'] ?? 'Conversation'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            subtitle: Wrap(
                              spacing: 8,
                              runSpacing: 2,
                              children: [
                                Text(
                                  _formatChatTime(row['updatedAt']),
                                  style: const TextStyle(fontSize: 11),
                                ),
                                Text(
                                  '$count msg',
                                  style: const TextStyle(fontSize: 11),
                                ),
                                if (compressed)
                                  Text(
                                    'Compressed',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: colors.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                Text(
                                  exp.label,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: exp.urgent
                                        ? colors.error
                                        : colors.onSurfaceVariant,
                                    fontWeight: exp.urgent
                                        ? FontWeight.w700
                                        : FontWeight.normal,
                                  ),
                                ),
                              ],
                            ),
                            trailing: IconButton(
                              tooltip: 'Delete conversation',
                              onPressed: deletingId != null
                                  ? null
                                  : () => _delete(id),
                              icon: deletingId == id
                                  ? const SizedBox.square(
                                      dimension: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.delete_outline, size: 19),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
