part of 'main.dart';

class ChefMark extends CustomPainter {
  const ChefMark();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 36, size.height / 36);
    final path = Path()
      ..moveTo(8, 21)
      ..cubicTo(-2, 19, 2, 6, 10, 9)
      ..cubicTo(13, 0, 24, 1, 26, 9)
      ..cubicTo(35, 6, 39, 19, 28, 21)
      ..lineTo(28, 31)
      ..lineTo(8, 31)
      ..close()
      ..moveTo(9, 27)
      ..lineTo(27, 27)
      ..moveTo(15, 27)
      ..lineTo(14, 21)
      ..moveTo(21, 27)
      ..lineTo(22, 21);
    canvas.drawPath(
      path,
      Paint()
        ..color = apricot
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(ChefMark oldDelegate) => false;
}

extension WorkShell on StationState {
  Widget topLine(bool main) {
    final status = pending > 0
        ? '$pending pending'
        : state['online'] == false
        ? 'Offline'
        : syncing
        ? 'Syncing'
        : 'Synced';
    final billingPage = page == 'Billing' && !locked;
    final reviewPage = page == 'Review bill' && !locked;
    final kitchen = page == 'Kitchen' && !locked;
    final size = MediaQuery.sizeOf(context);
    final tiny =
        size.height < 540 || MediaQuery.viewInsetsOf(context).bottom > 0;
    final narrow =
        size.width < 365 || MediaQuery.textScalerOf(context).scale(14) > 17;
    final title = reviewPage ? 'Current order' : page;
    final quantity = cart.values.fold<int>(
      0,
      (n, l) => n + (l["quantity"] as int),
    );
    final subtitle = billingPage
        ? 'Create orders, manage tables & generate bills'
        : kitchen
        ? 'Kitchen Display System (KDS)'
        : reviewPage
        ? '${table?["name"] ?? (mode == "takeout" ? "Takeaway" : "Delivery")}  ·  $quantity ${quantity == 1 ? "item" : "items"}'
        : [
            user['name'],
            user['role'],
          ].whereType<String>().map(pretty).join(' · ');
    final statusIcon = Icon(
      state['online'] == false
          ? Icons.cloud_off_outlined
          : pending > 0
          ? Icons.cloud_upload_outlined
          : Icons.cloud_done_outlined,
      color: pending > 0 ? apricot : mint,
      size: 19,
    );
    return Material(
      color: night,
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xff071a14), Color(0xff0b3023), ink],
                ),
                image: billingPage || kitchen
                    ? DecorationImage(
                        image: AssetImage(
                          kitchen
                              ? 'assets/service-kds.webp'
                              : 'assets/service-floor.webp',
                        ),
                        fit: BoxFit.cover,
                        alignment: Alignment.centerRight,
                        opacity: .2,
                      )
                    : null,
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [night, night.withAlpha(180), night.withAlpha(30)],
                ),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: main ? 'All apps' : 'Back',
                      onPressed: () => open(main ? 'Apps' : landing),
                      icon: Icon(
                        main
                            ? Icons.menu_rounded
                            : Icons.arrow_back_ios_new_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                    if (!narrow) ...[
                      const CustomPaint(
                        size: Size.square(32),
                        painter: ChefMark(),
                      ),
                      const SizedBox(width: 9),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              tiny ? title : 'MyOwnResto',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                letterSpacing: -.65,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (!tiny)
                            const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'Restaurant Management Suite',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Tooltip(
                      message: status,
                      child: TextButton(
                        onPressed: () => open('Sync'),
                        style: TextButton.styleFrom(
                          backgroundColor: Colors.white.withAlpha(22),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 9),
                          minimumSize: const Size(48, 36),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            statusIcon,
                            if (!narrow) ...[
                              const SizedBox(width: 5),
                              Text(
                                status,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Alerts and settings',
                      onPressed: () => open('Settings'),
                      icon: Badge(
                        isLabelVisible: state['push'] == false,
                        backgroundColor: apricot,
                        child: const Icon(
                          Icons.notifications_none_rounded,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                if (!tiny)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 2, 12, 9),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  title,
                                  style: const TextStyle(
                                    fontSize: 24,
                                    letterSpacing: -1,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              if (!narrow && subtitle.isNotEmpty)
                                Text(
                                  subtitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.white,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (billingPage)
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: size.width * .46,
                            ),
                            child: servicePicker(),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget navigation(Map<String, IconData> tabs, {required bool rail}) {
    final current = page == 'Review bill'
        ? 'Billing'
        : tabs.containsKey(page)
        ? page
        : 'Apps';
    final index = tabs.keys.toList().indexOf(current);
    final entries = tabs.entries.toList();
    void select(int i) => open(entries[i].key);
    String name(String key) => key == 'Apps' ? 'More' : key;
    if (entries.length == 1)
      return SafeArea(
        child: TextButton.icon(
          onPressed: () => open('Apps'),
          icon: const Icon(Icons.grid_view_rounded),
          label: const Text('More'),
        ),
      );
    if (rail)
      return NavigationRail(
        scrollable: true,
        minWidth: 84,
        backgroundColor: Colors.white,
        indicatorColor: ink,
        selectedIconTheme: const IconThemeData(color: apricot),
        labelType: NavigationRailLabelType.all,
        selectedIndex: index,
        onDestinationSelected: select,
        destinations: [
          for (final e in entries)
            NavigationRailDestination(
              icon: Icon(e.value),
              label: Text(name(e.key)),
            ),
        ],
      );
    return NavigationBar(
      height: MediaQuery.sizeOf(context).height < 540 ? 60 : 64,
      backgroundColor: Colors.white,
      indicatorColor: ink,
      selectedIndex: index,
      onDestinationSelected: select,
      animationDuration: motion(context),
      destinations: [
        for (final e in entries)
          NavigationDestination(
            icon: Icon(e.value, color: muted),
            selectedIcon: Icon(e.value, color: apricot),
            label: name(e.key),
          ),
      ],
    );
  }
}
