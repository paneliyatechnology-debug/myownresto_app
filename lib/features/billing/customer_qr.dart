part of '../../main.dart';

String _newKey() {
  final random = Random.secure();
  return List.generate(
    32,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

class RegisterKeys {
  final String origin;
  RegisterKeys(this.origin);
  static final _loading = <String, Future<RegisterKeys>>{};
  static Future<RegisterKeys> load(String scope) =>
      _loading.putIfAbsent(scope, () async {
        try {
          final store = await SharedPreferences.getInstance();
          Future<String> key(String name) async {
            final id = 'upi.$scope.$name';
            final saved = store.getString(id);
            if (saved != null) return saved;
            final value = _newKey();
            if (!await store.setString(id, value))
              throw StateError('Cannot save register identity');
            return value;
          }

          return RegisterKeys(await key('origin'));
        } finally {
          _loading.remove(scope);
        }
      });
}

extension CustomerQr on StationState {
  Future<void> showPaymentQr(
    String orderId,
    int amount, {
    int? version,
    String? number,
  }) async {
    final client = _client;
    final keys = await RegisterKeys.load(scope);
    if (!mounted || client != _client) return;
    final captured = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => PaymentQrSheet(
        client: client,
        keys: keys,
        amount: amount,
        orderId: orderId,
        version: version,
        number: number,
        owner: user['role'] == 'owner',
      ),
    );
    if (!mounted || client != _client) return;
    if (captured == true) {
      toast('Payment recorded · ${money(amount)}');
      await sync();
    }
    if (mounted && client == _client && page == 'Orders') await load(page);
  }
}

class PaymentQrSheet extends StatefulWidget {
  const PaymentQrSheet({
    super.key,
    required this.client,
    required this.keys,
    required this.orderId,
    required this.amount,
    required this.owner,
    this.number,
    this.version,
  });
  final PosClient client;
  final RegisterKeys keys;
  final String orderId;
  final String? number;
  final int amount;
  final int? version;
  final bool owner;
  @override
  State<PaymentQrSheet> createState() => _PaymentQrSheetState();
}

class _PaymentQrSheetState extends State<PaymentQrSheet> {
  Timer? timer;
  RowData? qr;
  bool busy = false, blocked = false, checking = false, confirming = false;
  String error = '';
  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  void schedule() {
    timer?.cancel();
    if (mounted && !blocked) timer = Timer(const Duration(seconds: 4), check);
  }

  void paid() {
    timer?.cancel();
    if (mounted && ModalRoute.of(context)?.isCurrent == true)
      Navigator.pop(context, true);
  }

  Future<void> check() async {
    if (!mounted || busy || blocked || checking) return;
    checking = true;
    try {
      final result = await widget.client.api('payments/upi-qr/${qr!["id"]}');
      if (!mounted || busy) return;
      if (result['status'] == 'captured') {
        paid();
        return;
      }
      setState(() {
        blocked = result['status'] != 'pending';
        error = blocked
            ? 'QR closed or bill changed. Check the bank and review Payments.'
            : '';
      });
    } catch (_) {
      if (mounted)
        setState(() => error = 'Reconnecting. Do not collect again.');
    } finally {
      checking = false;
    }
    schedule();
  }

  Future<void> submit() async {
    if (busy || blocked) return;
    timer?.cancel();
    setState(() {
      busy = true;
      error = '';
    });
    try {
      if (qr == null) {
        final result = await widget.client.api(
          'payments/upi-qr',
          method: 'POST',
          body: {
            'orderId': widget.orderId,
            'amountPaise': widget.amount,
            if (widget.version != null) 'expectedVersion': widget.version,
            'originKey': widget.keys.origin,
          },
        );
        if (!mounted) return;
        if (result is! RowData || result['id'] is! String)
          throw StateError('Check the order before retrying.');
        qr = result;
      } else {
        final result = await widget.client.api(
          'payments/upi-qr/${qr!["id"]}/done',
          method: 'POST',
          body: {'key': widget.keys.origin},
        );
        if (result['status'] != 'captured')
          throw StateError('Check payment status.');
        paid();
        return;
      }
    } catch (e) {
      if (!mounted) return;
      error = e is PlatformException
          ? e.message ?? 'Check payment status.'
          : e.toString();
      confirming = false;
    }
    if (!mounted) return;
    setState(() => busy = false);
    if (qr != null) schedule();
  }

  Widget code(String text) => Center(
    child: ColoredBox(
      color: Colors.white,
      child: CustomPaint(
        painter: CodePainter(text),
        size: Size.square(
          (MediaQuery.sizeOf(context).width - 64).clamp(120, 248).toDouble(),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final data = qr;
    final direct = data?['upiUri'] is String;
    final canFinish = direct && data?['canFinish'] == true && widget.owner;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'UPI QR · ${money(widget.amount)}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (widget.number != null) Text(widget.number!),
            const SizedBox(height: 12),
            if (data == null) ...[
              const Text(
                'QRs appear automatically on screens signed in as QR Display at this outlet.',
              ),
              FilledButton.icon(
                onPressed: busy ? null : submit,
                icon: const Icon(Icons.qr_code),
                label: const Text('Generate QR'),
              ),
            ] else if (!blocked) ...[
              if (data['onDisplay'] == true)
                const Text(
                  'Sent to customer display · Visible for up to 30 minutes',
                )
              else if (error.isEmpty && direct)
                code(data['upiUri'])
              else if (error.isEmpty && data['imageUrl'] is String)
                Image.network(
                  data['imageUrl'],
                  height: 225,
                  errorBuilder: (_, _, _) =>
                      const Text('QR unavailable. Check payment status.'),
                ),
              const SizedBox(height: 12),
              if (canFinish) ...[
                Text(
                  confirming
                      ? 'Confirm your bank received ${money(widget.amount)} for this bill.'
                      : 'Verify the credit in your bank before tapping Done.',
                ),
                FilledButton(
                  onPressed: busy || error.isNotEmpty
                      ? null
                      : confirming
                      ? submit
                      : () => setState(() => confirming = true),
                  child: Text(
                    confirming
                        ? 'Confirm credit · ${money(widget.amount)}'
                        : 'Done',
                  ),
                ),
              ] else
                Text(
                  direct
                      ? 'Waiting for owner approval'
                      : 'Waiting for Razorpay confirmation',
                ),
              const Text(
                'Closing keeps this bill pending. Reopen through Orders → UPI QR.',
              ),
            ],
            if (busy) const LinearProgressIndicator(),
            if (error.isNotEmpty)
              Text(
                error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            TextButton(
              onPressed: busy ? null : () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }
}
