import 'package:collection/collection.dart';

import '../core/data.dart';
import '../core/access_policy.dart';

List<RowData> _snapshot(dynamic data, String field) {
  final list = data is Map ? data[field] : data;
  if (list is! List || list.any((item) => item is! RowData)) {
    throw FormatException('Invalid $field response');
  }
  return list.cast<RowData>().toList();
}

/// Reads a snapshot for one screen. Only the caller commits the result.
final class RecordsRepository {
  const RecordsRepository({required this.api, required this.call});
  final Future<dynamic> Function(String) api;
  final Future<dynamic> Function(String, [RowData]) call;

  Future<List<RowData>> fetch(
    String name, {
    required RowData user,
    required RowData state,
    required bool fullHistory,
    required bool Function() stale,
  }) async {
    if (name == 'AI assistant') return [];
    if (name == 'Extended cloud sync')
      return [
        {
          'name': 'This device',
          'unsyncedBills': state['pending'] ?? 0,
          'cachedDishes': rows(state['menu']).length,
          'tables': rows(state['tables']).length,
        },
      ];
    if (name == 'Tables' && state['online'] == false)
      return rows(state['tables']);
    String path = routes[name]!.$3;
    if (name == 'Bookings' && fullHistory) path += '?history=1';
    if (['Reports', 'Cash sessions', 'Journals'].contains(name))
      path += '?outletId=${user["outletId"]}';
    if (['Orders', 'Sales analysis'].contains(name)) {
      final all = <String, RowData>{};
      for (int offset = 0; ; offset += 100) {
        final batch = _snapshot(await api('$path&offset=$offset'), 'orders');
        if (stale()) return [];
        final old = all.length;
        for (final r in batch) {
          all[r['id']] = r;
        }
        if ((name == 'Orders' && !fullHistory) ||
            batch.length < 100 ||
            all.length == old)
          break;
      }
      return all.values.toList();
    }
    if (['Payments', 'Plan history'].contains(name)) {
      final out = <RowData>[];
      List<RowData>? previous;
      for (int index = 0; ; index++) {
        final data = await api('$path&page=$index');
        if (stale()) return [];
        if (data is Map && data.isEmpty) break; // Empty legacy history page.
        final batch = _snapshot(data, 'items');
        if (batch.isEmpty) break;
        if (const DeepCollectionEquality().equals(previous, batch))
          throw StateError('History pagination did not advance');
        previous = batch;
        out.addAll(batch);
        if (data['more'] != true) break;
      }
      return out;
    }
    final data = await api(name == 'Recipes' ? '$path?view=directory' : path);
    if (stale()) return [];
    if (name == 'Menu') return _snapshot(data, 'items');
    if (name == 'Tables') return _snapshot(data, 'tables');
    if (name == 'Recipes' && data is! List) return _snapshot(data, 'recipes');

    if (name == 'Kiosk') {
      final saved = await call('kiosk');
      return [
        {
          ...data as RowData,
          if (saved['idleTimeoutSeconds'] is int)
            'idleTimeoutSeconds': saved['idleTimeoutSeconds'],
          if (saved['selectedLanguages'] is List)
            'selectedLanguages': (saved['selectedLanguages'] as List)
                .where((v) => data['languages'].contains(v))
                .toList(),
        },
      ];
    }
    if (name == 'Plans') {
      final sub = await api('saas/subscription');
      return [
        {'_header': true, '_mode': data['mode'], '_subscription': sub},
        for (final p in rows(data['plans']))
          {...p, '_mode': data['mode'], '_subscription': sub},
      ];
    }
    if (name == 'Printers')
      return [
        {
          'routes': data,
          'KOT': await call('paper', {'kind': 'KOT'}),
          'Bill': await call('paper', {'kind': 'Bill'}),
        },
      ];
    if (data is List &&
        data.isNotEmpty &&
        ['Recipes', 'Stock movements', 'Purchase orders'].contains(name)) {
      final stock = {
        for (final i in rows(await api('inventory/ingredients')))
          i['id']: '${i["name"]} (${i["unit"]})',
      };
      if (stale()) return [];
      final suppliers = name == 'Purchase orders'
          ? {for (final s in rows(await api('suppliers'))) s['id']: s['name']}
          : const {};
      final dishes = name == 'Recipes'
          ? {
              for (final d in rows(await api('menu/items?view=report')))
                d['id']: d['name'],
            }
          : const {};
      return [
        for (final r in rows(data))
          {
            ...r,
            if (name == 'Recipes')
              'name': dishes[r['itemId']] ?? 'Archived dish',
            if (name == 'Purchase orders')
              'supplier': suppliers[r['supplierId']] ?? 'Archived supplier',
            if (name == 'Stock movements')
              'name': stock[r['ingredientId']] ?? 'Archived ingredient',
            if (r['items'] is List)
              'items': [
                for (final line in rows(r['items']))
                  {
                    'ingredient':
                        stock[line['ingredientId']] ?? 'Archived ingredient',
                    ...line,
                  },
              ],
          },
      ];
    }

    if (data is List) return rows(data);
    if (name == 'Bookings')
      return [...rows(data['queue']), ...rows(data['bookings'])];
    if (name == 'Trial balance')
      return [
        {
          'name': 'Totals',
          'totalDebitPaise': data['totalDebitPaise'],
          'totalCreditPaise': data['totalCreditPaise'],
          'balanced': data['balanced'],
        },
        ...rows(data['rows']),
      ];
    if (name == 'Financial statements')
      return [
        for (final e in (data as RowData).entries)
          {'name': pretty(e.key), ...e.value as RowData},
      ];
    return [data as RowData];
  }
}
