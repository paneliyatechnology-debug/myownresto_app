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

    final size = MediaQuery.sizeOf(context);
    final tiny =
        size.height < 540 || MediaQuery.viewInsetsOf(context).bottom > 0;
    final narrow =
        size.width < 365 || MediaQuery.textScalerOf(context).scale(14) > 17;
    final title = reviewPage
        ? 'Current order'
        : page == 'Apps'
        ? 'More'
        : business.label(page, page);
    final quantity = reviewPage
        ? cart.values.fold<int>(0, (n, l) => n + (l['quantity'] as int))
        : 0;
    final short = tiny || narrow;
    final accent = billingPage ? Colors.white : accentInk;
    return Material(
      color: billingPage
          ? (nightView ? night : const Color(0xff0b4035))
          : nightView
          ? darkBg
          : paper,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  if (!main)
                    IconButton(
                      tooltip: 'Back',
                      onPressed: busy ? null : goBack,
                      icon: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: accent,
                        size: 21,
                      ),
                    )
                  else
                    Container(
                      width: 34,
                      height: 34,
                      margin: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        color: billingPage ? Colors.white.withAlpha(20) : ink,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      padding: const EdgeInsets.all(5),
                      child: const CustomPaint(painter: ChefMark()),
                    ),
                  Expanded(
                    child: Text(
                      tiny || billingPage ? title : 'MyOwnResto',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: billingPage ? 21 : 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -.65,
                        color: billingPage ? Colors.white : labelInk,
                      ),
                    ),
                  ),
                  if (!locked &&
                      page != 'AI assistant' &&
                      mayOpen(user, 'AI assistant'))
                    Tooltip(
                      message: 'MyOwnResto AI',
                      child: TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xff103c33),
                          backgroundColor: const Color(0xffffe3a8),
                          minimumSize: const Size(40, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 9),
                        ),
                        onPressed: busy ? null : () => open('AI assistant'),
                        child: const Text(
                          'AI',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  Tooltip(
                    message: status,
                    child: TextButton(
                      onPressed: locked ? null : () => open('Sync'),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 9),
                        minimumSize: const Size(42, 36),
                        backgroundColor: billingPage
                            ? Colors.white.withAlpha(24)
                            : panel,
                        foregroundColor: accent,
                        shape: const StadiumBorder(),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            state['online'] == false
                                ? Icons.cloud_off_outlined
                                : pending > 0
                                ? Icons.cloud_upload_outlined
                                : Icons.cloud_done_outlined,
                            size: 19,
                            color: pending > 0
                                ? Colors.orange.shade700
                                : accent,
                          ),
                          if (!short &&
                              size.width >= 410 &&
                              (pending == 0 || size.width > 460)) ...[
                            const SizedBox(width: 5),
                            Text(status, style: const TextStyle(fontSize: 12)),
                          ],
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Sign out',
                    onPressed: locked || syncing ? null : signOut,
                    icon: Icon(Icons.logout_rounded, color: accent, size: 20),
                  ),
                  if (size.width >= 440)
                    IconButton(
                      tooltip: nightView ? 'Light mode' : 'Dark mode',
                      onPressed: () => change(() => dim = !dim),
                      icon: Icon(
                        nightView
                            ? Icons.light_mode_outlined
                            : Icons.dark_mode_outlined,
                        color: accent,
                        size: 21,
                      ),
                    ),
                  IconButton(
                    tooltip: 'Alerts and settings',
                    onPressed: () => open('Settings'),
                    icon: Badge(
                      isLabelVisible: state['push'] == false,
                      backgroundColor: rust,
                      child: Icon(
                        Icons.notifications_none_rounded,
                        color: accent,
                      ),
                    ),
                  ),
                ],
              ),
              if (!tiny && billingPage) servicePicker(),
              if (!tiny && !billingPage)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 1, 6, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AnimatedSwitcher(
                              duration: motion(context, 160),
                              child: Text(
                                title,
                                key: ValueKey(title),
                                style: TextStyle(
                                  fontSize: narrow ? 22 : 27,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -1,
                                  color: labelInk,
                                ),
                              ),
                            ),
                            if (reviewPage || page == 'Apps')
                              Text(
                                reviewPage
                                    ? '${table?["name"] ?? business.modeLabel(mode)} · $quantity ${quantity == 1 ? 'item' : 'items'}'
                                    : [
                                            user['name'],
                                            user['role'],
                                            business.typeLabel,
                                          ]
                                          .whereType<String>()
                                          .map(pretty)
                                          .join(' · '),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: captionInk,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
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
      return Container(
        decoration: BoxDecoration(
          color: panel,
          border: Border(right: BorderSide(color: lineColor)),
        ),
        child: NavigationRail(
          scrollable: true,
          minWidth: 78,
          backgroundColor: panel,
          indicatorColor: accentInk.withAlpha(30),
          selectedIconTheme: IconThemeData(color: accentInk, size: 22),
          unselectedIconTheme: IconThemeData(color: captionInk, size: 21),
          selectedLabelTextStyle: TextStyle(
            fontFamily: 'Manrope',
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: accentInk,
          ),
          unselectedLabelTextStyle: TextStyle(
            fontFamily: 'Manrope',
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: captionInk,
          ),
          labelType: NavigationRailLabelType.all,
          selectedIndex: index,
          onDestinationSelected: select,
          trailing: Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Divider(
                  color: Color(0xff235242),
                  indent: 14,
                  endIndent: 14,
                ),
                const SizedBox(height: 6),
                IconButton(
                  tooltip: pending > 0
                      ? '$pending pending sync'
                      : 'Offline sync',
                  onPressed: () => open('Sync'),
                  icon: Badge(
                    isLabelVisible: pending > 0,
                    label: Text('$pending'),
                    backgroundColor: rust,
                    child: Icon(
                      state['online'] == false
                          ? Icons.cloud_off_outlined
                          : Icons.cloud_done_outlined,
                      color: pending > 0 ? accentInk : captionInk,
                      size: 20,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Settings',
                  onPressed: () => open('Settings'),
                  icon: Icon(
                    page == 'Settings'
                        ? Icons.settings_rounded
                        : Icons.settings_outlined,
                    color: page == 'Settings' ? accentInk : captionInk,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
          destinations: [
            for (final e in entries)
              NavigationRailDestination(
                icon: Icon(e.value),
                label: Text(name(e.key)),
              ),
          ],
        ),
      );
    final compact = MediaQuery.sizeOf(context).height < 540;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(10, 4, 10, compact ? 3 : 8),
        child: Material(
          color: panel,
          shape: StadiumBorder(side: BorderSide(color: lineColor)),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Row(
              children: [
                for (final (i, e) in entries.indexed)
                  Expanded(
                    child: Semantics(
                      selected: i == index,
                      button: true,
                      label: name(e.key),
                      child: Tooltip(
                        message: name(e.key),
                        excludeFromSemantics: true,
                        child: InkWell(
                          customBorder: const StadiumBorder(),
                          onTap: () => select(i),
                          child: ExcludeSemantics(
                            child: AnimatedContainer(
                              duration: motion(context, 190),
                              curve: Curves.easeOut,
                              constraints: const BoxConstraints(minHeight: 44),
                              padding: const EdgeInsets.symmetric(vertical: 5),
                              decoration: ShapeDecoration(
                                shape: const StadiumBorder(),
                                color: i == index
                                    ? accentInk.withAlpha(30)
                                    : Colors.transparent,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    e.value,
                                    size: 22,
                                    color: i == index ? accentInk : captionInk,
                                  ),
                                  if (!compact)
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 3,
                                        ),
                                        child: Text(
                                          name(e.key),
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: i == index
                                                ? FontWeight.w800
                                                : FontWeight.w600,
                                            color: i == index
                                                ? accentInk
                                                : captionInk,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
