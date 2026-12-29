import 'dart:convert';
import 'dart:typed_data';

import '../data/repo.dart';
import 'format.dart';

/// جدول جاهز للتصدير: عنوان، وعناوين أعمدة، وصفوف، وملخص تحت الجدول.
/// نفس الشكل بيستخدم في Excel وفي PDF، عشان الرقم يطلع واحد في الاتنين.
class ExportTable {
  final String title;
  final String subtitle;
  final List<String> headers;
  final List<List<String>> rows;
  final List<String> summary;

  const ExportTable({
    required this.title,
    this.subtitle = '',
    required this.headers,
    required this.rows,
    this.summary = const [],
  });

  bool get isEmpty => rows.isEmpty;
}

String _d(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// الفواتير في فترة.
Future<ExportTable> invoicesTable(Repo r, DateTime from, DateTime to) async {
  final list = await r.invoicesBetween(from, to);
  var total = 0;
  var paid = 0;
  final rows = <List<String>>[];
  for (final i in list) {
    total += i.total;
    paid += i.paid;
    rows.add([
      i.number,
      _d(i.issuedAt),
      i.customerName.isEmpty ? 'عميل نقدي' : i.customerName,
      moneyMinor(i.total),
      moneyMinor(i.paid),
      moneyMinor(i.total - i.paid),
      i.status == 'returned'
          ? 'مرتجعة'
          : (i.status == 'due' ? 'آجلة' : 'مسددة'),
    ]);
  }
  return ExportTable(
    title: 'الفواتير',
    subtitle: 'من ${_d(from)} إلى ${_d(to)}',
    headers: const ['رقم الفاتورة', 'التاريخ', 'العميل', 'الإجمالي', 'المدفوع', 'المتبقي', 'الحالة'],
    rows: rows,
    summary: [
      'عدد الفواتير: ${list.length}',
      'إجمالي المبيعات: ${moneyMinor(total)}',
      'المحصّل: ${moneyMinor(paid)}',
      'المتبقي: ${moneyMinor(total - paid)}',
    ],
  );
}

/// العملاء وأرصدتهم.
Future<ExportTable> customersTable(Repo r) async {
  final list = await r.customers();
  final rows = <List<String>>[];
  var total = 0;
  for (final c in list) {
    final b = await r.balance(c.id);
    total += b;
    rows.add([c.name, c.phone, moneyMinor(b)]);
  }
  return ExportTable(
    title: 'العملاء',
    subtitle: 'أرصدة العملاء الحالية',
    headers: const ['العميل', 'الهاتف', 'المتبقي عليه'],
    rows: rows,
    summary: ['عدد العملاء: ${list.length}', 'إجمالي المستحق: ${moneyMinor(total)}'],
  );
}

/// الموردين وأرصدتهم.
Future<ExportTable> suppliersTable(Repo r) async {
  final list = await r.suppliers();
  final balances = await r.supplierBalances();
  final rows = <List<String>>[];
  var total = 0;
  for (final s in list) {
    final b = balances[s.id] ?? 0;
    total += b;
    rows.add([s.name, s.phone, moneyMinor(b)]);
  }
  return ExportTable(
    title: 'الموردين',
    subtitle: 'أرصدة الموردين الحالية',
    headers: const ['المورد', 'الهاتف', 'المستحق له'],
    rows: rows,
    summary: ['عدد الموردين: ${list.length}', 'إجمالي المستحق لهم: ${moneyMinor(total)}'],
  );
}

/// الأصناف والمخزون وقيمته.
Future<ExportTable> stockTable(Repo r) async {
  final list = await r.items();
  var buyValue = 0;
  var sellValue = 0;
  final rows = <List<String>>[];
  for (final it in list) {
    buyValue += (it.buyPrice * it.stock).round();
    sellValue += (it.sellPrice * it.stock).round();
    rows.add([
      it.name,
      it.unit,
      qty(it.stock),
      moneyMinor(it.buyPrice),
      moneyMinor(it.sellPrice),
      moneyMinor((it.buyPrice * it.stock).round()),
      it.stock <= 0 ? 'خلص' : (it.stock <= it.lowStock ? 'قرب يخلص' : 'متوفر'),
    ]);
  }
  return ExportTable(
    title: 'الأصناف والمخزون',
    subtitle: 'الكميات وقيمة المخزون',
    headers: const ['الصنف', 'الوحدة', 'الكمية', 'سعر الشراء', 'سعر البيع', 'قيمة المخزون', 'الحالة'],
    rows: rows,
    summary: [
      'عدد الأصناف: ${list.length}',
      'قيمة المخزون بسعر الشراء: ${moneyMinor(buyValue)}',
      'قيمته بسعر البيع: ${moneyMinor(sellValue)}',
    ],
  );
}

/// الأرباح والهامش في فترة.
Future<ExportTable> profitTable(Repo r, DateTime from, DateTime to) async {
  final sales = await r.rangeSales(from, to);
  final profit = await r.rangeProfit(from, to);
  final tax = await r.taxForPeriod(from, to);
  final cost = sales - profit;
  final margin = sales == 0 ? 0.0 : (profit * 100 / sales);
  final top = await r.topItems(from, to, limit: 20);
  final rows = <List<String>>[
    for (final t in top)
      [
        (t['name'] ?? '') as String,
        qty(((t['qty'] ?? 0) as num).toDouble()),
        moneyMinor(((t['amount'] ?? 0) as num).toInt()),
      ],
  ];
  return ExportTable(
    title: 'الأرباح والهامش',
    subtitle: 'من ${_d(from)} إلى ${_d(to)}',
    headers: const ['الصنف', 'الكمية المباعة', 'قيمة البيع'],
    rows: rows,
    summary: [
      'المبيعات: ${moneyMinor(sales)}',
      'تكلفة البضاعة: ${moneyMinor(cost)}',
      'الربح: ${moneyMinor(profit)}',
      'نسبة الهامش: ${margin.toStringAsFixed(1)}٪',
      'الضريبة: ${moneyMinor(tax)}',
    ],
  );
}

/// اسم الملف: بادئة + تاريخ، من غير مسافات ولا رموز تتعب في التنزيلات.
String exportFileName(String prefix, DateTime now, String ext) =>
    'wared-$prefix-${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}.$ext';

/// حماية من صيغة CSV: أي خلية تبدأ بـ = أو + أو - أو @ بتتحول لنص عادي
/// عشان ما تتحولش لمعادلة لما تفتح في Excel.
String safeCell(String v) {
  if (v.isEmpty) return v;
  const risky = ['=', '+', '-', '@'];
  return risky.contains(v[0]) ? "'$v" : v;
}

/// CSV بترميز UTF-8 مع BOM — Excel بيفتح العربي صح بيه.
Uint8List csvBytes(ExportTable t) {
  final b = StringBuffer();
  b.writeln(t.title);
  if (t.subtitle.isNotEmpty) b.writeln(t.subtitle);
  b.writeln();
  b.writeln(t.headers.map(_csv).join(','));
  for (final r in t.rows) {
    b.writeln(r.map((c) => _csv(safeCell(c))).join(','));
  }
  if (t.summary.isNotEmpty) {
    b.writeln();
    for (final s in t.summary) {
      b.writeln(_csv(s));
    }
  }
  final body = b.toString();
  return Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(body)]);
}

String _csv(String v) {
  final needs = v.contains(',') || v.contains('"') || v.contains('\n');
  final escaped = v.replaceAll('"', '""');
  return needs ? '"$escaped"' : escaped;
}
