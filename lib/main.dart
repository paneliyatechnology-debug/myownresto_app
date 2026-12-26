import 'dart:math' show Random;
import 'dart:async';
import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:excel/excel.dart' as xl;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart' show Printing;
import 'package:qr/qr.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/access_policy.dart';
import 'core/business_profile.dart';
import 'core/data.dart';
import 'data/pos_client.dart';
import 'data/records_repository.dart';
import 'features/billing/cart.dart';
import 'features/billing/pricing.dart';

export 'core/access_policy.dart';
export 'core/business_profile.dart';
export 'core/data.dart';
export 'data/pos_client.dart';
export 'data/records_repository.dart';
export 'features/billing/cart.dart';
export 'features/billing/pricing.dart';

part 'design.dart';
part 'features/billing/customer_qr.dart';
part 'features/billing/outlet_display.dart';
part 'ui/station_controls.dart';
part 'features/billing/billing_actions.dart';
part 'features/billing/picker.dart';
part 'features/order/review.dart';
part 'features/kitchen/tickets.dart';
part 'features/kitchen/ready_ticket.dart';
part 'catalog.dart';
part 'features/billing/menu_controls.dart';
part 'features/billing/service.dart';
part 'shell.dart';
part 'ui/more.dart';
part 'ui/navigation_history.dart';
part 'requests.dart';
part 'checkout.dart';
part 'gateway.dart';
part 'printers.dart';
part 'dishes.dart';
part 'operations.dart';
part 'service_desk.dart';
part 'access.dart';
part 'actions.dart';
part 'resto_ai.dart';
part 'reports.dart';
part 'features/reports/summary.dart';
part 'device.dart';
part 'invoices.dart';

final nightMode = ValueNotifier<bool>(false);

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
    child: ValueListenableBuilder<bool>(
      valueListenable: nightMode,
      builder: (_, dark, _) => MaterialApp.router(
        routerConfig: router,
        title: 'MyOwnResto',
        debugShowCheckedModeBanner: false,
        theme: stationTheme(),
        darkTheme: stationDarkTheme(),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      ),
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
  int? extraPaise;
  String guestName = '', guestPhone = '';
  int discountPaise = 0, serviceRate = 0;
  void resetDetails() {
    guestName = guestPhone = '';
    discountPaise = serviceRate = 0;
  }

  bool loadingTables = false;
  final photos = DishImages();
  bool compactMenu = false, showPin = false;
  String appGroup = '', reportTab = 'Overview', reportPeriod = 'All time';
  String? outletTypeOverride;
  RowData? outletSettingsOverride;
  bool outletTypeLoaded = false;
  BusinessProfile get business => BusinessProfile.from(
    user,
    outletType: outletTypeOverride,
    settings: outletSettingsOverride,
  );
  final cart = <String, RowData>{};
  List<RowData>? records;
  List<RowData> get currentRows => records ?? const [];
  Timer? timer, accessTimer, reconnectTimer;
  bool reconnectPending = false;
  DateTimeRange? range;
  String selectedStatus = 'All', selectedType = 'All';
  bool get dim => nightMode.value;
  set dim(bool v) => nightMode.value = v;
  bool get nightView => nightMode.value;
  Color get panel => nightView ? darkSurface : Colors.white;
  Color get subPanel => nightView ? darkSurfaceAlt : sidePaper;
  Color get lineColor => nightView ? darkEdge : edge;
  Color get labelInk => nightView ? darkText : soot;
  Color get captionInk => nightView ? darkMuted : muted;
  Color get accentInk => nightView ? apricot : ink;
  int scanId = 0;
  int generation = 0;
  bool loading = false;
  String get scope =>
      ['tenantId', 'outletId', 'id'].map((s) => user[s]).join(':');
  bool get displayOnly => user['role'] == 'qr_display';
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
      : allowed('kds', 'update_kds') && business.kitchen
      ? 'Kitchen'
      : 'Apps';
  late PosClient _client = PosClient(scope);
  Future<dynamic> call(String method, [RowData data = const {}]) =>
      _client.call(method, data);
  Future<dynamic> api(
    String path, {
    String method = 'GET',
    RowData? body,
    String? key,
  }) => _client.api(path, method: method, body: body, key: key);
  bool checking = false;
  int quietPolls = 0;
  bool fullHistory = false;
  DateTime? nextCheck;
  void apply(RowData next) {
    change(() {
      final previous = scope;
      state = next;
      user = state['user'] ?? {};
      if (previous == scope) return;
      _client.close();
      _client = PosClient(scope);
      timer?.cancel();
      generation++;
      loading = false;
      _history.clear();
      page = landing;
      photos.clear();
      category = appGroup = filter = query = '';
      range = null;
      fullHistory = false;
      selectedStatus = selectedType = 'All';
      reconnectTimer?.cancel();
      reconnectPending = false;
      nextCheck = null;
      records = null;
      outletTypeOverride = null;
      outletSettingsOverride = null;
      setService(defaultMode);
      if (business.type == 'dine_in' &&
          outletTypeOverride == null &&
          user['outletType'] == null &&
          orderModes.contains('takeout')) {
        mode = 'takeout';
      }
      outletTypeLoaded = false;
      cart.clear();
      resetDetails();
      table = null;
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
      apply({});
    }
    setState(() => error = msg);
  }

  Future<void> guard(Future<void> Function() f) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = '';
    });
    final session = _client;
    try {
      await f();
    } catch (e) {
      if (session == _client) failed(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> sync({bool manual = false, bool uploadOnly = false}) async {
    if (displayOnly || !signed || syncing) return;
    final session = _client;
    setState(() => syncing = true);
    try {
      final s = await call(uploadOnly ? 'upload' : 'sync');
      if (!mounted || session != _client) return;
      nextCheck = DateTime.now().add(const Duration(seconds: 30));
      apply(uploadOnly ? {...state, ...s as RowData} : s);
      if (!mayOpen(user, page)) open(landing, reset: true);
      if (manual)
        toast(
          state['online'] != true
              ? 'Offline · saved bills will retry'
              : pending == 0
              ? 'Up to date'
              : 'Check pending bills',
        );
      if (page == 'Sync') await load(page);
    } catch (e) {
      if (session == _client &&
          (manual || e is PlatformException && e.code == '401'))
        failed(e);
    } finally {
      if (mounted) {
        setState(() => syncing = false);
        if (reconnectPending && session == _client && signed) {
          reconnectPending = false;
          if (pending > 0 || state['online'] != true) unawaited(sync());
        }
      }
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    accessTimer = Timer.periodic(const Duration(minutes: 1), (_) => recheck());
    channel.setMethodCallHandler((event) async {
      if (!mounted) return;
      if (event.method == 'ticketTap') {
        if (started) await _consumeTicket();
        return;
      }
      if (event.method == 'pushError') {
        toast('Alerts unavailable. Retry from Settings.');
        return;
      }
      if (displayOnly) return;
      if (event.method == 'offline') reconnectTimer?.cancel();
      if (event.method == 'online' && signed) {
        final session = _client;
        reconnectTimer?.cancel();
        reconnectTimer = Timer(const Duration(milliseconds: 750), () async {
          if (!mounted || !signed || session != _client) return;
          if (syncing) {
            reconnectPending = true;
            return;
          }
          if (state['online'] == true &&
              pending == 0 &&
              nextCheck?.isAfter(DateTime.now()) == true)
            return;
          await sync();
          if (mounted && signed && session == _client) {
            await call('alerts', {'auto': true});
          }
        });
        return;
      }
      if (signed) {
        final session = _client;
        final snapshot = await session.call('state');
        if (session == _client) apply(snapshot);
      }
    });
    guard(() async {
      apply(await call('state'));
      started = true;
      if (displayOnly) return;
      unawaited(_consumeTicket());
      if (signed) {
        open(landing, reset: true);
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
    _client.close();
    WidgetsBinding.instance.removeObserver(this);
    reconnectTimer?.cancel();
    accessTimer?.cancel();
    super.dispose();
  }

  void signIn() => guard(() async {
    final number = loginIdentifier(phone.text);
    if (number == null) {
      toast('Enter a valid email or mobile number');
      return;
    }
    if (!RegExp(r'^\d{4,6}$').hasMatch(pin.text)) {
      toast('Enter a 4–6 digit PIN');
      return;
    }
    apply(await call('login', {'phone': number, 'pin': pin.text}));
    showPin = false;
    pin.clear();
    if (displayOnly) return;
    nextCheck = DateTime.now().add(const Duration(seconds: 30));
    open(landing, reset: true);
    await call('alerts', {'auto': true});
  });
  final _history = <_Visit>[];

  void goBack() {
    if (busy) return;
    while (_history.isNotEmpty) {
      final visit = _history.removeLast();
      if (visit.page != page && canReturnTo(visit.page)) {
        _navigate(visit.page, restore: visit);
        return;
      }
    }
    if (page != landing && !locked) open(landing, reset: true);
  }

  bool canReturnTo(String title) =>
      mayOpen(user, title) &&
      business.allowsRoute(title) &&
      (!locked || title == 'Settings' || ownerBilling(user, title)) &&
      (title != 'Review bill' || cart.isNotEmpty);

  void open(String title, {bool reset = false}) =>
      _navigate(title, reset: reset);

  void _navigate(String title, {bool reset = false, _Visit? restore}) {
    if (!mayOpen(user, title)) return;
    if (reset) _history.clear();
    if (title == page && (loading || records != null) && error.isEmpty) return;
    if (title != page) {
      FocusManager.instance.primaryFocus?.unfocus();
      if (!reset && restore == null && canReturnTo(page)) {
        if (_history.length >= 64) _history.removeAt(0);
        _history.add(_Visit(this));
      }
    }
    quietPolls = 0;
    fullHistory = restore?.fullHistory ?? false;
    generation++;
    loading = false;
    range = restore?.range;
    selectedStatus = restore?.status ?? 'All';
    selectedType = restore?.type ?? 'All';
    timer?.cancel();
    setState(() {
      if (title == 'Apps') appGroup = restore?.group ?? '';
      page = title;
      records = null;
      filter = restore?.filter ?? '';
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
    if (displayOnly)
      return OutletDisplay(
        key: ValueKey(scope),
        client: _client,
        logout: signOut,
      );
    final main =
        _history.isEmpty && (page == landing || locked && page == "Settings");
    final size = MediaQuery.sizeOf(context);
    final rail = signed && !locked && size.width >= 600 && size.height >= 340;
    final tabs = <String, IconData>{
      if (billing) 'Billing': Icons.point_of_sale,
      if (allowed('orders', 'settle_bill view_reports'))
        'Orders': Icons.receipt_long_outlined,
      if (allowed('kds', 'update_kds') && business.kitchen)
        'Kitchen': Icons.soup_kitchen_outlined,
      if (mayOpen(user, 'Reports')) 'Reports': Icons.bar_chart_rounded,
      'Apps': Icons.grid_view_rounded,
    };
    return PopScope(
      canPop: !signed || main,
      onPopInvokedWithResult: (pop, _) {
        if (!pop) goBack();
      },
      child: Scaffold(
        backgroundColor: nightView ? darkBg : paper,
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
                                onTap: () => showDialog<void>(
                                  context: context,
                                  builder: (dialog) => AlertDialog(
                                    title: const Text("Error details"),
                                    content: SingleChildScrollView(
                                      child: SelectableText(error),
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(dialog),
                                        child: const Text("Close"),
                                      ),
                                    ],
                                  ),
                                ),
                                title: Text(
                                  error,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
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
                                : page == 'AI assistant'
                                ? _Chat(key: ValueKey(scope), station: this)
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
}
