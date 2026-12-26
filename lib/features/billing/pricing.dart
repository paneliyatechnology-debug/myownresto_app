import '../../core/data.dart';

String money(num p) => '₹${(p / 100).toStringAsFixed(2)}';
int price(RowData i) => i['discountedPricePaise'] ?? i['basePricePaise'] ?? 0;
int gross(RowData l) => l['unitPricePaise'] * l['quantity'];

int _lineTax(RowData line, int amount) {
  final rate = line['rate'] as num;
  return (amount * rate / (line['inclusive'] ? 100 + rate : 100)).round();
}

int tax(RowData line) => _lineTax(line, gross(line));

/// Amounts are in paise. Round GST per line, then the payable bill once
/// to the nearest rupee, matching the Android offline validator.
final class BillTotals {
  const BillTotals._(
    this.subtotal,
    this.gst,
    this.charge,
    this.discount,
    this.service,
  );
  final int discount, service;
  final int charge;
  final int subtotal;
  final int gst;
  int get payable =>
      ((subtotal - discount + gst + charge + service + 50) ~/ 100) * 100;
  int get rounding => payable - subtotal + discount - gst - charge - service;

  factory BillTotals.from(
    Iterable<RowData> lines, {
    int charge = 0,
    int discount = 0,
    int serviceRate = 0,
  }) {
    if (charge < 0) throw ArgumentError.value(charge);
    int subtotal = 0, gst = 0;
    final items = lines.toList();
    final base = items.fold<int>(0, (sum, l) => sum + gross(l));
    final applied = discount.clamp(0, base).toInt();
    var left = applied;
    for (final (index, line) in items.indexed) {
      final full = gross(line);
      final share = left == 0
          ? 0
          : (index == items.length - 1 ? left : (applied * full / base).round())
                .clamp(0, left)
                .clamp(0, full)
                .toInt();
      left -= share;
      final amount = full - share;
      final duty = _lineTax(line, amount);
      subtotal += line['inclusive'] ? amount - duty : amount;
      gst += duty;
    }
    return BillTotals._(
      subtotal + applied,
      gst,
      charge,
      applied,
      ((base - applied) * serviceRate / 100).round(),
    );
  }
}

int total(Iterable<RowData> lines) => BillTotals.from(lines).payable;
int paise(String? text) {
  if (text == null || !RegExp(r'^\d{1,7}(\.\d{1,2})?$').hasMatch(text))
    throw const FormatException('Enter rupees with up to two decimal places');
  return (double.parse(text) * 100).round();
}

num quantity(String? value) {
  final n = num.tryParse(value ?? '');
  if (n == null || !n.isFinite || n <= 0 || n > 10000000)
    throw const FormatException('Enter a positive quantity');
  return n;
}

// Outlet settings can restrict a dish, but cannot undo a menu-wide disable.
bool dishEnabled(RowData item) =>
    item['isAvailable'] != false &&
    item['outletOverride']?['isAvailable'] != false;

bool sellable(RowData item, String mode) =>
    dishEnabled(item) &&
    item[mode == 'dine_in' ? 'dineInAvailable' : 'takeawayAvailable'] != false;

RowData effectiveDish(RowData item, DateTime now) {
  final override = item['outletOverride'];
  final rules = rows(item['happyHourRules']);
  if (override == null && rules.isEmpty) return item;
  final result = <String, dynamic>{
    ...item,
    if (override != null) ...{
      'isAvailable': dishEnabled(item),
      if (override['pricePaise'] != null) ...{
        'basePricePaise': override['pricePaise'],
        'discountedPricePaise': null,
      },
    },
  };
  final time =
      '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
  for (final rule in rules) {
    final from = rule['startTime'].toString(), to = rule['endTime'].toString();
    final overnight = from.compareTo(to) > 0,
        early = time.compareTo(to) < 0,
        started = time.compareTo(from) >= 0;
    final day = overnight && early ? (now.weekday + 5) % 7 + 1 : now.weekday;
    if (rule['isActive'] == true &&
        rule['daysOfWeek'].toString().split(',').contains('$day') &&
        (overnight ? started || early : started && early)) {
      result['discountedPricePaise'] = rule['promoPricePaise'];
      break;
    }
  }
  return result;
}

String rupees(dynamic p) => p == null ? '' : (p / 100).toStringAsFixed(2);
