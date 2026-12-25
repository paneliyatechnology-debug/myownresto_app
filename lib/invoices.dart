part of 'main.dart';

String pdfName(String title, String number) =>
    'MyOwnResto-${title.replaceAll(' ', '-')}-${number.replaceAll(RegExp('[^a-zA-Z0-9_-]'), '-')}.pdf';

String invoiceDate(dynamic raw) {
  final date = DateTime.tryParse('$raw')
      ?.toUtc()
      .add(const Duration(hours: 5, minutes: 30));
  return date == null ? '' : '${date.toString().substring(0, 16)} IST';
}

Future<Uint8List> invoicePdf(
  RowData r, {
  RowData? snapshot,
  bool purchase = false,
}) async {
  final plan = snapshot != null;
  final taxInfo = snapshot?['tax'] as RowData?;
  final company = snapshot?['issuer'] as RowData? ?? {};
  final test = r['test'] == true || r['paymentMode'] == 'test';
  final title = plan
      ? (taxInfo == null ? 'Payment receipt' : 'GST tax invoice')
      : purchase
      ? 'Purchase order'
      : 'Sales bill';
  final number =
      taxInfo?['number'] ?? r['invoice'] ?? r['poNumber'] ?? r['orderNumber'];
  final amount = (plan ? r['amount'] : r['totalPaise']) as num;
  final doc = pw.Document(title: '$title $number', author: 'MyOwnResto');
  final font = pw.Font.ttf(await rootBundle.load('assets/DejaVuSans.ttf'));
  final green = PdfColor.fromHex('#123C32'), pale = PdfColor.fromHex('#E5F2EA');
  pw.MemoryImage? logo;
  try {
    final data = company['logo'];
    logo = pw.MemoryImage(
      data is String && data.contains(',')
          ? base64Decode(data.split(',').last)
          : (await rootBundle.load('assets/logo.png')).buffer.asUint8List(),
    );
  } catch (_) {
    logo = null;
  }
  pw.Widget text(String s, {double size = 10, PdfColor? color}) => pw.Text(
    s,
    style: pw.TextStyle(fontSize: size, color: color ?? green, lineSpacing: 2),
  );
  pw.Widget section(String name, List<dynamic> values) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 15),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        text(name, size: 9, color: PdfColors.teal700),
        pw.SizedBox(height: 5),
        for (final value in values)
          if (value != null && '$value'.trim().isNotEmpty) text('$value'),
      ],
    ),
  );
  pw.Widget sum(String label, num value, {bool highlight = false}) =>
      pw.Container(
        color: highlight ? pale : null,
        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            text(label, size: highlight ? 13 : 10),
            text(money(value), size: highlight ? 14 : 10),
          ],
        ),
      );
  final data = <List<String>>[
    ['Description', 'Qty', 'Rate', 'Amount'],
    if (plan)
      [
        '${r['plan']} · ${pretty(r['cycle'] ?? '')}\nPOS subscription${company['sac'] == null ? '' : '  /  SAC ${company['sac']}'}',
        '1',
        money(taxInfo?['net'] ?? amount),
        money(taxInfo?['net'] ?? amount),
      ]
    else
      for (final l in rows(r['items']))
        if (l['isVoided'] != true && (l['quantity'] ?? 0) > 0)
          [
            purchase
                ? l['ingredient']
                : [
                    l['itemName'],
                    l['variantName'],
                  ].whereType<String>().join(' '),
            '${l['quantity']}',
            money(l[purchase ? 'unitCostPaise' : 'unitPricePaise']),
            money(
              (l['quantity'] * l[purchase ? 'unitCostPaise' : 'unitPricePaise'])
                  .round(),
            ),
          ],
  ];
  if (data.length == 1) throw StateError('No billable items');
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      maxPages: 500,
      theme: pw.ThemeData.withFont(base: font, bold: font),
      header: (c) => pw.Container(
        color: green,
        margin: const pw.EdgeInsets.only(bottom: 16),
        padding: const pw.EdgeInsets.all(14),
        child: pw.Row(
          children: [
            if (logo != null)
              pw.Padding(
                padding: const pw.EdgeInsets.only(right: 12),
                child: pw.Image(
                  logo,
                  width: 50,
                  height: 40,
                  fit: pw.BoxFit.contain,
                ),
              ),
            pw.Expanded(child: text(title, size: 19, color: PdfColors.white)),
            text(
              test
                  ? 'TEST MODE'
                  : plan
                  ? 'PAID'
                  : pretty(r['status'] ?? '').toUpperCase(),
              size: 10,
              color: PdfColors.orange100,
            ),
          ],
        ),
      ),
      footer: (c) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 12),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            text('MyOwnResto   /   INR', size: 9),
            text('Page ${c.pageNumber} of ${c.pagesCount}', size: 9),
          ],
        ),
      ),
      build: (c) => [
        section('REFERENCE', [
          number,
          invoiceDate(r['date'] ?? r['createdAt']),
        ]),
        if (test)
          section('TEST PAYMENT', [
            'No money collected. Not valid for tax credit.',
          ]),
        if (plan) ...[
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: section('SUPPLIER', [
                  company['name'] ?? 'MyOwnResto',
                  company['address'],
                  company['phone'],
                  company['email'],
                  if ('${company["gstin"] ?? ""}'.isNotEmpty)
                    'GSTIN  ${company["gstin"]}',
                  taxInfo?['origin'],
                ]),
              ),
              pw.SizedBox(width: 20),
              pw.Expanded(
                child: section('BILLED TO', [
                  r['business'],
                  snapshot['buyerAddress'],
                  if ('${snapshot["buyerGstin"] ?? ""}'.isNotEmpty)
                    'GSTIN  ${snapshot["buyerGstin"]}',
                  if (taxInfo != null) 'Place of supply  ${taxInfo['place']}',
                ]),
              ),
            ],
          ),
          section(
            r['recurring'] == true
                ? 'RAZORPAY AUTO-RENEWAL'
                : 'RAZORPAY PAYMENT',
            [r['payment']],
          ),
        ] else if (purchase)
          section('SUPPLIER', [r['supplier']])
        else
          section('ORDER', [
            r['outletName'],
            pretty(r['orderType'] ?? ''),
            r['tableCode'],
            r['customerName'],
            if (r['method'] != null) 'Recorded locally · ${r['method']}',
          ]),
        pw.TableHelper.fromTextArray(
          data: data,
          headerDecoration: pw.BoxDecoration(color: green),
          headerStyle: pw.TextStyle(fontSize: 10, color: PdfColors.white),
          cellStyle: pw.TextStyle(fontSize: 10, color: green),
          cellPadding: const pw.EdgeInsets.all(8),
          oddRowDecoration: pw.BoxDecoration(color: pale),
          border: null,
          columnWidths: const {
            0: pw.FlexColumnWidth(4),
            1: pw.FlexColumnWidth(1),
            2: pw.FlexColumnWidth(2),
            3: pw.FlexColumnWidth(2),
          },
          cellAlignments: {
            for (int i = 1; i <= 3; i++) i: pw.Alignment.centerRight,
          },
        ),
        pw.SizedBox(height: 12),
        pw.Column(
          children: [
            if (taxInfo != null) ...[
              sum('Taxable value', taxInfo['net']),
              for (final p in rows(taxInfo['parts']))
                sum('${p["label"]}  ${p["rate"] / 100}%', p['value']),
            ],
            if (!plan && !purchase)
              for (final k in [
                'subtotalPaise',
                'discountPaise',
                'serviceChargePaise',
                'deliveryChargePaise',
                'cgstPaise',
                'sgstPaise',
                'igstPaise',
                if ((r['cgstPaise'] ?? 0) +
                        (r['sgstPaise'] ?? 0) +
                        (r['igstPaise'] ?? 0) ==
                    0)
                  'gstPaise',
                'roundOffPaise',
              ])
                if ((r[k] ?? 0) != 0)
                  sum(k=='deliveryChargePaise'?chargeLabel(r['orderType']??'delivery'):pretty(k), k == 'discountPaise' ? -r[k] : r[k]),
            sum(
              test
                  ? 'Simulated total'
                  : plan
                  ? 'Total paid'
                  : 'Total',
              amount,
              highlight: true,
            ),
            if (!plan && !purchase && r['paidPaise'] != null) ...[
              sum('Paid', r['paidPaise']),
              sum(
                'Balance due',
                (amount - r['paidPaise']).clamp(0, double.infinity),
              ),
            ],
          ],
        ),
        pw.SizedBox(height: 18),
        if (plan)
          section('NOTES', [
            taxInfo != null
                ? 'GST included. Reverse charge: No.'
                : 'Payment confirmation only. Not a GST tax invoice.',
            company['footer'],
          ]),
        if (taxInfo != null)
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: text('Authorised signatory', size: 9),
          ),
      ],
    ),
  );
  return doc.save();
}

extension InvoiceDownloads on StationState {
  Future<void> saveInvoice(
    RowData row, {
    bool plan = false,
    bool purchase = false,
  }) => guard(() async {
    final before = scope, source = page;
    if (!mayOpen(user, source)) return;
    RowData? snapshot;
    final r = {...row};
    if (plan) {
      if (source != 'Payments' ||
          user['role'] != 'owner' ||
          r['invoice'] == null ||
          r['status'] != 'paid')
        return;
      snapshot = await api(
        'saas/invoices/${Uri.encodeComponent(r["invoice"])}',
      );
    } else if (source == 'Sync') {
      if (!can('settle_bill') || r['method'] == '' || r['stage'] == 3) return;
      final lines = rows(r['lines']);
      final subtotal = lines.fold<int>(
        0,
        (sum, l) => sum + gross(l) - (l['inclusive'] == true ? tax(l) : 0),
      );
      final gst = lines.fold<int>(0, (sum, l) => sum + tax(l));
      r.addAll({
        'orderNumber': 'LOCAL-${r["time"]}',
        'date': DateTime.fromMillisecondsSinceEpoch(r['time'])
            .toUtc()
            .toIso8601String(),
        'status': 'Pending sync',
        'totalPaise': r['total'],
        'subtotalPaise': subtotal,
        'gstPaise': gst,
        'roundOffPaise': r['total'] - subtotal - gst - (r['deliveryChargePaise']??0),
        'items': [
          for (final l in lines) {...l, 'itemName': l['name']},
        ],
      });
    } else if (!purchase) {
      if (!can('settle_bill') || r['status'] == 'void') return;
      final items = await api('orders/${r["id"]}/items');
      r['items'] = items is List ? items : items['items'];
    }
    final bytes = await invoicePdf(r, snapshot: snapshot, purchase: purchase);
    if (!mounted || scope != before || page != source) return;
    final name = pdfName(
      plan
          ? (r['test'] == true ? 'TEST-Plan' : 'Plan')
          : purchase
          ? 'Purchase'
          : 'Bill',
      r['invoiceNumber'] ?? r['invoice'] ?? r['poNumber'] ?? r['orderNumber'],
    );
    final res = await call('export', {
      'name': name,
      'mime': 'application/pdf',
      'bytes': base64Encode(bytes),
    });
    if (res['saved'] == true) toast('Saved $name');
  });
  Widget paymentCard(RowData r) => block([
    heading('${r["plan"]} · ${money(r["amount"])}'),
    Text(
      '${pretty(r["cycle"])} · ${pretty(r["status"])}${r["recurring"] == true ? " · Auto-renewal" : ""}${r["test"] == true ? " · Test mode" : ""}',
    ),
    Text(invoiceDate(r['date'])),
    if (r['invoiceNumber'] != null) Text('Invoice ${r["invoiceNumber"]}'),
    if (r['payment'] != null) SelectableText(r['payment']),
    if (r['invoice'] != null && r['status'] == 'paid')
      action(
        r['invoiceNumber'] == null
            ? 'Download receipt PDF'
            : 'Download GST invoice PDF',
        () => saveInvoice(r, plan: true),
      ),
  ]);
}
