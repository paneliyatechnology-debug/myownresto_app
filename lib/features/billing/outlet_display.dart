part of '../../main.dart';

class OutletDisplay extends StatefulWidget {
  const OutletDisplay({super.key, required this.client, required this.logout});
  final PosClient client;
  final VoidCallback logout;
  @override
  State<OutletDisplay> createState() => _OutletDisplayState();
}

class _OutletDisplayState extends State<OutletDisplay>
    with WidgetsBindingObserver {
  Timer? _timer;
  bool active = true, loading = false;
  List<RowData> tickets = [];
  String message = 'Connecting…';
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    active = state == AppLifecycleState.resumed;
    _timer?.cancel();
    if (active) {
      unawaited(refresh());
    } else {
      setState(() => tickets = []);
    }
  }

  Future<void> refresh() async {
    if (!active || loading) return;
    loading = true;
    try {
      final data = await widget.client
          .api('payments/display')
          .timeout(const Duration(seconds: 8));
      if (mounted && active)
        setState(() {
          tickets = rows(data);
          message = 'Waiting for the next bill';
        });
    } catch (_) {
      if (mounted)
        setState(() {
          tickets = [];
          message = 'Display unavailable · Reconnecting…';
        });
    } finally {
      loading = false;
      if (mounted && active)
        _timer = Timer(const Duration(seconds: 4), refresh);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xff073c32),
    body: SafeArea(
      child: Column(
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: widget.logout,
              child: const Text(
                'Sign out',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ),
          Expanded(
            child: tickets.isEmpty
                ? Center(
                    child: Text(
                      message,
                      style: const TextStyle(color: Colors.white, fontSize: 20),
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(12),
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        for (final t in tickets)
                          Container(
                            width: 340,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: DefaultTextStyle(
                              style: const TextStyle(
                                color: Color(0xff073c32),
                                fontSize: 16,
                              ),
                              child: Column(
                                children: [
                                  Text(t['tableCode'] ?? 'Scan to pay'),
                                  Text(
                                    t['orderNumber'],
                                    textAlign: TextAlign.center,
                                  ),
                                  Text(
                                    money(t['amountPaise']),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 32,
                                    ),
                                  ),
                                  AspectRatio(
                                    aspectRatio: 1,
                                    child: t['upiUri'] is String
                                        ? CustomPaint(
                                            painter: CodePainter(t['upiUri']),
                                          )
                                        : Image.network(
                                            t['imageUrl'],
                                            errorBuilder: (_, _, _) =>
                                                const Center(
                                                  child: Text('QR unavailable'),
                                                ),
                                          ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    ),
  );
}
