import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wared/data/db.dart';
import 'package:wared/data/models.dart';
import 'package:wared/data/repo.dart';

Future<Repo> freshRepo({String country = 'eg'}) async {
  sqfliteFfiInit();
  final db = await Db.open(path: inMemoryDatabasePath, factory: databaseFactoryFfi);
  final store = await Repo.loadStore(db);
  store.name = 'بقالة النور';
  store.country = country;
  store.vatNumber = country == 'eg' ? '542678901' : '300000000000003';
  await db.update('stores', store.toMap(), where: 'id = ?', whereArgs: [store.id]);
  return Repo(db, store);
}

void main() {
  test('إصدار فاتورة: ترقيم متسلسل، ضريبة، خصم مخزون، رمز تحقق', () async {
    final repo = await freshRepo();
    final a = await repo.saveItem(
        Item(name: 'زيت عافية 1 لتر', sellPrice: 4800, buyPrice: 4000, stock: 20, lowStock: 3));
    final b = await repo.saveItem(
        Item(name: 'سكر 1 كجم', sellPrice: 3700, buyPrice: 3000, stock: 10, lowStock: 2));

    final inv = await repo.createInvoice(InvoiceDraft(lines: [
      InvoiceLine(itemId: a, name: 'زيت عافية 1 لتر', qty: 2, unitPrice: 4800),
      InvoiceLine(itemId: b, name: 'سكر 1 كجم', qty: 3, unitPrice: 3700),
    ]));

    expect(inv.seq, 1);
    expect(inv.total, 4800 * 2 + 3700 * 3);
    expect(inv.subtotal + inv.tax, inv.total);
    expect(inv.qr.isNotEmpty, true);
    expect(inv.status, 'paid');
    expect((await repo.item(a))!.stock, 18);
    final moves = await repo.moves(a);
    expect(moves.length, 1);
    expect(moves.first.delta, -2);
    expect(await repo.salesToday(), inv.total);
    expect(await repo.countToday(), 1);
  });

  test('السعودية 15%', () async {
    final repo = await freshRepo(country: 'sa');
    final id = await repo.saveItem(Item(name: 'ماء 600 مل', sellPrice: 115, buyPrice: 80, stock: 50));
    final inv = await repo.createInvoice(
        InvoiceDraft(lines: [InvoiceLine(itemId: id, name: 'ماء 600 مل', qty: 1, unitPrice: 115)]));
    expect(inv.taxRate, 0.15);
    expect(inv.subtotal, 100);
    expect(inv.tax, 15);
  });

  test('البيع الآجل والدفعة تخفض من أقدم فاتورة', () async {
    final repo = await freshRepo();
    final cid = await repo.saveCustomer(Customer(name: 'محمود عبد الله', phone: '01005551122'));
    final id = await repo.saveItem(Item(name: 'أرز 1 كجم', sellPrice: 3000, buyPrice: 2400, stock: 100));
    final inv = await repo.createInvoice(InvoiceDraft(
        customerId: cid,
        customerName: 'محمود عبد الله',
        paymentMethod: 'credit',
        lines: [InvoiceLine(itemId: id, name: 'أرز 1 كجم', qty: 10, unitPrice: 3000)]));
    expect(inv.status, 'due');
    expect(await repo.balance(cid), inv.total);
    await repo.recordPayment(Payment(customerId: cid, amount: inv.total));
    expect(await repo.balance(cid), 0);
    expect((await repo.invoice(inv.id))!.status, 'paid');
  });

  test('الإرجاع يعيد المخزون ويغيّر الحالة', () async {
    final repo = await freshRepo();
    final id = await repo.saveItem(Item(name: 'شاي 250 جم', sellPrice: 5500, buyPrice: 4500, stock: 5));
    final inv = await repo.createInvoice(InvoiceDraft(
        lines: [InvoiceLine(itemId: id, name: 'شاي 250 جم', qty: 2, unitPrice: 5500)]));
    expect((await repo.item(id))!.stock, 3);
    await repo.returnInvoice(inv.id, reason: 'صنف تالف');
    expect((await repo.item(id))!.stock, 5);
    expect((await repo.invoice(inv.id))!.status, 'returned');
    expect(await repo.salesToday(), 0);
  });

  test('المخزون المنخفض والنفاد', () async {
    final repo = await freshRepo();
    await repo.saveItem(Item(name: 'لبن', sellPrice: 1500, buyPrice: 1200, stock: 2, lowStock: 3));
    await repo.saveItem(Item(name: 'جبن', sellPrice: 6000, buyPrice: 5000, stock: 0, lowStock: 2));
    await repo.saveItem(Item(name: 'عسل', sellPrice: 12000, buyPrice: 9000, stock: 20, lowStock: 3));
    expect(await repo.lowStockCount(), 2);
    expect((await repo.items(filter: 'low')).first.name, 'لبن');
    expect((await repo.items(filter: 'out')).length, 1);
  });

  test('حذف الحساب يمسح كل البيانات', () async {
    final repo = await freshRepo();
    final id = await repo.saveItem(Item(name: 'سكر', sellPrice: 3700, buyPrice: 3000, stock: 4));
    await repo.saveCustomer(Customer(name: 'سارة'));
    await repo.createInvoice(
        InvoiceDraft(lines: [InvoiceLine(itemId: id, name: 'سكر', qty: 1, unitPrice: 3700)]));
    await repo.deleteAllData();
    expect(await repo.items(), isEmpty);
    expect(await repo.invoices(), isEmpty);
    expect(await repo.customers(), isEmpty);
  });
}
