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
    final counts = <String, int>{'All': currentRows.length};
    for (final ticket in currentRows) {
      final status = ticket['status'];
      if (status is String && status != 'All')
        counts[status] = (counts[status] ?? 0) + 1;
    }
    return SizedBox(
      height: MediaQuery.textScalerOf(context).scale(14).clamp(14, 40) + 32,
      child: ListView(
        key: const PageStorageKey('ticket-status-strip'),
        scrollDirection: Axis.horizontal,
        children: [
          for (final status in ['All', 'preparing', 'ready', 'new', 'served'])
            Padding(
              padding: const EdgeInsets.only(right: 5),
              child: Center(
                child: FilterChip(
                  visualDensity: VisualDensity.compact,
                  labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                  avatar: Icon(
                    switch (status) {
                      'preparing' => Icons.soup_kitchen_outlined,
                      'All' => Icons.grid_view_rounded,
                      'new' => Icons.fiber_new_outlined,
                      _ => Icons.check_circle_outline_rounded,
                    },
                    size: 18,
                    color: selectedStatus == status
                        ? (nightView ? night : apricot)
                        : accentInk,
                  ),
                  selectedColor: nightView ? apricot : ink,
                  backgroundColor: panel,
                  selected: status == selectedStatus,
                  showCheckmark: false,
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: status == selectedStatus
                        ? (nightView ? night : Colors.white)
                        : labelInk,
                  ),
                  label: Text('${pretty(status)}  ${counts[status] ?? 0}'),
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
        : s == 'new'
        ? const Color(0xff1565c0)
        : const Color(0xffe87917);
    final headerBg = nightView
        ? Colors.white.withAlpha(12)
        : ready
        ? const Color(0xffeaf7ee)
        : served
        ? sidePaper
        : s == 'new'
        ? const Color(0xffeef4fc)
        : const Color(0xfffff4ea);
    final ticketItems = rows(r['items']);
    final label =
        r['tableCode'] ??
        r['tableName'] ??
        pretty('${r["orderType"] ?? "Order"}');
    return AnimatedContainer(
      key: ValueKey(id),
      duration: motion(context, 300),
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: panel,
        boxShadow: const [lift],
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: nightView ? jade : edge),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(12, 9, 10, 8),
              decoration: BoxDecoration(
                color: headerBg,
                border: Border(
                  left: BorderSide(color: accent, width: 5),
                  bottom: BorderSide(color: nightView ? jade : edge),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withAlpha(nightView ? 50 : 28),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              r['tableCode'] == null
                                  ? Icons.shopping_bag_outlined
                                  : Icons.table_restaurant_outlined,
                              color: nightView ? Colors.white : accent,
                              size: 16,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              label,
                              style: TextStyle(
                                color: labelInk,
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      if (r['isVoidKot'] == true)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: rust,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'VOID',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      const Spacer(),
                      if (r['guestCount'] != null)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Text(
                            '${r["guestCount"]} guests',
                            style: TextStyle(color: captionInk, fontSize: 11.5),
                          ),
                        ),
                      if (created != null && !served) TicketAge(created),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 6,
                    runSpacing: 3,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '${r["kotNumber"]}',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: labelInk,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (r['kitchenStation'] != null)
                        Text(
                          '· ${r["kitchenStation"]}',
                          style: TextStyle(fontSize: 11.5, color: captionInk),
                        ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: nightView
                              ? Colors.white.withAlpha(20)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: accent.withAlpha(110),
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          pretty(s),
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: nightView ? Colors.white : accent,
                          ),
                        ),
                      ),
                      Text(
                        '· ${ticketItems.length} ${ticketItems.length == 1 ? "item" : "items"}',
                        style: TextStyle(fontSize: 11, color: captionInk),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 2),
              child: Column(
                children: [
                  for (int idx = 0; idx < ticketItems.length; idx++) ...[
                    if (idx > 0)
                      Divider(
                        height: 1,
                        color: nightView ? jade.withAlpha(90) : edge,
                      ),
                    (() {
                      final l = ticketItems[idx];
                      final struck = l['struckOff'] == true;
                      final notes = l['notes']?.toString().trim() ?? '';
                      return InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: served || busy
                            ? null
                            : () => mutate(
                                'kds/kots/$id/strike/${l["orderItemId"]}',
                                {},
                                method: 'PATCH',
                              ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 22,
                                height: 22,
                                child: Checkbox(
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  visualDensity: VisualDensity.compact,
                                  side: BorderSide(color: captionInk),
                                  value: struck,
                                  onChanged: served || busy
                                      ? null
                                      : (_) => mutate(
                                          'kds/kots/$id/strike/${l["orderItemId"]}',
                                          {},
                                          method: 'PATCH',
                                        ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      [
                                        l['itemName'],
                                        l['variantName'],
                                      ].whereType<String>().join(' · '),
                                      style: TextStyle(
                                        color: struck ? captionInk : labelInk,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                        decoration: struck
                                            ? TextDecoration.lineThrough
                                            : null,
                                      ),
                                    ),
                                    if (notes.isNotEmpty)
                                      Container(
                                        margin: const EdgeInsets.only(top: 3),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: nightView
                                              ? Colors.white.withAlpha(18)
                                              : const Color(0xfffff8e1),
                                          borderRadius: BorderRadius.circular(
                                            5,
                                          ),
                                        ),
                                        child: Text(
                                          notes,
                                          style: TextStyle(
                                            color: nightView
                                                ? apricot
                                                : const Color(0xff8a5a00),
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: struck
                                      ? Colors.transparent
                                      : (nightView
                                            ? Colors.white.withAlpha(18)
                                            : sidePaper),
                                  borderRadius: BorderRadius.circular(7),
                                ),
                                child: Text(
                                  '× ${l["quantity"]}',
                                  style: TextStyle(
                                    color: struck ? captionInk : labelInk,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    })(),
                  ],
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(6, 2, 10, 6),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: nightView ? jade.withAlpha(90) : edge,
                  ),
                ),
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  PopupMenuButton<String>(
                    tooltip: 'Ticket printing',
                    icon: Icon(
                      Icons.print_outlined,
                      color: captionInk,
                      size: 20,
                    ),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'print', child: Text('Print KOT')),
                      PopupMenuItem(
                        value: 'queue',
                        child: Text('Queue reprint'),
                      ),
                    ],
                    onSelected: (choice) async {
                      if (choice == 'print') {
                        await printLocal('KOT', [
                          'Kitchen · ${r["kotNumber"]}',
                          '${r["tableCode"] ?? r["orderType"]} · ${r["kitchenStation"]}',
                          for (final l in ticketItems)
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
                        minimumSize: const Size(0, 34),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 6,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9),
                        ),
                        textStyle: const TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: busy
                          ? null
                          : () => mutate('kds/kots/$id/status', {
                              'status': next,
                            }, method: 'PATCH'),
                      icon: Icon(
                        ready ? Icons.done_all_rounded : Icons.check_rounded,
                        size: 16,
                      ),
                      label: Text(ready ? 'Served' : 'Mark $next'),
                    )
                  else if (served)
                    action(
                      'Recall',
                      () => mutate('kds/kots/$id/recall', {}),
                      light: true,
                      compact: true,
                      icon: Icons.undo_rounded,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
