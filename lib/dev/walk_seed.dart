import 'package:sqflite/sqflite.dart';
import '../app.dart';
import '../data/models.dart';
import '../data/repo.dart';

/// زرع بيانات حقيقية في قاعدة البيانات الحقيقية — لبناء المسار (WALK) فقط.
///
/// مش صور ولا حالة وهمية: نفس [Repo] اللي التطبيق بيستخدمه، والصفوف بتتحفظ في
/// نفس قاعدة sqflite. الهدف إن المسار يبدأ من محل فيه عميل وفاتورة آجلة، وبعد كده
/// كل خطوة (دفعة، إرجاع) بتتعمل بـadb tap على الشاشة زي أي مستخدم.
class WalkSeed {
  static Future<void> seedIfEmpty(AppState state) async {
    final db = state.db;
    if (db == null) return;
    final n = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM invoices')) ?? 0;
    if (n > 0) return;

    final store = state.store;
    store.name = 'بقالة النور';
    store.address = 'شارع الجمهورية، المنيا';
    store.phone = '01005551122';
    store.businessType = 'بقالة';
    await db.update('stores', store.toMap(), where: 'id = ?', whereArgs: [store.id]);

    final repo = Repo(db, store);
    final oil = await repo.saveItem(Item(
        name: 'زيت عافية 1 لتر',
        unit: 'لتر',
        sellPrice: 4800,
        buyPrice: 4000,
        stock: 24,
        lowStock: 3,
        barcode: '6221031'));
    await repo.saveItem(Item(
        name: 'سكر 1 كجم', unit: 'كجم', sellPrice: 3700, buyPrice: 3000, stock: 2, lowStock: 5));
    final cust = await repo.saveCustomer(Customer(name: 'محمود عبد الله', phone: '01005551122'));

    // موظفين بكودات: عشان شاشة دخول الموظف تتجرّب على جهاز حقيقي.
    if ((await repo.employees()).isEmpty) {
      final e1 = await repo.saveEmployee(Employee(name: 'محمود عبد الله', role: 'cashier'));
      await repo.setEmployeePin(e1);
      final e2 = await repo.saveEmployee(Employee(name: 'سيد إبراهيم', role: 'manager'));
      await repo.setEmployeePin(e2);
    }

    await repo.createInvoice(InvoiceDraft(
      issuedAt: DateTime.now(),
      customerId: cust,
      customerName: 'محمود عبد الله',
      paymentMethod: 'credit',
      lines: [InvoiceLine(itemId: oil, name: 'زيت عافية 1 لتر', qty: 4, unitPrice: 4800)],
    ));

    // فاتورة قديمة اتسجلت قبل ما رمز الإيصال يتحول للينك: رمزها القديم (TLV/Base64)
    // متخزن في القاعدة زي ما هو، ودي اللي بنثبت إن العرض الجديد بيحوّلها للينك.
    final legacy = Invoice(
      storeId: store.id,
      seq: 900,
      customerName: 'عميل قديم',
      issuedAt: DateTime.now(),
      subtotal: 10000,
      tax: 1400,
      total: 11400,
      paid: 11400,
      status: 'paid',
      paymentMethod: 'cash',
      qr: 'AQtNb2JpbGVnVXNlcgEUMjAyNi0xMi0yOFQwMDowMDowMFoFMTE0LjAwBTE0LjAw',
    );
    final legacyId = await db.insert('invoices', legacy.toMap());
    await db.insert('invoice_lines', {
      'invoice_id': legacyId,
      'item_id': oil,
      'name': 'زيت عافية 1 لتر',
      'qty': 2.0,
      'unit_price': 5000,
      'line_total': 10000,
      'note': '',
    });

    await state.init();
  }
}
