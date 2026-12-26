import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/main.dart';

void main() {
  testWidgets(
    'A QR account shows only the outlet feed and clears paid tickets',
    (tester) async {
      final messenger = tester.binding.defaultBinaryMessenger;
      final feed = [
        for (final id in ['T1', 'T2'])
          {
            'tableCode': id,
            'orderNumber': 'QA-$id',
            'amountPaise': 100,
            'upiUri': 'upi://pay?tr=$id',
          },
      ];
      messenger.setMockMethodCallHandler(channel, (call) async {
        final req = jsonDecode(call.arguments as String);
        expect(req['path'], 'payments/display');
        expect(req['method'], 'GET');
        return jsonEncode(feed);
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await tester.pumpWidget(
        MaterialApp(
          home: OutletDisplay(client: PosClient('screen'), logout: () {}),
        ),
      );
      await tester.pump();
      expect(find.text('T1'), findsOneWidget);
      expect(find.text('T2'), findsOneWidget);
      expect(find.text('Done'), findsNothing);
      feed.removeAt(0);
      await tester.pump(const Duration(seconds: 4));
      await tester.pump();
      expect(find.text('T1'), findsNothing);
      expect(find.text('T2'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Two bills share one display and only the matching Done clears a bill',
    (tester) async {
      const qa = String.fromEnvironment('QR_QA');
      final ids = qa.isEmpty
          ? ['first', 'second']
          : jsonDecode(File('$qa/ids.json').readAsStringSync()) as List;
      final keys = RegisterKeys('4' * 64);
      final pending = <String>{};
      String send(RowData request) {
        final res = Process.runSync('node', [
          'send.cjs',
          jsonEncode(request),
        ], workingDirectory: qa);
        expect(res.exitCode, 0, reason: res.stderr);
        return res.stdout;
      }

      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        final req = jsonDecode(call.arguments as String);
        final body = req['body'];
        final path = req['path'] as String;
        expect(call.method, 'api');
        if (path == 'payments/upi-qr') {
          expect(body['amountPaise'], 100);
          expect(body.containsKey('displayKey'), isFalse);
          expect(body['originKey'], keys.origin);
          pending.add(body['orderId']);
          if (qa.isEmpty)
            return jsonEncode({
              'id': body['orderId'],
              'onDisplay': true,
              'canFinish': true,
              'upiUri': 'upi://pay',
            });
        } else if (path.endsWith('/done')) {
          expect(body['key'], keys.origin);
          if (qa.isEmpty) {
            pending.remove(path.split('/')[2]);
            return '{"status":"captured"}';
          }
        } else {
          expect(path, startsWith('payments/upi-qr/'));
          if (qa.isEmpty) return '{"status":"pending"}';
        }
        return send(req);
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      int count() => qa.isEmpty
          ? pending.length
          : (jsonDecode(
              send({'method': 'GET', 'path': 'payments/display'}),
            ) as List).length;
      final client = PosClient('test');
      final completed = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  for (final id in ids)
                    TextButton(
                      onPressed: () async {
                        final result = await showModalBottomSheet<bool>(
                          context: context,
                          isScrollControlled: true,
                          builder: (_) => PaymentQrSheet(
                            client: client,
                            keys: keys,
                            orderId: id,
                            amount: 100,
                            owner: true,
                          ),
                        );
                        if (result == true) completed.add(id);
                      },
                      child: Text(id),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      Future<void> tap(String text) async {
        await tester.tap(
          text == "Confirm credit"
              ? find.textContaining(text)
              : find.text(text),
        );
        await tester.pumpAndSettle();
      }

      for (final id in ids) {
        await tap(id);
        await tap('Generate QR');
        expect(find.text('Done'), findsOneWidget);
        await tap('Close');
      }
      expect(count(), 2);
      for (final id in ids) {
        await tap(id);
        await tap('Generate QR');
        await tap('Done');
        await tap('Confirm credit');
        expect(completed.last, id);
        expect(count(), 2 - completed.length);
      }
    },
  );
}
