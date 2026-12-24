part of 'main.dart';

const gatewayPath = 'payments/razorpay/settings';
const gatewayPage = 'Razorpay settings';
bool gatewayAllowed(RowData u) =>
    u['role'] == 'owner' && u['entitlements']?.contains('settings') == true;

extension Gateway on StationState {
  Future<void> gatewayUpdate(String operation, RowData payload) =>
      guard(() async {
        if (locked || page != gatewayPage || !gatewayAllowed(user)) return;
        final result = await api(
          '$gatewayPath$operation',
          method: 'POST',
          body: payload,
        );
        if (!mounted || page != gatewayPage || !gatewayAllowed(user)) return;
        change(() => records = [result]);
        toast(
          operation == '/enabled'
              ? result['enabled'] == true
                    ? 'Online payments enabled'
                    : 'Online payments disabled'
              : 'Connection verified',
        );
      });
  Widget gatewayPanel(RowData r) {
    final configured = r['configured'] == true, enabled = r['enabled'] == true;
    final key = '${r["keyId"] ?? ""}';
    return block([
      heading('Online payments'),
      const Text(
        'Receive customer payments in this outlet’s Razorpay account. Subscription payments use the platform account.',
      ),
      const Divider(),
      Text(
        configured
            ? '${pretty(r["mode"] ?? "test")} mode · ${enabled ? "Enabled" : "Disabled"}'
            : 'No account connected',
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
      if (key.length >= 4)
        Text('Key ID ending in ${key.substring(key.length - 4)}'),
      if (r['lastVerifiedAt'] != null)
        Text('Verified ${displayValue("lastVerifiedAt", r["lastVerifiedAt"])}'),
      action(configured ? 'Update credentials' : 'Connect account', () async {
        final input = await showDialog<RowData>(
          context: context,
          barrierDismissible: false,
          builder: (_) => GatewayForm(live: r['mode'] == 'live'),
        );
        if (input != null) await gatewayUpdate('', input);
      }),
      if (configured) ...[
        action(
          'Test connection',
          () => gatewayUpdate('/test', {}),
          light: true,
        ),
        if (enabled || r['lastVerifiedAt'] != null)
          action(
            enabled ? 'Disable online payments' : 'Enable online payments',
            () async {
              if (await confirm(
                enabled
                    ? 'Disable online payments?'
                    : 'Enable ${r["mode"]} payments?',
                enabled
                    ? 'Customers will no longer be able to pay online through this account.'
                    : r['mode'] == 'live'
                    ? 'Live payments charge real customers.'
                    : 'Only simulated payments are supported in test mode.',
              ))
                await gatewayUpdate('/enabled', {'enabled': !enabled});
            },
            light: true,
          ),
      ],
      const Divider(),
      const Text(
        'For booking payments, configure the webhook on your public HTTPS domain at /api/v1/public/booking-webhook. Keep the webhook secret private.',
      ),
    ]);
  }
}

class GatewayForm extends StatefulWidget {
  final bool live;
  const GatewayForm({required this.live, super.key});
  @override
  State<GatewayForm> createState() => _GatewayFormState();
}

class _GatewayFormState extends State<GatewayForm> {
  final formKey = GlobalKey<FormState>();
  final fields = {
    'keyId': 'Key ID',
    'keySecret': 'Key secret',
    'webhookSecret': 'Webhook secret',
  };
  late final controls = {
    for (final k in fields.keys) k: TextEditingController(),
  };
  late bool live = widget.live;
  @override
  void dispose() {
    for (final c in controls.values) {
      c.clear();
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Connect Razorpay'),
    content: SingleChildScrollView(
      child: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Test')),
                ButtonSegment(value: true, label: Text('Live')),
              ],
              selected: {live},
              onSelectionChanged: (v) => setState(() {
                live = v.first;
                for (final c in controls.values) {
                  c.clear();
                }
              }),
            ),
            for (final e in fields.entries)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: TextFormField(
                  controller: controls[e.key],
                  obscureText: e.key != 'keyId',
                  autocorrect: false,
                  enableSuggestions: false,
                  enableIMEPersonalizedLearning: false,
                  autofillHints: null,
                  decoration: InputDecoration(labelText: e.value),
                  validator: (v) {
                    if (e.key == 'keyId') {
                      return RegExp(
                            '^rzp_${live ? "live" : "test"}_[a-zA-Z0-9]+\$',
                          ).hasMatch(v?.trim() ?? '')
                          ? null
                          : 'Enter a matching key ID';
                    }
                    return (v?.trim().length ?? 0) < 8
                        ? 'At least 8 characters required'
                        : null;
                  },
                ),
              ),
            const SizedBox(height: 10),
            const Text(
              'Saving verifies the keys and switches payments off until you enable them.',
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
          if (formKey.currentState!.validate())
            Navigator.pop(context, <String, dynamic>{
              for (final e in controls.entries)
                e.key: e.key == 'keyId' ? e.value.text.trim() : e.value.text,
            });
        },
        child: const Text('Verify & save'),
      ),
    ],
  );
}
