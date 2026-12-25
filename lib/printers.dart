part of 'main.dart';

const papers = {
  '58mm': (58, 200),
  '72mm': (72, 200),
  '76mm': (76, 200),
  '80mm': (80, 200),
  '112mm': (112, 250),
  'A4': (210, 297),
  'A5': (148, 210),
  'Letter': (216, 279),
  'Custom': (100, 100),
};
PdfPageFormat paperFormat(RowData p) {
  final size = papers[p['paper']] ?? papers['80mm']!;
  final width = p['paper'] == 'Custom' ? p['width'] : size.$1,
      height = p['paper'] == 'Custom' ? p['height'] : size.$2;
  if (width is! num ||
      height is! num ||
      width < 40 ||
      width > 320 ||
      height < 40 ||
      height > 1200)
    throw const FormatException('Use 40–320 mm width and 40–1200 mm height');
  return PdfPageFormat(
    width * PdfPageFormat.mm,
    height * PdfPageFormat.mm,
    marginAll: 4 * PdfPageFormat.mm,
  );
}

Future<List<int>> printFile(RowData profile, List<String> lines) async {
  final doc = pw.Document();
  final font = pw.Font.ttf(await rootBundle.load('assets/DejaVuSans.ttf'));
  doc.addPage(
    pw.MultiPage(
      pageFormat: paperFormat(profile),
      build: (_) => [
        for (final line in lines)
          pw.Text(line, style: pw.TextStyle(font: font, fontSize: 10)),
      ],
    ),
  );
  return doc.save();
}

extension PrinterTools on StationState {
  Future<void> printLocal(String kind, List<String> lines) => guard(() async {
    final profile = await call('paper', {'kind': kind});
    final bytes = await printFile(profile, lines);
    await Printing.layoutPdf(
      name: 'MyOwnResto $kind',
      format: paperFormat(profile),
      dynamicLayout: false,
      onLayout: (_) async => Uint8List.fromList(bytes),
    );
  });
  Future<void> choosePaper(String kind) async {
    final paper = await pick('$kind paper', {
      for (final k in papers.keys) k: k,
    });
    if (paper == null) return;
    Future<void> save(RowData data) => guard(() async {
      paperFormat(data);
      await call('paper', {'kind': kind, 'config': data});
      await load('Printers');
      toast('Saved $kind paper');
    });
    if (paper == 'Custom') {
      await form(
        'Custom paper',
        {'width': 'Width (mm)', 'height': 'Height (mm)'},
        (v) => save({
          'paper': paper,
          'width': int.parse(v['width']!),
          'height': int.parse(v['height']!),
        }),
      );
    } else {
      await save({'paper': paper});
    }
  }

  Future<void> bindUsb() async {
    RowData? scan;
    await guard(() async {
      scan = await api('kds/printers/usb');
    });
    if (scan == null) return;
    if (scan!['enabled'] != true)
      return toast('USB setup is disabled on the server');
    final devices = rows(scan!['devices']);
    if (devices.isEmpty) return toast('No printers found on the POS server');
    final device = await pick<RowData>('Server USB printer', {
      for (final d in devices)
        d: '${d["model"]} · ${d["queue"]}${d["ready"] == true ? "" : " (offline)"}',
    });
    if (device == null) return;
    final format = await pick('Printer format', {
      'escpos': 'Thermal roll',
      'text': 'Office printer',
      'tspl': 'Label printer',
    });
    if (format == null) return;
    Future<void> save(RowData media) async {
      if (await confirm(
        'Use for KOT and bills?',
        '${device["queue"]} · $format · ${media["widthMm"]} mm',
      ))
        await mutate('kds/printers/usb', {
          'id': device['id'],
          'media': {'format': format, ...media},
        });
    }

    if (format == 'tspl') {
      final dpi = await pick('Resolution', {203: '203 dpi', 300: '300 dpi'});
      if (dpi != null)
        await form(
          'Label dimensions',
          {
            'widthMm': 'Width (mm)',
            'heightMm': 'Height (mm)',
            'gapMm': 'Gap (mm)',
          },
          (v) async {
            final dims = v.map((k, s) => MapEntry(k, double.parse(s)));
            if (dims.entries.any(
              (e) =>
                  !e.value.isFinite ||
                  e.value < 0 ||
                  e.key != 'gapMm' && e.value == 0,
            ))
              return toast('Invalid media dimensions');
            await save({...dims, 'dpi': dpi});
          },
        );
    } else {
      final width = format == 'text'
          ? 210
          : await pick('Roll width', {58: '58 mm', 80: '80 mm'});
      if (width != null) await save({'widthMm': width});
    }
  }

  Widget printerPanel(RowData r) => block([
    heading('Android printing'),
    const Text(
      'Choose a printer in the Android print dialog. Paper settings are saved for this outlet on this device.',
    ),
    for (final kind in ['KOT', 'Bill'])
      Wrap(
        spacing: 8,
        children: [
          action(
            '$kind · ${r[kind]?["paper"] ?? "80mm"}',
            () => choosePaper(kind),
          ),
          action(
            'Test $kind',
            () => printLocal(kind, [
              'MyOwnResto',
              '$kind printer test',
              '${DateTime.now()}',
              '1 × Sample dish',
              'End of test',
            ]),
            light: true,
          ),
        ],
      ),
    const Divider(),
    heading('POS server printers'),
    action('Scan USB printers', bindUsb),
    for (final printer in rows(r['routes'])) ...[
      Text(
        '${printer["queue"]} · ${printer["station"]} · ${printer["widthMm"]} mm',
      ),
      Text(
        '${printer["format"]} · ${printer["offline"] == true ? "Offline" : "Configured"} · Auto print ${printer["autoPrint"] == true ? "on" : "off"}',
      ),
      action('Print test ticket', () async {
        if (await confirm('Send test ticket?', printer['queue'].toString()))
          await guard(() async {
            await api(
              'kds/printers/test',
              method: 'POST',
              body: {'station': printer['station']},
            );
            toast('Test sent');
          });
      }, light: true),
    ],
  ]);
  Future<void> printBill(RowData r) async {
    final data = await lookup('orders/${r["id"]}/items');
    if (data.isEmpty) return toast('No bill items');
    final lines = [
      'MyOwnResto · ${r["orderNumber"]}',
      '${r["status"]} · ${displayValue("createdAt", r["createdAt"])}',
      for (final l in data)
        '${l["quantity"]} × ${l["itemName"]} ${l["variantName"] ?? ""}   ${money((l["quantity"] ?? 1) * (l["unitPricePaise"] ?? 0))}',
      for (final k in [
        'subtotalPaise',
        'discountPaise',
        'serviceChargePaise',
        if((r['deliveryChargePaise']??0)>0)'deliveryChargePaise',
        'cgstPaise',
        'sgstPaise',
        'roundOffPaise',
        'totalPaise',
        'paidPaise',
      ])
        if (r[k] != null) '${k=="deliveryChargePaise"?chargeLabel(r["orderType"]??"delivery"):pretty(k)}  ${money(r[k])}',
    ];
    final route = await pick('Print bill', {
      'android': 'Android print dialog',
      'server': 'Server printer',
    });
    if (route == 'android') await printLocal('Bill', lines);
    if (route == 'server')
      await guard(() async {
        await api(
          'kds/printers/bill',
          method: 'POST',
          body: {'reference': r['orderNumber'], 'lines': lines},
        );
        toast('Bill sent');
      });
  }
}
