part of '../../main.dart';

// One local clock for visible tickets. No requests on timer ticks.
final kitchenClock = StreamProvider.autoDispose<DateTime>((ref) async* {
  yield DateTime.now();
  yield* Stream.periodic(const Duration(seconds: 1), (_) => DateTime.now());
});

class TicketAge extends ConsumerWidget {
  const TicketAge(this.start, {super.key});
  final DateTime start;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(kitchenClock).value ?? DateTime.now();
    final age = now.isBefore(start) ? Duration.zero : now.difference(start);
    final late = age.inMinutes >= 15;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: late ? const Color(0xfffce1df) : sidePaper,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        child: Text(
          '${age.inMinutes.toString().padLeft(2, "0")}:${(age.inSeconds % 60).toString().padLeft(2, "0")}',
          style: TextStyle(
            color: late ? const Color(0xffc62828) : ink,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

extension TicketBoard on StationState {
  Widget kitchenFilters() {
    final tickets = rows(records);
    return SizedBox(
      height: 50,
      child: ListView(
        key: const PageStorageKey('ticket-status-strip'),
        scrollDirection: Axis.horizontal,
        children: [
          for (final status in ['All', 'preparing', 'ready', 'new', 'served'])
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Center(
                child: FilterChip(
                  avatar: Icon(
                    switch (status) {
                      'preparing' => Icons.soup_kitchen_outlined,
                      'All' => Icons.grid_view_rounded,
                      'new' => Icons.fiber_new_outlined,
                      _ => Icons.check_circle_outline_rounded,
                    },
                    size: 18,
                    color: selectedStatus == status ? apricot : ink,
                  ),
                  selectedColor: ink,
                  backgroundColor: Colors.white,
                  selected: status == selectedStatus,
                  showCheckmark: false,
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: status == selectedStatus ? Colors.white : soot,
                  ),
                  label: Text(
                    '${pretty(status)}  ${tickets.where((r) => status == "All" || r["status"] == status).length}',
                  ),
                  onSelected: (_) => change(() => selectedStatus = status),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget kitchenTicket(RowData r) {
    final id = r['id'], s = r['status'];
    final created = DateTime.tryParse('${r["createdAt"]}');
    final ready = s == 'ready', served = s == 'served';
    final next = switch (s) {
      'new' => 'preparing',
      'preparing' => 'ready',
      'ready' => 'served',
      _ => null,
    };
    final accent = ready
        ? const Color(0xff168344)
        : served
        ? muted
        : const Color(0xffe87917);
    final label =
        r['tableCode'] ??
        r['tableName'] ??
        pretty('${r["orderType"] ?? "Order"}');
    return AnimatedContainer(
      key: ValueKey(id),
      duration: motion(context, 300),
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(
        color: panel,
        boxShadow: const [lift],
        borderRadius: BorderRadius.circular(18),
        border: Border(left: BorderSide(color: accent, width: 5)),
      ),
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  r['tableCode'] == null
                      ? Icons.shopping_bag_outlined
                      : Icons.table_restaurant_outlined,
                  color: labelInk,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: labelInk,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ),
                if (r['guestCount'] != null)
                  Text(
                    '${r["guestCount"]} guests  ',
                    style: TextStyle(color: captionInk),
                  ),
                if (created != null && !served) TicketAge(created),
              ],
            ),
            Text(
              '${r["kotNumber"]} · ${r["kitchenStation"]} · ${pretty(s)}',
              style: TextStyle(
                fontSize: 12,
                color: captionInk,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (r['isVoidKot'] == true)
              const Text(
                'VOID',
                style: TextStyle(color: rust, fontWeight: FontWeight.w800),
              ),
            for (final l in rows(r['items']))
              CheckboxListTile(
                dense: true,
                side: BorderSide(color: captionInk),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                value: l['struckOff'] == true,
                title: Text(
                  '${[l["itemName"], l["variantName"]].whereType<String>().join(" · ")}  × ${l["quantity"]}',
                  style: TextStyle(
                    color: labelInk,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                subtitle: (l['notes']?.toString().trim() ?? '').isEmpty
                    ? null
                    : Text(
                        l['notes'].toString(),
                        style: TextStyle(color: captionInk),
                      ),
                onChanged: served || busy
                    ? null
                    : (_) => mutate(
                        'kds/kots/$id/strike/${l["orderItemId"]}',
                        {},
                        method: 'PATCH',
                      ),
              ),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                PopupMenuButton<String>(
                  tooltip: 'Ticket printing',
                  icon: Icon(Icons.print_outlined, color: captionInk),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'print', child: Text('Print KOT')),
                    PopupMenuItem(value: 'queue', child: Text('Queue reprint')),
                  ],
                  onSelected: (choice) async {
                    if (choice == 'print') {
                      await printLocal('KOT', [
                        'Kitchen · ${r["kotNumber"]}',
                        '${r["tableCode"] ?? r["orderType"]} · ${r["kitchenStation"]}',
                        for (final l in rows(r['items']))
                          '${l["quantity"]} × ${l["itemName"]} ${l["notes"] ?? ""}',
                      ]);
                    } else if (await confirm(
                      'Send to kitchen printer?',
                      r['kotNumber'],
                    ))
                      await mutate('kds/kots/$id/reprint', {'mode': 'queue'});
                  },
                ),
                if (next != null)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: ready ? mint : rust,
                      foregroundColor: ready ? night : Colors.white,
                    ),
                    onPressed: busy
                        ? null
                        : () => mutate('kds/kots/$id/status', {
                            'status': next,
                          }, method: 'PATCH'),
                    icon: Icon(
                      ready ? Icons.done_all_rounded : Icons.check_rounded,
                    ),
                    label: Text(ready ? 'Served' : 'Mark $next'),
                  )
                else if (served)
                  action(
                    'Recall',
                    () => mutate('kds/kots/$id/recall', {}),
                    light: true,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
