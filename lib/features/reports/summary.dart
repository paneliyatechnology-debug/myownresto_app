part of '../../main.dart';

const _salesMetrics = {
  'grossSalesPaise': 'Gross sales',
  'netProfitPaise': 'Net profit',
  'avgOrderValuePaise': 'Average bill',
  'totalDiscountPaise': 'Discounts',
  'totalExpensesPaise': 'Expenses',
  'totalGstPaise': 'Total GST',
  'totalCgstPaise': 'CGST',
  'totalSgstPaise': 'SGST',
};

/// The summary endpoint returns payment amounts in paise even though
/// the nested payment keys have no unit suffix.
class SalesSummary {
  SalesSummary(this.data);
  final RowData data;
  num? amount(String key) => data[key] as num?;
  String formatted(String key) =>
      amount(key) == null ? '—' : money(amount(key)!);
  Map<String, num> get payments => {
    for (final entry in (data['byPaymentMode'] as Map? ?? const {}).entries)
      if (entry.value is num)
        (entry.key == 'upi' ? 'UPI' : pretty(entry.key.toString())):
            entry.value as num,
  };

  List<List<Object>> exportRows() => [
    ['All time', 'Metric', 'Value'],
    for (final key in ['orderCount', 'voidCount'])
      ['Orders', key == 'orderCount' ? 'Settled' : 'Voided', data[key] ?? '—'],
    for (final e in _salesMetrics.entries)
      [
        'Sales (INR)',
        e.value,
        amount(e.key) == null ? '—' : amount(e.key)! / 100,
      ],
    for (final e in payments.entries) ['Payments (INR)', e.key, e.value / 100],
  ];
}

class SalesOverview extends StatelessWidget {
  const SalesOverview(
    this.summary, {
    super.key,
    this.activeTab = 'Overview',
    this.onTab,
    this.quickReports = const [],
  });
  final SalesSummary summary;
  final String activeTab;
  final ValueChanged<String>? onTab;
  final List<(String, IconData, VoidCallback)> quickReports;

  static const _tabs = <(String, IconData)>[
    ('Overview', Icons.space_dashboard_outlined),
    ('Sales', Icons.trending_up_rounded),
    ('GST & Tax', Icons.receipt_long_outlined),
    ('Payments', Icons.account_balance_wallet_outlined),
  ];

  static const _modeColors = <String, Color>{
    'Cash': jade,
    'UPI': Color(0xffb28a24),
    'Card': Color(0xff43739a),
  };

  Color _colorFor(String mode) => _modeColors[mode] ?? rust;

  Widget _kpi({
    required BuildContext context,
    required String label,
    required String value,
    required IconData icon,
    String? sub,
    bool primary = false,
    bool soft = false,
  }) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = primary
        ? ink
        : soft
        ? (dark ? darkSurfaceAlt : mint)
        : (dark ? darkSurface : surface);
    final fg = primary ? Colors.white : (dark ? darkText : ink);
    final labelColor = primary ? apricot : (dark ? darkMuted : muted);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: primary
            ? (dark ? Border.all(color: jade.withAlpha(110)) : null)
            : soft
            ? (dark ? Border.all(color: darkEdge) : null)
            : Border.all(color: dark ? darkEdge : edge),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: labelColor,
                  ),
                ),
              ),
              Icon(icon, size: 16, color: primary || dark ? apricot : jade),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
          ),
          if (sub != null) ...[
            const SizedBox(height: 3),
            Text(
              sub,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: primary ? Colors.white70 : (dark ? darkMuted : muted),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _section(
    BuildContext context,
    String title,
    List<Widget> content, {
    String? trailing,
  }) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: dark ? darkSurface : surface,
        border: Border.all(color: dark ? darkEdge : edge),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: dark ? darkText : soot,
                  ),
                ),
              ),
              if (trailing != null)
                Text(
                  trailing,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: dark ? apricot : jade,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ...content,
        ],
      ),
    );
  }

  Widget _pair(
    BuildContext context,
    String title,
    String value, {
    Color? dot,
    String? share,
  }) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          if (dot != null) ...[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: 7),
          ],
          Expanded(
            child: Text(
              title,
              style: TextStyle(color: dark ? darkMuted : muted),
            ),
          ),
          if (share != null) ...[
            Text(
              share,
              style: TextStyle(
                color: dark ? darkMuted : muted,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: dark ? darkText : soot,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final payments = summary.payments;
    final collected = payments.values.fold<num>(0, (sum, value) => sum + value);
    final settled = summary.data['orderCount'] ?? 0;
    final voided = summary.data['voidCount'] ?? 0;

    final kpis = [
      _kpi(
        context: context,
        label: 'Gross sales',
        value: summary.formatted('grossSalesPaise'),
        icon: Icons.trending_up_rounded,
        sub: '$settled settled orders',
        primary: true,
      ),
      _kpi(
        context: context,
        label: 'Net profit',
        value: summary.formatted('netProfitPaise'),
        icon: Icons.account_balance_wallet_outlined,
        sub: 'After GST & expenses',
        soft: true,
      ),
      _kpi(
        context: context,
        label: 'Orders',
        value: '$settled',
        icon: Icons.receipt_long_outlined,
        sub: '$voided voided',
      ),
      _kpi(
        context: context,
        label: 'Average bill',
        value: summary.formatted('avgOrderValuePaise'),
        icon: Icons.analytics_outlined,
        sub: 'GST ${summary.formatted('totalGstPaise')}',
      ),
    ];

    final subHeaderStyle = TextStyle(
      fontSize: 10.5,
      fontWeight: FontWeight.w800,
      letterSpacing: 1.1,
      color: dark ? darkMuted : muted,
    );

    final breakdown = _section(context, 'Sales breakdown', [
      Text('ORDERS & AVERAGES', style: subHeaderStyle),
      _pair(context, 'Settled orders', '${summary.data["orderCount"] ?? "—"}'),
      _pair(context, 'Voided orders', '${summary.data["voidCount"] ?? "—"}'),
      _pair(context, 'Average bill', summary.formatted('avgOrderValuePaise')),
      const Divider(),
      Text('TAXES & DEDUCTIONS', style: subHeaderStyle),
      for (final key in [
        'totalGstPaise',
        'totalCgstPaise',
        'totalSgstPaise',
        'totalDiscountPaise',
        'totalExpensesPaise',
      ])
        _pair(context, _salesMetrics[key]!, summary.formatted(key)),
    ]);

    final activePayments = payments.entries.where((e) => e.value > 0).toList();
    final mix = _section(
      context,
      'Payment mix',
      [
        if (collected > 0 && activePayments.isNotEmpty) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 10,
              child: Row(
                children: [
                  for (final e in activePayments)
                    Expanded(
                      flex: (e.value.round()).clamp(1, 1 << 30),
                      child: ColoredBox(color: _colorFor(e.key)),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (payments.isEmpty) const Text('No payments recorded'),
        for (final e in payments.entries) ...[
          _pair(
            context,
            e.key,
            money(e.value),
            dot: _colorFor(e.key),
            share: collected > 0
                ? '${((e.value / collected) * 100).toStringAsFixed(1)}%'
                : '0.0%',
          ),
          LinearProgressIndicator(
            value: collected > 0 ? (e.value / collected).clamp(0.0, 1.0) : 0,
            minHeight: 6,
            borderRadius: BorderRadius.circular(6),
            color: _colorFor(e.key),
            backgroundColor: dark ? darkSurfaceAlt : sidePaper,
          ),
          const SizedBox(height: 6),
        ],
        const Divider(),
        _pair(context, 'Net collected', money(collected)),
        Text(
          'Payments after refunds',
          style: TextStyle(color: dark ? darkMuted : muted, fontSize: 11),
        ),
      ],
      trailing: money(collected),
    );

    final tabBar = onTab == null
        ? const SizedBox.shrink()
        : SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                for (final t in _tabs)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      avatar: Icon(
                        t.$2,
                        size: 16,
                        color: activeTab == t.$1
                            ? (dark ? night : apricot)
                            : (dark ? darkMuted : ink),
                      ),
                      label: Text(t.$1),
                      selected: activeTab == t.$1,
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      selectedColor: dark ? apricot : ink,
                      backgroundColor: dark ? darkSurface : surface,
                      labelStyle: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: activeTab == t.$1
                            ? (dark ? night : Colors.white)
                            : (dark ? darkText : soot),
                      ),
                      onSelected: (_) => onTab!(t.$1),
                    ),
                  ),
              ],
            ),
          );

    final quickStrip = quickReports.isEmpty
        ? const SizedBox.shrink()
        : Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: dark ? darkSurface : surface,
              border: Border.all(color: dark ? darkEdge : edge),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('DETAILED REPORTS', style: subHeaderStyle),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final q in quickReports)
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        avatar: Icon(
                          q.$2,
                          size: 16,
                          color: dark ? apricot : ink,
                        ),
                        label: Text(
                          q.$1,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: dark ? darkText : ink,
                          ),
                        ),
                        backgroundColor: dark ? darkSurfaceAlt : sidePaper,
                        onPressed: q.$3,
                      ),
                  ],
                ),
              ],
            ),
          );

    final num settledNum = (settled is num) ? settled : 0;
    final num voidedNum = (voided is num) ? voided : 0;
    final totalOrders = settledNum + voidedNum;
    final grossNum = summary.amount('grossSalesPaise') ?? 0;
    final profitNum = summary.amount('netProfitPaise') ?? 0;
    final gstNum = summary.amount('totalGstPaise') ?? 0;
    final cgstNum = summary.amount('totalCgstPaise') ?? 0;
    final sgstNum = summary.amount('totalSgstPaise') ?? 0;
    final discountNum = summary.amount('totalDiscountPaise') ?? 0;
    final expenseNum = summary.amount('totalExpensesPaise') ?? 0;
    final marginPct = grossNum > 0
        ? '${((profitNum / grossNum) * 100).toStringAsFixed(1)}%'
        : '—';
    final voidRate = totalOrders > 0
        ? '${((voidedNum / totalOrders) * 100).toStringAsFixed(1)}%'
        : '0.0%';

    return LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
        final fourCol = box.maxWidth >= 560 * scale;
        final twoColKpi = box.maxWidth >= 284 * scale;
        final wideSplit = box.maxWidth >= 640 * scale;

        Widget rowPair(Widget first, Widget second) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: first),
            const SizedBox(width: 10),
            Expanded(child: second),
          ],
        );

        final kpiGrid = fourCol
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (int i = 0; i < kpis.length; i++) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(child: kpis[i]),
                  ],
                ],
              )
            : twoColKpi
            ? Column(
                children: [
                  rowPair(kpis[0], kpis[1]),
                  const SizedBox(height: 10),
                  rowPair(kpis[2], kpis[3]),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (int i = 0; i < kpis.length; i++) ...[
                    if (i > 0) const SizedBox(height: 8),
                    kpis[i],
                  ],
                ],
              );

        Widget body;
        if (activeTab == 'Sales') {
          final orderHealth = _section(context, 'Order activity', [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 10,
                child: Row(
                  children: [
                    if (settledNum > 0)
                      Expanded(
                        flex: settledNum.round().clamp(1, 1 << 30),
                        child: const ColoredBox(color: jade),
                      ),
                    if (voidedNum > 0)
                      Expanded(
                        flex: voidedNum.round().clamp(1, 1 << 30),
                        child: const ColoredBox(color: rust),
                      ),
                    if (totalOrders == 0)
                      Expanded(
                        child: ColoredBox(
                          color: dark ? darkSurfaceAlt : sidePaper,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            _pair(context, 'Settled orders', '$settled', dot: jade),
            _pair(
              context,
              'Voided orders',
              '$voided',
              dot: rust,
              share: voidRate,
            ),
            const Divider(),
            _pair(
              context,
              'Average bill',
              summary.formatted('avgOrderValuePaise'),
            ),
            _pair(context, 'Profit margin', marginPct),
          ]);
          final revSection = _section(context, 'Revenue & deductions', [
            _pair(
              context,
              'Gross sales',
              summary.formatted('grossSalesPaise'),
            ),
            _pair(context, 'Discounts', money(discountNum)),
            _pair(context, 'Expenses', money(expenseNum)),
            const Divider(),
            _pair(context, 'Net profit', money(profitNum)),
          ]);
          body = wideSplit
              ? rowPair(orderHealth, revSection)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    orderHealth,
                    const SizedBox(height: 10),
                    revSection,
                  ],
                );
        } else if (activeTab == 'GST & Tax') {
          final gstSplit = _section(
            context,
            'GST breakdown',
            [
              if (gstNum > 0) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: SizedBox(
                    height: 10,
                    child: Row(
                      children: [
                        if (cgstNum > 0)
                          Expanded(
                            flex: cgstNum.round().clamp(1, 1 << 30),
                            child: ColoredBox(color: dark ? apricot : ink),
                          ),
                        if (sgstNum > 0)
                          Expanded(
                            flex: sgstNum.round().clamp(1, 1 << 30),
                            child: const ColoredBox(color: jade),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              _pair(context, 'CGST', money(cgstNum), dot: dark ? apricot : ink),
              _pair(context, 'SGST', money(sgstNum), dot: jade),
              const Divider(),
              _pair(context, 'Total GST', money(gstNum)),
              _pair(
                context,
                'Est. taxable sales',
                money((grossNum - gstNum).clamp(0, grossNum)),
              ),
            ],
            trailing: money(gstNum),
          );
          final taxSummary = _section(context, 'Margins & expenses', [
            _pair(
              context,
              'Gross sales',
              summary.formatted('grossSalesPaise'),
            ),
            _pair(context, 'Total GST', money(gstNum)),
            _pair(context, 'Total expenses', money(expenseNum)),
            _pair(context, 'Discounts given', money(discountNum)),
            const Divider(),
            _pair(context, 'Net profit', money(profitNum), share: marginPct),
          ]);
          body = wideSplit
              ? rowPair(gstSplit, taxSummary)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    gstSplit,
                    const SizedBox(height: 10),
                    taxSummary,
                  ],
                );
        } else if (activeTab == 'Payments') {
          body = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _kpi(
                context: context,
                label: 'Net collected',
                value: money(collected),
                icon: Icons.account_balance_wallet_outlined,
                sub: 'Payments recorded across ${payments.length} modes',
                primary: true,
              ),
              const SizedBox(height: 10),
              mix,
            ],
          );
        } else {
          body = wideSplit
              ? rowPair(mix, breakdown)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    mix,
                    const SizedBox(height: 10),
                    breakdown,
                  ],
                );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            tabBar,
            if (activeTab != 'Payments') ...[
              kpiGrid,
              const SizedBox(height: 12),
            ],
            body,
            quickStrip,
          ],
        );
      },
    );
  }
}
