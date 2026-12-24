part of 'main.dart';

const gold = Color(0xffd4af37),
    night = Color(0xff071e17),
    soot = Color(0xff101713);
const lift = BoxShadow(
  color: Color(0x10000000),
  blurRadius: 16,
  offset: Offset(0, 4),
);
Duration motion(BuildContext context, [int ms = 250]) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: ms);
const ink = Color(0xff064b32),
    paper = Color(0xfff7f7f3),
    sidePaper = Color(0xfff0f1ed),
    apricot = Color(0xfff5d78e),
    surface = Color(0xffffffff),
    mint = Color(0xffddf3d2),
    rust = Color(0xffb3420b),
    jade = Color(0xff287a50),
    muted = Color(0xff59685f),
    edge = Color(0xffe2e5df),
    darkBg = Color(0xff0b1512),
    darkSurface = Color(0xff13221d),
    darkSurfaceAlt = Color(0xff1a2e27),
    darkEdge = Color(0xff254137),
    darkText = Color(0xffeaf2ee),
    darkMuted = Color(0xff9bb3a8);

ThemeData stationTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: ink,
    primary: ink,
    secondary: gold,
    onSecondary: soot,
    primaryContainer: mint,
    onPrimaryContainer: ink,
    secondaryContainer: sidePaper,
    onSecondaryContainer: ink,
    surfaceContainerHighest: sidePaper,
    surface: Colors.white,
    onSurface: ink,
    onSurfaceVariant: muted,
    outlineVariant: edge,
  );
  final base = ThemeData(
    fontFamily: "Manrope",
    useMaterial3: true,
    colorScheme: scheme,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));
  OutlineInputBorder border(Color c) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: c),
  );
  return base.copyWith(
    scaffoldBackgroundColor: paper,
    textTheme: base.textTheme
        .apply(bodyColor: soot, displayColor: soot)
        .copyWith(
          bodyMedium: base.textTheme.bodyMedium?.copyWith(
            fontSize: 13,
            color: soot,
          ),
          bodyLarge: base.textTheme.bodyLarge?.copyWith(
            fontSize: 14,
            color: soot,
          ),
          titleMedium: base.textTheme.titleMedium?.copyWith(
            fontSize: 14,
            color: soot,
          ),
          titleLarge: base.textTheme.titleLarge?.copyWith(
            fontSize: 20,
            color: soot,
          ),
        ),
    expansionTileTheme: const ExpansionTileThemeData(
      shape: Border(),
      collapsedShape: Border(),
      tilePadding: EdgeInsets.symmetric(horizontal: 10),
    ),
    listTileTheme: const ListTileThemeData(
      minTileHeight: 44,
      minVerticalPadding: 4,
      horizontalTitleGap: 10,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: paper,
      foregroundColor: ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    navigationBarTheme: NavigationBarThemeData(
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected)
              ? FontWeight.w800
              : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? ink : muted,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      prefixIconColor: jade,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: border(edge),
      enabledBorder: border(edge),
      focusedBorder: border(jade),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: muted,
        selectedBackgroundColor: ink,
        selectedForegroundColor: Colors.white,
        side: const BorderSide(color: edge),
        shape: shape,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        textStyle: base.textTheme.labelLarge!.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: ink,
        foregroundColor: Colors.white,
        minimumSize: const Size(44, 38),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        shape: shape,
        textStyle: base.textTheme.labelLarge!.copyWith(
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: ink,
        side: const BorderSide(color: edge),
        minimumSize: const Size(44, 38),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        shape: shape,
        textStyle: base.textTheme.labelLarge!.copyWith(
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: ink,
        minimumSize: const Size(36, 36),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        shape: shape,
        textStyle: base.textTheme.labelLarge!.copyWith(
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: paper,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ink,
    ),
    dividerTheme: const DividerThemeData(color: edge, space: 16),
    chipTheme: base.chipTheme.copyWith(
      selectedColor: mint,
      side: const BorderSide(color: edge),
    ),
  );
}

ThemeData stationDarkTheme() {
  final scheme = ColorScheme.fromSeed(
    brightness: Brightness.dark,
    seedColor: jade,
    primary: apricot,
    onPrimary: night,
    secondary: jade,
    onSecondary: Colors.white,
    primaryContainer: darkSurfaceAlt,
    onPrimaryContainer: darkText,
    secondaryContainer: darkSurfaceAlt,
    onSecondaryContainer: darkText,
    surfaceContainerHighest: darkSurfaceAlt,
    surface: darkSurface,
    onSurface: darkText,
    onSurfaceVariant: darkMuted,
    outlineVariant: darkEdge,
  );
  final base = ThemeData(
    brightness: Brightness.dark,
    fontFamily: "Manrope",
    useMaterial3: true,
    colorScheme: scheme,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));
  OutlineInputBorder border(Color c) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: c),
  );
  return base.copyWith(
    scaffoldBackgroundColor: darkBg,
    cardColor: darkSurface,
    canvasColor: darkSurface,
    textTheme: base.textTheme
        .apply(bodyColor: darkText, displayColor: darkText)
        .copyWith(
          bodyMedium: base.textTheme.bodyMedium?.copyWith(
            fontSize: 13,
            color: darkText,
          ),
          bodyLarge: base.textTheme.bodyLarge?.copyWith(
            fontSize: 14,
            color: darkText,
          ),
          titleMedium: base.textTheme.titleMedium?.copyWith(
            fontSize: 14,
            color: darkText,
          ),
          titleLarge: base.textTheme.titleLarge?.copyWith(
            fontSize: 20,
            color: darkText,
          ),
        ),
    expansionTileTheme: const ExpansionTileThemeData(
      shape: Border(),
      collapsedShape: Border(),
      iconColor: darkMuted,
      collapsedIconColor: darkMuted,
      textColor: darkText,
      collapsedTextColor: darkText,
      tilePadding: EdgeInsets.symmetric(horizontal: 10),
    ),
    listTileTheme: const ListTileThemeData(
      minTileHeight: 44,
      minVerticalPadding: 4,
      horizontalTitleGap: 10,
      textColor: darkText,
      iconColor: darkMuted,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: darkBg,
      foregroundColor: darkText,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: darkSurface,
      indicatorColor: apricot,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected)
              ? FontWeight.w800
              : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? apricot : darkMuted,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: darkSurface,
      prefixIconColor: apricot,
      hintStyle: const TextStyle(color: darkMuted),
      labelStyle: const TextStyle(color: darkMuted),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: border(darkEdge),
      enabledBorder: border(darkEdge),
      focusedBorder: border(apricot),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: darkSurface,
        foregroundColor: darkMuted,
        selectedBackgroundColor: apricot,
        selectedForegroundColor: night,
        side: const BorderSide(color: darkEdge),
        shape: shape,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        textStyle: base.textTheme.labelLarge!.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: apricot,
        foregroundColor: night,
        minimumSize: const Size(44, 38),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        shape: shape,
        textStyle: base.textTheme.labelLarge!.copyWith(
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: darkText,
        side: const BorderSide(color: darkEdge),
        minimumSize: const Size(44, 38),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        shape: shape,
        textStyle: base.textTheme.labelLarge!.copyWith(
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: apricot,
        minimumSize: const Size(36, 36),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        shape: shape,
        textStyle: base.textTheme.labelLarge!.copyWith(
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: darkSurface,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: const TextStyle(
        fontFamily: 'Manrope',
        fontSize: 18,
        fontWeight: FontWeight.w800,
        color: darkText,
      ),
      contentTextStyle: const TextStyle(
        fontFamily: 'Manrope',
        fontSize: 13.5,
        color: darkMuted,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: darkEdge),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: darkSurface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: darkSurfaceAlt,
      textStyle: const TextStyle(color: darkText, fontFamily: 'Manrope'),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: darkEdge),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: darkSurfaceAlt,
      contentTextStyle: TextStyle(color: darkText, fontFamily: 'Manrope'),
    ),
    dividerTheme: const DividerThemeData(color: darkEdge, space: 16),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: darkSurface,
      selectedColor: apricot,
      labelStyle: const TextStyle(color: darkText),
      side: const BorderSide(color: darkEdge),
    ),
  );
}

class Spotlight extends StatelessWidget {
  final String caption, title, subtitle;
  final IconData icon;
  const Spotlight(
    this.caption,
    this.title,
    this.subtitle, {
    this.icon = Icons.insights_rounded,
    super.key,
  });
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
    decoration: BoxDecoration(
      color: ink,
      borderRadius: BorderRadius.circular(22),
    ),
    child: Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: apricot,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Icon(icon, color: ink, size: 28),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                caption.toUpperCase(),
                style: const TextStyle(
                  color: apricot,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
              if (subtitle.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    subtitle,
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

const _groups = <String, List<String>>{
  'Service': [
    'Dashboard',
    'Orders',
    'Kitchen',
    'Tables',
    'Bookings',
    'Online orders',
    'QR codes',
    'Menu',
    'Online menu',
    'Kiosk',
    'Aggregator orders',
  ],
  'Inventory': [
    'Ingredients',
    'Stock movements',
    'Recipes',
    'Purchase orders',
    'Suppliers',
    'Transfers',
    'Transfer activity',
    'Shifts',
  ],
  'Finance & insights': [
    'Reports',
    'Sales analysis',
    'GST',
    'Expenses',
    'Cash sessions',
    'Accounts',
    'Journals',
    'Outlet ledger',
    'Trial balance',
    'Financial statements',
    'Receivables',
    'Reconciliation',
    'Consolidated sales',
  ],
  'Growth': ['Customers', 'Coupons', 'Campaigns', 'AI assistant'],
  'Workspace': [
    'Staff',
    'Roles',
    'Tasks',
    'Activity',
    'Hierarchy',
    'Outlets',
    'Printers',
    gatewayPage,
    'Extended cloud sync',
    'Settings',
  ],
  'Subscription': [
    'My plan',
    'Plans',
    'Billing details',
    'Payments',
    'Plan history',
  ],
};
const _icons = <String, IconData>{
  'Dashboard': Icons.space_dashboard_outlined,
  'Orders': Icons.receipt_long_outlined,
  'Kitchen': Icons.soup_kitchen_outlined,
  'Tables': Icons.table_restaurant_outlined,
  'Bookings': Icons.calendar_month_outlined,
  'Online orders': Icons.shopping_bag_outlined,
  'QR codes': Icons.qr_code_2_rounded,
  'Menu': Icons.restaurant_menu,
  'Online menu': Icons.storefront_outlined,
  'Kiosk': Icons.touch_app_outlined,
  'Aggregator orders': Icons.delivery_dining_outlined,
  'Ingredients': Icons.grass,
  'Stock movements': Icons.swap_vert_rounded,
  'Recipes': Icons.menu_book_outlined,
  'Purchase orders': Icons.shopping_cart_checkout_outlined,
  'Suppliers': Icons.local_shipping_outlined,
  'Transfers': Icons.compare_arrows_rounded,
  'Transfer activity': Icons.history_rounded,
  'Shifts': Icons.schedule_rounded,
  'Reports': Icons.bar_chart_rounded,
  'Sales analysis': Icons.insights_rounded,
  'GST': Icons.percent_rounded,
  'Expenses': Icons.wallet_outlined,
  'Cash sessions': Icons.point_of_sale_outlined,
  'Accounts': Icons.account_balance_outlined,
  'Journals': Icons.book_outlined,
  'Outlet ledger': Icons.library_books_outlined,
  'Trial balance': Icons.balance_outlined,
  'Financial statements': Icons.article_outlined,
  'Receivables': Icons.payments_outlined,
  'Reconciliation': Icons.fact_check_outlined,
  'Consolidated sales': Icons.domain_outlined,
  'Customers': Icons.people_outline,
  'Coupons': Icons.local_offer_outlined,
  'Campaigns': Icons.campaign_outlined,
  'AI assistant': Icons.auto_awesome_outlined,
  'Staff': Icons.groups_outlined,
  'Roles': Icons.shield_outlined,
  'Tasks': Icons.checklist_rounded,
  'Activity': Icons.timeline_rounded,
  'Hierarchy': Icons.account_tree_outlined,
  'Outlets': Icons.store_outlined,
  'Printers': Icons.print_outlined,
  gatewayPage: Icons.credit_card_outlined,
  'Extended cloud sync': Icons.cloud_sync_outlined,
  'Settings': Icons.settings_outlined,
  'My plan': Icons.workspace_premium_outlined,
  'Plans': Icons.layers_outlined,
  'Billing details': Icons.badge_outlined,
  'Payments': Icons.receipt_outlined,
  'Plan history': Icons.event_note_outlined,
};
const _groupColors = <String, (Color, Color)>{
  'Service': (Color(0xffe6f4ec), ink),
  'Inventory': (Color(0xfffff3e0), Color(0xffb45309)),
  'Finance & insights': (Color(0xffe8f0fe), Color(0xff1e40af)),
  'Growth': (Color(0xfffef3c7), Color(0xff92400e)),
  'Workspace': (Color(0xfff0f1ed), Color(0xff334155)),
  'Subscription': (Color(0xffffebe6), rust),
};
const _appDescriptions = <String, String>{
  'Dashboard': 'Live sales snapshot',
  'Orders': 'History, bills & refunds',
  'Kitchen': 'KOT display queue',
  'Tables': 'Floor plan & status',
  'Bookings': 'Waitlist & reservations',
  'Online orders': 'Web order queue',
  'QR codes': 'Table ordering QRs',
  'Menu': 'Dishes, prices & photos',
  'Online menu': 'Digital menu settings',
  'Kiosk': 'Self-service config',
  'Aggregator orders': 'Swiggy/Zomato orders',
  'Ingredients': 'Stock levels & alerts',
  'Stock movements': 'In/out inventory log',
  'Recipes': 'Dish ingredient maps',
  'Purchase orders': 'Vendor restocking',
  'Suppliers': 'Vendor directory',
  'Transfers': 'Move outlet stock',
  'Transfer activity': 'Transfer audit trail',
  'Shifts': 'Cash register shifts',
  'Reports': 'Summary & KPIs',
  'Sales analysis': 'Detailed order trends',
  'GST': 'Tax breakdown report',
  'Expenses': 'Track outlet costs',
  'Cash sessions': 'Drawer reconciliation',
  'Accounts': 'Chart of accounts',
  'Journals': 'Manual ledger entries',
  'Outlet ledger': 'Outlet transactions',
  'Trial balance': 'Debit/credit balance',
  'Financial statements': 'P&L & balance sheet',
  'Receivables': 'Customer dues',
  'Reconciliation': 'Match settlements',
  'Consolidated sales': 'All-outlet overview',
  'Customers': 'Guest CRM & loyalty',
  'Coupons': 'Promo codes & offers',
  'Campaigns': 'Marketing outreach',
  'AI assistant': 'Smart business helper',
  'Staff': 'Team members & PINs',
  'Roles': 'Permissions matrix',
  'Tasks': 'Team checklists',
  'Activity': 'Audit logs',
  'Hierarchy': 'Outlet structure',
  'Outlets': 'Branch management',
  'Printers': 'KOT & bill routing',
  gatewayPage: 'Online payment setup',
  'Extended cloud sync': 'Backup & upload',
  'Settings': 'Alerts & preferences',
  'My plan': 'Active subscription',
  'Plans': 'Upgrade or renew',
  'Billing details': 'GST & invoice info',
  'Payments': 'Plan invoices',
  'Plan history': 'Past renewals',
};

extension StationDesign on StationState {
  Widget signInScreen() => LayoutBuilder(
    builder: (context, box) {
      final wide = box.maxWidth >= 720 && box.maxHeight >= 330;
      final art = Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/counter.webp', fit: BoxFit.cover),
          Positioned(
            left: 18,
            top: 18,
            child: Container(
              padding: const EdgeInsets.fromLTRB(7, 6, 16, 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(40),
              ),
              child: Row(
                children: [
                  Image.asset('assets/logo.png', width: 33),
                  const SizedBox(width: 8),
                  heading('MyOwnResto'),
                ],
              ),
            ),
          ),
        ],
      );
      final form = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'STAFF ACCESS',
            style: TextStyle(
              color: rust,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Welcome back',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              letterSpacing: -1.3,
              fontSize: 29,
              height: 1.16,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Sign in to your restaurant workspace.',
            style: TextStyle(color: muted),
          ),
          const SizedBox(height: 26),
          TextField(
            controller: phone,
            textInputAction: TextInputAction.next,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Phone number',
              prefixIcon: Icon(Icons.phone_outlined),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: pin,
            obscureText: !showPin,
            keyboardType: TextInputType.number,
            onSubmitted: (_) => signIn(),
            decoration: InputDecoration(
              suffixIcon: IconButton(
                tooltip: showPin ? 'Hide PIN' : 'Show PIN',
                onPressed: () => change(() => showPin = !showPin),
                icon: Icon(
                  showPin
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
              ),
              labelText: 'Staff PIN',
              prefixIcon: Icon(Icons.lock_outline),
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size(48, 54)),
            onPressed: busy ? null : signIn,
            label: const Text('Sign in'),
            icon: const Icon(Icons.arrow_forward_rounded),
            iconAlignment: IconAlignment.end,
          ),
        ],
      );
      if (wide)
        return Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(32),
                  child: art,
                ),
              ),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(36),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 410),
                    child: block([form]),
                  ),
                ),
              ),
            ),
          ],
        );
      final height = (box.maxWidth * .78).clamp(165.0, 360.0);
      return ListView(
        children: [
          Stack(
            children: [
              SizedBox(height: height, child: art),
          Container(
            margin: EdgeInsets.only(top: height - 30),
            padding: const EdgeInsets.fromLTRB(24, 30, 24, 32),
            decoration: BoxDecoration(
              color: nightView ? darkBg : paper,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(32),
              ),
            ),
            child: form,
          ),
            ],
          ),
        ],
      );
    },
  );
  Widget setting(IconData icon, String title, VoidCallback tap) {
    final exit = icon == Icons.logout;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: CircleAvatar(
        radius: 16,
        backgroundColor: exit
            ? (nightView ? const Color(0xff3f1d1d) : const Color(0xffffe5dd))
            : (nightView ? darkSurfaceAlt : mint),
        child: Icon(
          icon,
          size: 20,
          color: exit
              ? (nightView ? const Color(0xffff8a80) : rust)
              : (nightView ? apricot : ink),
        ),
      ),
      title: Text(
        title,
        style: TextStyle(
          color: exit
              ? (nightView ? const Color(0xffff8a80) : rust)
              : labelInk,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
      trailing: exit
          ? null
          : Icon(Icons.chevron_right, size: 19, color: captionInk),
      onTap: busy ? null : tap,
    );
  }

  Widget apps() {
    final visible = {...routes.keys, 'Settings'}
        .where(
          (n) =>
              mayOpen(user, n) &&
              business.allowsRoute(n) &&
              (n.toLowerCase().contains(filter.trim().toLowerCase()) ||
                  business
                      .label(n, n)
                      .toLowerCase()
                      .contains(filter.trim().toLowerCase()) ||
                  (_appDescriptions[n] ?? '').toLowerCase().contains(
                    filter.trim().toLowerCase(),
                  )),
        )
        .toSet();
    final groups = {
      ..._groups,
      'Other': visible
          .difference(_groups.values.expand((v) => v).toSet())
          .toList(),
    };

    final categories = groups.keys
        .where((g) => groups[g]!.any(visible.contains))
        .toList();
    final active = categories.contains(appGroup) && filter.isEmpty
        ? appGroup
        : '';
    final userName = (user['name']?.toString().trim().isNotEmpty ?? false)
        ? user['name'].toString()
        : 'Workspace';
    final initials = userName.substring(0, 1).toUpperCase();

    Widget appTile(String name, String group, {bool card = false}) {
      final colors = _groupColors[group] ?? (mint, ink);
      final desc = _appDescriptions[name];
      final tile = ListTile(
        contentPadding: EdgeInsets.symmetric(
          horizontal: card ? 10 : 6,
          vertical: card ? 4 : 2,
        ),
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: nightView ? darkSurfaceAlt : colors.$1,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(
            _icons[name] ?? Icons.apps_rounded,
            size: 20,
            color: nightView ? apricot : colors.$2,
          ),
        ),
        title: Text(
          business.label(name, name),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: labelInk,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: desc == null
            ? null
            : Text(
                desc,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: captionInk, fontSize: 11.5),
              ),
        trailing: Icon(Icons.chevron_right_rounded, size: 18, color: captionInk),
        onTap: busy ? null : () => open(name),
      );
      if (!card) return tile;
      return Container(
        decoration: BoxDecoration(
          color: panel,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: lineColor),
        ),
        child: Material(type: MaterialType.transparency, child: tile),
      );
    }

    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 560;
        final cols = (box.maxWidth / 250).floor().clamp(1, 3);
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1020),
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                if (filter.isEmpty)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [night, ink],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundColor: apricot,
                              child: Text(
                                initials,
                                style: const TextStyle(
                                  color: night,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 17,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    userName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                    ),
                                  ),
                                  Text(
                                    [
                                      pretty('${user['role'] ?? 'staff'}'),
                                      business.typeLabel,
                                      '${visible.length} modules',
                                    ].join(' · '),
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final q in <(String, IconData)>[
                              ('Settings', Icons.settings_outlined),
                              ('Sync', Icons.cloud_sync_outlined),
                              if (mayOpen(user, 'Printers'))
                                ('Printers', Icons.print_outlined),
                              if (mayOpen(user, 'Dashboard'))
                                ('Dashboard', Icons.space_dashboard_outlined),
                            ])
                              InkWell(
                                borderRadius: BorderRadius.circular(20),
                                onTap: () => open(q.$1),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withAlpha(24),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: Colors.white.withAlpha(36),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(q.$2, size: 14, color: apricot),
                                      const SizedBox(width: 5),
                                      Text(
                                        q.$1 == 'Sync' && pending > 0
                                            ? 'Sync ($pending)'
                                            : q.$1,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                TextField(
                  onChanged: (v) => change(() => filter = v),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Search modules, reports, settings…',
                  ),
                ),
                const SizedBox(height: 10),
                if (filter.isEmpty) ...[
                  SizedBox(
                    height: 40,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final group in ['', ...categories])
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              visualDensity: VisualDensity.compact,
                              selected: active == group,
                              showCheckmark: false,
                              selectedColor: nightView ? apricot : ink,
                              backgroundColor: panel,
                              labelStyle: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: active == group
                                    ? (nightView ? night : Colors.white)
                                    : labelInk,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                              label: Text(group.isEmpty ? 'All apps' : group),
                              onSelected: (_) => change(() => appGroup = group),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                if (visible.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: Text('No matching apps')),
                  ),
                for (final group in categories)
                  if (active.isEmpty || group == active) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(2, 12, 2, 8),
                      child: Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: (_groupColors[group] ?? (mint, ink)).$2,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(child: heading(group)),
                          const SizedBox(width: 8),
                          Text(
                            '${groups[group]!.where(visible.contains).length}',
                            style: const TextStyle(
                              color: muted,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Expanded(child: Divider()),
                        ],
                      ),
                    ),
                    if (!wide || cols == 1)
                      block([
                        for (final name in groups[group]!.where(
                          visible.contains,
                        ))
                          appTile(name, group),
                      ])
                    else
                      LayoutBuilder(
                        builder: (_, gridBox) {
                          final itemW =
                              (gridBox.maxWidth - 10 * (cols - 1)) / cols;
                          return Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              for (final name in groups[group]!.where(
                                visible.contains,
                              ))
                                SizedBox(
                                  width: itemW,
                                  child: appTile(name, group, card: true),
                                ),
                            ],
                          );
                        },
                      ),
                  ],
              ],
            ),
          ),
        );
      },
    );
  }
}
