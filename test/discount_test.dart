import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wared/core/tax.dart';
import 'package:wared/data/db.dart';
import 'package:wared/data/models.dart';
import 'package:wared/data/repo.dart';

Future<Repo> repo() async {
  sqfliteFfiInit();
  final db = await Db.open(path: ':memory:', factory: databaseFactoryFfi);
  final store = await Repo.loadStore(db);
  return Repo(db, store);
}

InvoiceLine line(int price, double qty) =>
    InvoiceLine(itemId: 1, name: 'Rice', qty: qty, unitPrice: price);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('خصم مبلغ ثابت: بينزل من الإجمالي والضريبة بتتحسب بعد الخصم', () async {
    final r = await repo();
    final inv = await r.createInvoice(InvoiceDraft(
      lines: [line(10000, 2)], // 200.00 شامل الضريبة 14%
      discount: 2000, // 20.00
      discountType: 'amount',
      discountValue: 20,
    ));
    expect(inv.discount, 2000);
    expect(inv.total, 18000, reason: 'الإجمالي بعد الخصم');
    final expected = TaxEngine.compute(grossMinor: 18000, rate: 0.14, inclusive: true);
    expect(inv.subtotal, expected.subtotalMinor);
    expect(inv.tax, expected.taxMinor);
    expect(inv.total, inv.subtotal + inv.tax);
  });

  test('خصم نسبة: بيتحسب من الإجمالي قبل الخصم', () async {
    final r = await repo();
    final gross = 20000;
    final pct = 10.0;
    final discount = (gross * pct / 100).round();
    final inv = await r.createInvoice(InvoiceDraft(
      lines: [line(10000, 2)],
      discount: discount,
      discountType: 'percent',
      discountValue: pct,
    ));
    expect(inv.discount, 2000);
    expect(inv.discountType, 'percent');
    expect(inv.discountValue, 10);
    expect(inv.total, 18000);
  });

  test('بدون خصم: الأرقام زي ما هي', () async {
    final r = await repo();
    final inv = await r.createInvoice(InvoiceDraft(lines: [line(5000, 1)]));
    expect(inv.discount, 0);
    expect(inv.total, 5000);
  });

  test('الخصم محفوظ في القاعدة وبيرجع مع الفاتورة', () async {
    final r = await repo();
    final created = await r.createInvoice(InvoiceDraft(
      lines: [line(10000, 1)],
      discount: 1000,
      discountType: 'amount',
      discountValue: 10,
    ));
    final loaded = await r.invoice(created.id);
    expect(loaded!.discount, 1000);
    expect(loaded.discountType, 'amount');
    expect(loaded.discountValue, 10);
  });
}
