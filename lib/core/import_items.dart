/// تحليل ملف الأصناف النصي (CSV / TSV) — بلا أي مكتبة خارجية.
/// الأعمدة: الاسم, الوحدة, سعر البيع, سعر الشراء, الكمية, حد التنبيه, الباركود
/// كلهم اختياريون ما عدا الاسم وسعر البيع.
class ParsedItem {
  final int line;
  final String name;
  final String unit;
  final int sell;
  final int buy;
  final double stock;
  final double low;
  final String barcode;
  final String? error;

  const ParsedItem({
    required this.line,
    this.name = '',
    this.unit = 'قطعة',
    this.sell = 0,
    this.buy = 0,
    this.stock = 0,
    this.low = 0,
    this.barcode = '',
    this.error,
  });

  bool get ok => error == null;
}

List<ParsedItem> parseItemsText(String text) {
  final out = <ParsedItem>[];
  final lines = text.split(RegExp(r'\r?\n'));
  var n = 0;
  for (final raw in lines) {
    n++;
    final line = raw.trim();
    if (line.isEmpty) continue;
    final sep = line.contains('\t') ? '\t' : (line.contains(';') ? ';' : ',');
    final cells = line.split(sep).map((e) => e.trim()).toList();
    final isHeader = n == 1 &&
        (cells.first.contains('اسم') || cells.first.toLowerCase().contains('name'));
    if (isHeader) continue;
    String cell(int i) => i < cells.length ? cells[i] : '';
    final name = cell(0);
    if (name.isEmpty) {
      out.add(ParsedItem(line: n, error: 'الصف بدون اسم صنف'));
      continue;
    }
    final sell = _money(cell(2));
    if (sell == null || sell <= 0) {
      out.add(ParsedItem(line: n, name: name, error: 'سعر البيع غير صالح: «${cell(2)}»'));
      continue;
    }
    final buy = _money(cell(3));
    if (buy == null) {
      out.add(ParsedItem(line: n, name: name, error: 'سعر الشراء غير صالح: «${cell(3)}»'));
      continue;
    }
    out.add(ParsedItem(
      line: n,
      name: name,
      unit: cell(1).isEmpty ? 'قطعة' : cell(1),
      sell: sell,
      buy: buy,
      stock: double.tryParse(cell(4).replaceAll(',', '.')) ?? 0,
      low: double.tryParse(cell(5).replaceAll(',', '.')) ?? 0,
      barcode: cell(6),
    ));
  }
  return out;
}

int? _money(String s) {
  if (s.isEmpty) return 0;
  final cleaned = s.replaceAll(RegExp(r'[^\d.,-]'), '').replaceAll(',', '');
  final v = double.tryParse(cleaned);
  if (v == null) return null;
  return (v * 100).round();
}
