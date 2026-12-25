part of 'main.dart';

extension Dishes on StationState {
  Future<void> importDishes() async {
    final scan = await pick('Menu import', {
      false: 'CSV / Excel',
      if (has('ai')) true: 'Scan photo or PDF',
    });
    if (scan == null ||
        !await confirm(
          'Upload menu?',
          scan
              ? 'Upload a menu card for AI extraction. Review items before saving.'
              : 'Import valid rows directly. Include category, name and price_rupees columns.',
        ))
      return;
    RowData? data;
    await guard(() async {
      data = await call('menuFile', {'scan': scan});
      if (!scan && data?['importedCount'] != null) {
        await refreshCatalog();
      }
    });
    if (!mounted || data == null || data!.isEmpty) return;
    if (!scan) {
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('${data!["importedCount"]} imported'),
          content: SingleChildScrollView(
            child: Text('${data!["errors"] ?? ""}'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }
    final dishes = rows(data!['items']);
    final selected = <RowData>{};
    final accept = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, redraw) => AlertDialog(
          title: const Text('Review scanned items'),
          content: SizedBox(
            width: 350,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final d in dishes)
                  CheckboxListTile(
                    title: Text('${d["name"]} · ₹${d["priceRupees"]}'),
                    subtitle: Text(
                      '${d["categoryName"]} ${d["isDuplicate"] == true ? "· Possible duplicate" : ""}',
                    ),
                    value: selected.contains(d),
                    onChanged: (v) => redraw(() {
                      if (v == true) {
                        selected.add(d);
                      } else {
                        selected.remove(d);
                      }
                    }),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: selected.isEmpty ? null : () => Navigator.pop(c, true),
              child: Text('Save ${selected.length}'),
            ),
          ],
        ),
      ),
    );
    if (accept == true)
      await mutate('menu/ai/bulk-save', {
        'jobId': data!['jobId'],
        'items': [
          for (final item in selected)
            {
              for (final k in [
                'name',
                'categoryName',
                'priceRupees',
                'gstRate',
                'description',
                'dietaryType',
                'variants',
                'addons',
                'kitchenStation',
              ])
                if (item[k] != null) k: item[k],
            },
        ],
      });
  }

  Future<List<RowData>?> selectExtras(List<RowData> extras) async {
    if (extras.isEmpty) return [];
    final chosen = <RowData>{};
    final groups = extras.map((r) => r['groupName']).toSet();
    return showDialog<List<RowData>>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, redraw) {
          final required = extras
              .where((r) => r['isRequired'] == true)
              .map((r) => r['groupName'])
              .toSet();
          return AlertDialog(
            title: const Text('Customise dish'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final group in groups) ...[
                    Text(
                      '$group${required.contains(group) ? " · Choose at least one" : ""}',
                    ),
                    for (final e in extras.where(
                      (r) => r['groupName'] == group,
                    ))
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(e['name']),
                        subtitle: Text(money(e['pricePaise'])),
                        value: chosen.contains(e),
                        onChanged: (v) => redraw(() {
                          if (v == true) {
                            chosen.add(e);
                          } else {
                            chosen.remove(e);
                          }
                        }),
                      ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed:
                    required.every(
                      (g) => chosen.any((e) => e['groupName'] == g),
                    )
                    ? () => Navigator.pop(
                        c,
                        extras.where(chosen.contains).toList(),
                      )
                    : null,
                child: const Text('Add to order'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> editDish([RowData? source]) async {
    final categories = await lookup('menu/categories');
    if (categories.isEmpty) return toast('Add a category first');
    if (!mounted || page != 'Menu') return;
    final result = await Navigator.push<RowData>(
      context,
      MaterialPageRoute(builder: (_) => DishEditor(categories, source ?? {})),
    );
    if (result == null || !mounted || page != 'Menu') return;
    await mutate(
      source == null ? 'menu/items' : 'menu/items/${source["id"]}',
      result,
      method: source == null ? 'POST' : 'PATCH',
    );
  }

  Future<void> bulk() async {
    final selected = <String>{};
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, redraw) => AlertDialog(
          title: Text('${selected.length} selected'),
          content: SizedBox(
            width: 360,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final r in currentRows)
                  CheckboxListTile(
                    title: Text(r['name']),
                    value: selected.contains(r['id']),
                    onChanged: (yes) => redraw(() {
                      if (yes == true) {
                        selected.add(r['id']);
                      } else {
                        selected.remove(r['id']);
                      }
                    }),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: selected.isEmpty ? null : () => Navigator.pop(c, true),
              child: const Text('Continue'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final operation = await pick('Update dishes', {
      'enable': 'Enable',
      'disable': 'Disable',
      'change_category': 'Move category',
      'delete': 'Delete',
    });
    if (operation == null) return;
    RowData? category;
    if (operation == 'change_category') {
      category = await choose('Category', await lookup('menu/categories'));
      if (category == null) return;
    }
    if (await confirm(
      '${pretty(operation)}?',
      'Apply to ${selected.length} dishes?',
    ))
      await mutate('menu/items/bulk', {
        'itemIds': selected.toList(),
        'action': operation,
        if (category != null) 'categoryId': category['id'],
      });
  }

  Future<void> categoryTools() async {
    final items = await lookup('menu/categories');
    final r = await choose('Category', items);
    if (r == null) return;
    final op = await pick(r['name'], {
      'rename': 'Rename',
      'top': 'Move to top',
      'delete': 'Delete',
    });
    final path = 'menu/categories/${r["id"]}';
    if (op == 'rename')
      await form('Rename category', {
        'name': 'Name',
      }, (v) => mutate(path, v, method: 'PATCH'));
    if (op == 'top')
      await mutate('menu/categories/reorder', {
        'ids': [
          r['id'],
          for (final other in items)
            if (other != r) other['id'],
        ],
      });
    if (op == 'delete' && await confirm('Delete category?', r['name']))
      await mutate(path, {}, method: 'DELETE');
  }

  List<Widget> menuTools() => [
    Wrap(
      spacing: 6,
      children: [
        action('Manage categories', categoryTools, light: true),
        action('Bulk edit', bulk, light: true),
        action('Translate', () async {
          final language = await pick('Translate menu', {
            'gu': 'Gujarati',
            'hi': 'Hindi',
            'en': 'English',
            'mr': 'Marathi',
          });
          if (language != null)
            await mutate('menu/translate', {'targetLanguage': language});
        }, light: true),
        action('Import menu', importDishes, light: true),
      ],
    ),
  ];
  List<Widget> dishActions(RowData r) => [
    Wrap(
      spacing: 5,
      children: [
        action('Customise', () => editDish(r), light: true),
        action('More', () async {
          final path = 'menu/items/${r["id"]}';
          final op = await pick(r['name'], {
            'copy': 'Duplicate',
            'price': 'Outlet price',
            'promo': 'Happy hours',
            'top': 'Move to top',
            if (has('ai')) 'image': 'Generate dish image',
            'delete': 'Delete dish',
          });
          if (op == 'copy') await mutate('$path/duplicate', {});
          if (op == 'top')
            await mutate('menu/items/reorder', {
              'ids': [
                r['id'],
                for (final d in currentRows)
                  if (d['id'] != r['id']) d['id'],
              ],
            });
          if (op == 'delete' && await confirm('Delete this dish?', r['name']))
            await mutate(path, {}, method: 'DELETE');
          if (op == 'price')
            await form(
              'Outlet override',
              {'value': 'Price ₹'},
              (v) => mutate('$path/outlet-override', {
                'outletId': user['outletId'],
                'pricePaise': paise(v['value']),
              }, method: 'PUT'),
            );
          if (op == 'promo')
            await form(
              'Happy hours',
              {
                'label': 'Promotion',
                'price': 'Price ₹',
                'startTime': 'Start HH:mm',
                'endTime': 'End HH:mm',
                'daysOfWeek': 'Days 1–7, comma separated',
              },
              (v) async {
                final pattern = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');
                if (!pattern.hasMatch(v['startTime']!) ||
                    !pattern.hasMatch(v['endTime']!) ||
                    v['startTime'] == v['endTime'] ||
                    !RegExp(r'^[1-7](,[1-7])*$').hasMatch(v['daysOfWeek']!))
                  return toast('Check time and days');
                await mutate('$path/happy-hours', {
                  'label': v['label'],
                  'promoPricePaise': paise(v['price']),
                  'startTime': v['startTime'],
                  'endTime': v['endTime'],
                  'daysOfWeek': v['daysOfWeek'],
                });
              },
            );
          if (op == 'image' &&
              await confirm('Generate and replace image?', r['name']))
            await guard(() async {
              final image = await api(
                'menu/ai/generate-image',
                method: 'POST',
                body: {'itemName': r['name']},
              );
              if (image['imageUrl'] is! String)
                throw StateError('Image unavailable');
              await api(
                path,
                method: 'PATCH',
                body: {'imageUrl': image['imageUrl']},
              );
              await refreshCatalog();
            });
        }, light: true),
      ],
    ),
    if (rows(r['variants']).isNotEmpty || rows(r['addons']).isNotEmpty)
      Text(
        '${rows(r["variants"]).length} variants · ${rows(r["addons"]).length} add-ons',
      ),
    for (final rule in rows(r['happyHourRules']))
      Text(
        '${rule["label"]} · ${rule["startTime"]}–${rule["endTime"]} · ${money(rule["promoPricePaise"])}',
      ),
  ];
}

class DishEditor extends StatefulWidget {
  final List<RowData> categories;
  final RowData dish;
  const DishEditor(this.categories, this.dish, {super.key});
  @override
  State<DishEditor> createState() => _DishEditorState();
}

class _DishEditorState extends State<DishEditor> {
  late final RowData d;
  String error = '';
  @override
  void initState() {
    super.initState();
    final item = widget.dish;
    d = {
      'categoryId': widget.categories.first['id'],
      'dietaryType': 'veg',
      'gstMode': 'exclusive',
      'gstRate': 5,
      'kitchenStation': 'MAIN',
      'prepTimeMins': 10,
      'isRecommended': false,
      for (final k in [
        'isAvailable',
        'dineInAvailable',
        'takeawayAvailable',
        'onlineAvailable',
      ])
        k: true,
      ...item,
      'price': rupees(item['basePricePaise']),
      'sale': rupees(item['discountedPricePaise']),
      for (final k in ['variants', 'addons'])
        k: <RowData>[
          for (final v in rows(item[k]))
            {...v, 'price': rupees(v['pricePaise'])},
        ],
    };
    d['gstRate'] = num.tryParse('${d["gstRate"]}') ?? 5;
    if (!widget.categories.any((c) => c['id'] == d['categoryId']))
      d['categoryId'] = null;
  }

  Widget input(String k, String label, {RowData? row}) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextFormField(
      key: ValueKey('$k-${identityHashCode(row ?? d)}'),
      initialValue: '${(row ?? d)[k] ?? ""}',
      decoration: InputDecoration(labelText: label),
      onChanged: (v) => (row ?? d)[k] = v.trim(),
    ),
  );
  Widget dropdown(String k, String title, Map<dynamic, String> options) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: DropdownButtonFormField<dynamic>(
          initialValue: d[k],
          isExpanded: true,
          decoration: InputDecoration(labelText: title),
          items: [
            for (final e in options.entries)
              DropdownMenuItem(value: e.key, child: Text(e.value)),
          ],
          onChanged: (v) => setState(() => d[k] = v),
        ),
      );
  Widget options(String key) {
    final variants = key == 'variants', list = d[key] as List<RowData>;
    return Column(
      children: [
        for (final v in list)
          Card(
            key: ObjectKey(v),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                children: [
                  if (!variants) input('groupName', 'Group', row: v),
                  input(
                    'name',
                    variants ? 'Variant name' : 'Add-on name',
                    row: v,
                  ),
                  input(
                    'price',
                    variants ? 'Full price ₹' : 'Extra price ₹',
                    row: v,
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(variants ? 'Default' : 'Required group'),
                          value:
                              v[variants ? 'isDefault' : 'isRequired'] == true,
                          onChanged: (val) => setState(() {
                            if (variants)
                              for (final x in list) {
                                x['isDefault'] = false;
                              }
                            v[variants ? 'isDefault' : 'isRequired'] = val;
                          }),
                        ),
                      ),
                      IconButton(
                        onPressed: () => setState(() => list.remove(v)),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        OutlinedButton(
          onPressed: () => setState(() => list.add({'price': '0.00'})),
          child: Text(variants ? 'Add variant' : 'Add extra'),
        ),
      ],
    );
  }

  void save() {
    try {
      final base = paise(d['price']),
          sale = d['sale'] == '' ? null : paise(d['sale']);
      if (d['categoryId'] == null ||
          '${d["name"] ?? ""}'.isEmpty ||
          sale != null && sale > base)
        throw const FormatException('Check category, name and prices');
      final mins = int.tryParse('${d["prepTimeMins"]}');
      if (mins == null || mins < 1)
        throw const FormatException('Enter preparation time in minutes');
      final result = <String, dynamic>{
        for (final k in [
          'categoryId',
          'name',
          'description',
          'dietaryType',
          'gstRate',
          'gstMode',
          'barcode',
          'hsnCode',
          'imageUrl',
          'kitchenStation',
          'isRecommended',
          'isAvailable',
          'dineInAvailable',
          'takeawayAvailable',
          'onlineAvailable',
        ])
          if (d[k] != null) k: d[k],
        'basePricePaise': base,
        'discountedPricePaise': sale,
        'prepTimeMins': mins,
        'subcategory': d['subcategory'],
      };
      for (final k in ['variants', 'addons']) {
        final list = d[k] as List<RowData>;
        if (list.any(
          (v) =>
              '${v["name"] ?? ""}'.isEmpty ||
              k == 'addons' && '${v["groupName"] ?? ""}'.isEmpty,
        ))
          throw const FormatException('Name all options and groups');
        RowData clean(RowData v) => {
          'name': v['name'],
          'pricePaise': v['price'] != null
              ? paise(v['price'])
              : v['pricePaise'],
          if (k == 'variants')
            'isDefault': v['isDefault'] == true
          else ...{
            'groupName': v['groupName'],
            'isRequired': v['isRequired'] == true,
          },
        };
        final updated = list.map(clean).toList();
        if (jsonEncode(updated) !=
            jsonEncode(rows(widget.dish[k]).map(clean).toList()))
          result[k] = updated;
      }
      Navigator.pop(context, result);
    } on FormatException catch (e) {
      setState(() => error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.dish.isEmpty ? 'Add dish' : 'Customise dish'),
    ),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            input('name', 'Dish name'),
            dropdown('categoryId', 'Category', {
              for (final c in widget.categories) c['id']: c['name'],
            }),
            input('subcategory', 'Subcategory'),
            input('description', 'Description'),
            input('price', 'Base price ₹'),
            input('sale', 'Discount price ₹ (optional)'),
            dropdown('dietaryType', 'Diet', {
              'veg': 'Vegetarian',
              'non_veg': 'Non-vegetarian',
              'egg': 'Egg',
            }),
            dropdown('gstRate', 'GST', {
              for (final v in [0, 5, 12, 18, 28]) v: '$v%',
            }),
            dropdown('gstMode', 'Tax mode', {
              'inclusive': 'Included',
              'exclusive': 'Added',
            }),
            input('barcode', 'Barcode'),
            input('hsnCode', 'HSN code'),
            input('prepTimeMins', 'Preparation minutes'),
            input('kitchenStation', 'Kitchen station'),
            if (!'${d["imageUrl"]}'.startsWith('data:'))
              input('imageUrl', 'Dish image URL'),
            for (final k in [
              'isAvailable',
              'isRecommended',
              'dineInAvailable',
              'takeawayAvailable',
              'onlineAvailable',
            ])
              SwitchListTile(
                title: Text(pretty(k)),
                value: d[k] == true,
                onChanged: (v) => setState(() => d[k] = v),
              ),
            options('variants'),
            options('addons'),
            if (error != '') Text(error, style: const TextStyle(color: rust)),
            FilledButton(onPressed: save, child: const Text('Save dish')),
          ],
        ),
      ),
    ),
  );
}

extension RecipeReview on StationState {
  Future<void> reviewDishRecipe(RowData dish) async {
    final session = _client;
    final data = await api(
      'recipes/ai-suggest',
      method: 'POST',
      body: {'itemId': dish['id']},
    );
    if (!mounted || session != _client || !mayOpen(user, 'Recipes')) return;
    final stock = rows(data['stock']);
    if (stock.isEmpty)
      return toast('Add stock in Ingredients, then open Recipes');
    final amounts = <String, String>{
      for (final line in rows(data['suggestedIngredients']))
        line['ingredientId']: line['quantity']?.toString() ?? '',
    };
    String? problem;
    bool saving = false;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (c) => StatefulBuilder(
        builder: (c, draw) {
          final selected = stock.where((i) => amounts.containsKey(i['id']));
          return PopScope(
            canPop: !saving,
            child: AlertDialog(
              title: Text('Recipe · ${dish["name"]}'),
              content: SizedBox(
                width: 420,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        data['source'] == null
                            ? 'Choose ingredients for one serving.'
                            : 'Based on ${data["source"]}. Check quantities for one serving.',
                      ),
                      for (final i in selected)
                        Row(
                          key: ValueKey(i['id']),
                          children: [
                            Expanded(
                              child: TextFormField(
                                initialValue: amounts[i['id']],
                                enabled: !saving,
                                decoration: InputDecoration(
                                  labelText: i['name'],
                                  suffixText: i['unit'],
                                ),
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                onChanged: (v) => amounts[i['id']] = v,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Remove',
                              onPressed: saving
                                  ? null
                                  : () => draw(() => amounts.remove(i['id'])),
                              icon: const Icon(Icons.remove_circle_outline),
                            ),
                          ],
                        ),
                      if (amounts.length < stock.length)
                        TextButton(
                          onPressed: saving
                              ? null
                              : () async {
                                  final id = await pick<String>(
                                    'Add ingredient',
                                    {
                                      for (final i in stock)
                                        if (!amounts.containsKey(i['id']))
                                          i['id']:
                                              '${i["name"]} · ${i["unit"]}',
                                    },
                                  );
                                  if (id != null && c.mounted)
                                    draw(() => amounts[id] = '');
                                },
                          child: const Text('Add ingredient'),
                        ),
                      if (problem != null)
                        Text(
                          problem!,
                          style: TextStyle(
                            color: Theme.of(c).colorScheme.error,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.pop(c),
                  child: const Text('Later'),
                ),
                FilledButton(
                  onPressed: saving || amounts.isEmpty
                      ? null
                      : () async {
                          final items = <RowData>[];
                          for (final entry in amounts.entries) {
                            final q = double.tryParse(entry.value);
                            if (q == null || !q.isFinite || q <= 0) {
                              draw(() => problem = 'Enter positive quantities');
                              return;
                            }
                            items.add({
                              'ingredientId': entry.key,
                              'quantity': q,
                            });
                          }
                          if (session != _client || !mayOpen(user, 'Recipes'))
                            return;
                          draw(() => saving = true);
                          try {
                            await api(
                              'recipes',
                              method: 'POST',
                              body: {'itemId': dish['id'], 'items': items},
                            );
                            if (c.mounted) Navigator.pop(c);
                            if (mounted) toast('Recipe saved');
                          } catch (e) {
                            if (c.mounted)
                              draw(() {
                                saving = false;
                                problem = e.toString();
                              });
                          }
                        },
                  child: const Text('Save recipe'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
