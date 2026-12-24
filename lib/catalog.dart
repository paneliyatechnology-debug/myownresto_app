part of 'main.dart';

// Keep decoded providers out of order payloads and reuse across rebuilds.
class DishImages {
  final _images = <String, ImageProvider>{};
  void clear() => _images.clear();
  ImageProvider? resolve(String? source, String? origin) {
    final raw = source?.trim() ?? '';
    if (raw.isEmpty) return null;
    if (raw == '/menu-photos/pani-puri.webp')
      return const AssetImage('assets/pani-puri.webp');
    final key = raw.startsWith('data:') ? raw : '$origin|$raw';
    final found = _images.remove(key);
    if (found != null) return _images[key] = found;
    ImageProvider image;
    try {
      if (raw.startsWith('data:')) {
        if (!RegExp(
              r'^data:image/(jpeg|jpg|png|webp|gif);base64,',
              caseSensitive: false,
            ).hasMatch(raw) ||
            raw.length > 12000000)
          return null;
        image = MemoryImage(base64Decode(raw.substring(raw.indexOf(',') + 1)));
      } else {
        final url = Uri.parse(origin ?? '').resolve(raw);
        if (url.scheme != 'https' ||
            url.host.isEmpty ||
            url.userInfo.isNotEmpty)
          return null;
        image = NetworkImage(url.toString());
      }
    } on FormatException {
      return null;
    }
    if (_images.length >= 40) _images.remove(_images.keys.first);
    return _images[key] = ResizeImage.resizeIfNeeded(480, null, image);
  }
}

extension Catalogue on StationState {
  Widget photo(RowData? item, {double radius = 15}) {
    final image = photos.resolve(item?['imageUrl'], state['origin']);
    Widget placeholder() => ColoredBox(
      color: const Color(0xfff7ead9),
      child: Center(
        child: Icon(
          Icons.room_service_outlined,
          size: 32,
          color: ink.withAlpha(150),
        ),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: image == null
          ? placeholder()
          : Image(
              image: image,
              fit: BoxFit.cover,
              excludeFromSemantics: true,
              errorBuilder: (_, __, ___) => placeholder(),
            ),
    );
  }

  Future<void> chooseService() async {
    final selected = await pick('Order type', {
      for (final m in business.modes)
        if (m != 'dine_in' || has('tables')) m: business.modeLabel(m),
    });
    if (selected == null || !mounted) return;
    if (cart.isNotEmpty && mode != selected) {
      toast('Finish the current bill first');
      return;
    }
    if (selected != mode)
      change(() {
        mode = selected;
        table = null;
      });
    if (mode == 'dine_in' && cart.isEmpty) open('Tables');
  }

  Widget servicePicker() => TextButton.icon(
    onPressed: busy ? null : chooseService,
    style: TextButton.styleFrom(
      backgroundColor: MediaQuery.sizeOf(context).height < 540
          ? ink
          : Colors.white.withAlpha(22),
      side: const BorderSide(color: apricot),
      minimumSize: const Size(44, 36),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      foregroundColor: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    ),
    icon: const Icon(Icons.expand_more, size: 18),
    iconAlignment: IconAlignment.end,
    label: Text(
      mode == 'dine_in'
          ? 'Dine-in · ${table?["code"] ?? table?["name"] ?? "Table"}'
          : business.modeLabel(mode),
      maxLines: 1,
    ),
  );
  Widget catalog() {
    final now = DateTime.now();
    final menu = rows(state['menu'])
        .map((r) => effectiveDish(r, now))
        .where(
          (m) =>
              m['isAvailable'] != false &&
              m[mode == 'dine_in' ? 'dineInAvailable' : 'takeawayAvailable'] !=
                  false,
        )
        .toList();
    final byId = {for (final item in menu) item['id']: item};
    final totals = BillTotals.from(cart.values);
    final quantities = <String, int>{};
    for (final l in cart.values) {
      final id = l['itemId'];
      quantities[id] = (quantities[id] ?? 0) + (l['quantity'] as int);
    }
    final pinned = ref.watch(dishPins(scope)).value ?? <String>{};
    final filters = <String, bool Function(RowData)>{
      'All dishes': (_) => true,
      if (pinned.isNotEmpty) 'Favourites': (r) => pinned.contains(r['id']),
      'In bill': (r) => quantities.containsKey(r['id']),
      if (menu.any((i) => i['isRecommended'] == true))
        'Popular': (r) => r['isRecommended'] == true,
      for (final t in ['veg', 'non_veg', 'egg'])
        if (menu.any((i) => i['dietaryType'] == t))
          pretty(t): (r) => r['dietaryType'] == t,
      for (final group
          in menu
              .map((r) => r['categoryName'] ?? r['subcategory'])
              .whereType<String>()
              .where((s) => s.trim().isNotEmpty)
              .toSet())
        '• $group': (r) => (r['categoryName'] ?? r['subcategory']) == group,
    };
    final active = filters.containsKey(category) ? category : 'All dishes';
    final term = query.trim().toLowerCase();
    final items = menu
        .where(filters[active]!)
        .where(
          (r) =>
              term.isEmpty ||
              '${r["name"]} ${r["barcode"] ?? ""} ${r["categoryName"] ?? ""} ${r["subcategory"] ?? ""}'
                  .toLowerCase()
                  .contains(term),
        )
        .toList();
    final count = quantities.values.fold<int>(0, (a, b) => a + b);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return LayoutBuilder(
      builder: (context, box) {
        final wide =
            box.maxWidth >= 760 &&
            box.maxHeight > 380 &&
            MediaQuery.textScalerOf(context).scale(16) <= 21;
        if (box.maxHeight < 72)
          return SingleChildScrollView(
            child: TextFormField(
              initialValue: query,
              decoration: const InputDecoration(hintText: 'Search'),
              onChanged: (q) => change(() => query = q),
            ),
          );
        final short = box.maxHeight < 285;
        final list =
            compactMenu ||
            box.maxWidth < 335 ||
            box.maxHeight < 400 ||
            MediaQuery.textScalerOf(context).scale(16) > 21;
        final footer = Material(
          color: ink,
          borderRadius: BorderRadius.circular(32),
          child: InkWell(
            borderRadius: BorderRadius.circular(32),
            onTap: busy
                ? null
                : () => count > 0
                      ? open('Review bill')
                      : toast('Select a dish first'),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(15, 6, 6, 6),
              child: Row(
                children: [
                  const Icon(
                    Icons.shopping_cart_outlined,
                    color: Colors.white,
                    size: 21,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: motion(context),
                      child: FittedBox(
                        key: ValueKey((count, totals.payable)),
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '$count ${count == 1 ? "item" : "items"}  ·  ${money(totals.payable)}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: apricot,
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Review bill',
                          style: TextStyle(
                            color: night,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                        SizedBox(width: 4),
                        Icon(
                          Icons.arrow_forward_rounded,
                          size: 17,
                          color: night,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            key: ValueKey(scanId),
                            initialValue: query,
                            textInputAction: TextInputAction.search,
                            decoration: InputDecoration(
                              prefixIcon: const Icon(Icons.search_rounded),
                              hintText: 'Search dishes, barcode…',
                              hintStyle: const TextStyle(fontSize: 14),
                              suffixIcon: !short
                                  ? IconButton(
                                      tooltip: 'Scan barcode',
                                      icon: const Icon(
                                        Icons.qr_code_scanner_rounded,
                                      ),
                                      onPressed: () async {
                                        final before = scope;
                                        final code = await context.push<String>(
                                          '/scan',
                                        );
                                        if (this.mounted &&
                                            before == scope &&
                                            page == 'Billing' &&
                                            code != null)
                                          change(() {
                                            scanId++;
                                            query = code;
                                            category = '';
                                          });
                                      },
                                    )
                                  : null,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 12,
                              ),
                            ),
                            onChanged: (q) => change(() => query = q),
                            onFieldSubmitted: (q) {
                              final exact = items.where(
                                (r) =>
                                    q.trim().isNotEmpty &&
                                    r['barcode']?.toString() == q.trim(),
                              );
                              if (exact.length == 1) add(exact.first);
                            },
                          ),
                        ),
                        if (!keyboard &&
                            MediaQuery.sizeOf(context).height < 540) ...[
                          const SizedBox(width: 8),
                          servicePicker(),
                        ],
                        if (box.maxHeight >= 400 &&
                            box.maxWidth >= 335 &&
                            MediaQuery.textScalerOf(context).scale(16) <= 21)
                          IconButton(
                            color: labelInk,
                            tooltip: list ? 'Photo grid' : 'Compact list',
                            onPressed: () =>
                                change(() => compactMenu = !compactMenu),
                            icon: Icon(
                              list
                                  ? Icons.grid_view_rounded
                                  : Icons.view_agenda_outlined,
                            ),
                          ),
                      ],
                    ),
                    if (!short || (box.maxWidth > 500 && box.maxHeight > 280))
                      SizedBox(
                        height: 50,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            if (mode == 'dine_in')
                              Center(
                                child: Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ActionChip(
                                    avatar: const Icon(
                                      Icons.table_restaurant,
                                      size: 16,
                                    ),
                                    label: Text(
                                      table?['name'] ?? 'Select table',
                                    ),
                                    onPressed: () => cart.isEmpty
                                        ? open('Tables')
                                        : toast(
                                            'Finish the current bill first',
                                          ),
                                  ),
                                ),
                              ),
                            for (final f in filters.keys)
                              Center(
                                child: Padding(
                                  padding: const EdgeInsets.only(right: 7),
                                  child: FilterChip(
                                    avatar: Icon(
                                      f == "All dishes"
                                          ? Icons.grid_view_rounded
                                          : f == "Favourites"
                                          ? Icons.favorite_outline
                                          : f == "In bill"
                                          ? Icons.shopping_bag_outlined
                                          : Icons.restaurant_rounded,
                                      color: f == active ? Colors.white : jade,
                                      size: 16,
                                    ),
                                    showCheckmark: false,
                                    selectedColor: nightView ? apricot : ink,
                                    backgroundColor: panel,
                                    selected: f == active,
                                    label: Text(
                                      f == 'All dishes'
                                          ? 'All dishes  ${menu.length}'
                                          : f == 'In bill'
                                          ? 'In bill  $count'
                                          : f,
                                    ),
                                    labelStyle: TextStyle(
                                      color: f == active
                                          ? (nightView ? night : Colors.white)
                                          : accentInk,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    onSelected: (_) =>
                                        change(() => category = f),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    Expanded(
                      child: items.isEmpty
                          ? Center(
                              child: menu.isEmpty
                                  ? action(
                                      'Refresh menu',
                                      () => sync(manual: true),
                                    )
                                  : Text(
                                      'No dishes match this filter',
                                      style: TextStyle(color: labelInk),
                                    ),
                            )
                          : LayoutBuilder(
                              builder: (c, b) {
                                final cols = list
                                    ? (b.maxWidth / 300).floor().clamp(1, 4)
                                    : (b.maxWidth / 175).floor().clamp(
                                        2,
                                        MediaQuery.sizeOf(context).width >= 1024
                                            ? 4
                                            : 3,
                                      );
                                final scale =
                                    (MediaQuery.textScalerOf(c).scale(16) - 16)
                                        .clamp(0, 80);
                                return NotificationListener<UserScrollNotification>(
                                  onNotification: (n) {
                                    if (n.metrics.pixels <= 8 && !showCartBar) {
                                      change(() => showCartBar = true);
                                    } else if (n.direction ==
                                            ScrollDirection.reverse &&
                                        showCartBar) {
                                      change(() => showCartBar = false);
                                    } else if (n.direction ==
                                            ScrollDirection.forward &&
                                        !showCartBar) {
                                      change(() => showCartBar = true);
                                    }
                                    return false;
                                  },
                                  child: GridView.builder(
                                    key: ValueKey((active, list, term)),
                                    keyboardDismissBehavior:
                                        ScrollViewKeyboardDismissBehavior.onDrag,
                                    gridDelegate:
                                        SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: cols,
                                          crossAxisSpacing: 9,
                                          mainAxisSpacing: 9,
                                          mainAxisExtent:
                                              (list
                                                  ? 94.0
                                                  : ((b.maxWidth -
                                                                    12 *
                                                                        (cols -
                                                                            1)) /
                                                                cols *
                                                                .47)
                                                            .clamp(68, 130) +
                                                        78) +
                                              scale * 3,
                                        ),
                                    padding: const EdgeInsets.only(
                                      top: 3,
                                      bottom: 12,
                                    ),
                                    itemCount: items.length,
                                    itemBuilder: (_, n) => dishTile(
                                      items[n],
                                      quantities[items[n]['id']] ?? 0,
                                      list,
                                      pinned.contains(items[n]["id"]),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                    if (!wide &&
                        !keyboard &&
                        box.maxHeight > 155 &&
                        (!short || count > 0))
                      AnimatedSize(
                        duration: motion(context, 220),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.topCenter,
                        child: AnimatedSlide(
                          duration: motion(context, 220),
                          curve: Curves.easeOutCubic,
                          offset: showCartBar
                              ? Offset.zero
                              : const Offset(0, 1.3),
                          child: AnimatedOpacity(
                            duration: motion(context, 180),
                            opacity: showCartBar ? 1.0 : 0.0,
                            child: showCartBar
                                ? Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: footer,
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (wide)
              Container(
                width: 288,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: panel,
                  border: Border(left: BorderSide(color: lineColor)),
                ),
                child: Material(
                  color: panel,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(child: heading('Current order')),
                          CircleAvatar(
                            backgroundColor: apricot,
                            radius: 15,
                            child: Text(
                              '$count',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        table?['name'] ?? business.modeLabel(mode),
                        style: const TextStyle(color: muted),
                      ),
                      const Divider(),
                      Expanded(
                        child: cart.isEmpty
                            ? const Center(
                                child: Text('Select a dish to start'),
                              )
                            : ListView(
                                children: [
                                  for (final entry in cart.values)
                                    ListTile(
                                      onTap: () => open('Review bill'),
                                      leading: SizedBox.square(
                                        dimension: 44,
                                        child: photo(
                                          byId[entry['itemId']],
                                          radius: 12,
                                        ),
                                      ),
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(
                                        '${entry["quantity"]} × ${entry["name"]}',
                                      ),
                                      subtitle: entry['variantName'] == null
                                          ? null
                                          : Text(entry['variantName']),
                                      trailing: Text(money(gross(entry))),
                                    ),
                                ],
                              ),
                      ),
                      if (cart.isNotEmpty) ...[
                        Row(
                          children: [
                            const Expanded(child: Text('Before GST')),
                            Text(money(totals.subtotal)),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const Divider(),
                        Row(
                          children: [
                            const Expanded(child: Text('GST')),
                            Text(money(totals.gst)),
                          ],
                        ),
                        const SizedBox(height: 14),
                      ],
                      footer,
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  void reduceDish(RowData item) {
    final lines = cart.entries
        .where((e) => e.value['itemId'] == item['id'])
        .toList();
    if (lines.isEmpty) return;
    if (lines.length > 1) {
      open('Review bill');
      return;
    }
    change(() {
      showCartBar = true;
      if (--lines.first.value['quantity'] == 0) cart.remove(lines.first.key);
      if (cart.isEmpty && category == 'In bill') category = '';
    });
  }

  Widget dishTile(RowData r, int qty, bool list, bool pinned) {
    if (!list)
      return DishCard(
        key: ValueKey(r["id"]),
        name: r["name"],
        amount: money(price(r)).replaceFirst(RegExp(r'\.00$'), ''),
        image: photo(r, radius: 0),
        count: qty,
        increment: () => add(r),
        decrement: () => reduceDish(r),
        pinned: pinned,
        veg: r['dietaryType'] == 'veg',
        pin: () => ref.read(dishPins(scope).notifier).toggle(r['id']),
      );

    final badge = Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(
        Icons.radio_button_checked,
        size: 14,
        color: r['dietaryType'] == 'veg' ? jade : rust,
      ),
    );
    final addButton = AnimatedContainer(
      duration: const Duration(milliseconds: 170),
      decoration: BoxDecoration(
        color: qty > 0 ? ink : const Color(0xffffe8d5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (qty > 0) ...[
            Semantics(
              button: true,
              label: 'Reduce quantity',
              child: InkWell(
                onTap: () => reduceDish(r),
                child: const SizedBox.square(
                  dimension: 35,
                  child: Icon(Icons.remove_rounded, color: apricot, size: 19),
                ),
              ),
            ),
            SizedBox(
              width: 16,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '$qty',
                  style: const TextStyle(
                    fontSize: 14,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
          SizedBox.square(
            dimension: 35,
            child: Icon(
              Icons.add_rounded,
              color: qty > 0 ? apricot : rust,
              size: 21,
            ),
          ),
        ],
      ),
    );
    final info = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            r['name'],
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 14,
              height: 1.16,
              letterSpacing: -.25,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const Spacer(),
          SizedBox(
            height: 35,
            child: Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      money(price(r)),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: jade,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
                if (qty == 0) addButton,
              ],
            ),
          ),
        ],
      ),
    );
    final image = Stack(
      fit: StackFit.expand,
      children: [
        photo(r, radius: 0),
        Positioned(left: 8, top: 8, child: badge),
        if (qty > 0) Positioned(right: 6, bottom: 6, child: addButton),
      ],
    );
    return Material(
      color: qty > 0
          ? (nightView ? const Color(0xff1c3a2e) : mint)
          : panel,
      elevation: qty > 0 ? 3 : 1,
      shadowColor: Colors.black.withAlpha(nightView ? 80 : 42),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(19),
        side: BorderSide(
          color: qty > 0 ? (nightView ? apricot : jade) : lineColor,
          width: qty > 0 ? 2 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => add(r),
        child: Row(
          children: [
            SizedBox(width: 103, child: image),
            Expanded(child: info),
          ],
        ),
      ),
    );
  }
}
