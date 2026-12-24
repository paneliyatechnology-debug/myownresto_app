part of 'main.dart';

bool ownerBilling(RowData user, String page) =>
    user['role'] == 'owner' && routes[page]?.$1 == 'subscription';
RowData verifyQuote(
  RowData order,
  String mode,
  int amount,
  bool recurring, {
  String? resume,
}) {
  final id = order[recurring ? 'subscriptionId' : 'razorpayOrderId'];
  if (!['test', 'live'].contains(mode) ||
      order['mode'] != mode ||
      order['amount'] != amount ||
      amount <= 0 ||
      (order['currency'] ?? (recurring ? 'INR' : null)) != 'INR' ||
      order['keyId'] is! String ||
      !order['keyId'].startsWith('rzp_${mode}_') ||
      id is! String ||
      id.isEmpty ||
      resume != null && resume != id ||
      !recurring &&
          (order['attemptId'] is! String || order['attemptId'].isEmpty)) {
    throw StateError(
      'Payment details changed. Refresh the plans before paying.',
    );
  }
  return {
    'key': order['keyId'],
    'currency': 'INR',
    'theme': {'color': '#103b31'},
    if (recurring)
      'subscription_id': id
    else ...{
      'order_id': id,
      'amount': amount,
    },
  };
}

(String, RowData) verification(
  RowData order,
  PaymentSuccessResponse response,
  bool recurring,
) {
  final id = recurring
      ? (response.data?['razorpay_subscription_id'])
      : response.orderId;
  if (id == null ||
      id != order[recurring ? 'subscriptionId' : 'razorpayOrderId'] ||
      response.paymentId?.isNotEmpty != true ||
      response.signature?.isNotEmpty != true) {
    throw StateError(
      'Unmatched payment. Check payment history before retrying.',
    );
  }
  return (
    recurring
        ? 'saas/renewal/verify'
        : 'saas/checkout/${order["attemptId"]}/verify',
    {
      'paymentId': response.paymentId,
      'signature': response.signature,
      if (recurring) 'subscriptionId': id,
    },
  );
}

Future<PaymentSuccessResponse> razorpaySheet(RowData options) async {
  final sdk = Razorpay(), result = Completer<PaymentSuccessResponse>();
  sdk.on(Razorpay.EVENT_PAYMENT_SUCCESS, (PaymentSuccessResponse r) {
    if (!result.isCompleted) result.complete(r);
  });
  sdk.on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse e) {
    if (!result.isCompleted)
      result.completeError(
        StateError(
          'Checkout cancelled or failed. Refresh your plan before retrying.',
        ),
      );
  });
  try {
    sdk.open(options);
    return await result.future.timeout(const Duration(minutes: 15));
  } finally {
    sdk.clear();
  }
}

// A signed callback can arrive before Razorpay updates the mandate.
Future<String> settleMandateStatus(
  String status,
  Future<String> Function() refresh, {
  required bool Function() stillHere,
  Future<void> Function(Duration)? delay,
}) async {
  for (final seconds in [2, 5]) {
    if (status != 'created' || !stillHere()) break;
    await (delay ?? Future<void>.delayed)(Duration(seconds: seconds));
    if (!stillHere()) break;
    try {
      status = await refresh();
    } catch (_) {
      break;
    }
  }
  return status;
}

extension Subscription on StationState {
  Future<void> refreshPlan() async {
    final before = scope;
    try {
      final updated = await call('sync');
      if (mounted && before == scope) {
        apply(updated);
      }
    } finally {
      if (mounted && before == scope && ownerBilling(user, page))
        await load(page);
    }
  }

  Future<void> mandate(RowData m, String op) async {
    if (op == 'cancel' &&
        !await confirm(
          'Stop auto-renewal?',
          'Future charges stop. Your current paid period continues until expiry.',
        ))
      return;
    await guard(() async {
      if (!ownerBilling(user, page)) return;
      await api(
        'saas/renewal/$op',
        method: 'POST',
        body: {'subscriptionId': m['subscriptionId']},
      );
      await refreshPlan();
      toast(op == 'cancel' ? 'Auto-renewal stopped' : 'Renewal refreshed');
    });
  }

  Future<void> checkout(
    RowData plan,
    String cycle,
    bool recurring, {
    String? resume,
  }) async {
    final code = plan['planCode'],
        amount = plan['prices']?[cycle],
        mode = plan['_mode'],
        before = scope;
    if (code != 'free' && (amount is! int || amount <= 0))
      return toast('Price unavailable');
    if (!await confirm(
      code == 'free'
          ? 'Switch to Free?'
          : '${mode == "test" ? "Test" : "Live"} · ${plan["name"]}',
      code == 'free'
          ? 'Paid features may become unavailable.'
          : '${money(amount)} · $cycle\n${recurring ? "Authorise automatic charges every billing cycle until cancelled." : "One-time payment."}\nSwitching plans replaces the current term.',
    ))
      return;
    await guard(() async {
      if (!ownerBilling(user, page) || scope != before) return;
      try {
        if (code == 'free') {
          await api(
            'saas/subscription',
            method: 'PATCH',
            body: {'planCode': code},
          );
          return;
        }
        final order = await api(
          'saas/checkout',
          method: 'POST',
          body: {
            'planCode': code,
            'billingCycle': cycle,
            'expectedAmount': amount,
            'recurring': recurring,
          },
        );
        final options = verifyQuote(
          order,
          mode,
          amount,
          recurring,
          resume: resume,
        );
        final response = await razorpaySheet({
          ...options,
          'name': 'MyOwnResto',
          'description': '$code · $cycle · $mode',
        });
        if (!mounted || scope != before)
          throw StateError('Workspace changed. Check your payment history.');
        final request = verification(order, response, recurring);
        final result = await api(request.$1, method: 'POST', body: request.$2);
        if (!recurring && result['activated'] != true)
          throw StateError(
            'Payment under review. Check history before paying again.',
          );
        if (recurring) {
          bool current() =>
              mounted && scope == before && ownerBilling(user, page);
          final state = await settleMandateStatus(
            result['status'] ?? 'created',
            () async {
              final check = await api(
                'saas/renewal/refresh',
                method: 'POST',
                body: {'subscriptionId': order['subscriptionId']},
              );
              return check['status'] as String;
            },
            stillHere: current,
          );
          if (current())
            toast(
              state == 'created'
                  ? 'Authorisation pending. Refresh renewal before retrying.'
                  : 'Auto-renewal · $state',
            );
        } else if (mounted && scope == before) {
          toast('Payment verified');
        }
      } finally {
        if (mounted && scope == before) await refreshPlan();
      }
    });
  }

  Widget planCard(RowData r) {
    final sub = r['_subscription'], renewal = sub['renewal'];
    final current = sub['planCode'] == r['planCode'],
        active = renewal?['active'] == true;
    final paid =
        sub['planCode'] != 'free' &&
        sub['status'] != 'trial' &&
        sub['paymentRequired'] != true;
    return block([
      Row(
        children: [
          const Icon(Icons.layers_outlined),
          const SizedBox(width: 10),
          Expanded(child: heading(r['name'])),
          if (current)
            const Chip(label: Text('Current'), backgroundColor: apricot),
        ],
      ),
      Text(r['summary'] ?? ''),
      if (r['features'] is List)
        ExpansionTile(
          key: PageStorageKey(('features', scope, r['planCode'])),
          title: const Text('Included features'),
          tilePadding: EdgeInsets.zero,
          children: [
            for (final feature in r['features'])
              ListTile(
                dense: true,
                leading: const Icon(Icons.check_circle_outline, color: jade),
                title: Text(pretty(feature.toString())),
              ),
          ],
        ),
      if (!active && r['planCode'] == 'free' && !current)
        action(
          'Switch to Free',
          () => checkout(r, 'monthly', false),
          light: true,
        ),
      if (r['planCode'] != 'free')
        for (final cycle in ['monthly', 'yearly'])
          if ((r['prices']?[cycle] ?? 0) > 0) ...[
            const Divider(),
            Text(
              '${pretty(cycle)} · ${money(r["prices"][cycle])}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            if (!active)
              Wrap(
                spacing: 6,
                children: [
                  action(
                    current && paid ? 'Renew once' : 'Pay once',
                    () => checkout(r, cycle, false),
                  ),
                  if (current || !paid)
                    action(
                      'Enable auto-renewal',
                      () => checkout(r, cycle, true),
                      light: true,
                    ),
                ],
              ),
          ],
    ], color: current ? mint : Colors.white);
  }

  Widget planHeader(RowData r) {
    final sub = r['_subscription'], m = sub['renewal'];
    return block([
      heading('${sub["planCode"]} · ${sub["status"]}'),
      Text('Razorpay · ${r["_mode"]} mode'),
      if (sub['expiresAt'] != null)
        Text('Expires ${displayValue("expiresAt", sub["expiresAt"])}'),
      action(
        'Billing & GST details',
        () => open('Billing details'),
        light: true,
      ),
      action('Plan invoices & payments', () => open('Payments')),
      action('Plan history', () => open('Plan history'), light: true),
      if (m != null) ...[
        Text('Auto-renewal · ${m["status"]} · ${m["cycle"]}'),
        if (m['amount'] != null) Text(money(m['amount'])),
        if (m['active'] == true) ...[
          if (m['nextCharge'] != null)
            Text('Next charge ${displayValue("nextCharge", m["nextCharge"])}'),
          if (m['status'] == 'created')
            action(
              'Resume authorisation',
              () => checkout(
                {
                  'name': m['plan'],
                  'planCode': m['plan'],
                  'prices': {m['cycle']: m['amount']},
                  '_mode': r['_mode'],
                },
                m['cycle'],
                true,
                resume: m['subscriptionId'],
              ),
            ),
          action('Refresh renewal', () => mandate(m, 'refresh')),
          action('Stop auto-renewal', () => mandate(m, 'cancel'), light: true),
          const Text(
            'Stop auto-renewal before changing plans or making a manual payment.',
          ),
        ],
      ],
    ]);
  }
}
