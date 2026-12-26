part of '../../main.dart';

String chargeLabel(String type) =>
    type == 'takeout' ? 'Packing charge' : 'Delivery charge';
IconData serviceIcon(String type) => switch (type) {
  'dine_in' => Icons.table_restaurant_rounded,
  'delivery' => Icons.delivery_dining_rounded,
  _ => Icons.shopping_bag_outlined,
};

extension ServiceSelection on StationState {
  List<String> get orderModes => [
    for (final type in business.modes)
      if (type != 'dine_in' || mayOpen(user, 'Tables')) type,
  ];
  String get defaultMode {
    final modes = orderModes;
    return modes.contains(business.firstMode)
        ? business.firstMode
        : modes.firstOrNull ?? business.firstMode;
  }

  bool get acceptsFee => mode != 'dine_in' && !business.retail;
  int get orderFee => acceptsFee ? extraPaise ?? 0 : 0;
  BillTotals get billTotals => BillTotals.from(
    cart.values,
    charge: orderFee,
    discount: can('give_discount') ? discountPaise : 0,
    serviceRate: can('give_discount') ? serviceRate : 0,
  );
  void setService(String type, {RowData? selected, int? fee}) {
    mode = type;
    table = type == 'dine_in' ? selected : null;
    extraPaise = acceptsFee ? fee : null;
  }

  Future<int?> _askFee(String type, {int? current}) =>
      showModalBottomSheet<int>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: panel,
        showDragHandle: true,
        builder: (_) => _FeeSheet(type: type, current: current),
      );

  Future<bool> editFee({bool onlyIfUnset = false}) async {
    if (!acceptsFee || onlyIfUnset && extraPaise != null) return true;
    final session = _client, type = mode;
    final value = await _askFee(type, current: extraPaise);
    if (!mounted || session != _client || mode != type || value == null)
      return false;
    change(() => extraPaise = value);
    return true;
  }

  Future<void> chooseService(String type) async {
    if (busy || loadingTables || !orderModes.contains(type)) return;
    final session = _client;
    final dine = type == 'dine_in';
    if (!dine && type == mode) {
      await editFee();
      return;
    }
    if (cart.isNotEmpty && type != mode) {
      final menu = {for (final r in rows(state['menu'])) r['id']: r};
      for (final l in cart.values) {
        final dish = menu[l['itemId']];
        if (dish == null || !sellable(dish, type)) {
          toast(
            '${l["name"]} is unavailable for ${business.modeLabel(type)}. Review your bill first.',
          );
          return;
        }
      }
    }
    RowData? selected;
    int? fee;
    if (dine) {
      var tables = rows(state['tables']);
      if (state['online'] == true) {
        try {
          change(() => loadingTables = true);
          final live = await api('tables/live?view=pos');
          if (!mounted || session != _client) return;
          final areas = <dynamic, dynamic>{
            if (live is RowData)
              for (final area in rows(live['areas'])) area['id']: area['name'],
          };
          tables = [
            for (final t in rows(live is List ? live : live['tables']))
              {
                ...t,
                if (areas[t['areaId']] != null) 'areaName': areas[t['areaId']],
              },
          ];
          state['tables'] = tables;
        } catch (e) {
          if (mounted && session == _client) failed(e);
          return;
        } finally {
          if (mounted) change(() => loadingTables = false);
        }
      }
      if (!mounted || session != _client || page != 'Billing') return;
      selected = await showModalBottomSheet<RowData>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        showDragHandle: true,
        backgroundColor: panel,
        builder: (_) => _TableSheet(
          tables: tables,
          selected: table?['id'],
          online: state['online'] == true,
        ),
      );
      if (selected == null) return;
    } else if (!business.retail) {
      fee = await _askFee(type);
      if (fee == null) return;
    }
    if (!mounted ||
        session != _client ||
        !orderModes.contains(type) ||
        page != 'Billing')
      return;
    if (cart.isNotEmpty && (type != mode || table?['id'] != selected?['id'])) {
      final target =
          selected?['code'] ?? selected?['name'] ?? business.modeLabel(type);
      if (!await confirm(
        'Switch to $target?',
        'Only unsent items will move. Existing kitchen tickets and payments stay on the original order.',
      ))
        return;
    }
    if (!mounted || session != _client) return;
    change(() {
      setService(type, selected: selected, fee: fee);
      category = '';
    });
  }

  Widget servicePicker() {
    final modes = orderModes;
    if (modes.isEmpty)
      return const Text(
        'No order types available',
        style: TextStyle(color: Colors.white),
      );
    return LayoutBuilder(
      builder: (context, box) {
        final room = box.maxWidth >= 650;
        final selected = mode == 'dine_in'
            ? (table?['code'] ?? table?['name'])
            : null;
        final detail = mode == 'dine_in'
            ? selected == null
                  ? 'Select table'
                  : '$selected  ·  ${table?['activeOrderId'] == null ? 'New order' : 'Running order'}'
            : orderFee > 0
            ? '${chargeLabel(mode)}  ·  ${money(orderFee)}'
            : 'Add ${chargeLabel(mode).toLowerCase()}';
        final disabled = busy || loadingTables;
        final tabs = Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Colors.black.withAlpha(50),
            borderRadius: BorderRadius.circular(17),
          ),
          child: Row(
            children: [
              for (final type in modes)
                Expanded(
                  child: Semantics(
                    selected: mode == type,
                    button: true,
                    child: InkWell(
                      key: ValueKey('service:$type'),
                      borderRadius: BorderRadius.circular(13),
                      onTap: disabled ? null : () => chooseService(type),
                      child: AnimatedContainer(
                        duration: motion(context, 180),
                        curve: Curves.easeOut,
                        constraints: const BoxConstraints(minHeight: 42),
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        decoration: BoxDecoration(
                          color: type == mode
                              ? const Color(0xfffff7e4)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                serviceIcon(type),
                                size: 18,
                                color: type == mode ? ink : Colors.white70,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                business.modeLabel(type),
                                style: TextStyle(
                                  color: type == mode ? ink : Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
        if (!acceptsFee && mode != 'dine_in') return tabs;
        final action = InkWell(
          onTap: disabled ? null : () => chooseService(mode),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            constraints: const BoxConstraints(minHeight: 38),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            child: Row(
              children: [
                if (loadingTables)
                  const SizedBox.square(
                    dimension: 14,
                    child: CircularProgressIndicator(
                      color: apricot,
                      strokeWidth: 2,
                    ),
                  )
                else
                  Icon(
                    mode == 'dine_in'
                        ? Icons.grid_view_rounded
                        : orderFee > 0
                        ? Icons.edit_outlined
                        : Icons.add_circle_outline_rounded,
                    color: apricot,
                    size: 17,
                  ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  mode == 'dine_in'
                      ? (selected == null ? 'Floor' : 'Change')
                      : orderFee > 0
                      ? 'Edit'
                      : 'Optional',
                  style: const TextStyle(
                    color: apricot,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: apricot,
                  size: 19,
                ),
              ],
            ),
          ),
        );
        return room
            ? Row(
                children: [
                  Expanded(child: tabs),
                  const SizedBox(width: 15),
                  SizedBox(width: 282, child: action),
                ],
              )
            : Column(mainAxisSize: MainAxisSize.min, children: [tabs, action]);
      },
    );
  }
}

class _FeeSheet extends StatefulWidget {
  const _FeeSheet({required this.type, this.current});
  final String type;
  final int? current;
  @override
  State<_FeeSheet> createState() => _FeeSheetState();
}

class _FeeSheetState extends State<_FeeSheet> {
  late final input = TextEditingController(
    text: (widget.current ?? 0) > 0 ? rupees(widget.current) : '',
  );
  String? error;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void submit() {
    try {
      final amount = paise(input.text.trim());
      if (amount <= 0)
        throw const FormatException(
          'Enter a positive amount or choose No charge.',
        );
      Navigator.pop(context, amount);
    } on FormatException catch (e) {
      setState(() => error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 18,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  chargeLabel(widget.type),
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              IconButton(
                tooltip: 'Cancel',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const Text('Optional · Added once to this bill only.'),
          const SizedBox(height: 16),
          TextField(
            controller: input,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              prefixText: '₹  ',
              hintText: '0.00',
              errorText: error,
              errorMaxLines: 2,
            ),
            onSubmitted: (_) => submit(),
            onChanged: (_) {
              if (error != null) setState(() => error = null);
            },
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final value in [10, 20, 30, 50])
                OutlinedButton(
                  onPressed: () => setState(() {
                    input.text = '$value';
                    error = null;
                  }),
                  child: Text('₹$value'),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: () => Navigator.pop(context, 0),
                  child: const Text('No charge'),
                ),
              ),
              Expanded(
                child: FilledButton(
                  onPressed: submit,
                  child: const Text('Apply charge'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _TableSheet extends StatefulWidget {
  const _TableSheet({
    required this.tables,
    required this.selected,
    required this.online,
  });
  final List<RowData> tables;
  final String? selected;
  final bool online;
  @override
  State<_TableSheet> createState() => _TableSheetState();
}

class _TableSheetState extends State<_TableSheet> {
  String search = '';
  @override
  Widget build(BuildContext context) {
    final visible = widget.tables
        .where(
          (r) => [
            r['code'],
            r['name'],
            r['areaName'],
          ].join(' ').toLowerCase().contains(search),
        )
        .toList();
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .68,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Select table',
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cancel',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              if (!widget.online)
                const Text(
                  'Offline · Last synced floor. Check availability before seating.',
                ),
              if (widget.tables.length > 6)
                TextField(
                  onChanged: (v) =>
                      setState(() => search = v.trim().toLowerCase()),
                  decoration: const InputDecoration(
                    hintText: 'Find a table',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
              const SizedBox(height: 12),
              if (visible.isEmpty)
                Center(
                  child: Text(
                    search.isEmpty
                        ? 'No tables available. Check sync and floor setup.'
                        : 'No matching tables',
                  ),
                ),
              LayoutBuilder(
                builder: (context, box) {
                  final columns = (box.maxWidth / 132).floor().clamp(1, 4);
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final r in visible)
                        SizedBox(
                          width: (box.maxWidth - 10 * (columns - 1)) / columns,
                          child: tile(r, scheme),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget tile(RowData r, ColorScheme scheme) {
    final running = r['activeOrderId'] != null;
    final status = r['activeOrder']?['status'] == 'billed'
        ? 'billed'
        : r['status'];
    final free = status == 'free' && !running;
    final enabled =
        r['mergedIntoTableId'] == null &&
        r['id'] != null &&
        (free ||
            running && widget.online && status != 'billed' ||
            status == 'seated' && !running && widget.online);
    final label = r['mergedIntoTableId'] != null
        ? 'Merged'
        : status == 'billed'
        ? 'Billed'
        : running
        ? 'Running'
        : free
        ? 'Available'
        : status == 'seated'
        ? 'Checked in'
        : pretty('$status');
    final current = r['id'] == widget.selected;
    return Material(
      color: current ? scheme.primaryContainer : scheme.surfaceContainerHighest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: current ? scheme.primary : scheme.outlineVariant,
        ),
      ),
      child: InkWell(
        key: ValueKey('table:${r["id"]}'),
        borderRadius: BorderRadius.circular(16),
        onTap: enabled ? () => Navigator.pop(context, r) : null,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${r["code"] ?? r["name"]}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Icon(
                    current
                        ? Icons.check_circle_rounded
                        : enabled
                        ? Icons.table_restaurant_rounded
                        : Icons.lock_outline_rounded,
                    size: 18,
                  ),
                ],
              ),
              if (r['areaName'] != null)
                Text(
                  r['areaName'],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12),
                ),
              if (running && r['activeOrder']?['totalPaise'] is int)
                Text(
                  money(r['activeOrder']['totalPaise']),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                )
              else if (r['capacity'] != null)
                Text(
                  '${r["capacity"]} seats',
                  style: const TextStyle(fontSize: 12),
                ),
              const SizedBox(height: 6),
              Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: enabled ? scheme.primary : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
