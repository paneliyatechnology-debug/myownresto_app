part of '../../main.dart';

extension BillingActions on StationState {
  void _resetBill() {
    category = '';
    cart.clear();
    resetDetails();
    setService(orderModes.contains(mode) ? mode : defaultMode);
    query = '';
  }

  Future<void> add(RowData item) async {
    if (mode == 'dine_in' && table == null) {
      await chooseService('dine_in');
      if (!mounted || table == null || page != 'Billing') return;
    }
    final variants = rows(item['variants']);
    RowData? v;
    if (variants.isNotEmpty) {
      v = await pick(item['name'], {
        for (final x in variants) x: '${x["name"]}   ${money(x["pricePaise"])}',
      });
      if (v == null) return;
    }
    final extras = await selectExtras(rows(item['addons']));
    if (extras == null || !mounted) return;
    // Availability may change while a variant or extras sheet is open.
    final current = rows(state['menu'])
        .firstWhereOrNull((r) => r['id'] == item['id']);
    if (current == null || !sellable(current, mode)) {
      toast('This dish is no longer available');
      return;
    }
    if (!MediaQuery.disableAnimationsOf(context))
      unawaited(HapticFeedback.selectionClick());
    change(() {
      addDish(cart, item, variant: v, extras: extras);
    });
  }

  Future<String?> payment({bool allowQr = false}) =>
      pick(allowQr ? 'Payment method' : 'Payment received', {
        if (allowQr &&
            state['online'] == true &&
            table?['activeOrderId'] == null &&
            billTotals.payable >= 100)
          'qr': 'UPI QR · Customer display',
        'cash': 'Cash',
        'upi': 'UPI · already received',
        'card': 'Card · already received',
      });
  Future<void> save(String method) async {
    if (!orderModes.contains(mode) || (mode == 'dine_in' && table == null)) {
      toast('Select a valid order type and table first');
      return;
    }
    final amount = billTotals.payable;
    final requestQr = method == 'qr';
    if (requestQr &&
        (state['online'] != true ||
            !can('settle_bill') ||
            table?['activeOrderId'] != null)) {
      toast('Open the synced bill in Orders to generate a QR.');
      return;
    }
    if (table?['activeOrderId'] != null && state['online'] != true) {
      toast('Reconnect to edit a shared order');
      return;
    }
    if (!await confirm(
      requestQr
          ? 'Send KOT and prepare QR?'
          : method.isEmpty
          ? 'Send order to kitchen?'
          : 'Record ${money(amount)} received?',
      requestQr
          ? 'Save an unpaid order for ${money(amount)}.'
          : method.isEmpty
          ? 'Offline tickets reach the kitchen after sync.'
          : 'Confirm $method received. This also queues the kitchen ticket.',
    ))
      return;
    await guard(() async {
      if (table?['activeOrderId'] != null) {
        final id = table!['activeOrderId'];
        await api(
          'orders/$id/items/add',
          method: 'POST',
          body: {'items': orderItems(cart.values)},
          key: 'add-${stamp()}',
        );
        _resetBill();
        open('Tables');
        await api('orders/$id/kot', method: 'POST', key: 'kot-${stamp()}');
        toast('Items added and sent to kitchen');
        return;
      }
      final bill = {
        'clientOrderId': 'android-${stamp()}-${user["id"]}',
        'method': requestQr ? '' : method,
        'orderType': mode,
        'total': amount,
        if (guestName.isNotEmpty) 'customerName': guestName,
        if (guestPhone.isNotEmpty) 'customerPhone': guestPhone,
        if (billTotals.discount > 0) ...{
          'discountValue': billTotals.discount,
          'discountType': 'flat',
        },
        if (can('give_discount') && serviceRate > 0)
          'serviceChargeRate': serviceRate,
        if (orderFee > 0) 'deliveryChargePaise': orderFee,
        'lines': cart.values.toList(),
        if (table != null) 'tableId': table!['id'],
        'time': DateTime.now().millisecondsSinceEpoch,
      };
      final session = _client;
      final saved = await call('save', {'bill': bill});
      if (!mounted || session != _client) return;
      apply({...state, ...saved as RowData});
      _resetBill();
      open('Billing');
      if (requestQr) {
        await sync();
        if (!mounted || session != _client) return;
        final history = rows(await session.call('history'));
        if (!mounted || session != _client) return;
        final remote = history.firstWhereOrNull(
          (row) => row['id'] == bill['clientOrderId'] && row['stage'] == 3,
        )?['remote'];
        if (remote is! String || remote.isEmpty) {
          toast('Unpaid bill saved. Check Sync, then open Orders → UPI QR.');
          return;
        }
        await showPaymentQr(remote, amount);
        return;
      }
      toast('Saved locally · ${money(amount)}');
      if (state['online'] == true) unawaited(sync(uploadOnly: true));
    });
  }
}
