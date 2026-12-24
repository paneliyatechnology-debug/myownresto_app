part of '../../main.dart';

extension OrderReview on StationState {
  Widget review() {
    final lines = cart.values;
    final gst = lines.fold<int>(0, (a, l) => a + tax(l));
    final base = lines.fold<int>(
      0,
      (a, l) => a + gross(l) - (l['inclusive'] ? tax(l) : 0),
    );
    final sum = total(lines);
    final byId = {for (final r in rows(state['menu'])) r['id']: r};
    final settle =
        can('settle_bill') && sum > 0 && table?['activeOrderId'] == null;
    Widget amount(String title, int value, {bool finalRow = false}) =>
        Container(
          padding: EdgeInsets.symmetric(
            vertical: 6,
            horizontal: finalRow ? 12 : 4,
          ),
          decoration: BoxDecoration(
            color: finalRow ? ink : null,
            borderRadius: BorderRadius.circular(12),
          ),
          child: DefaultTextStyle(
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: finalRow ? 18 : 14,
              color: finalRow ? Colors.white : labelInk,
              fontWeight: finalRow ? FontWeight.w800 : FontWeight.w600,
            ),
            child: Row(
              children: [
                Expanded(child: Text(title)),
                Expanded(
                  child: FittedBox(
                    alignment: Alignment.centerRight,
                    fit: BoxFit.scaleDown,
                    child: Text(money(value)),
                  ),
                ),
              ],
            ),
          ),
        );
    Widget line(MapEntry<String, RowData> e) {
      final l = e.value;
      void remove({bool all = false}) => change(() {
        if (all || --l['quantity'] == 0) cart.remove(e.key);
        if (cart.isEmpty) {
          category = '';
          page = 'Billing';
        }
      });
      return Column(
        key: ValueKey(e.key),
        children: [
          Row(
            children: [
              SizedBox.square(dimension: 54, child: photo(byId[l['itemId']])),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      [
                        l['name'],
                        l['variantName'],
                        l['extras'],
                      ].whereType<String>().join(' · '),
                      style: TextStyle(
                        color: labelInk,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      money(l['unitPricePaise']),
                      style: TextStyle(color: captionInk),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Remove dish',
                onPressed: busy ? null : () => remove(all: true),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: Color(0xffc62828),
                ),
              ),
            ],
          ),
          Row(
            children: [
              IconButton(
                color: labelInk,
                tooltip: 'Decrease',
                onPressed: busy ? null : () => remove(),
                icon: const Icon(Icons.remove_rounded),
              ),
              Text(
                '${l["quantity"]}',
                style: TextStyle(color: labelInk, fontWeight: FontWeight.w800),
              ),
              IconButton(
                color: labelInk,
                tooltip: 'Increase',
                onPressed: busy ? null : () => change(() => l['quantity']++),
                icon: const Icon(Icons.add_rounded),
              ),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    money(gross(l)),
                    style: TextStyle(
                      color: labelInk,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
          TextFormField(
            initialValue: l['notes'],
            enabled: !busy,
            decoration: const InputDecoration(
              isDense: true,
              hintText: 'Kitchen note',
              prefixIcon: Icon(Icons.edit_note_rounded),
            ),
            onChanged: (s) => l['notes'] = s,
          ),
        ],
      );
    }

    final summary = block([
      amount('Subtotal', base),
      amount('GST', gst),
      if (sum != base + gst) amount('Rounding', sum - base - gst),
      amount('Total', sum, finalRow: true),
    ]);
    final buttons = Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: mint,
                foregroundColor: night,
                padding: const EdgeInsets.symmetric(horizontal: 6),
              ),
              onPressed: busy || cart.isEmpty ? null : () => save(''),
              icon: const Icon(Icons.print_outlined, size: 20),
              label: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Send KOT'),
              ),
            ),
          ),
          if (settle) ...[
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                onPressed: busy
                    ? null
                    : () async {
                        final m = await payment();
                        if (m != null && mounted) save(m);
                      },
                icon: const Icon(Icons.credit_card_rounded, size: 20),
                label: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('Settle bill'),
                ),
              ),
            ),
          ],
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, b) {
        final wide = b.maxWidth >= 760;
        final sticky =
            b.maxHeight > 260 && MediaQuery.viewInsetsOf(context).bottom == 0;
        final content = ListView(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
          children: [
            block([
              for (final e in cart.entries) ...[
                if (e.key != cart.keys.first) const Divider(),
                line(e),
              ],
            ]),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: nightView ? apricot : ink,
              ),
              onPressed: busy ? null : () => open('Billing'),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add items'),
            ),
            const SizedBox(height: 12),
            if (!wide) summary,
            if (!wide && !sticky) buttons,
          ],
        );
        if (wide)
          return Row(
            children: [
              Expanded(child: content),
              SizedBox(
                width: 340,
                child: ListView(
                  padding: const EdgeInsets.all(14),
                  children: [summary, buttons],
                ),
              ),
            ],
          );
        return Column(
          children: [
            Expanded(child: content),
            if (sticky)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: buttons,
              ),
          ],
        );
      },
    );
  }
}
