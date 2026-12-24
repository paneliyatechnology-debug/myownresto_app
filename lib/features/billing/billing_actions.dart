part of '../../main.dart';

extension BillingActions on StationState {
  void _resetBill() {
    category = '';
    cart.clear();
    table = null;
    mode = 'takeout';
    query = '';
  }

  Future<void> add(RowData item) async {
    if (mode == 'dine_in' && table == null) {
      open('Tables');
      return;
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
    if (!MediaQuery.disableAnimationsOf(context))
      unawaited(HapticFeedback.selectionClick());
    change(() {
      showCartBar = true;
      addDish(cart, item, variant: v, extras: extras);
    });
  }

  Future<String?> payment() => pick('Payment received', {
    'cash': 'Cash',
    'upi': 'UPI · already received',
    'card': 'Card · already received',
  });
  Future<void> save(String method) async {
    final amount = total(cart.values);
    if (table?['activeOrderId'] != null && state['online'] != true) {
      toast('Reconnect to edit a shared order');
      return;
    }
    if (!await confirm(
      method.isEmpty
          ? 'Send order to kitchen?'
          : 'Record ${money(amount)} received?',
      method.isEmpty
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
        'method': method,
        'orderType': mode,
        'total': amount,
        'lines': cart.values.toList(),
        if (table != null) 'tableId': table!['id'],
        'time': DateTime.now().millisecondsSinceEpoch,
      };
      final saved = await call('save', {'bill': bill});
      apply({...state, ...saved as RowData});
      _resetBill();
      open('Billing');
      toast('Saved locally · ${money(amount)}');
      if (state['online'] == true) unawaited(sync(uploadOnly: true));
    });
  }
}
