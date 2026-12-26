import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/data/records_repository.dart';

void main() {
  Future<List<Map<String, dynamic>>> load(
    String page,
    dynamic response, {
    Map<String, dynamic> extra = const {},
  }) {
    var first = true;
    return RecordsRepository(
      api: (path) async {
        if (first) {
          first = false;
          return response;
        }
        if (!extra.containsKey(path)) fail('Unexpected request $path');
        return extra[path];
      },
      call: (m, [d = const {}]) async => fail(m),
    ).fetch(
      page,
      user: {'outletId': 'branch'},
      state: {},
      fullHistory: false,
      stale: () => false,
    );
  }

  final dish = <String, dynamic>{
    'id': 'a',
    'name': 'Tea',
    'basePricePaise': 1000,
    'imageUrl': 'photo',
    'isAvailable': false,
    'variants': [
      {'id': 'v'},
    ],
    'addons': [
      {'id': 'x'},
    ],
    'outletOverride': {'pricePaise': 1200},
    'happyHourRules': [],
  };
  test(
    'List and combined menu preserve prices, availability and images',
    () async {
      expect(await load('Menu', [dish]), [dish]);
      expect(
        await load('Menu', {
          'items': [dish],
          'categories': [],
        }),
        [dish],
      );
      expect(await load('Menu', {'items': []}), isEmpty);
    },
  );
  test(
    'Reject missing collections instead of clearing a loaded screen',
    () async {
      for (final page in ['Menu', 'Orders', 'Tables', 'Recipes', 'Payments']) {
        await expectLater(
          load(page, {'unexpected': true}),
          throwsFormatException,
        );
      }
    },
  );
  test('Live tables and order IDs survive response projection', () async {
    final table = {'id': 't', 'activeOrderId': 'o'};
    expect(
      await load('Tables', {
        'tables': [table],
      }),
      [table],
    );
    final order = {'id': 'o', 'totalPaise': 900, 'status': 'open'};
    expect(await load('Orders', [order]), [order]);
    expect(
      await load('Orders', {
        'orders': [order],
      }),
      [order],
    );
  });
  test('Legacy empty plan history is a valid empty page', () async {
    expect(await load('Plan history', <String, dynamic>{}), isEmpty);
  });
  test('New recipe directory needs no follow-up lookups', () async {
    final recipe = {
      'name': 'Tea',
      'items': [
        {'ingredient': 'Milk (ml)', 'quantity': 50},
      ],
    };
    expect(
      await load('Recipes', {
        'recipes': [recipe],
      }),
      [recipe],
    );
  });
  test(
    'Legacy recipe response still resolves ingredient and dish labels',
    () async {
      final result = await load(
        'Recipes',
        [
          {
            'itemId': 'a',
            'items': [
              {'ingredientId': 'm', 'quantity': 50},
            ],
          },
        ],
        extra: {
          'menu/items?view=report': [dish],
          'inventory/ingredients': [
            {'id': 'm', 'name': 'Milk', 'unit': 'ml'},
          ],
        },
      );
      expect(result.single['name'], 'Tea');
      expect(result.single['items'][0]['ingredient'], 'Milk (ml)');
    },
  );
}
