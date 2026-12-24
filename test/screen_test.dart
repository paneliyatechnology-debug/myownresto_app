import 'dart:io';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final loader = FontLoader('Manrope')
      ..addFont(rootBundle.load('assets/Manrope.ttf'));
    await loader.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });
  test('Photos reuse uploaded data, support relative paths and reject malformed sources', () {
    final images = DishImages();
    const img = 'data:image/jpeg;base64,AA==';
    expect(images.resolve(img, null), same(images.resolve(img, null)));
    expect(images.resolve('/photo.jpg', 'https://example.org'), isNotNull);
    expect(images.resolve('data:image/png;base64,???', null), isNull);
    expect(images.resolve('http://example.org/test', null), isNull);
    expect(images.resolve(null, null), isNull);
  });
  testWidgets('Phone sign in, billing and workspace', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    final key = GlobalKey();
    final dir = Platform.environment['SCREEN_DIR'];
    Future<void> capture(String name) async {
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      if (dir == null) return;
      final boundary =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      await t.runAsync(() async {
        final img = await boundary.toImage();
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        File('$dir/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
        img.dispose();
      });
    }

    final pictures = <String, RowData>{};
    if (dir != null && File('$dir/photos.json').existsSync()) {
      for (final row in rows(
        jsonDecode(File('$dir/photos.json').readAsStringSync()),
      )) {
        pictures[row['name']] = row;
      }
    }
    final state = {
      'user': {
        'id': 'test',
        'role': 'owner',
        'name': 'Mira',
        'planCode': 'pro',
        'entitlements': routes.values.map((v) => v.$1).toSet().toList()
          ..add('pos'),
        'permissions': ['create_order', 'settle_bill'],
      },
      'online': true,
      'menu': [
        for (final dish in [
          'Paneer Tikka',
          'Veg Spring Rolls',
          'French Fries',
          'Chilli Paneer',
          'Dal Tadka',
          'Cold Coffee',
          'Farmhouse Pizza',
          'Fresh Lime Soda',
        ])
          {
            'id': dish,
            'name': dish,
            'dietaryType': 'veg',
            'basePricePaise': 18000,
            'gstRate': 5,
            ...?pictures[dish],
          },
      ],
    };
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      c,
    ) async {
      if (c.method == 'api') {
        final path = jsonDecode(c.arguments)['path'];
        if (path == 'kds/kots')
          return jsonEncode([
            for (var i = 1; i <= 12; i++)
              {
                'id': 'ticket$i',
                'tableCode': 'T$i',
                'kotNumber': 'KOT-$i',
                "createdAt": DateTime.now()
                    .subtract(Duration(minutes: i + 2))
                    .toIso8601String(),
                'kitchenStation': 'Main',
                'status': i.isEven ? 'ready' : 'preparing',
                'items': [
                  {'quantity': 2, 'itemName': 'Paneer Tikka'},
                ],
              },
          ]);
        if (path.startsWith('orders?'))
          return jsonEncode([
            for (var i = 1; i <= 5; i++)
              {
                'id': 'order$i',
                'orderNumber': 'ORD-$i',
                'orderType': 'dine_in',
                'tableCode': 'T$i',
                'totalPaise': 23100,
                'paidPaise': 23100,
                'status': 'settled',
                'createdAt': '2026-12-24T06:10:00Z',
              },
          ]);
        return '[]';
      }
      return jsonEncode(c.method == 'state' ? {'user': {}} : state);
    });
    await t.pumpWidget(RepaintBoundary(key: key, child: const Resto()));
    await t.pumpAndSettle();
    if (dir != null) {
      final ctx = t.element(find.byType(Station));
      await t.runAsync(() async {
        for (final asset in [
          'assets/service-floor.webp',
          'assets/service-kds.webp',
          'assets/logo.png',
          'assets/counter.webp',
        ]) {
          await precacheImage(AssetImage(asset), ctx);
        }
      });
      await t.pump();
    }
    await capture('login');
    final app = t.state<StationState>(find.byType(Station));
    app.apply(state);
    await t.pumpAndSettle();
    if (dir != null) {
      final ctx = t.element(find.byType(Station));
      await t.runAsync(() async {
        for (final r in rows(state['menu'])) {
          final photo = app.photos.resolve(r['imageUrl'], null);
          if (photo != null) await precacheImage(photo, ctx);
        }
      });
    }
    await t.tap(find.text('Paneer Tikka'));
    await capture('billing');
    await t.tap(find.byIcon(Icons.remove_rounded).first);
    await t.pumpAndSettle();
    expect(app.cart, isEmpty);
    await t.tap(find.text('Paneer Tikka'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Compact list'));
    await capture('compact');
    await t.tap(find.text('Review bill'));
    await capture('review');
    app.open('Apps');
    await capture('apps');
    app.open('Settings');
    await capture('settings');
    app.open('Kitchen');
    await capture('kitchen');
    app.change(() => app.dim = true);
    await capture('night');
    app.change(() => app.dim = false);
    expect(find.text('T1'), findsOneWidget);
    app.open('Orders');
    await capture('orders');
    expect(find.text('ORD-1'), findsOneWidget);
    app.open('Billing');
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1080, 720);
    app.change(() => app.compactMenu = false);
    await capture('tablet');
    expect(find.text('Current order'), findsOneWidget);
    app.open('Kitchen');
    await capture('board');
    expect(find.text('T3'), findsOneWidget);
    app.open('Billing');
    await t.binding.setSurfaceSize(null);
    t.view.physicalSize = const Size(844, 390);
    await capture('landscape');
    t.view.physicalSize = const Size(1280, 800);
    await capture('wide');
    t.view.physicalSize = const Size(320, 568);
    await capture('small');
    t.platformDispatcher.textScaleFactorTestValue = 1.35;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await capture('largeText');
    t.view.viewInsets = const FakeViewPadding(bottom: 285);
    await capture('keyboard');
  });
}
