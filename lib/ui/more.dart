part of '../main.dart';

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
    'Sync',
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
  'Sync': Icons.cloud_sync_outlined,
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
  'Sync': 'Offline bills and uploads',
  'Settings': 'Alerts & preferences',
  'My plan': 'Active subscription',
  'Plans': 'Upgrade or renew',
  'Billing details': 'GST & invoice info',
  'Payments': 'Plan invoices',
  'Plan history': 'Past renewals',
};

extension ModuleDirectory on StationState {
  Widget apps() {
    final term = filter.trim().toLowerCase();
    final allowed = {...routes.keys, 'Sync', 'Settings'}
        .where((name) => mayOpen(user, name) && business.allowsRoute(name))
        .toSet();
    final groups = {
      ..._groups,
      'Other': allowed
          .difference(_groups.values.expand((v) => v).toSet())
          .toList(),
    };
    final sections = <String, List<String>>{};
    for (final entry in groups.entries) {
      final names = entry.value
          .where(
            (name) =>
                allowed.contains(name) &&
                [
                  name,
                  business.label(name, name),
                  entry.key,
                  _appDescriptions[name] ?? '',
                ].any((field) => field.toLowerCase().contains(term)),
          )
          .toList();
      if (names.isNotEmpty) sections[entry.key] = names;
    }
    final active = term.isEmpty && sections.containsKey(appGroup)
        ? appGroup
        : '';
    final matches = sections.values.expand((v) => v);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1180),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
          child: Column(
            children: [
              TextFormField(
                initialValue: filter,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Search tools and settings',
                  prefixIcon: const Icon(Icons.search_rounded),
                  filled: true,
                  fillColor: panel,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(15),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(15),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (s) => change(() => filter = s),
                onFieldSubmitted: (_) {
                  if (term.isNotEmpty && matches.length == 1)
                    open(matches.single);
                },
              ),
              if (term.isEmpty && MediaQuery.viewInsetsOf(context).bottom == 0)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  key: const PageStorageKey('more-sections'),
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      for (final section in ['', ...sections.keys])
                        Semantics(
                          selected: active == section,
                          child: TextButton(
                            style: TextButton.styleFrom(
                              backgroundColor: active == section
                                  ? accentInk
                                  : null,
                              foregroundColor: active == section
                                  ? panel
                                  : captionInk,
                              minimumSize: const Size(44, 36),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 13,
                              ),
                              shape: const StadiumBorder(),
                            ),
                            onPressed: () => change(() => appGroup = section),
                            child: Text(
                              section.isEmpty ? 'All tools' : section,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final cols = (box.maxWidth / (316 * scale.clamp(1, 2)))
                        .floor()
                        .clamp(1, 3);
                    final width = (box.maxWidth - 14 * (cols - 1)) / cols;
                    return ListView(
                      key: PageStorageKey(
                        'directory:$scope:$active:${term.isEmpty}',
                      ),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.only(bottom: 24),
                      children: [
                        if (matches.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(28),
                            child: Center(child: Text('No matching tools')),
                          ),
                        Wrap(
                          spacing: 14,
                          children: [
                            for (final section in sections.entries)
                              if (active.isEmpty || active == section.key)
                                SizedBox(
                                  width: width,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                          12,
                                          12,
                                          8,
                                          7,
                                        ),
                                        child: Text(
                                          section.key.toUpperCase(),
                                          style: TextStyle(
                                            color: captionInk,
                                            fontSize: 11.5,
                                            letterSpacing: 1,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      Material(
                                        color: panel,
                                        borderRadius: BorderRadius.circular(20),
                                        clipBehavior: Clip.antiAlias,
                                        child: Column(
                                          children: [
                                            for (final name
                                                in section.value) ...[
                                              if (name != section.value.first)
                                                Divider(
                                                  height: 1,
                                                  indent: 60,
                                                  color: lineColor,
                                                ),
                                              _moduleRow(name, section.key),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _moduleRow(String name, String section) {
    final colors = _groupColors[section] ?? (mint, ink);
    return InkWell(
      key: ValueKey('module:$name'),
      onTap: busy ? null : () => open(name),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 35,
              height: 35,
              decoration: BoxDecoration(
                color: colors.$2,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                _icons[name] ?? Icons.apps_rounded,
                size: 20,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    business.label(name, name),
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: labelInk,
                    ),
                  ),
                  if (_appDescriptions[name] != null)
                    Text(
                      _appDescriptions[name]!,
                      style: TextStyle(fontSize: 12, color: captionInk),
                    ),
                ],
              ),
            ),
            if (name == 'Sync' && pending > 0) Badge(label: Text('$pending')),
            Icon(
              Icons.chevron_right_rounded,
              color: captionInk.withAlpha(155),
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
