typedef RowData = Map<String, dynamic>;
List<RowData> rows(dynamic value) =>
    value is List ? value.whereType<RowData>().toList() : [];
String stamp() => DateTime.now().microsecondsSinceEpoch.toString();
String pretty(String key) {
  final s = key
      .replaceAll('Paise', '')
      .replaceAllMapped(
        RegExp('[a-z0-9][A-Z]'),
        (m) => '${m[0]![0]} ${m[0]![1]}',
      )
      .replaceAll('_', ' ');
  return s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}
