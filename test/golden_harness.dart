import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wared/app.dart';
import 'package:wared/data/db.dart';
import 'package:wared/data/models.dart';
import 'package:wared/data/repo.dart';

/// يهيّئ الخطوط والبيانات ثم يرسم شاشة ويحفظ صورتها
class GoldenHarness {
  static bool _fontsLoaded = false;

  static Future<void> loadFonts() async {
    if (_fontsLoaded) return;
    final fonts = {
      'Rubik': 'assets/fonts/Rubik.ttf',
      'NotoArabic': 'assets/fonts/NotoSansArabic.ttf',
      'MSymbols': 'assets/fonts/MaterialSymbolsRounded.ttf',
    };
    for (final e in fonts.entries) {
      final loader = FontLoader(e.key)..addFont(rootBundle.load(e.value));
      await loader.load();
    }
    _fontsLoaded = true;
  }

  static Future<(AppState, int, int)> seeded() async {
    sqfliteFfiInit();
    final db = await Db.open(path: inMemoryDatabasePath, factory: databaseFactoryFfi);
    final store = await Repo.loadStore(db);
    store.name = 'بقالة النور';
    store.address = 'فرع المنيا · شارع الجمهورية';
    store.phone = '01005551122';
    store.vatNumber = '542678901';
    store.businessType = 'بقالة';
    await db.update('stores', store.toMap(), where: 'id = ?', whereArgs: [store.id]);
    final repo = Repo(db, store);

    final oil = await repo.saveItem(Item(
        name: 'زيت عافية 1 لتر', unit: 'لتر', sellPrice: 4800, buyPrice: 4000, stock: 24, lowStock: 3, barcode: '6221031'));
    final sugar = await repo.saveItem(
        Item(name: 'سكر 1 كجم', unit: 'كجم', sellPrice: 3700, buyPrice: 3000, stock: 2, lowStock: 5));
    await repo.saveItem(
        Item(name: 'أرز مصري 1 كجم', unit: 'كجم', sellPrice: 4200, buyPrice: 3400, stock: 0, lowStock: 4));
    await repo.saveItem(
        Item(name: 'شاي العروسة 250 جم', unit: 'علبة', sellPrice: 5500, buyPrice: 4500, stock: 12, lowStock: 3));

    final cust = await repo.saveCustomer(
        Customer(name: 'محمود عبد الله', phone: '01005551122'));
    await repo.saveCustomer(Customer(name: 'سارة إبراهيم', phone: '01112223334'));

    // وقت ثابت عشان الـgolden ما يتغيرش كل مرة (كان بيكتب الساعة الحقيقية)
    // لازم يكون «النهارده» عشان الشاشات اللي بتحسب مبيعات اليوم — تاريخ ثابت بيكسر الـgolden كل يوم
    final now = DateTime.now();
    final fixed = DateTime(now.year, now.month, now.day, 10, 30);
    // كل نداء للساعة بيزيد ثانية، فالترتيب ثابت (سجل التعديلات كان بيتلخبط
    // لأن صفوف بنفس التوقيت بتيجي بترتيب عشوائي)
    var tick = 0;
    Repo.clock = () => fixed.add(Duration(seconds: tick++));
    final inv1 = await repo.createInvoice(InvoiceDraft(issuedAt: fixed, lines: [
      InvoiceLine(itemId: oil, name: 'زيت عافية 1 لتر', qty: 2, unitPrice: 4800),
      InvoiceLine(itemId: sugar, name: 'سكر 1 كجم', qty: 3, unitPrice: 3700),
    ]));
    final inv2 = await repo.createInvoice(InvoiceDraft(issuedAt: fixed.add(const Duration(minutes: 5)),
      customerId: cust,
      customerName: 'محمود عبد الله',
      paymentMethod: 'credit',
      lines: [InvoiceLine(itemId: oil, name: 'زيت عافية 1 لتر', qty: 4, unitPrice: 4800)],
    ));
    await repo.saveExpense(Expense(category: 'إيجار', amount: 300000));
    await repo.saveExpense(Expense(category: 'كهرباء', amount: 50000));
    await repo.saveExpense(Expense(category: 'نقل', amount: 12000));
    await repo.saveEmployee(Employee(storeId: store.id, name: 'محمود عبد الله', role: 'cashier'));
    await repo.saveEmployee(
        Employee(storeId: store.id, name: 'هدى محمد', role: 'manager', canSeeProfit: true));

    final state = AppState();
    await state.init(database: db);
    state.store = store;
    state.repo = Repo(db, store);
    return (state, inv1.id, cust);
  }

  static Future<void> shot(
    WidgetTester tester, {
    required Widget screen,
    required String name,
    required Size size,
    required bool dark,
    required AppState state,
  }) async {
    tester.view.physicalSize = Size(size.width * 3, size.height * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    state.store.themeMode = dark ? 'dark' : 'light';
    state.mode = dark ? ThemeMode.dark : ThemeMode.light;
    await tester.pumpWidget(WaredApp(state: state, home: Scaffold(body: screen)));
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 120)));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/${name}_${size.width.toInt()}x${size.height.toInt()}_${dark ? 'night' : 'day'}.png'),
    );
  }
}
