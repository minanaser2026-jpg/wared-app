import 'package:flutter_test/flutter_test.dart';
import 'package:wared/core/import_items.dart';

void main() {
  test('تحليل ملف أصناف بترويسة وأعمدة كاملة', () {
    const text = '''الاسم, الوحدة, سعر البيع, سعر الشراء, الكمية, حد التنبيه, الباركود
زيت عافية 1 لتر, لتر, 48, 40, 24, 3, 6221031
سكر 1 كجم, كجم, 37.5, 30, 10, 2,''';
    final rows = parseItemsText(text);
    expect(rows.length, 2);
    expect(rows.every((e) => e.ok), true);
    expect(rows.first.name, 'زيت عافية 1 لتر');
    expect(rows.first.sell, 4800);
    expect(rows.first.buy, 4000);
    expect(rows.first.stock, 24);
    expect(rows.first.barcode, '6221031');
    expect(rows.last.sell, 3750);
  });

  test('صفوف بها أخطاء لا تُحفظ', () {
    const text = 'شاي, علبة, 0, 10, 5\nقهوة, علبة, 55, abc, 5\n, علبة, 10, 8, 1';
    final rows = parseItemsText(text);
    expect(rows.length, 3);
    expect(rows[0].ok, false);
    expect(rows[0].error!.contains('سعر البيع'), true);
    expect(rows[1].ok, false);
    expect(rows[2].ok, false);
  });

  test('يدعم الفاصلة المنقوطة والتاب', () {
    final semi = parseItemsText('أرز; كجم; 30; 25; 12; 2');
    expect(semi.single.ok, true);
    expect(semi.single.sell, 3000);
    final tab = parseItemsText('ملح\tكجم\t10\t8\t40\t5');
    expect(tab.single.name, 'ملح');
    expect(tab.single.buy, 800);
  });
}
