import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wared/data/db.dart';
import 'package:wared/data/models.dart';
import 'package:wared/data/repo.dart';
import 'package:wared/data/reports_repo.dart';

Future<Repo> fresh() async {
  sqfliteFfiInit();
  final db = await Db.open(path: inMemoryDatabasePath, factory: databaseFactoryFfi);
  final s = await Repo.loadStore(db);
  s.name = 'بقالة النور';
  await db.update('stores', s.toMap(), where: 'id = ?', whereArgs: [s.id]);
  return Repo(db, s);
}

void main() {
  test('تقسيم مبيعات الوردية نقدي/بطاقة', () async {
    final repo = await fresh();
    final id = await repo.saveItem(Item(name: 'سكر', sellPrice: 1000, buyPrice: 800, stock: 100));
    await repo.createInvoice(InvoiceDraft(
        paymentMethod: 'cash',
        lines: [InvoiceLine(itemId: id, name: 'سكر', qty: 2, unitPrice: 1000)]));
    await repo.createInvoice(InvoiceDraft(
        paymentMethod: 'card',
        lines: [InvoiceLine(itemId: id, name: 'سكر', qty: 1, unitPrice: 1000)]));
    await repo.createInvoice(InvoiceDraft(
        paymentMethod: 'credit',
        customerName: 'محمود',
        lines: [InvoiceLine(itemId: id, name: 'سكر', qty: 5, unitPrice: 1000)]));

    final now = DateTime.now();
    final split = await repo.salesSplit(now.subtract(const Duration(minutes: 5)), now.add(const Duration(minutes: 5)));
    expect(split['cash'], 2000);
    expect(split['card'], 1000);
    expect(split['count'], 3);
  });

  test('مصاريف الشهر والتوزيع بالبند', () async {
    final repo = await fresh();
    final now = DateTime.now();
    final from = DateTime(now.year, now.month, 1);
    final to = DateTime(now.year, now.month + 1, 1);
    await repo.saveExpense(Expense(category: 'إيجار', amount: 300000, paidAt: now));
    await repo.saveExpense(Expense(category: 'كهرباء', amount: 50000, paidAt: now));
    await repo.saveExpense(Expense(category: 'إيجار', amount: 20000, paidAt: now));
    expect(await repo.expensesTotal(from, to), 370000);
    final byCat = await repo.expensesByCategory(from, to);
    expect(byCat['إيجار'], 320000);
    expect(byCat['كهرباء'], 50000);
    expect(byCat.keys.first, 'إيجار');
  });

  test('سجل التعديلات يسجّل الفواتير والأصناف والمصاريف', () async {
    final repo = await fresh();
    final id = await repo.saveItem(Item(name: 'لبن', sellPrice: 1500, buyPrice: 1200, stock: 10));
    await repo.createInvoice(
        InvoiceDraft(lines: [InvoiceLine(itemId: id, name: 'لبن', qty: 1, unitPrice: 1500)]));
    await repo.saveExpense(Expense(category: 'نقل', amount: 5000));

    final all = await repo.auditLog();
    expect(all.length >= 3, true);
    final invoicesOnly = await repo.auditLog(entity: 'invoice');
    expect(invoicesOnly.every((e) => e.entity == 'invoice'), true);
    expect(invoicesOnly.first.action, 'أصدر فاتورة');
  });

  test('ضريبة الفترة تجمع ضريبة الفواتير', () async {
    final repo = await fresh();
    final id = await repo.saveItem(Item(name: 'عصير', sellPrice: 1140, buyPrice: 900, stock: 10));
    await repo.createInvoice(
        InvoiceDraft(lines: [InvoiceLine(itemId: id, name: 'عصير', qty: 1, unitPrice: 1140)]));
    final now = DateTime.now();
    final tax = await repo.taxForPeriod(DateTime(now.year, now.month, 1), DateTime(now.year, now.month + 1, 1));
    expect(tax, 140);
  });
}
