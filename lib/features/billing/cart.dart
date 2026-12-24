import 'dart:convert';

import '../../core/data.dart';
import 'pricing.dart';

void addDish(
  Map<String, RowData> cart,
  RowData item, {
  RowData? variant,
  List<RowData> extras = const [],
}) {
  final key = jsonEncode([
    item['id'],
    variant?['id'] ?? variant?['name'],
    for (final x in extras) x['id'] ?? x['name'],
  ]);
  final line = cart.putIfAbsent(
    key,
    () => {
      'itemId': item['id'],
      'name': item['name'],
      'quantity': 0,
      'unitPricePaise':
          (variant?['pricePaise'] ?? price(item)) +
          extras.fold<int>(0, (sum, e) => sum + (e['pricePaise'] as int)),
      if (extras.isNotEmpty) 'extras': extras.map((x) => x['name']).join(', '),
      'rate': num.tryParse('${item["gstRate"]}') ?? 0,
      'inclusive': item['gstMode'] == 'inclusive',
      if (variant != null) 'variantName': variant['name'],
    },
  );
  line['quantity']++;
}

/// Existing tables use the order API instead of the offline bill envelope.
List<RowData> orderItems(Iterable<RowData> lines) => [
  for (final l in lines)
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
        'notes': [l['extras'], l['notes']].whereType<String>().join(' · '),
    },
];
