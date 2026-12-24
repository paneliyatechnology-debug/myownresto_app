import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:excel/excel.dart' as xl;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf/pdf.dart';
import 'package:qr/qr.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:printing/printing.dart' show Printing;
part 'design.dart';
part 'features/billing/picker.dart';
part 'features/order/review.dart';
part 'features/kitchen/tickets.dart';
part 'catalog.dart';
part 'shell.dart';
part 'requests.dart';
part 'checkout.dart';
part 'gateway.dart';
part 'printers.dart';
part 'dishes.dart';
part 'operations.dart';
part 'access.dart';
part 'actions.dart';
part 'reports.dart';
part 'device.dart';
part 'invoices.dart';

typedef RowData = Map<String, dynamic>;
const channel = MethodChannel('myownresto/pos');
String money(num p) => '₹${(p / 100).toStringAsFixed(2)}';
List<RowData> rows(dynamic v) =>
    v is List ? v.whereType<RowData>().toList() : [];
int price(RowData i) => i['discountedPricePaise'] ?? i['basePricePaise'] ?? 0;
int gross(RowData l) => l['unitPricePaise'] * l['quantity'];
int tax(RowData l) =>
    (gross(l) * l['rate'] / (l['inclusive'] ? 100 + l['rate'] : 100)).round();
int total(Iterable<RowData> lines) =>
    ((lines.fold<int>(
              0,
              (a, l) => a + gross(l) + (l['inclusive'] ? 0 : tax(l)),
            ) +
            50) ~/
        100) *
    100;
String stamp() => DateTime.now().microsecondsSinceEpoch.toString();
void main() => runApp(const Resto());

class Resto extends StatefulWidget {
  const Resto({super.key});
  @override
  State<Resto> createState() => _RestoState();
}

class _RestoState extends State<Resto> {
  late final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const Station()),
      GoRoute(path: '/scan', builder: (_, _) => const ScanDish()),
    ],
  );
  @override
  void dispose() {
    router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ProviderScope(
    child: MaterialApp.router(
      routerConfig: router,
      title: 'MyOwnResto',
      debugShowCheckedModeBanner: false,
      theme: stationTheme(),
    ),
  );
}

class Station extends ConsumerStatefulWidget {
  const Station({super.key});
  @override
  ConsumerState<Station> createState() => StationState();
}

class StationState extends ConsumerState<Station> with WidgetsBindingObserver {
  void change(VoidCallback fn) {
    if (mounted) setState(fn);
  }

  RowData state = {}, user = {};
  final phone = TextEditingController(), pin = TextEditingController();
  bool busy = false, syncing = false, started = false;
  String page = 'Billing',
      mode = 'takeout',
      query = '',
      filter = '',
      error = '',
      category = '';
  RowData? table;
  final photos = DishImages();
  bool compactMenu = false, showPin = false;
  String appGroup = '';
  final cart = <String, RowData>{};
  dynamic records;
  Timer? timer, accessTimer;
  DateTimeRange? range;
  String selectedStatus = 'All', selectedType = 'All';
  bool dim = false;
  bool get nightView =>
      dim &&
      signed &&
      !locked &&
      ['Billing', 'Review bill', 'Kitchen'].contains(page);
  Color get panel => nightView ? const Color(0xff15352b) : Colors.white;
  Color get labelInk => nightView ? Colors.white : soot;
  Color get captionInk => nightView ? const Color(0xffb9d3c7) : muted;
  int scanId = 0;
  int generation = 0;
  bool loading = false;
  String get scope =>
      ['tenantId', 'outletId', 'id'].map((s) => user[s]).join(':');
  bool get signed => user['id'] != null;
  bool get locked =>
      state['locked'] == true ||
      (user['expiresAt'] != null &&
          DateTime.tryParse(user['expiresAt'])?.isBefore(DateTime.now()) ==
              true);
  bool can(String p) => user['permissions']?.contains(p) == true;
  bool has(String f) => user['entitlements']?.contains(f) == true;
  bool allowed(String f, String p) => permits(user, f, p);
  bool get billing => allowed('pos', 'create_order');
  int get pending => state['pending'] ?? 0;
  String get landing => billing
      ? 'Billing'
      : allowed('kds', 'update_kds')
      ? 'Kitchen'
      : 'Apps';
  Future<dynamic> call(String method, [RowData data = const {}]) async =>
      jsonDecode(
        (await channel.invokeMethod<String>(
          method,
          jsonEncode({...data, 'scope': scope}),
        ))!,
      );
  final pool = RequestPool();
  bool checking = false;
  int quietPolls = 0;
  bool fullHistory = false;
  DateTime? nextCheck;
  void apply(dynamic next) {
    if (mounted)
      setState(() {
        if (user['id'] != next['user']?['id']) {
          photos.clear();
          category = "";
          appGroup = "";
          pool.clear();
          nextCheck = null;
        }
        state = next;
        user = state['user'] ?? {};
      });
  }

  void toast(String s) {
    if (mounted)
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(s)));
  }

  void failed(Object e) {
    if (!mounted) return;
    final msg = e is PlatformException
        ? e.message ?? 'Request failed'
        : e.toString();
    if (e is PlatformException && e.code == '401') {
      setState(() {
        photos.clear();
        category = '';
        appGroup = '';
        user = {};
        timer?.cancel();
        generation++;
        records = null;
        filter = "";
        query = "";
        mode = "takeout";
        category = '';
        cart.clear();
        table = null;
      });
    }
    setState(() => error = msg);
  }

  Future<void> guard(Future<void> Function() f) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = '';
    });
    try {
      await f();
    } catch (e) {
      failed(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> sync({bool manual = false, bool uploadOnly = false}) async {
    if (!signed || syncing) return;
    final old = scope;
    setState(() => syncing = true);
    try {
      final s = await call(uploadOnly ? 'upload' : 'sync');
      nextCheck = DateTime.now().add(const Duration(seconds: 30));
      if (old != scope) return;
      apply(uploadOnly ? {...state, ...s as RowData} : s);
      if (!mayOpen(user, page)) open(landing);
      if (manual) toast(pending == 0 ? 'Up to date' : 'Check pending bills');
      if (page == 'Sync') await load(page);
    } catch (e) {
      if (old == scope && (manual || e is PlatformException && e.code == '401'))
        failed(e);
    } finally {
      if (mounted) setState(() => syncing = false);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    accessTimer = Timer.periodic(const Duration(minutes: 1), (_) => recheck());
    channel.setMethodCallHandler((event) async {
      if (!mounted) return;
      if (event.method == 'pushError') {
        toast('Alerts unavailable. Retry from Settings.');
        return;
      }
      if (event.method == 'online' && signed) {
        if (state['online'] == true &&
            pending == 0 &&
            nextCheck?.isAfter(DateTime.now()) == true)
          return;
        await sync();
        if (signed) await call('alerts', {'auto': true});
        if (state['online'] == true) return;
      }
      if (signed) apply(await call('state'));
    });
    guard(() async {
      apply(await call('state'));
      started = true;
      if (signed) {
        open(landing);
        await call('alerts', {'auto': true});
        if (state['online'] != false) unawaited(sync());
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed && signed && pending == 0)
      unawaited(recheck());
    if (s == AppLifecycleState.resumed && signed && pending > 0)
      unawaited(sync());
  }

  @override
  void dispose() {
    timer?.cancel();
    phone.dispose();
    pin.dispose();
    channel.setMethodCallHandler(null);
    WidgetsBinding.instance.removeObserver(this);
    accessTimer?.cancel();
    super.dispose();
  }

  Future<T?> pick<T>(String title, Map<T, String> values) =>
      showModalBottomSheet<T>(
        context: context,
        useSafeArea: true,
        showDragHandle: true,
        builder: (c) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(title: heading(title)),
              for (final v in values.entries)
                ListTile(
                  title: Text(v.value),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.pop(c, v.key),
                ),
            ],
          ),
        ),
      );
  Future<bool> confirm(String title, String body) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Confirm'),
            ),
          ],
        ),
      ) ??
      false;
  Widget heading(String s) => Text(
    s,
    style: const TextStyle(
      fontSize: 17,
      letterSpacing: -.5,
      fontWeight: FontWeight.w700,
      color: ink,
    ),
  );
  Widget block(List<Widget> children, {Color color = Colors.white}) =>
      Container(
        margin: const EdgeInsets.only(bottom: 9),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color == Colors.white ? panel : color,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: nightView ? jade : edge),
          boxShadow: [
            BoxShadow(
              color: ink.withAlpha(12),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: children,
          ),
        ),
      );
  Widget action(String label, VoidCallback fn, {bool light = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: FilledButton(
      style: light
          ? FilledButton.styleFrom(
              backgroundColor: sidePaper,
              foregroundColor: ink,
              side: const BorderSide(color: edge),
            )
          : null,
      onPressed: busy ? null : fn,
      child: Text(label),
    ),
  );
  void signIn() => guard(() async {
    final number = phone.text.replaceAll(RegExp(r'[\s-]'), '');
    if (number.isEmpty || pin.text.isEmpty) {
      toast('Enter your number and PIN');
      return;
    }
    apply(await call('login', {'phone': number, 'pin': pin.text}));
    showPin = false;
    pin.clear();
    nextCheck = DateTime.now().add(const Duration(seconds: 30));
    open(landing);
    await call('alerts', {'auto': true});
  });
  void open(String title) {
    if (!mayOpen(user, title)) return;
    if (title == page && (loading || records != null) && error.isEmpty) return;
    quietPolls = 0;
    fullHistory = false;
    generation++;
    loading = false;
    range = null;
    selectedStatus = 'All';
    selectedType = 'All';
    timer?.cancel();
    setState(() {
      if (title == 'Apps') appGroup = '';
      page = title;
      records = null;
      filter = '';
      error = '';
    });
    if (localPages.contains(title)) return;
    unawaited(load(title));
    if ([
      'Kitchen',
      'Orders',
      'Tables',
      'Online orders',
      'Bookings',
    ].contains(title)) {
      timer = Timer.periodic(const Duration(seconds: 15), (tick) {
        if (title != 'Kitchen' && tick.tick % (1 << quietPolls) != 0) return;
        if (ModalRoute.of(context)?.isCurrent == false) return;
        if (signed &&
            !loading &&
            !locked &&
            !busy &&
            WidgetsBinding.instance.lifecycleState ==
                AppLifecycleState.resumed &&
            state['online'] == true)
          unawaited(load(title, poll: true));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final main = page == landing;
    final size = MediaQuery.sizeOf(context);
    final rail = signed && !locked && size.width >= 600 && size.height >= 340;
    final tabs = <String, IconData>{
      if (billing) 'Billing': Icons.point_of_sale,
      if (allowed('orders', 'settle_bill view_reports'))
        'Orders': Icons.receipt_long_outlined,
      if (allowed('kds', 'update_kds')) 'Kitchen': Icons.soup_kitchen_outlined,
      if (mayOpen(user, 'Reports')) 'Reports': Icons.bar_chart_rounded,
      'Apps': Icons.grid_view_rounded,
    };
    return PopScope(
      canPop: !signed || main,
      onPopInvokedWithResult: (pop, _) {
        if (!pop && !busy) open(landing);
      },
      child: Scaffold(
        backgroundColor: nightView ? night : paper,
        body: Column(
          children: [
            if (signed) topLine(main),
            Expanded(
              child: SafeArea(
                top: !signed,
                bottom: rail || !signed || locked,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (rail) navigation(tabs, rail: true),
                    Expanded(
                      child: Column(
                        children: [
                          if (busy || syncing)
                            const LinearProgressIndicator(minHeight: 3),
                          if (error.isNotEmpty)
                            Material(
                              color: const Color(0xffffe4da),
                              child: ListTile(
                                title: Text(
                                  error,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: rust,
                                  ),
                                ),
                                trailing: IconButton(
                                  icon: const Icon(Icons.close),
                                  onPressed: () => setState(() => error = ''),
                                ),
                              ),
                            ),
                          Expanded(
                            child: !started
                                ? const Center(
                                    child: CircularProgressIndicator(),
                                  )
                                : !signed
                                ? signInScreen()
                                : locked && !ownerBilling(user, page) ||
                                      !mayOpen(user, page)
                                ? settings()
                                : page == 'Billing'
                                ? catalog()
                                : page == 'Review bill'
                                ? review()
                                : operations(),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar:
            !signed ||
                locked ||
                rail ||
                MediaQuery.viewInsetsOf(context).bottom > 0
            ? null
            : navigation(tabs, rail: false),
      ),
    );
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
    final key = jsonEncode([
      item['id'],
      v?['id'] ?? v?['name'],
      for (final x in extras) x['id'] ?? x['name'],
    ]);
    if (!MediaQuery.disableAnimationsOf(context))
      unawaited(HapticFeedback.selectionClick());
    setState(() {
      final l = cart.putIfAbsent(
        key,
        () => {
          'itemId': item['id'],
          'name': item['name'],
          'quantity': 0,
          'unitPricePaise':
              (v?['pricePaise'] ?? price(item)) +
              extras.fold<int>(0, (sum, e) => sum + (e['pricePaise'] as int)),
          if (extras.isNotEmpty)
            'extras': extras.map((x) => x['name']).join(', '),
          'rate': num.tryParse('${item["gstRate"]}') ?? 0,
          'inclusive': item['gstMode'] == 'inclusive',
          if (v != null) 'variantName': v['name'],
        },
      );
      l['quantity']++;
    });
  }

  Future<String?> payment() => pick('Payment received', {
    'cash': 'Cash',
    'upi': 'UPI · already received',
    'card': 'Card · already received',
  });
  void save(String method) async {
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
        final lines = [
          for (final l in cart.values)
            {
              for (final k in [
                'itemId',
                'quantity',
                'unitPricePaise',
                'notes',
                'variantName',
              ])
                if (l[k] != null) k: l[k],
              if (l['extras'] != null)
                'notes': [
                  l['extras'],
                  l['notes'],
                ].whereType<String>().join(' · '),
            },
        ];
        await api(
          'orders/$id/items/add',
          method: 'POST',
          body: {'items': lines},
          key: 'add-${stamp()}',
        );
        category = '';
        cart.clear();
        table = null;
        mode = 'takeout';
        query = '';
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
      apply(await call('save', {'bill': bill}));
      category = '';
      cart.clear();
      table = null;
      mode = 'takeout';
      query = '';
      open('Billing');
      toast('Saved locally · ${money(amount)}');
      if (state['online'] == true) unawaited(sync(uploadOnly: true));
    });
  }
}
