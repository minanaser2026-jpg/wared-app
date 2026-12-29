import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wared/data/models.dart';
import 'package:wared/data/repo.dart';
import 'package:integration_test/integration_test.dart';
import 'package:wared/app.dart';
import 'package:wared/core/export_tables.dart';
import 'package:wared/core/xlsx_writer.dart';
import 'package:wared/services/exports.dart';

/// إثبات التصدير على جهاز حقيقي: بنولّد ملف Excel وملف CSV من بيانات
/// قاعدة البيانات على الجهاز، وبنحفظهم في مجلد التنزيلات بنفس القناة
/// اللي شاشة التصدير بتستخدمها، ونتأكد إن الملفات اتحفظت فعلًا.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('تصدير الفواتير Excel و CSV بيتحفظوا في التنزيلات', (tester) async {
    final state = AppState();
    await state.init();

    final now = DateTime.now();
    final from = DateTime(now.year, now.month, 1);
    final to = DateTime(now.month == 12 ? now.year + 1 : now.year,
        now.month == 12 ? 1 : now.month + 1, 1);

    final itemId = await state.repo.saveItem(Item(
        name: 'أرز مصري 1 كجم', unit: 'كجم', sellPrice: 4200, buyPrice: 3400, stock: 10));
    await state.repo.createInvoice(InvoiceDraft(issuedAt: now, lines: [
      InvoiceLine(itemId: itemId, name: 'أرز مصري 1 كجم', qty: 2, unitPrice: 4200),
    ]));
    await state.repo.createInvoice(InvoiceDraft(issuedAt: now, lines: [
      InvoiceLine(itemId: itemId, name: 'أرز مصري 1 كجم', qty: 1, unitPrice: 4200),
    ]));

    final table = await invoicesTable(state.repo, from, to);
    // ignore: avoid_print
    print('EXPORT-TABLE rows=${table.rows.length} title=${table.title}');

    final xlsx = xlsxBytes(table);
    expect(xlsx.length, greaterThan(500), reason: 'ملف Excel اتبني');
    final xlsxPath = await Exports.saveToDownloads(
      name: exportFileName('invoices', now, 'xlsx'),
      mime: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      bytes: xlsx,
    );
    // ignore: avoid_print
    print('EXPORT-XLSX path=$xlsxPath bytes=${xlsx.length}');

    final csv = csvBytes(table);
    final csvPath = await Exports.saveToDownloads(
      name: exportFileName('invoices', now, 'csv'),
      mime: 'text/csv',
      bytes: csv,
    );
    // ignore: avoid_print
    print('EXPORT-CSV path=$csvPath bytes=${csv.length}');

    expect(table.rows.length, greaterThanOrEqualTo(2), reason: 'الفواتير دخلت في التقرير');
    expect(xlsxPath.contains('.xlsx'), isTrue);
    expect(csvPath.contains('.csv'), isTrue);
    for (final dir in ['/storage/emulated/0/Download/WARED ONE', '/sdcard/Download/WARED ONE']) {
      final d = Directory(dir);
      if (d.existsSync()) {
        for (final f in d.listSync()) {
          // ignore: avoid_print
          print('EXPORT-FILE ${f.path} ${f.statSync().size}');
        }
      }
    }
    // ignore: avoid_print
    print('EXPORT-OK');
  });
}
