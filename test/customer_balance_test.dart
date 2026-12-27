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
  test('فاتورة آجلة ٥٠٠ على عميل: رصيده ٥٠٠ مش صفر', () async {
    final repo = await freshRepo();
    final cid = await repo.saveCustomer(Customer(name: 'عميل تجربة', phone: '01000000001'));
    final item = await repo.saveItem(Item(name: 'منتج', sellPrice: 50000, buyPrice: 40000, stock: 10));
    final inv = await repo.createInvoice(InvoiceDraft(
      customerId: cid,
      customerName: 'عميل تجربة',
      paymentMethod: 'credit',
      lines: [InvoiceLine(itemId: item, name: 'منتج', qty: 1, unitPrice: 50000)],
    ));
    expect(inv.status, 'due');
    expect(inv.customerId, cid);
    expect(await repo.balance(cid), 50000);
  });

  test('دفعة جزئية ٢٠٠ من ٥٠٠: الباقي ٣٠٠ (مش ١٠٠)', () async {
    final repo = await freshRepo();
    final cid = await repo.saveCustomer(Customer(name: 'عميل تجربة', phone: '01000000001'));
    final item = await repo.saveItem(Item(name: 'منتج', sellPrice: 50000, buyPrice: 40000, stock: 10));
    await repo.createInvoice(InvoiceDraft(
      customerId: cid,
      customerName: 'عميل تجربة',
      paymentMethod: 'credit',
      lines: [InvoiceLine(itemId: item, name: 'منتج', qty: 1, unitPrice: 50000)],
    ));
    await repo.recordPayment(Payment(customerId: cid, amount: 20000));
    expect(await repo.balance(cid), 30000);
    await repo.recordPayment(Payment(customerId: cid, amount: 30000));
    expect(await repo.balance(cid), 0);
  });

  test('فاتورة بمعرّف عميل صفر تتسجل بدون عميل', () async {
    final repo = await freshRepo();
    final item = await repo.saveItem(Item(name: 'منتج', sellPrice: 10000, buyPrice: 8000, stock: 5));
    final inv = await repo.createInvoice(InvoiceDraft(
      customerId: 0,
      customerName: 'عميل تجربة',
      paymentMethod: 'credit',
      lines: [InvoiceLine(itemId: item, name: 'منتج', qty: 1, unitPrice: 10000)],
    ));
    expect(inv.customerId, isNull);
  });

  test('إصلاح الفواتير القديمة: ترجع لصاحبها بالاسم لو وحيد', () async {
    final repo = await freshRepo();
    final db = repo.db;
    final cid = await repo.saveCustomer(Customer(name: 'عميل تجربة'));
    final item = await repo.saveItem(Item(name: 'منتج', sellPrice: 10000, buyPrice: 8000, stock: 5));
    // فاتورة قديمة اتحفظت على عميل رقم صفر
    final inv = await repo.createInvoice(InvoiceDraft(
      customerName: 'عميل تجربة',
      paymentMethod: 'credit',
      lines: [InvoiceLine(itemId: item, name: 'منتج', qty: 1, unitPrice: 10000)],
    ));
    await db.update('invoices', {'customer_id': 0}, where: 'id = ?', whereArgs: [inv.id]);
    expect(await repo.balance(cid), 0);

    await Db.relinkOrphanInvoices(db);
    expect(await repo.balance(cid), inv.total);

    // عميل مكرر بنفس الاسم: ما نربطش عشوائي
    await repo.saveCustomer(Customer(name: 'عميل مكرر'));
    await repo.saveCustomer(Customer(name: 'عميل مكرر'));
    final inv2 = await repo.createInvoice(InvoiceDraft(
      customerName: 'عميل مكرر',
      paymentMethod: 'credit',
      lines: [InvoiceLine(itemId: item, name: 'منتج', qty: 1, unitPrice: 10000)],
    ));
    await db.update('invoices', {'customer_id': 0}, where: 'id = ?', whereArgs: [inv2.id]);
    await Db.relinkOrphanInvoices(db);
    final row = (await db.query('invoices', where: 'id = ?', whereArgs: [inv2.id])).first;
    expect(row['customer_id'], 0);
  });
}
