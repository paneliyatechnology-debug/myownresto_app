part of 'main.dart';

String recordTitle(RowData r, String fallback) =>
    '${r["entryNumber"] ?? r["poNumber"] ?? r["orderNumber"] ?? r["title"] ?? r["customerName"] ?? r["name"] ?? r["invoiceNumber"] ?? r["code"] ?? r["plan"] ?? r["displayName"] ?? fallback}';
bool showField(String k) => !RegExp(
  r'(^id$|Id$|token|password|secret|hash|^pin$|idempotency|privateKey|signature|base64|dataUrl)',
  caseSensitive: false,
).hasMatch(k);
String displayValue(String k, dynamic v) {
  if (v is bool) return v ? 'Yes' : 'No';
  if (v is num && (k.endsWith('Paise') || ['monthly', 'yearly'].contains(k)))
    return money(v);
  if (v is String && RegExp(r'^\d{4}-\d\d-\d\dT').hasMatch(v)) {
    final date = DateTime.tryParse(v)?.toLocal();
    if (date != null) return date.toString().substring(0, 16);
  }
  return '$v';
}

Iterable<MapEntry<String, String>> fieldsOf(Map r, [String prefix = '']) sync* {
  for (final e in r.entries) {
    final k = e.key.toString(), v = e.value;
    if (!showField(k) || v == null || v == '') continue;
    final label = '$prefix${pretty(k)}';
    if (v is Map) {
      yield* fieldsOf(v, '$label / ');
    } else if (v is List) {
      for (int i = 0; i < v.length; i++) {
        final entry = v[i];
        if (entry is Map) {
          yield* fieldsOf(entry, '$label ${i + 1} / ');
        } else {
          yield MapEntry('$label ${i + 1}', displayValue(k, entry));
        }
      }
    } else {
      yield MapEntry(label, displayValue(k, v));
    }
  }
}

List<Widget> details(RowData r) => [
  for (final e in fieldsOf(r))
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Builder(
        builder: (context) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                e.key,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                e.value,
                textAlign: TextAlign.end,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    ),
];

List<List<Object>> reportGrid(List<RowData> data) {
  if (data.isEmpty) return [];
  if (data.length == 1 &&
      data.first.containsKey('grossSalesPaise') &&
      data.first.containsKey('byPaymentMode'))
    return SalesSummary(data.first).exportRows();
  if (data.first['orderNumber'] != null &&
      data.first.containsKey('totalPaise')) {
    final sums = [0.0, 0.0, 0.0, 0.0];
    return [
      [
        'Order',
        'Date',
        'Type',
        'Status',
        'Mode',
        'GST INR',
        'Total INR',
        'Paid INR',
        'Due INR',
      ],
      for (final r in data)
        (() {
          final num total = r['totalPaise'] ?? 0, paid = r['paidPaise'] ?? 0;
          final amounts = [
            (r['gstPaise'] ?? 0) / 100,
            total / 100,
            paid / 100,
            r['status'] == 'void' ? 0.0 : (total - paid) / 100,
          ];
          if (r['status'] != 'void' && r['paymentMode'] != 'test') {
            for (int i = 0; i < 4; i++) {
              sums[i] += amounts[i];
            }
          }
          return <Object>[
            r['orderNumber'] ?? '',
            displayValue('createdAt', r['createdAt'] ?? ''),
            r['orderType'] ?? '',
            r['status'] ?? '',
            r['paymentMode'] ?? '',
            ...amounts,
          ];
        })(),
      ['Live totals', '', '', '', '', ...sums],
    ];
  }
  return [
    ['Record', 'Field', 'Value'],
    for (int i = 0; i < data.length; i++)
      for (final e in fieldsOf(data[i]))
        [recordTitle(data[i], '#${i + 1}'), e.key, e.value],
  ];
}

Future<List<int>> document(
  String title,
  List<List<Object>> grid,
  bool pdf,
) async {
  if (pdf) {
    final doc = pw.Document();
    final font = pw.Font.ttf(await rootBundle.load('assets/DejaVuSans.ttf'));
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        maxPages: 2000,
        theme: pw.ThemeData.withFont(base: font, bold: font),
        header: (_) => pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 8),
          child: pw.Text(
            'MyOwnResto   /   $title',
            style: const pw.TextStyle(fontSize: 17),
          ),
        ),
        footer: (c) => pw.Text('Page ${c.pageNumber} / ${c.pagesCount}'),
        build: (_) => [
          pw.TableHelper.fromTextArray(
            data: [
              for (final row in grid)
                [
                  for (final v in row)
                    v is double ? v.toStringAsFixed(2) : v.toString(),
                ],
            ],
            headerDecoration: const pw.BoxDecoration(color: PdfColors.teal900),
            headerStyle: const pw.TextStyle(
              color: PdfColors.white,
              fontSize: 9,
            ),
            cellStyle: const pw.TextStyle(fontSize: 9),
            oddRowDecoration: const pw.BoxDecoration(color: PdfColors.grey100),
            border: null,
          ),
        ],
      ),
    );
    return doc.save();
  }
  final book = xl.Excel.createExcel(), sheet = book['Sheet1'];
  for (int i = 0; i < grid.length; i++) {
    sheet.appendRow([
      for (final v in grid[i])
        v is num
            ? xl.DoubleCellValue(double.parse(v.toStringAsFixed(2)))
            : xl.TextCellValue(v.toString()),
    ]);
  }
  for (int j = 0; j < grid.first.length; j++) {
    sheet.setColumnWidth(j, grid.first.length == 3 ? 42 : 22);
    sheet
        .cell(xl.CellIndex.indexByColumnRow(columnIndex: j, rowIndex: 0))
        .cellStyle = xl.CellStyle(
      bold: true,
      backgroundColorHex: xl.ExcelColor.fromHexString('#FFE2EFE7'),
    );
  }
  sheet.setRowHeight(0, 24);
  return book.encode()!;
}

extension Analysis on StationState {
  List<RowData> filtered(List<RowData> data) => data.where((r) {
    if (page == 'Bookings')
      return selectedType == 'All' ||
          (selectedType == 'Waitlist') == (r['reservedAt'] == null);
    if (page == 'Online orders')
      return (selectedStatus == 'All' || deskStatus(r) == selectedStatus) &&
          (selectedType == 'All' || r['source'] == selectedType);

    if (selectedStatus != 'All' && r['status'] != selectedStatus ||
        selectedType != 'All' && r['orderType'] != selectedType)
      return false;
    if (range == null) return true;
    final d = DateTime.tryParse('${r["createdAt"] ?? r["date"]}')?.toLocal();
    return d != null &&
        !d.isBefore(range!.start) &&
        !DateUtils.dateOnly(d).isAfter(range!.end);
  }).toList();
  Future<void> download(
    String title,
    List<RowData> data,
    bool pdf,
  ) => guard(() async {
    final bytes = await document(title, reportGrid(data), pdf);
    final res = await call('export', {
      'bytes': base64Encode(bytes),
      'name':
          '$title-${DateTime.now().toString().split(" ").first}.${pdf ? "pdf" : "xlsx"}',
      'mime': pdf
          ? 'application/pdf'
          : 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    });
    if (res['saved'] == true) toast('File saved');
  });
  Widget reportBar(List<RowData> data) {
    final all = currentRows;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        decoration: BoxDecoration(
          color: panel,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: lineColor),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 16),
                      child: Text(
                        page == 'Reports'
                            ? 'Outlet · All time'
                            : '${data.length} ${data.length == 1 ? "record" : "records"}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  if (page != 'Orders' || can('view_reports'))
                    for (final pdf in [true, false])
                      IconButton(
                        tooltip: pdf ? 'Download PDF' : 'Download Excel',
                        onPressed: busy || data.isEmpty
                            ? null
                            : () => download(page, data, pdf),
                        icon: Icon(
                          pdf
                              ? Icons.picture_as_pdf_outlined
                              : Icons.table_chart_outlined,
                          color: pdf ? rust : jade,
                        ),
                      ),
                ],
              ),
              if (all.any(
                    (r) => r['status'] != null || r['orderType'] != null,
                  ) ||
                  all.every((r) => r['createdAt'] != null))
                ExpansionTile(
                  key: PageStorageKey(('filters', scope, page)),
                  title: Text(
                    [
                      if (selectedStatus != 'All') pretty(selectedStatus),
                      if (selectedType != 'All') pretty(selectedType),
                      if (range != null) 'Date range',
                      if (selectedStatus == 'All' &&
                          selectedType == 'All' &&
                          range == null)
                        'Filters',
                    ].join(' · '),
                  ),
                  leading: const Icon(Icons.tune_rounded),
                  childrenPadding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (final pair in [
                          ('status', selectedStatus),
                          ('orderType', selectedType),
                        ])
                          if (all.any((r) => r[pair.$1] != null))
                            action(
                              '${pretty(pair.$1)} · ${pair.$2}',
                              () async {
                                final v = await pick<String>(pretty(pair.$1), {
                                  'All': 'All',
                                  for (final r in all)
                                    if (r[pair.$1] != null)
                                      r[pair.$1].toString(): pretty(
                                        '${r[pair.$1]}',
                                      ),
                                });
                                if (v != null)
                                  change(() {
                                    if (pair.$1 == 'status') {
                                      selectedStatus = v;
                                    } else {
                                      selectedType = v;
                                    }
                                  });
                              },
                              light: true,
                              compact: true,
                            ),
                        if (all.every((r) => r['createdAt'] != null))
                          action(
                            range == null
                                ? 'Date range'
                                : '${range!.start.toString().split(" ").first} – ${range!.end.toString().split(" ").first}',
                            () async {
                              final value = await showDateRangePicker(
                                context: context,
                                firstDate: DateTime(2000),
                                lastDate: DateTime(2100),
                                initialDateRange: range,
                              );
                              if (value != null) change(() => range = value);
                            },
                            light: true,
                            compact: true,
                            icon: Icons.date_range_outlined,
                          ),
                        if (range != null)
                          action(
                            'Clear dates',
                            () => change(() => range = null),
                            light: true,
                            compact: true,
                          ),
                      ],
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
