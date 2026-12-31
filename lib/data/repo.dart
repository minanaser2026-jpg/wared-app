import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import '../core/invoice_link.dart';
import '../core/tax.dart';
import '../sync/engine.dart';
import '../sync/payloads.dart';
import 'models.dart';
import 'permissions.dart';
import 'pin.dart';

class InvoiceDraft {
  final List<InvoiceLine> lines;
  final int? customerId;
  final String customerName;
  final String paymentMethod;
  /// مبلغ الخصم بالقرش (محسوب من النسبة أو المبلغ الثابت).
  final int discount;
  /// 'amount' أو 'percent' — للعرض على الفاتورة والإيصال.
  final String discountType;
  /// القيمة اللي كتبها المستخدم: مبلغ بالجنيه أو نسبة مئوية.
  final double discountValue;
  final DateTime? issuedAt;
  const InvoiceDraft({
    required this.lines,
    this.customerId,
    this.customerName = 'عميل نقدي',
    this.paymentMethod = 'cash',
    this.discount = 0,
    this.discountType = 'amount',
    this.discountValue = 0,
    this.issuedAt,
  });

  int get gross {
    var sum = 0;
    for (final l in lines) {
      sum += l.lineTotal;
    }
    return sum - discount;
  }

  double get qty {
    var q = 0.0;
    for (final l in lines) {
      q += l.qty;
    }
    return q;
  }
}

/// مسودة فاتورة محفوظة: نفس بيانات [InvoiceDraft] بس ليها معرّف ووقت آخر تعديل.
/// بتتحوّل لفاتورة حقيقية لما المستخدم يخلّصها، وساعتها بتتشال.
class InvoiceDraftRow {
  final int id;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int customerId;
  final String customerName;
  final String paymentMethod;
  final int discount;
  final String discountType;
  final double discountValue;
  final List<InvoiceLine> lines;
  const InvoiceDraftRow({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    required this.customerId,
    required this.customerName,
    required this.paymentMethod,
    required this.discount,
    required this.discountType,
    required this.discountValue,
    required this.lines,
  });

  int get gross {
    var sum = 0;
    for (final l in lines) {
      sum += l.lineTotal;
    }
    final g = sum - discount;
    return g < 0 ? 0 : g;
  }

  double get qty {
    var q = 0.0;
    for (final l in lines) {
      q += l.qty;
    }
    return q;
  }

  InvoiceDraft get draft => InvoiceDraft(
        lines: List.of(lines),
        customerId: customerId == 0 ? null : customerId,
        customerName: customerName,
        paymentMethod: paymentMethod,
        discount: discount,
        discountType: discountType,
        discountValue: discountValue,
      );

  static InvoiceDraftRow fromMap(Map<String, Object?> m) {
    final raw = (m['lines_json'] ?? '[]') as String;
    final list = <InvoiceLine>[];
    try {
      final arr = jsonDecode(raw) as List<dynamic>;
      for (final e in arr) {
        final j = (e as Map).cast<String, Object?>();
        list.add(InvoiceLine(
          itemId: (j['item_id'] as num?)?.toInt() ?? 0,
          name: (j['name'] ?? '') as String,
          qty: (j['qty'] as num?)?.toDouble() ?? 0,
          unitPrice: (j['unit_price'] as num?)?.toInt() ?? 0,
        ));
      }
    } catch (_) {
      // مسودة تالفة متكسرش الشاشة — بترجع فاضية والمستخدم يبدأ من جديد.
    }
    DateTime at(Object? v) => DateTime.tryParse((v ?? '') as String) ?? DateTime(2000);
    return InvoiceDraftRow(
      id: (m['id'] as num).toInt(),
      createdAt: at(m['created_at']),
      updatedAt: at(m['updated_at']),
      customerId: (m['customer_id'] as num?)?.toInt() ?? 0,
      customerName: (m['customer_name'] ?? 'عميل نقدي') as String,
      paymentMethod: (m['payment_method'] ?? 'cash') as String,
      discount: (m['discount'] as num?)?.toInt() ?? 0,
      discountType: (m['discount_type'] ?? 'amount') as String,
      discountValue: (m['discount_value'] as num?)?.toDouble() ?? 0,
      lines: list,
    );
  }
}

class DaySeries {
  final DateTime day;
  final int sales;
  const DaySeries(this.day, this.sales);
}

/// طول كود دخول الموظف. صاحب المحل قرر ٤ أرقام (كود المحل نفسه ٦).
const int employeePinDigits = 4;

class Repo {
  /// محرك المزامنة (اختياري). لما يكون موجود، كل تعديل بيتسجل في الـoutbox
  /// في نفس الـtransaction — فمفيش تعديل يضيع لو التطبيق اتقفل فجأة.
  SyncEngine? sync;

  /// ساعة قابلة للاستبدال في الاختبارات (عشان الـgolden يبقى ثابت).
  static DateTime Function() clock = DateTime.now;

  final Database db;
  final Store store;
  Repo(this.db, this.store);

  CountryProfile get profile => CountryProfile.of(store.country);

  static Future<Store> loadStore(Database db) async {
    final rows = await db.query('stores', limit: 1);
    if (rows.isEmpty) {
      final s = Store(name: '', country: 'eg', createdAt: DateTime.now());
      await db.insert('stores', s.toMap());
      return s;
    }
    return Store.fromMap(rows.first);
  }

  Future<void> saveStore(Store s) async {
    // الربط بحساب السحابة شأن الجهاز: بنقراه قبل الكتابة، وحفظ الإعدادات
    // ما بيغيّروش أبداً.
    final boundRows = await db.query('stores',
        columns: ['cloud_uid'], where: 'id = ?', whereArgs: [store.id], limit: 1);
    final boundUid = boundRows.isEmpty ? '' : (boundRows.first['cloud_uid'] as String? ?? '');
    final map = s.toMap()..remove('cloud_uid');
    await db.update('stores', map, where: 'id = ?', whereArgs: [s.id]);
    // إعدادات المحل لازم تسافر: من غيرها جهاز الكاشير بيعرض اسم وعملة وضريبة
    // غير اللي عند صاحب المحل. أكواد الدخول (pin) مابتنسافرش.
    // مستند المحل بيتكتب من جهاز صاحب المحل بس. جهاز مدير أو كاشير ما
    // بيسجّلش العملية من الأصل، فمفيش عملية تترفض على السيرفر وتوقف الطابور.
    final ownerDevice = sync != null && boundUid.isNotEmpty && boundUid == sync!.actorUid;
    final uid = await uidFor('stores', s.id);
    final payload = s.toMap()
      // ربط الجهاز بحساب سحابي شأن الجهاز نفسه: مايسافرش لأجهزة تانية.
      ..remove('cloud_uid')
      ..remove('owner_pin_hash')
      ..remove('owner_pin_salt')
      ..remove('owner_pin_attempts')
      ..remove('owner_pin_locked_until');
    if (ownerDevice) {
      await sync!.record(
        deviceId: sync!.deviceId,
        kind: 'op',
        tbl: 'stores',
        rowId: uid,
        payload: {...payload, 'handler': 'store.save', 'uid': uid},
      );
    }
  }

  /// هوية عالمية للصف: `<deviceId>-<table>-<id>`. بتتولد مرة واحدة وبتفضل ثابتة.
  /// الـ`id` الرقمي محلي بس — لو اتبعت لجهاز تاني ممكن يتعارض مع صف عنده.
  Future<String> uidFor(String table, int id, {DatabaseExecutor? tx}) async {
    final t = tx ?? db;
    final rows = await t.query(table, columns: ['uid'], where: 'id = ?', whereArgs: [id], limit: 1);
    final existing = rows.isEmpty ? null : (rows.first['uid'] as String?);
    if (existing != null && existing.isNotEmpty) return existing;
    final dev = sync?.deviceId ?? 'local';
    final uid = '$dev-$table-$id';
    await t.update(table, {'uid': uid}, where: 'id = ?', whereArgs: [id]);
    return uid;
  }

  Future<List<Item>> items({String query = '', String filter = 'all'}) async {
    final where = <String>['deleted_at IS NULL'];
    final args = <Object?>[];
    if (query.isNotEmpty) {
      where.add('(name LIKE ? OR barcode LIKE ?)');
      args..add('%$query%')..add('%$query%');
    }
    if (filter == 'low') where.add('stock > 0 AND stock <= low_stock');
    if (filter == 'out') where.add('stock <= 0');
    final rows = await db.query('items',
        where: where.join(' AND '), whereArgs: args, orderBy: 'name COLLATE NOCASE');
    return rows.map(Item.fromMap).toList();
  }

  Future<Item?> item(int id) async {
    final rows = await db.query('items', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : Item.fromMap(rows.first);
  }

  Future<Item?> itemByBarcode(String code) async {
    if (code.isEmpty) return null;
    final rows = await db.query('items',
        where: 'barcode = ? AND deleted_at IS NULL', whereArgs: [code], limit: 1);
    return rows.isEmpty ? null : Item.fromMap(rows.first);
  }

  Future<int> saveItem(Item it) async {
    if (it.id == 0) {
      final id = await db.insert('items', it.toMap());
      final uid = await uidFor('items', id);
      await sync?.record(
        deviceId: sync!.deviceId,
        kind: 'upsert',
        tbl: 'items',
        rowId: uid,
        payload: {...it.toMap(), 'id': id, 'uid': uid},
      );
      await _audit('أضاف الصنف', 'item', id, it.name);
      return id;
    }
    await db.update('items', it.toMap(), where: 'id = ?', whereArgs: [it.id]);
    final uid = await uidFor('items', it.id);
    await sync?.record(
      deviceId: sync!.deviceId,
      kind: 'upsert',
      tbl: 'items',
      rowId: uid,
      payload: {...it.toMap(), 'id': it.id, 'uid': uid},
    );
    await _audit('عدّل الصنف', 'item', it.id, it.name);
    return it.id;
  }

  Future<void> deleteItem(int id) async {
    await db.update('items', {'deleted_at': DateTime.now().toIso8601String()},
        where: 'id = ?', whereArgs: [id]);
    final uid = await uidFor('items', id);
    await sync?.record(deviceId: sync!.deviceId, kind: 'delete', tbl: 'items', rowId: uid, payload: {});
    await _audit('حذف الصنف', 'item', id, '');
  }

  Future<int> lowStockCount() async {
    final r = await db.rawQuery(
        'SELECT COUNT(*) c FROM items WHERE deleted_at IS NULL AND stock > 0 AND stock <= low_stock');
    final o = await db.rawQuery(
        'SELECT COUNT(*) c FROM items WHERE deleted_at IS NULL AND stock <= 0');
    return ((r.first['c'] as int) + (o.first['c'] as int));
  }

  Future<List<StockMove>> moves(int itemId, {int days = 30}) async {
    final from = DateTime.now().subtract(Duration(days: days));
    final rows = await db.query('stock_moves',
        where: 'item_id = ? AND at >= ?',
        whereArgs: [itemId, from.toIso8601String()],
        orderBy: 'at DESC');
    return rows.map(StockMove.fromMap).toList();
  }

  Future<void> adjustStock(int itemId, double delta, String reason, {String note = ''}) async {
    await db.rawUpdate('UPDATE items SET stock = stock + ? WHERE id = ?', [delta, itemId]);
    final at = DateTime.now().toIso8601String();
    await db.insert('stock_moves', {
      'store_id': store.id,
      'item_id': itemId,
      'delta': delta,
      'reason': reason,
      'at': at,
      'note': note,
    });
    final s = sync;
    if (s != null) {
      final itemUid = await uidFor('items', itemId);
      await s.record(
        deviceId: s.deviceId,
        kind: 'op',
        tbl: 'stock_moves',
        rowId: '$itemUid-$at',
        payload: {
          'handler': 'stock.move',
          'item_uid': itemUid,
          'item_id': itemId,
          'delta': delta,
          'reason': reason,
          'note': note,
        },
      );
    }
  }

  Future<List<Customer>> customers({String query = '', String filter = 'all'}) async {
    final rows = await db.query('customers',
        where: 'deleted_at IS NULL', orderBy: 'name COLLATE NOCASE');
    var list = rows.map(Customer.fromMap).toList();
    if (query.isNotEmpty) {
      final q = query.replaceAll(RegExp(r'\D'), '');
      list = list
          .where((c) =>
              c.name.contains(query) ||
              (q.isNotEmpty && c.phone.replaceAll(RegExp(r'\D'), '').endsWith(q)))
          .toList();
    }
    if (filter == 'due') {
      final out = <Customer>[];
      for (final c in list) {
        if (await balance(c.id) > 0) out.add(c);
      }
      return out;
    }
    if (filter == 'settled') {
      final out = <Customer>[];
      for (final c in list) {
        if (await balance(c.id) <= 0) out.add(c);
      }
      return out;
    }
    return list;
  }

  Future<Customer?> customer(int id) async {
    final rows = await db.query('customers', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : Customer.fromMap(rows.first);
  }

  Future<int> saveCustomer(Customer c) async {
    if (c.id == 0) {
      final id = await db.insert('customers', c.toMap());
      final uid = await uidFor('customers', id);
      await sync?.record(
        deviceId: sync!.deviceId,
        kind: 'upsert',
        tbl: 'customers',
        rowId: uid,
        payload: {...c.toMap(), 'id': id, 'uid': uid},
      );
      await _audit('أضاف عميلًا', 'customer', id, c.name);
      return id;
    }
    await db.update('customers', c.toMap(), where: 'id = ?', whereArgs: [c.id]);
    final cuid = await uidFor('customers', c.id);
    await sync?.record(
      deviceId: sync!.deviceId,
      kind: 'upsert',
      tbl: 'customers',
      rowId: cuid,
      payload: {...c.toMap(), 'id': c.id, 'uid': cuid},
    );
    await _audit('عدّل عميلًا', 'customer', c.id, c.name);
    return c.id;
  }

  /// بيرجّع معرّف المورد بالاسم، وينشئه لو مش موجود. الاسم الفاضي = بدون مورد.
  Future<int?> _supplierIdFor(String name) async {
    final clean = name.trim();
    if (clean.isEmpty) return null;
    final found = await db.query('suppliers',
        columns: ['id'], where: 'name = ? AND deleted_at IS NULL', whereArgs: [clean], limit: 1);
    if (found.isNotEmpty) return found.first['id'] as int;
    final id = await db.insert('suppliers', {
      'name': clean,
      'created_at': DateTime.now().toIso8601String(),
    });
    await uidFor('suppliers', id);
    return id;
  }

  /// الموردين (من غير المحذوفين)، مع بحث بالاسم أو آخر أرقام التليفون.
  Future<List<Supplier>> suppliers({String query = ''}) async {
    final rows = await db.query('suppliers',
        where: 'deleted_at IS NULL', orderBy: 'name COLLATE NOCASE');
    var list = rows.map(Supplier.fromMap).toList();
    if (query.isNotEmpty) {
      final q = query.replaceAll(RegExp(r'\D'), '');
      list = list
          .where((s) =>
              s.name.contains(query) ||
              (q.isNotEmpty && s.phone.replaceAll(RegExp(r'\D'), '').endsWith(q)))
          .toList();
    }
    return list;
  }

  Future<int> saveSupplier(Supplier s) async {
    if (s.id == 0) {
      final id = await db.insert('suppliers', s.toMap());
      final uid = await uidFor('suppliers', id);
      await sync?.record(
        deviceId: sync!.deviceId,
        kind: 'upsert',
        tbl: 'suppliers',
        rowId: uid,
        payload: {...s.toMap(), 'id': id, 'uid': uid},
      );
      await _audit('أضاف موردًا', 'supplier', id, s.name);
      return id;
    }
    await db.update('suppliers', s.toMap(), where: 'id = ?', whereArgs: [s.id]);
    final suid = await uidFor('suppliers', s.id);
    await sync?.record(
      deviceId: sync!.deviceId,
      kind: 'upsert',
      tbl: 'suppliers',
      rowId: suid,
      payload: {...s.toMap(), 'id': s.id, 'uid': suid},
    );
    await _audit('عدّل موردًا', 'supplier', s.id, s.name);
    return s.id;
  }

  /// حساب كل مورد: الرصيد الافتتاحي + إجمالي مشترياته − اللي اتدفع منها.
  /// الرقم موجب يعني «إحنا مدينين للمورد»، وسالب يعني «المورد مدين لنا».
  Future<Map<int, int>> supplierBalances() async {
    final rows = await db.rawQuery('''
      SELECT s.id AS id,
             s.opening_balance AS opening,
             COALESCE(SUM(p.total), 0) AS bought,
             COALESCE(SUM(p.paid), 0) AS paid
      FROM suppliers s
      LEFT JOIN purchases p ON p.supplier_id = s.id AND p.deleted_at IS NULL
      WHERE s.deleted_at IS NULL
      GROUP BY s.id
    ''');
    return {
      for (final r in rows)
        (r['id'] as int):
            ((r['opening'] as num).toInt() +
                (r['bought'] as num).toInt() -
                (r['paid'] as num).toInt()),
    };
  }

  Future<int> balance(int customerId) async {
    // المتبقي على العميل = مجموع (إجمالي الفاتورة - المدفوع فيها).
    // الدفعات بتتوزّع على الفواتير لحظة تسجيلها وبتزوّد «paid» جوه الفاتورة،
    // فطرح جدول payments كمان كان بيخصم الدفعة مرتين (فاتورة ٥٠٠ ودفعة ٢٠٠ كانت تطلع ١٠٠).
    final inv = await db.rawQuery(
        'SELECT COALESCE(SUM(total - paid),0) s FROM invoices WHERE customer_id = ? AND status != ?',
        [customerId, 'returned']);
    final result = (inv.first['s'] as num).toInt();
    return result < 0 ? 0 : result;
  }

  Future<int> totalDue() async {
    final r = await db.rawQuery(
        'SELECT COALESCE(SUM(total - paid),0) s FROM invoices WHERE status = ?', ['due']);
    return (r.first['s'] as num).toInt();
  }

  Future<List<Payment>> payments(int customerId) async {
    final rows = await db.query('payments',
        where: 'customer_id = ?', whereArgs: [customerId], orderBy: 'paid_at DESC');
    return rows.map(Payment.fromMap).toList();
  }

  Future<void> recordPayment(Payment pay) async {
    final payId = await db.insert('payments', pay.toMap());
    final payUid = await uidFor('payments', payId);
    final custUid = await uidFor('customers', pay.customerId);
    final invUid = pay.invoiceId == null ? null : await uidFor('invoices', pay.invoiceId!);
    await sync?.record(
      deviceId: sync!.deviceId,
      kind: 'op',
      tbl: 'payments',
      rowId: payUid,
      payload: {
        'handler': 'payment.record',
        'uid': payUid,
        'customer_uid': custUid,
        'invoice_uid': invUid,
        'customer_id': pay.customerId,
        'invoice_id': pay.invoiceId,
        'amount': pay.amount,
        'method': pay.method,
        'paid_at': pay.paidAt.toIso8601String(),
      },
    );
    var left = pay.amount;
    final dues = await db.query('invoices',
        where: 'customer_id = ? AND status = ?',
        whereArgs: [pay.customerId, 'due'],
        orderBy: 'issued_at ASC');
    for (final row in dues) {
      if (left <= 0) break;
      final inv = Invoice.fromMap(row);
      final take = left >= inv.due ? inv.due : left;
      final newPaid = inv.paid + take;
      await db.update('invoices', {
        'paid': newPaid,
        'status': newPaid >= inv.total ? 'paid' : 'due',
      }, where: 'id = ?', whereArgs: [inv.id]);
      left -= take;
    }
    await _audit('سجّل دفعة', 'payment', pay.customerId, (pay.amount / 100).toStringAsFixed(2));
  }

  /// فواتير فترة محددة — للتصدير والتقارير.
  Future<List<Invoice>> invoicesBetween(DateTime from, DateTime to) async {
    final rows = await db.query('invoices',
        where: 'issued_at >= ? AND issued_at < ?',
        whereArgs: [from.toIso8601String(), to.toIso8601String()],
        orderBy: 'issued_at ASC');
    return rows.map(Invoice.fromMap).toList();
  }

  Future<List<Invoice>> invoices({String filter = 'all', String query = '', int limit = 200}) async {
    final where = <String>[];
    final args = <Object?>[];
    if (filter == 'paid') where.add("status = 'paid'");
    if (filter == 'due') where.add("status = 'due'");
    if (filter == 'returned') where.add("status = 'returned'");
    if (query.isNotEmpty) {
      where.add('(CAST(seq AS TEXT) LIKE ? OR customer_name LIKE ?)');
      args..add('%$query%')..add('%$query%');
    }
    final rows = await db.query('invoices',
        where: where.isEmpty ? null : where.join(' AND '),
        whereArgs: args,
        orderBy: 'issued_at DESC',
        limit: limit);
    return rows.map(Invoice.fromMap).toList();
  }

  Future<Invoice?> invoice(int id) async {
    final rows = await db.query('invoices', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : Invoice.fromMap(rows.first);
  }

  Future<List<InvoiceLine>> lines(int invoiceId) async {
    final rows = await db.query('invoice_lines',
        where: 'invoice_id = ?', whereArgs: [invoiceId], orderBy: 'id ASC');
    return rows.map(InvoiceLine.fromMap).toList();
  }

  Future<Invoice> createInvoice(InvoiceDraft draft) async {
    final issued = draft.issuedAt ?? DateTime.now();
    return db.transaction((txn) async {
      final seqRows = await txn.rawQuery('SELECT COALESCE(MAX(seq),0) m FROM invoices');
      final seq = (seqRows.first['m'] as int) + 1;
      final totals = TaxEngine.compute(
        grossMinor: draft.gross,
        rate: profile.vatRate,
        inclusive: store.taxInclusive,
      );
      final paidFull = draft.paymentMethod != 'credit';
      // معرّف صفر معناه «مفيش عميل» — لو اتسجل صفر الفاتورة تختفي من رصيد العميل الحقيقي.
      final custId = (draft.customerId ?? 0) == 0 ? null : draft.customerId;
      final inv = Invoice(
        storeId: store.id,
        seq: seq,
        customerId: custId,
        customerName: draft.customerName,
        issuedAt: issued,
        subtotal: totals.subtotalMinor,
        tax: totals.taxMinor,
        total: totals.totalMinor,
        taxRate: profile.vatRate,
        taxInclusive: store.taxInclusive,
        discount: draft.discount,
        discountType: draft.discountType,
        discountValue: draft.discountValue,
        paid: paidFull ? totals.totalMinor : 0,
        status: paidFull ? 'paid' : 'due',
        paymentMethod: draft.paymentMethod,
        // الرمز على الإيصال: لينك لصفحة فاتورة مقروءة فيها كل حاجة،
        // يفتحها أي موبايل بالكاميرا من غير تطبيق ولا تسجيل.
        qr: InvoiceLink.build(
          storeName: store.name.isEmpty ? 'وارد ون' : store.name,
          invoiceNumber: seq.toString(),
          issuedAt: issued,
          subtotalMinor: totals.subtotalMinor,
          taxMinor: totals.taxMinor,
          totalMinor: totals.totalMinor,
          paidMinor: paidFull ? totals.totalMinor : 0,
          status: paidFull ? 'paid' : 'due',
          phone: store.phone,
          address: store.address,
          discountMinor: draft.discount,
          currency: profile.currencySymbol,
          items: [
            for (final l in draft.lines)
              (name: l.name, qty: l.qty, unitPrice: l.unitPrice, note: l.note),
          ],
        ),
      );
      final id = await txn.insert('invoices', inv.toMap());
      debugPrint('QR> ${inv.qr.replaceAll("\n", " | ")}');
      final invUid = await uidFor('invoices', id, tx: txn);
      for (final l in draft.lines) {
        await txn.insert('invoice_lines', {...l.toMap(), 'invoice_id': id});
        await txn.rawUpdate('UPDATE items SET stock = stock - ? WHERE id = ?', [l.qty, l.itemId]);
        await txn.insert('stock_moves', {
          'store_id': store.id,
          'item_id': l.itemId,
          'delta': -l.qty,
          'reason': 'sale',
          'ref_id': id,
          'at': issued.toIso8601String(),
          'note': '',
        });
      }
      final custUid2 = custId == null ? null : await uidFor('customers', custId, tx: txn);
      final lineUids = <String>[];
      for (final l in draft.lines) {
        lineUids.add(await uidFor('items', l.itemId, tx: txn));
      }
      await sync?.record(
        deviceId: sync!.deviceId,
        kind: 'op',
        tbl: 'invoices',
        rowId: invUid,
        tx: txn,
        payload: invoiceIssuePayload(
          uid: invUid,
          series: sync!.series,
          seq: seq,
          customerUid: custUid2,
          customerId: custId,
          discount: draft.discount,
          discountType: draft.discountType,
          discountValue: draft.discountValue,
          customerName: draft.customerName,
          issuedAt: issued.toIso8601String(),
          subtotal: totals.subtotalMinor,
          tax: totals.taxMinor,
          total: totals.totalMinor,
          taxRate: profile.vatRate,
          taxInclusive: store.taxInclusive ? 1 : 0,
          paid: paidFull ? totals.totalMinor : 0,
          status: paidFull ? 'paid' : 'due',
          paymentMethod: draft.paymentMethod,
          lines: [
            for (var i = 0; i < draft.lines.length; i++)
              invoiceLinePayload(
                itemUid: lineUids[i],
                itemId: draft.lines[i].itemId,
                name: draft.lines[i].name,
                qty: draft.lines[i].qty,
                unitPrice: draft.lines[i].unitPrice,
                lineTotal: draft.lines[i].lineTotal,
              ),
          ],
        ),
      );
      final auditId = await txn.insert('audit_log', {
        'store_id': store.id,
        'actor': 'المالك',
        'action': 'أصدر فاتورة',
        'entity': 'invoice',
        'entity_id': id,
        'detail': 'فاتورة $seq',
        'at': issued.toIso8601String(),
      });
      await _recordAudit(auditId, tx: txn);
      return Invoice.fromMap({...inv.toMap(), 'id': id});
    });
  }

  Future<void> returnInvoice(int id, {String reason = ''}) async {
    final inv = await invoice(id);
    if (inv == null || inv.status == 'returned') return;
    final ls = await lines(id);
    for (final l in ls) {
      await db.rawUpdate('UPDATE items SET stock = stock + ? WHERE id = ?', [l.qty, l.itemId]);
      await db.insert('stock_moves', {
        'store_id': store.id,
        'item_id': l.itemId,
        'delta': l.qty,
        'reason': 'return',
        'ref_id': id,
        'at': DateTime.now().toIso8601String(),
        'note': reason,
      });
    }
    await db.update('invoices', {
      'status': 'returned',
      'returned_at': DateTime.now().toIso8601String(),
      'note': reason,
    }, where: 'id = ?', whereArgs: [id]);
    await _audit('أرجع فاتورة', 'invoice', id, reason);
  }

  Future<int> salesToday() async {
    final start = DateTime.now();
    final from = DateTime(start.year, start.month, start.day);
    final r = await db.rawQuery(
        "SELECT COALESCE(SUM(total),0) s FROM invoices WHERE issued_at >= ? AND status != 'returned'",
        [from.toIso8601String()]);
    return (r.first['s'] as num).toInt();
  }

  Future<int> salesYesterday() async {
    final now = DateTime.now();
    final from = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 1));
    final to = DateTime(now.year, now.month, now.day);
    final r = await db.rawQuery(
        "SELECT COALESCE(SUM(total),0) s FROM invoices WHERE issued_at >= ? AND issued_at < ? AND status != 'returned'",
        [from.toIso8601String(), to.toIso8601String()]);
    return (r.first['s'] as num).toInt();
  }

  /// المحصّل اليوم: المدفوع من فواتير النهارده.
  Future<int> collectedToday() async {
    final now = DateTime.now();
    final from = DateTime(now.year, now.month, now.day);
    final r = await db.rawQuery(
        "SELECT COALESCE(SUM(paid),0) s FROM invoices WHERE issued_at >= ? AND status != 'returned'",
        [from.toIso8601String()]);
    return (r.first['s'] as num).toInt();
  }

  /// المستحق من فواتير النهارده اللي لسه ما اتحصّلتش.
  Future<int> dueToday() async {
    final now = DateTime.now();
    final from = DateTime(now.year, now.month, now.day);
    final r = await db.rawQuery(
        "SELECT COALESCE(SUM(total - paid),0) s FROM invoices WHERE issued_at >= ? AND status = 'due'",
        [from.toIso8601String()]);
    return (r.first['s'] as num).toInt();
  }

  /// المتأخر: مستحقات فواتير آجلة من أيام قبل النهارده.
  Future<int> overdue() async {
    final now = DateTime.now();
    final from = DateTime(now.year, now.month, now.day);
    final r = await db.rawQuery(
        "SELECT COALESCE(SUM(total - paid),0) s FROM invoices WHERE issued_at < ? AND status = 'due'",
        [from.toIso8601String()]);
    return (r.first['s'] as num).toInt();
  }

  /// آخر فاتورة للعميل (عشان قائمة العملاء تقول سبب «مسدد» مش صفر جاف).
  Future<Invoice?> lastInvoice(int customerId) async {
    final rows = await db.query('invoices',
        where: "customer_id = ? AND status != 'returned'",
        whereArgs: [customerId],
        orderBy: 'issued_at DESC',
        limit: 1);
    return rows.isEmpty ? null : Invoice.fromMap(rows.first);
  }

  Future<int> countToday() async {
    final now = DateTime.now();
    final from = DateTime(now.year, now.month, now.day);
    final r = await db.rawQuery(
        "SELECT COUNT(*) c FROM invoices WHERE issued_at >= ? AND status != 'returned'",
        [from.toIso8601String()]);
    return r.first['c'] as int;
  }

  Future<List<DaySeries>> last7Days() async {
    final out = <DaySeries>[];
    final now = DateTime.now();
    for (var i = 6; i >= 0; i--) {
      final day = DateTime(now.year, now.month, now.day).subtract(Duration(days: i));
      final next = day.add(const Duration(days: 1));
      final r = await db.rawQuery(
          "SELECT COALESCE(SUM(total),0) s FROM invoices WHERE issued_at >= ? AND issued_at < ? AND status != 'returned'",
          [day.toIso8601String(), next.toIso8601String()]);
      out.add(DaySeries(day, (r.first['s'] as num).toInt()));
    }
    return out;
  }

  Future<int> rangeSales(DateTime from, DateTime to) async {
    final r = await db.rawQuery(
        "SELECT COALESCE(SUM(total),0) s FROM invoices WHERE issued_at >= ? AND issued_at < ? AND status != 'returned'",
        [from.toIso8601String(), to.toIso8601String()]);
    return (r.first['s'] as num).toInt();
  }

  Future<int> rangeProfit(DateTime from, DateTime to) async {
    final r = await db.rawQuery('''
      SELECT COALESCE(SUM((l.unit_price - COALESCE(i.buy_price,0)) * l.qty),0) s
      FROM invoice_lines l
      JOIN invoices v ON v.id = l.invoice_id
      LEFT JOIN items i ON i.id = l.item_id
      WHERE v.issued_at >= ? AND v.issued_at < ? AND v.status != 'returned'
    ''', [from.toIso8601String(), to.toIso8601String()]);
    return (r.first['s'] as num).toInt();
  }

  Future<List<Map<String, Object?>>> topItems(DateTime from, DateTime to, {int limit = 3}) async {
    return db.rawQuery('''
      SELECT l.name name, SUM(l.qty) qty, SUM(l.line_total) amount
      FROM invoice_lines l JOIN invoices v ON v.id = l.invoice_id
      WHERE v.issued_at >= ? AND v.issued_at < ? AND v.status != 'returned'
      GROUP BY l.name ORDER BY amount DESC LIMIT ?
    ''', [from.toIso8601String(), to.toIso8601String(), limit]);
  }

  Future<int> taxForPeriod(DateTime from, DateTime to) async {
    final r = await db.rawQuery(
        "SELECT COALESCE(SUM(tax),0) s FROM invoices WHERE issued_at >= ? AND issued_at < ? AND status != 'returned'",
        [from.toIso8601String(), to.toIso8601String()]);
    return (r.first['s'] as num).toInt();
  }

  /// فاتورة شراء: بترفع المخزون، وبتحدّث آخر تكلفة للصنف، وبتسجّل حركة مخزون.
  Future<int> savePurchase(Purchase pu, List<PurchaseLine> lines) async {
    final total = lines.fold<int>(0, (a, l) => a + l.total);
    // المورد بيتسجل في جدول الموردين مرة واحدة، والفاتورة بتتربط بيه بالمعرّف
    // عشان حسابه يتحسب صح.
    final supplierId = await _supplierIdFor(pu.supplier);
    final id = await db.insert('purchases',
        {...pu.toMap(), 'total': total, 'supplier_id': supplierId});
    for (final l in lines) {
      await db.insert('purchase_lines', {...l.toMap(), 'purchase_id': id});
      if (l.itemId != null) {
        await db.rawUpdate('UPDATE items SET stock = stock + ?, buy_price = ? WHERE id = ?',
            [l.qty, l.unitCost, l.itemId]);
        await db.insert('stock_moves', {
          'store_id': store.id,
          'item_id': l.itemId,
          'delta': l.qty,
          'reason': 'purchase',
          'ref_id': id,
          'at': DateTime.now().toIso8601String(),
          'note': pu.supplier.isEmpty ? 'فاتورة شراء' : 'شراء من ${pu.supplier}',
        });
      }
    }
    final s = sync;
    if (s != null) {
      final uid = await uidFor('purchases', id);
      final payloadLines = <Map<String, dynamic>>[];
      for (final l in lines) {
        payloadLines.add({
          'item_uid': l.itemId == null ? null : await uidFor('items', l.itemId!),
          'name': l.name,
          'qty': l.qty,
          'unit_cost': l.unitCost,
        });
      }
      await s.record(
        deviceId: s.deviceId,
        kind: 'op',
        tbl: 'purchases',
        rowId: uid,
        payload: {
          'handler': 'purchase.save',
          'uid': uid,
          'supplier': pu.supplier,
          'at': pu.at.toIso8601String(),
          'total': total,
          'paid': pu.paid,
          'method': pu.method,
          'note': pu.note,
          'lines': payloadLines,
        },
      );
    }
    await _audit('سجّل فاتورة شراء', 'purchase', id,
        '${lines.length} صنف · ${(total / 100).toStringAsFixed(2)}');
    return id;
  }

  Future<List<Purchase>> purchases() async {
    final rows = await db.query('purchases',
        where: 'deleted_at IS NULL', orderBy: 'at DESC', limit: 200);
    return rows.map(Purchase.fromMap).toList();
  }

  Future<List<PurchaseLine>> purchaseLines(int purchaseId) async {
    final rows = await db.query('purchase_lines', where: 'purchase_id = ?', whereArgs: [purchaseId]);
    return rows.map(PurchaseLine.fromMap).toList();
  }

  Future<int> saveExpense(Expense e) async {
    final id = await db.insert('expenses', e.toMap());
    final s = sync;
    if (s != null) {
      final uid = await uidFor('expenses', id);
      await s.record(
        deviceId: s.deviceId,
        kind: 'op',
        tbl: 'expenses',
        rowId: uid,
        payload: {
          'handler': 'expense.save',
          'uid': uid,
          'category': e.category,
          'amount': e.amount,
          'paid_at': e.paidAt.toIso8601String(),
          'method': e.method,
          'note': e.note,
        },
      );
    }
    await _audit('سجّل مصروفًا', 'expense', id, e.category);
    return id;
  }

  Future<List<Expense>> expenses({DateTime? from, DateTime? to}) async {
    final rows = await db.query('expenses',
        where: from != null ? 'paid_at >= ? AND paid_at < ?' : null,
        whereArgs: from != null ? [from.toIso8601String(), (to ?? DateTime.now()).toIso8601String()] : null,
        orderBy: 'paid_at DESC');
    return rows.map(Expense.fromMap).toList();
  }

  /// بيطلب موافقة على عملية حساسة (خصم فوق الحد أو إرجاع).
  Future<int> requestApproval({
    required String kind,
    int amount = 0,
    String ref = '',
    String note = '',
  }) async {
    final req = ApprovalRequest(
      storeId: store.id,
      kind: kind,
      employeeId: currentEmployeeId,
      employeeName: currentEmployeeName,
      amount: amount,
      ref: ref,
      note: note,
      createdAt: clock(),
    );
    final id = await db.insert('approval_requests', req.toMap());
    await _audit('طلب موافقة', 'approval', id, req.kindLabel);
    return id;
  }

  /// الطلبات المعلّقة، الأحدث الأول.
  Future<List<ApprovalRequest>> pendingApprovals() async {
    final rows = await db.query('approval_requests',
        where: 'status = ?', whereArgs: ['pending'], orderBy: 'created_at DESC');
    return rows.map(ApprovalRequest.fromMap).toList();
  }

  /// الموافقة أو الرفض.
  Future<void> decideApproval(int id, bool approve, {String by = 'صاحب المحل'}) async {
    await db.update(
        'approval_requests',
        {
          'status': approve ? 'approved' : 'rejected',
          'decided_by': by,
          'decided_at': clock().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [id]);
    await _audit(approve ? 'وافق على طلب' : 'رفض طلب', 'approval', id, by);
  }

  Future<Shift?> openShift() async {
    final rows = await db.query('shifts',
        where: 'closed_at IS NULL', orderBy: 'opened_at DESC', limit: 1);
    return rows.isEmpty ? null : Shift.fromMap(rows.first);
  }

  Future<Shift> startShift({int openingCash = 0, String cashier = ''}) async {
    final s = Shift(storeId: store.id, openedAt: clock(), openingCash: openingCash, cashier: cashier);
    final id = await db.insert('shifts', s.toMap());
    final sy = sync;
    if (sy != null) {
      final uid = await uidFor('shifts', id);
      await sy.record(
        deviceId: sy.deviceId,
        kind: 'op',
        tbl: 'shifts',
        rowId: uid,
        payload: {
          'handler': 'shift.start',
          'uid': uid,
          'opened_at': s.openedAt.toIso8601String(),
          'opening_cash': openingCash,
          'cashier': cashier,
          'note': s.note,
        },
      );
    }
    return Shift.fromMap({...s.toMap(), 'id': id});
  }

  Future<void> closeShift(Shift s, int counted) async {
    final closedAt = clock().toIso8601String();
    await db.update('shifts', {
      'closed_at': closedAt,
      'counted_cash': counted,
      'expected_cash': s.expectedCash,
    }, where: 'id = ?', whereArgs: [s.id]);
    final sy = sync;
    if (sy != null) {
      final uid = await uidFor('shifts', s.id);
      await sy.record(
        deviceId: sy.deviceId,
        kind: 'op',
        tbl: 'shifts',
        rowId: uid,
        payload: {
          'handler': 'shift.close',
          'uid': uid,
          'closed_at': closedAt,
          'counted_cash': counted,
          'expected_cash': s.expectedCash,
        },
      );
    }
  }

  Future<void> deleteAllData() async {
    await db.transaction((txn) async {
      for (final t in [
        'invoice_lines', 'invoices', 'payments', 'stock_moves', 'expenses', 'shifts', 'audit_log',
        'customers', 'items', 'stores'
      ]) {
        await txn.delete(t);
      }
    });
  }

  Future<List<Employee>> employees() async {
    final rows = await db.query('employees', orderBy: 'created_at ASC');
    return rows.map(Employee.fromMap).toList();
  }

  Future<int> saveEmployee(Employee e) async {
    await ensureSystemRoles();
    if (e.roleId == null) e.roleId = await roleIdForKey(e.role);
    if (e.id == 0) {
      final id = await db.insert('employees', e.toMap());
      await _recordEmployee(id);
      await _audit('أضاف موظفًا', 'employee', id, e.name);
      return id;
    }
    await db.update('employees', e.toMap(), where: 'id = ?', whereArgs: [e.id]);
    await _recordEmployee(e.id);
    await _audit('عدّل صلاحيات ${e.name}', 'employee', e.id, e.roleLabel);
    return e.id;
  }

  /// الموظف لازم يبقى على السيرفر: جهاز تاني مابيعرفش أسماء الموظفين ولا
  /// أكوادهم من غير العملية دي، فالموظف مايقدرش يشتغل من تليفونه.
  Future<void> _recordEmployee(int id) async {
    if (sync == null) return;
    final rows = await db.query('employees', where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return;
    final uid = await uidFor('employees', id);
    // بصمة الكود وملحه **مش** بيسافروا مع العملية: كل الأعضاء بيقروا sync_ops،
    // وكود ٤ أرقام ببصمة واحدة بيتكسر في لمح البصر. البصمة بتتكتب في مستند
    // الموظف نفسه (stores/{storeId}/employees/{uid}) المقصور على صاحب المحل
    // والموظف صاحب الكود.
    final payload = Map<String, Object?>.from(rows.first)
      ..remove('pin_hash')
      ..remove('pin_salt')
      ..remove('pin_len')
      ..['id'] = id
      ..['uid'] = uid;
    await sync!.record(
      deviceId: sync!.deviceId,
      kind: 'upsert',
      tbl: 'employees',
      rowId: uid,
      payload: payload,
    );
  }

  // ---------- أدوار وصلاحيات الموظفين ----------

  /// الأدوار الافتراضية التلاتة وصلاحياتها. بتتزرع مرة وتتحدّث لو ناقصة.
  Future<void> ensureSystemRoles() async {
    for (final (key, name, perms) in Perm.systemRoles) {
      final found =
          await db.query('roles', where: 'key = ?', whereArgs: [key], limit: 1);
      final int id;
      if (found.isEmpty) {
        id = await db.insert('roles', {
          'store_id': store.id,
          'key': key,
          'name': name,
          'system': 1,
          'created_at': clock().toIso8601String(),
        });
      } else {
        id = found.first['id'] as int;
      }
      for (final p in perms) {
        try {
          await db.insert('role_permissions', {'role_id': id, 'perm': p});
        } catch (_) {
          // الصلاحية موجودة
        }
      }
    }
  }

  Future<int?> roleIdForKey(String key) async {
    final rows = await db.query('roles', where: 'key = ?', whereArgs: [key], limit: 1);
    if (rows.isEmpty) return null;
    return rows.first['id'] as int;
  }

  /// صلاحيات الموظف الفعلية. null = صاحب المحل (كل حاجة).
  /// موظف موقوف = مفيش أي صلاحية.
  Future<Set<String>> permissionsOf(int? employeeId) async {
    if (employeeId == null) return Perm.owner;
    final rows =
        await db.query('employees', where: 'id = ?', whereArgs: [employeeId], limit: 1);
    if (rows.isEmpty) return <String>{};
    final e = Employee.fromMap(rows.first);
    if (!e.active) return <String>{};
    if (e.role == 'owner') return Perm.owner;
    await ensureSystemRoles();
    final rid = e.roleId ?? await roleIdForKey(e.role);
    if (rid == null) return <String>{};
    final pr = await db.query('role_permissions', where: 'role_id = ?', whereArgs: [rid]);
    return {for (final r in pr) r['perm'] as String};
  }

  /// كاتب مستند الكود في السحابة. التطبيق بيركّبه بعد ما يعرف رقم المتجر.
  /// (البصمة ما بتسافرش في sync_ops خلاص.)
  Future<void> Function(String memberUid, String hash, String salt, int len)? pinDocWriter;

  /// الموظف المرتبط بجهاز معيّن (uid)، أو null.
  Future<Employee?> employeeForMember(String memberUid) async {
    if (memberUid.isEmpty) return null;
    final rows = await db.query('employees',
        where: 'member_uid = ?', whereArgs: [memberUid], limit: 1);
    if (rows.isEmpty) return null;
    return Employee.fromMap(rows.first);
  }

  /// بعد موافقة صاحب المحل: نربط جهاز الموظف (uid) بصف موظف.
  /// لو فيه صف بنفس الاسم لسه مش مربوط بنستخدمه، وإلا بنعمل صف جديد.
  Future<int> linkEmployeeToMember(String memberUid, String name) async {
    if (memberUid.isEmpty) return 0;
    final existing = await employeeForMember(memberUid);
    if (existing != null) return existing.id;
    final byName = await db.query('employees',
        where: "member_uid = '' AND name = ?", whereArgs: [name], limit: 1);
    final int id;
    if (byName.isNotEmpty) {
      id = byName.first['id'] as int;
      await db.update('employees', {'member_uid': memberUid},
          where: 'id = ?', whereArgs: [id]);
    } else {
      id = await db.insert('employees', {
        'store_id': store.id,
        'name': name.isEmpty ? 'موظف' : name,
        'role': 'cashier',
        'active': 1,
        'can_invoice': 1,
        'can_return': 1,
        'can_see_profit': 0,
        'can_discount_over_10': 0,
        'member_uid': memberUid,
        'created_at': clock().toIso8601String(),
      });
    }
    await _recordEmployee(id);
    return id;
  }

  /// الموظف على جهازه: بننزّل بصمة كوده من مستنده في السحابة ونخزنها محليًا،
  /// عشان يقدر يدخل وهو أوفلاين بعد كده.
  Future<void> cacheOwnPin(String memberUid, String hash, String salt, int len) async {
    if (memberUid.isEmpty || hash.isEmpty) return;
    await db.update(
        'employees',
        {'pin_hash': hash, 'pin_salt': salt, 'pin_len': len},
        where: 'member_uid = ?',
        whereArgs: [memberUid]);
  }

  /// بيظبط كود دخول جديد لموظف وبيرجّع الكود نفسه مرة واحدة بس.
  /// اللي بيتخزن بعد كده بصمة + ملح، والكود مايتقريش تاني من قاعدة البيانات.
  Future<String> setEmployeePin(int id, {int digits = 4}) async {
    // كود الموظف ٤ أرقام دايماً — ده قرار صاحب المحل، وأي رقم تاني بيترفض
    // بدل ما يتخزن كود بطول مختلف والشاشة ماتعرفش تدخله.
    if (digits != employeePinDigits) {
      throw ArgumentError('كود الموظف لازم يكون $employeePinDigits أرقام');
    }
    final pin = PinCode.generate(employeePinDigits);
    final salt = PinCode.newSalt();
    await db.update(
        'employees',
        {
          'pin_hash': PinCode.hash(pin, salt),
          'pin_salt': salt,
          'pin_len': employeePinDigits,
          'failed_attempts': 0,
          'locked_until': null,
        },
        where: 'id = ?',
        whereArgs: [id]);
    // العملية المتزامنة بتشيل البصمة، فبنكتبها في مستند الموظف في السحابة
    // (مقصور على صاحب المحل والموظف صاحب الكود) عشان يدخل من جهازه.
    final row = await db.query('employees',
        columns: ['member_uid', 'pin_hash', 'pin_salt', 'pin_len'],
        where: 'id = ?',
        whereArgs: [id],
        limit: 1);
    final memberUid = (row.isNotEmpty ? (row.first['member_uid'] ?? '') : '') as String;
    if (memberUid.isNotEmpty && pinDocWriter != null) {
      await pinDocWriter!(memberUid, row.first['pin_hash'] as String,
          row.first['pin_salt'] as String, row.first['pin_len'] as int);
    }
    await _recordEmployee(id);
    return pin;
  }

  /// التحقق من الكود مع حد للمحاولات وقفل مؤقت.
  /// بيرجّع نتيجة واضحة بدل true/false عشان الشاشة تقول السبب.
  /// قفل دخول الموظف بعد ٥ محاولات غلط على نفس الجهاز: ١٠ دقايق.
  static const int pinMaxAttempts = 5;
  static const Duration pinLockFor = Duration(minutes: 10);

  /// ثواني القفل المتبقية للموظف (صفر لو مفتوح).
  Future<int> employeeLockSeconds(int id) async {
    final rows = await db.query('employees', columns: ['locked_until'],
        where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return 0;
    final raw = rows.first['locked_until'] as String?;
    if (raw == null || raw.isEmpty) return 0;
    final until = DateTime.tryParse(raw);
    if (until == null) return 0;
    final left = until.difference(clock()).inSeconds;
    return left > 0 ? left : 0;
  }

  Future<PinCheck> verifyEmployeePin(int id, String pin) async {
    final rows =
        await db.query('employees', where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return PinCheck.noSuchEmployee;
    final e = Employee.fromMap(rows.first);
    if (!e.active) return PinCheck.inactive;
    if (e.pinHash.isEmpty || e.pinSalt.isEmpty) return PinCheck.noPin;
    if (e.isLockedAt(clock())) return PinCheck.locked;
    if (pin.length != e.pinLen) return PinCheck.wrong;

    if (PinCode.matches(pin, e.pinSalt, e.pinHash)) {
      if (e.failedAttempts != 0 || e.lockedUntil != null) {
        await db.update('employees', {'failed_attempts': 0, 'locked_until': null},
            where: 'id = ?', whereArgs: [id]);
      }
      return PinCheck.ok;
    }

    final attempts = e.failedAttempts + 1;
    if (attempts >= pinMaxAttempts) {
      await db.update(
          'employees',
          {
            'failed_attempts': 0,
            'locked_until': clock().add(pinLockFor).toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [id]);
      return PinCheck.lockedNow;
    }
    await db.update('employees', {'failed_attempts': attempts},
        where: 'id = ?', whereArgs: [id]);
    return PinCheck.wrong;
  }

  // ---------- الأجهزة المعتمدة ----------

  /// اعتماد جهاز: أي جهاز جديد لازم صاحب المحل يعتمده قبل ما يشتغل.
  Future<void> approveDevice(String uid, {String name = '', int? employeeId}) async {
    final found = await db.query('devices', where: 'uid = ?', whereArgs: [uid], limit: 1);
    if (found.isEmpty) {
      await db.insert('devices', {
        'store_id': store.id,
        'uid': uid,
        'name': name,
        'employee_id': employeeId,
        'approved_at': clock().toIso8601String(),
        'approved_by': 'المالك',
        'last_seen_at': clock().toIso8601String(),
      });
    } else {
      await db.update(
          'devices',
          {
            'name': name.isEmpty ? (found.first['name'] ?? '') : name,
            'employee_id': employeeId ?? found.first['employee_id'],
            'approved_at': clock().toIso8601String(),
            'approved_by': 'المالك',
            'revoked_at': null,
          },
          where: 'uid = ?',
          whereArgs: [uid]);
    }
    await _audit('اعتمد جهازًا', 'device', null, name.isEmpty ? uid : name);
  }

  /// سحب جهاز: بيتوقف عن المزامنة فورًا.
  Future<void> revokeDevice(String uid) async {
    await db.update('devices', {'revoked_at': clock().toIso8601String()},
        where: 'uid = ?', whereArgs: [uid]);
    await _audit('سحب جهازًا', 'device', null, uid);
  }

  Future<bool> isDeviceApproved(String uid) async {
    final rows = await db.query('devices', where: 'uid = ?', whereArgs: [uid], limit: 1);
    if (rows.isEmpty) return false;
    return rows.first['revoked_at'] == null;
  }

  Future<List<Map<String, Object?>>> devices() =>
      db.query('devices', orderBy: 'approved_at DESC');

  /// آخر ظهور للجهاز — الأساس اللي بيتحدد بيه أبطأ جهاز نشط.
  Future<void> touchDevice(String uid) async {
    await db.update('devices', {'last_seen_at': clock().toIso8601String()},
        where: 'uid = ?', whereArgs: [uid]);
  }

  // ---------- كود صاحب المحل ----------

  Future<bool> get hasOwnerPin async {
    final rows = await db.query('stores',
        columns: ['owner_pin_hash'], where: 'id = ?', whereArgs: [store.id], limit: 1);
    if (rows.isEmpty) return false;
    return ((rows.first['owner_pin_hash'] ?? '') as String).isNotEmpty;
  }

  /// بيظبط كود صاحب المحل وبيرجّعه مرة واحدة بس.
  Future<String> setOwnerPin({int digits = 6}) async {
    final pin = PinCode.generate(digits);
    final salt = PinCode.newSalt();
    await db.update(
        'stores',
        {
          'owner_pin_hash': PinCode.hash(pin, salt),
          'owner_pin_salt': salt,
          'owner_pin_len': digits,
          'owner_pin_attempts': 0,
          'owner_pin_locked_until': null,
        },
        where: 'id = ?',
        whereArgs: [store.id]);
    await _audit('غيّر كود صاحب المحل', 'store', store.id, '');
    return pin;
  }

  /// بيحفظ كود صاحب المحل اللي اختاره بنفسه (أول مرة بيدخله بنفسه).
  Future<void> setOwnerPinValue(String pin) async {
    final salt = PinCode.newSalt();
    await db.update(
        'stores',
        {
          'owner_pin_hash': PinCode.hash(pin, salt),
          'owner_pin_salt': salt,
          'owner_pin_len': pin.length,
          'owner_pin_attempts': 0,
          'owner_pin_locked_until': null,
        },
        where: 'id = ?',
        whereArgs: [store.id]);
    await _audit('ضبط كود صاحب المحل', 'store', store.id, '');
  }

  /// التحقق من كود صاحب المحل بنفس حدود المحاولات والقفل المؤقت.
  Future<PinCheck> verifyOwnerPin(String pin) async {
    final rows = await db.query('stores',
        columns: [
          'owner_pin_hash',
          'owner_pin_salt',
          'owner_pin_len',
          'owner_pin_attempts',
          'owner_pin_locked_until',
        ],
        where: 'id = ?',
        whereArgs: [store.id],
        limit: 1);
    if (rows.isEmpty) return PinCheck.noPin;
    final r = rows.first;
    final hash = (r['owner_pin_hash'] ?? '') as String;
    final salt = (r['owner_pin_salt'] ?? '') as String;
    if (hash.isEmpty || salt.isEmpty) return PinCheck.noPin;
    final len = (r['owner_pin_len'] ?? 6) as int;
    final attempts = (r['owner_pin_attempts'] ?? 0) as int;
    final lockedRaw = r['owner_pin_locked_until'] as String?;
    final lockedUntil = lockedRaw == null ? null : DateTime.tryParse(lockedRaw);
    if (lockedUntil != null && lockedUntil.isAfter(clock())) return PinCheck.locked;
    if (pin.length != len) return PinCheck.wrong;
    if (PinCode.matches(pin, salt, hash)) {
      if (attempts != 0 || lockedRaw != null) {
        await db.update('stores', {'owner_pin_attempts': 0, 'owner_pin_locked_until': null},
            where: 'id = ?', whereArgs: [store.id]);
      }
      return PinCheck.ok;
    }
    final next = attempts + 1;
    if (next >= 5) {
      await db.update(
          'stores',
          {
            'owner_pin_attempts': 0,
            'owner_pin_locked_until':
                clock().add(const Duration(minutes: 5)).toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [store.id]);
      return PinCheck.lockedNow;
    }
    await db.update('stores', {'owner_pin_attempts': next},
        where: 'id = ?', whereArgs: [store.id]);
    return PinCheck.wrong;
  }

  Future<String> ensureStoreCode() async {
    if (store.storeCode.isNotEmpty) return store.storeCode;
    final code = (clock().millisecondsSinceEpoch % 900000 + 100000).toString();
    store.storeCode = code;
    await saveStore(store);
    return code;
  }

  // ---------- مسودات الفواتير: احفظ الفاتورة وكمّلها بعدين ----------

  /// بيحفظ المسودة (جديدة أو تعديل مسودة موجودة) وبيرجّع معرّفها.
  Future<int> saveInvoiceDraft(InvoiceDraft d, {int? id}) async {
    final now = clock().toIso8601String();
    final rows = <String, Object?>{
      'updated_at': now,
      'customer_id': d.customerId ?? 0,
      'customer_name': d.customerName,
      'payment_method': d.paymentMethod,
      'discount': d.discount,
      'discount_type': d.discountType,
      'discount_value': d.discountValue,
      'lines_json': jsonEncode([
        for (final l in d.lines)
          {
            'item_id': l.itemId,
            'name': l.name,
            'qty': l.qty,
            'unit_price': l.unitPrice,
          }
      ]),
    };
    if (id != null) {
      await db.update('invoice_drafts', rows, where: 'id = ?', whereArgs: [id]);
      return id;
    }
    rows['created_at'] = now;
    return db.insert('invoice_drafts', rows);
  }

  /// المسودات المحفوظة، الأحدث تعديلًا الأول.
  Future<List<InvoiceDraftRow>> invoiceDrafts() async {
    final rows = await db.query('invoice_drafts', orderBy: 'updated_at DESC');
    return [for (final r in rows) InvoiceDraftRow.fromMap(r)];
  }

  Future<InvoiceDraftRow?> invoiceDraft(int id) async {
    final rows = await db.query('invoice_drafts', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : InvoiceDraftRow.fromMap(rows.first);
  }

  Future<void> deleteInvoiceDraft(int id) async {
    await db.delete('invoice_drafts', where: 'id = ?', whereArgs: [id]);
  }

  /// الموظف الذي يعمل على الجهاز الآن. null = صاحب المحل.
  /// أي عملية بتتسجل في سجل التعديلات بتاخد الموظف والجهاز تلقائيًا.
  int? currentEmployeeId;

  /// اسم الموظف اللي عليه الجلسة الآن (بيتسجل مع أي عملية حساسة).
  String currentEmployeeName = '';

  /// معرّف الجهاز الحالي، بيتكتب مع كل سطر في سجل التعديلات.
  String currentDeviceId = '';

  Future<void> _audit(String action, String entity, int? id, String detail,
      {int? employeeId,
      String deviceId = '',
      String before = '',
      String after = ''}) async {
    final emp = employeeId ?? currentEmployeeId;
    var actor = 'المالك';
    if (emp != null) {
      final rows = await db
          .query('employees', columns: ['name'], where: 'id = ?', whereArgs: [emp], limit: 1);
      actor = rows.isEmpty ? 'موظف' : (rows.first['name'] as String);
    }
    final auditId = await db.insert('audit_log', {
      'store_id': store.id,
      'actor': actor,
      'action': action,
      'entity': entity,
      'entity_id': id,
      'detail': detail,
      'employee_id': emp,
      'device_id': deviceId.isEmpty ? currentDeviceId : deviceId,
      'before_json': before,
      'after_json': after,
      'at': clock().toIso8601String(),
    });
    await _recordAudit(auditId);
  }

  /// سجل التعديلات بيسافر مع المزامنة: من غير كده صاحب المحل بيشوف بس اللي
  /// حصل على تليفونه، وسجل الكاشير بيضيع مع أول إعادة تثبيت.
  Future<void> _recordAudit(int id, {DatabaseExecutor? tx}) async {
    if (sync == null) return;
    final rows = await (tx ?? db)
        .query('audit_log', where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return;
    final uid = await uidFor('audit_log', id, tx: tx);
    await sync!.record(
      deviceId: sync!.deviceId,
      kind: 'upsert',
      tbl: 'audit_log',
      rowId: uid,
      tx: tx,
      payload: {...rows.first, 'id': id, 'uid': uid},
    );
  }
}
