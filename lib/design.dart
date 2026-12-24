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
    edge = Color(0xffe2e5df);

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
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
  OutlineInputBorder border(Color c) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: BorderSide(color: c),
  );
  return base.copyWith(
    scaffoldBackgroundColor: paper,
    textTheme: base.textTheme.apply(
      bodyColor: soot,
      displayColor: soot,
      fontSizeFactor: .93,
    ),
    listTileTheme: const ListTileThemeData(
      minTileHeight: 48,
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
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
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
        minimumSize: const Size(48, 48),
        shape: shape,
        textStyle: base.textTheme.labelLarge!.copyWith(
          fontWeight: FontWeight.w700,
          fontSize: 14,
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
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: ink,
      borderRadius: BorderRadius.circular(22),
    ),
    child: Row(
      children: [
        Container(
          width: 46,
          height: 50,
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
                  fontSize: 22,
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
  'Menu': Icons.restaurant_menu,
  'QR codes': Icons.qr_code,
  'Online orders': Icons.shopping_bag_outlined,
  'Settings': Icons.settings_outlined,
  'Staff': Icons.groups_outlined,
  'Roles': Icons.shield_outlined,
  'Printers': Icons.print_outlined,
  'Customers': Icons.people_outline,
  'Reports': Icons.bar_chart,
  'Payments': Icons.receipt_outlined,
  'Plans': Icons.layers_outlined,
  'Ingredients': Icons.grass,
  'Suppliers': Icons.local_shipping_outlined,
  'Recipes': Icons.menu_book_outlined,
  'Expenses': Icons.wallet_outlined,
  'Tasks': Icons.checklist,
  'Coupons': Icons.local_offer_outlined,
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
                decoration: const BoxDecoration(
                  color: paper,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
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
        backgroundColor: exit ? const Color(0xffffe5dd) : mint,
        child: Icon(icon, size: 20, color: exit ? rust : ink),
      ),
      title: Text(
        title,
        style: TextStyle(
          color: exit ? rust : ink,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
      trailing: exit
          ? null
          : const Icon(Icons.chevron_right, size: 19, color: muted),
      onTap: busy ? null : tap,
    );
  }

  Widget apps() {
    final visible = {...routes.keys, 'Settings'}
        .where(
          (n) =>
              mayOpen(user, n) &&
              n.toLowerCase().contains(filter.trim().toLowerCase()),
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
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        TextField(
          onChanged: (v) => change(() => filter = v),
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Find an app',
          ),
        ),
        const SizedBox(height: 12),
        if (filter.isEmpty) ...[
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final group in ['', ...categories])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      selected: active == group,
                      showCheckmark: false,
                      selectedColor: apricot,
                      shape: const StadiumBorder(),
                      label: Text(group.isEmpty ? 'All apps' : group),
                      onSelected: (_) => change(() => appGroup = group),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (visible.isEmpty) const Center(child: Text('No matching apps')),
        for (final group in categories)
          if (active.isEmpty || group == active) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  heading(group),
                  const SizedBox(width: 12),
                  const Expanded(child: Divider()),
                ],
              ),
            ),
            block([
              for (final name in groups[group]!.where(visible.contains))
                setting(
                  _icons[name] ?? Icons.apps_rounded,
                  name,
                  () => open(name),
                ),
            ]),
          ],
      ],
    );
  }
}
