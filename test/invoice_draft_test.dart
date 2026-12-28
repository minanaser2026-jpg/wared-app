import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wared/data/db.dart';
import 'package:wared/data/models.dart';
import 'package:wared/data/repo.dart';

Future<Repo> freshRepo() async {
  sqfliteFfiInit();
  final db = await Db.open(path: inMemoryDatabasePath, factory: databaseFactoryFfi);
  final store = await Repo.loadStore(db);
  store.name = 'بقالة النور';
  store.country = 'eg';
  store.vatNumber = '542678901';
  await db.update('stores', store.toMap(), where: 'id = ?', whereArgs: [store.id]);
  return Repo(db, store);
}

void main() {
  test('مسودة فاتورة: بتتحفظ وترجع بنفس الأصناف والخصم', () async {
    final repo = await freshRepo();
    final oil = await repo.saveItem(
        Item(name: 'زيت عافية 1 لتر', sellPrice: 4800, buyPrice: 4000, stock: 20, lowStock: 3));

    final id = await repo.saveInvoiceDraft(InvoiceDraft(
      lines: [
        InvoiceLine(itemId: oil, name: 'زيت عافية 1 لتر', qty: 3, unitPrice: 4800),
        InvoiceLine(itemId: 0, name: 'كيس بلاستيك', qty: 2, unitPrice: 100),
      ],
      customerName: 'محمود عبد الله',
      customerId: null,
      discount: 500,
      discountType: 'amount',
      discountValue: 5,
    ));

    final all = await repo.invoiceDrafts();
    expect(all.length, 1);
    final d = all.first;
    expect(d.id, id);
    expect(d.customerName, 'محمود عبد الله');
    expect(d.lines.length, 2);
    expect(d.lines.first.qty, 3);
    expect(d.lines.first.unitPrice, 4800);
    expect(d.lines.last.name, 'كيس بلاستيك');
    expect(d.discount, 500);
    expect(d.gross, 4800 * 3 + 100 * 2 - 500);

    // المسودة لوحدها مابتعملش فاتورة ولا بتنقص مخزون.
    expect((await repo.item(oil))!.stock, 20);
    expect((await repo.invoices()).length, 0);
  });

  test('تعديل مسودة موجودة: بتتحدث مش بتتكرر', () async {
    final repo = await freshRepo();
    final id = await repo.saveInvoiceDraft(InvoiceDraft(
      lines: [InvoiceLine(itemId: 0, name: 'صنف', qty: 1, unitPrice: 1000)],
    ));
    final id2 = await repo.saveInvoiceDraft(
      InvoiceDraft(
        lines: [InvoiceLine(itemId: 0, name: 'صنف', qty: 5, unitPrice: 1000)],
        customerName: 'عميل تاني',
      ),
      id: id,
    );
    expect(id2, id);
    final all = await repo.invoiceDrafts();
    expect(all.length, 1);
    expect(all.first.lines.first.qty, 5);
    expect(all.first.customerName, 'عميل تاني');
  });

  test('حذف المسودة: بتتشال من القايمة', () async {
    final repo = await freshRepo();
    final id = await repo.saveInvoiceDraft(InvoiceDraft(
      lines: [InvoiceLine(itemId: 0, name: 'صنف', qty: 1, unitPrice: 1000)],
    ));
    await repo.deleteInvoiceDraft(id);
    expect(await repo.invoiceDrafts(), isEmpty);
  });

  test('المسودة تتحول لفاتورة حقيقية وتتشال بعدها', () async {
    final repo = await freshRepo();
    final oil = await repo.saveItem(
        Item(name: 'زيت عافية 1 لتر', sellPrice: 4800, buyPrice: 4000, stock: 20, lowStock: 3));
    final id = await repo.saveInvoiceDraft(InvoiceDraft(
      lines: [InvoiceLine(itemId: oil, name: 'زيت عافية 1 لتر', qty: 2, unitPrice: 4800)],
    ));
    final d = (await repo.invoiceDrafts()).first;
    final inv = await repo.createInvoice(d.draft);
    await repo.deleteInvoiceDraft(id);

    expect(inv.total, 4800 * 2);
    expect((await repo.item(oil))!.stock, 18);
    expect(await repo.invoiceDrafts(), isEmpty);
  });

  test('مسودة بلا أصناف أو بصنف محذوف ماتكسرش', () async {
    final repo = await freshRepo();
    final id = await repo.saveInvoiceDraft(InvoiceDraft(lines: []));
    final d = (await repo.invoiceDrafts()).first;
    expect(d.lines, isEmpty);
    expect(d.gross, 0);
    await repo.deleteInvoiceDraft(id);

    // صنف اتشال من المخزن بعد ما المسودة اتكتبت: السطر بيفضل زي ما هو.
    final oil = await repo.saveItem(Item(name: 'زيت', sellPrice: 4800, buyPrice: 4000, stock: 5));
    await repo.saveInvoiceDraft(InvoiceDraft(
      lines: [InvoiceLine(itemId: oil, name: 'زيت', qty: 1, unitPrice: 4800)],
    ));
    final kept = (await repo.invoiceDrafts()).first;
    expect(kept.lines.single.name, 'زيت');
    expect(kept.gross, 4800);
  });

  test('ملاحظة على سطر الفاتورة: بتتحفظ مع السطر وترجع معه', () async {
    final repo = await freshRepo();
    final oil = await repo.saveItem(
        Item(name: 'زيت عافية 1 لتر', sellPrice: 4800, buyPrice: 4000, stock: 20, lowStock: 3));
    final inv = await repo.createInvoice(InvoiceDraft(lines: [
      InvoiceLine(itemId: oil, name: 'زيت عافية 1 لتر', qty: 1, unitPrice: 4800, note: 'بدون فاتورة'),
      InvoiceLine(itemId: oil, name: 'زيت عافية 1 لتر', qty: 2, unitPrice: 4800),
    ]));
    final lines = await repo.lines(inv.id);
    expect(lines.length, 2);
    expect(lines.first.note, 'بدون فاتورة');
    expect(lines.last.note, '');
  });
}
