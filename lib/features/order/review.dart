part of '../../main.dart';

extension OrderReview on StationState {
  Future<void> editDetails() async {
    final key = GlobalKey<FormState>();
    var name = guestName,
        mobile = guestPhone,
        discount = discountPaise,
        rate = serviceRate;
    final limit = cart.values.fold<int>(0, (sum, line) => sum + gross(line));
    final allowed = can('give_discount');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Bill details'),
        scrollable: true,
        content: Form(
          key: key,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: name,
                maxLength: 100,
                decoration: const InputDecoration(labelText: 'Customer name'),
                onChanged: (v) => name = v.trim(),
              ),
              TextFormField(
                initialValue: mobile,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Mobile (optional)',
                ),
                onChanged: (v) => mobile = v.replaceAll(RegExp(r'[\s-]'), ''),
                validator: (_) =>
                    mobile.isEmpty ||
                        RegExp(r'^(?:\+91)?\d{10}$').hasMatch(mobile)
                    ? null
                    : 'Enter a 10-digit number',
              ),
              if (allowed) ...[
                TextFormField(
                  initialValue: discount == 0 ? '' : rupees(discount),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Discount (₹)'),
                  validator: (v) {
                    try {
                      discount = v == null || v.isEmpty ? 0 : paise(v);
                      return discount > limit
                          ? 'Maximum ${money(limit)}'
                          : null;
                    } on FormatException {
                      return 'Enter a valid amount';
                    }
                  },
                ),
                TextFormField(
                  initialValue: rate == 0 ? '' : '$rate',
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Service charge (%)',
                  ),
                  validator: (v) {
                    rate = v == null || v.isEmpty ? 0 : int.tryParse(v) ?? -1;
                    return rate < 0 || rate > 20 ? 'Enter 0 to 20' : null;
                  },
                ),
              ],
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
              if (key.currentState!.validate()) Navigator.pop(c, true);
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    if (ok == true && mounted)
      change(() {
        guestName = name;
        guestPhone = mobile;
        discountPaise = discount;
        serviceRate = rate;
      });
  }

  Widget review() {
    final totals = billTotals;
    final sum = totals.payable;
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
      final dish = byId[l['itemId']];
      final disabled = dish != null && !sellable(dish, mode);
      void remove({bool all = false}) => change(() {
        if (all || --l['quantity'] == 0) cart.remove(e.key);
        if (cart.isEmpty) {
          extraPaise = null;
          resetDetails();
          category = '';
          goBack();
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
                    if (disabled)
                      const Text(
                        'Unavailable for new orders',
                        style: TextStyle(color: rust),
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
                onPressed: busy || disabled
                    ? null
                    : () => change(() => l['quantity']++),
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
      if (table?['activeOrderId'] == null)
        TextButton.icon(
          onPressed: busy ? null : editDetails,
          icon: const Icon(Icons.person_outline),
          label: Text(
            [
                  guestName,
                  guestPhone,
                ].where((v) => v.isNotEmpty).join(' · ').isEmpty
                ? (can('give_discount')
                      ? 'Customer, discount & service'
                      : 'Add customer')
                : [
                    guestName,
                    guestPhone,
                  ].where((v) => v.isNotEmpty).join(' · '),
          ),
        ),
      if (acceptsFee)
        TextButton.icon(
          onPressed: busy ? null : () => editFee(),
          icon: Icon(
            orderFee > 0
                ? Icons.edit_outlined
                : Icons.add_circle_outline_rounded,
            size: 18,
          ),
          label: Text(
            '${orderFee > 0 ? "Edit" : "Add"} ${chargeLabel(mode).toLowerCase()}',
          ),
        ),
      amount('Subtotal', totals.subtotal),
      if (totals.discount > 0) amount('Discount', -totals.discount),
      amount('GST', totals.gst),
      if (totals.service > 0) amount('Service ($serviceRate%)', totals.service),
      if (orderFee > 0) amount(chargeLabel(mode), orderFee),
      if (totals.rounding != 0) amount('Rounding', totals.rounding),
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
              onPressed: busy || cart.isEmpty
                  ? null
                  : () async {
                      if (await editFee(onlyIfUnset: true) && mounted)
                        await save('');
                    },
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
                        if (!await editFee(onlyIfUnset: true) || !mounted)
                          return;
                        final m = await payment(allowQr: true);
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
