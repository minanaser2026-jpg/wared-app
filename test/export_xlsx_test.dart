import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wared/core/export_tables.dart';
import 'package:wared/core/xlsx_writer.dart';

/// بنتأكد إن ملف Excel اللي بنصدّره ملف حقيقي وأن البيانات جواه فعلاً،
/// وإن ملف CSV بيفتح بالعربي صح.
void main() {
  const table = ExportTable(
    title: 'الفواتير',
    subtitle: 'من 2026-12-01 إلى 2026-12-29',
    headers: ['رقم الفاتورة', 'العميل', 'الإجمالي'],
    rows: [
      ['1', 'محمود عبد الله', '125.00'],
      ['2', 'سارة إبراهيم', '80.50'],
    ],
    summary: ['عدد الفواتير: 2', 'إجمالي المبيعات: 205.50'],
  );

  test('ملف Excel حقيقي: بيتفتح كأرشيف وفيه البيانات', () {
    final bytes = xlsxBytes(table);
    expect(bytes.length, greaterThan(1000));

    final archive = ZipDecoder().decodeBytes(bytes);
    final names = archive.files.map((f) => f.name).toList();
    expect(names.any((n) => n.contains('xl/workbook.xml')), isTrue);
    expect(names.any((n) => n.contains('worksheets/sheet1.xml')), isTrue);

    // النصوص بتتخزن في sharedStrings في الغالب، وبنجمع كل المحتوى وندوّر فيه.
    final all = StringBuffer();
    for (final f in archive.files) {
      if (!f.isFile) continue;
      try {
        final raw = f.content as dynamic;
        all.write(utf8.decode(List<int>.from(raw as Iterable), allowMalformed: true));
      } catch (_) {
        // ملفات ثنائية مش نصية — مش محتاجينها في الفحص
      }
    }
    final content = all.toString();
    expect(content.contains('محمود عبد الله'), isTrue,
        reason: 'اسم العميل لازم يكون جوه الملف');
    expect(content.contains('سارة إبراهيم'), isTrue);
    expect(content.contains('125.00'), isTrue);
  });

  test('ملف CSV بيفتح بالعربي: BOM في الأول وكل صف في سطر', () {
    final bytes = csvBytes(table);
    expect(bytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
    final text = utf8.decode(bytes.sublist(3));
    expect(text.contains('محمود عبد الله'), isTrue);
    expect(text.split('\n').where((l) => l.contains('سارة إبراهيم')).length, 1);
  });

  test('الخلايا اللي بتبدأ برموز المعادلات بتتحول لنص عادي', () {
    expect(safeCell('=SUM(A1)'), "'=SUM(A1)");
    expect(safeCell('+5'), "'+5");
    expect(safeCell('عادي'), 'عادي');
  });

  test('اسم الملف من غير مسافات ولا رموز', () {
    final name = exportFileName('invoices', DateTime(2026, 12, 29), 'xlsx');
    expect(name, 'wared-invoices-20261229.xlsx');
  });

  test('الجدول الفاضي بيطلع ملف صالح برضه', () {
    const empty = ExportTable(title: 'العملاء', headers: ['العميل', 'الهاتف'], rows: []);
    final bytes = xlsxBytes(empty);
    expect(bytes.length, greaterThan(500));
    expect(ZipDecoder().decodeBytes(bytes).files.isNotEmpty, isTrue);
  });
}
