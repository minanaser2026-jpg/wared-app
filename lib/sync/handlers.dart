import 'package:sqflite/sqflite.dart';

import 'engine.dart';
import 'models.dart';

/// معالجات العمليات الـappend-only.
/// المحرك بيمنع التطبيق المزدوج بالـop_id، والمعالج بيضمن إن الحركة نفسها
/// ما تتكررش (فواتير برقم السلسلة، حركات مخزون بـop_id).
/// بيقرا رقم من أي شكل (int أو نص) — الحمولات القديمة كانت بتبعت أرقام كنصوص.
int asInt(Object? v) {
  if (v is num) return v.toInt();
  if (v == null) return 0;
  return int.tryParse('$v') ?? 0;
}

double asDouble(Object? v) {
  if (v is num) return v.toDouble();
  if (v == null) return 0;
  return double.tryParse('$v') ?? 0;
}

/// الـid المحلي المقابل لهوية عالمية (uid). null يعني الصف مش موجود هنا.
Future<int?> _idByUid(Database db, String table, Object? uid) async {
  if (uid is! String || uid.isEmpty) return null;
  final r = await db.query(table, columns: ['id'], where: 'uid = ?', whereArgs: [uid], limit: 1);
  return r.isEmpty ? null : (r.first['id'] as num).toInt();
}

/// الرقم التالي الحر في سلسلة أرقام الفواتير على الجهاز ده.
Future<int> _nextSeq(Database db) async {
  final r = await db.rawQuery('SELECT COALESCE(MAX(seq),0) m FROM invoices');
  return (r.first['m'] as num).toInt() + 1;
}

Future<void> Function(Database, SyncOp) invoiceIssue([SyncEngine? engine]) {
  return (db, op) async {
    final p = op.payload;
    final series = (p['series'] as String?) ?? op.deviceId.toUpperCase();
    var seq = (p['seq'] as num?)?.toInt() ?? 0;
    // رقم الفاتورة = سلسلة الجهاز + رقمه المتسلسل. مفيش تعارض ممكن.
    final invoiceUid = (p['uid'] as String?) ?? op.rowId;
    final already = await db.query('invoices',
        where: 'device_id = ? AND seq = ?', whereArgs: [op.deviceId, seq], limit: 1);
    if (already.isNotEmpty) return;
    final dup = await db.query('invoices', where: 'uid = ?', whereArgs: [invoiceUid], limit: 1);
    if (dup.isNotEmpty) return;

    // رقم الفاتورة لازم يبقى فريد على كل أجهزة المحل. لو جهازين أصدرا فاتورة
    // وكل واحد مش محدّث، الرقم بيتكرر — فالأحدث (بساعة المزامنة، وبعدها الهوية)
    // بيكسب الرقم، والتاني بياخد الرقم اللي بعده. القاعدة واحدة عند كل الأجهزة،
    // فبيوصلوا لنفس النتيجة بعد المزامنة.
    final clash = await db.query('invoices',
        where: 'seq = ? AND uid != ?', whereArgs: [seq, invoiceUid], limit: 1);
    if (clash.isNotEmpty) {
      final clashHlc = (clash.first['hlc'] as num?)?.toInt() ?? 0;
      final clashUid = (clash.first['uid'] as String?) ?? '';
      final incomingWins =
          op.hlc > clashHlc || (op.hlc == clashHlc && invoiceUid.compareTo(clashUid) > 0);
      if (incomingWins) {
        seq = await _nextSeq(db);
      } else {
        final movedSeq = await _nextSeq(db);
        final localId = (clash.first['id'] as num).toInt();
        await db.update('invoices', {'seq': movedSeq}, where: 'id = ?', whereArgs: [localId]);
        // باقي الأجهزة لازم تعرف إن الرقم المحلي اتغيّر، وإلا يفضل عندها قديم.
        if (engine != null && clashUid.isNotEmpty) {
          await engine.record(
            deviceId: engine.deviceId,
            kind: 'op',
            tbl: 'invoices',
            rowId: clashUid,
            payload: {'handler': 'invoice.renumber', 'uid': clashUid, 'seq': movedSeq},
          );
        }
      }
    }

    final id = await db.insert('invoices', {
      'uid': invoiceUid,
      'seq': seq,
      'customer_id': p['customer_id'],
      'customer_name': p['customer_name'] ?? 'عميل نقدي',
      // تاريخ الفاتورة الأصلي لو العملية شايلاه (الرفع الأول بيشيله)،
      // وإلا وقت العملية نفسها — نفس سلوك كل العمليات القديمة بالظبط.
      'issued_at': (p['issued_at'] as String?) ?? op.createdAt,
      'subtotal': p['subtotal'] ?? 0,
      'tax': p['tax'] ?? 0,
      'total': p['total'] ?? 0,
      'discount': asInt(p['discount']),
      'discount_type': p['discount_type'] ?? 'amount',
      'discount_value': asDouble(p['discount_value']),
      'tax_rate': p['tax_rate'] ?? 0.14,
      'tax_inclusive': p['tax_inclusive'] ?? 1,
      'paid': p['paid'] ?? 0,
      'status': p['status'] ?? 'paid',
      'payment_method': p['payment_method'] ?? 'cash',
      'qr': p['qr'] ?? '',
      'device_id': op.deviceId,
      'hlc': op.hlc,
      'rev': 1,
    });
    Future<int> localItemId(Map<String, dynamic> l) async {
      final uid = l['item_uid'] as String?;
      if (uid != null && uid.isNotEmpty) {
        final r = await db.query('items', columns: ['id'], where: 'uid = ?', whereArgs: [uid], limit: 1);
        if (r.isNotEmpty) return (r.first['id'] as num).toInt();
      }
      return asInt(l['item_id']);
    }

    for (final line in (p['lines'] as List? ?? const [])) {
      final l = (line as Map).cast<String, dynamic>();
      await db.insert('invoice_lines', {
        'invoice_id': id,
        'item_id': await localItemId(l),
        'name': l['name'] ?? '',
        'qty': asDouble(l['qty']),
        'unit_price': asInt(l['unit_price']),
        'line_total': asInt(l['line_total']),
      });
    }
    // خصم المخزون مرة واحدة بس (نفس الـop_id ما يتنفذش مرتين)
    for (final line in (p['lines'] as List? ?? const [])) {
      final l = (line as Map).cast<String, dynamic>();
      final qty = asDouble(l['qty']);
      if (qty == 0) continue;
      final localId = await localItemId(l);
      await db.rawUpdate('UPDATE items SET stock = stock - ? WHERE id = ?', [qty, localId]);
      await db.insert('stock_moves', {
        'item_id': localId,
        'delta': -qty,
        'reason': 'sale',
        'at': op.createdAt,
        'ref_id': id,
      });
    }
    _ = series; // السلسلة بتتسجل في السيرفر، والرقم المعروض = series-seq
  };
}

/// تغيير رقم فاتورة اتغيّر بسبب تعارض ترقيم بين جهازين.
Future<void> Function(Database, SyncOp) invoiceRenumber() {
  return (db, op) async {
    final p = op.payload;
    final id = await _idByUid(db, 'invoices', p['uid'] ?? op.rowId);
    if (id == null) return;
    final seq = asInt(p['seq']);
    if (seq <= 0) return;
    final row = await db.query('invoices', columns: ['seq'], where: 'id = ?', whereArgs: [id], limit: 1);
    if (row.isEmpty) return;
    if (asInt(row.first['seq']) == seq) return;
    await db.update('invoices', {'seq': seq, 'hlc': op.hlc}, where: 'id = ?', whereArgs: [id]);
  };
}

Future<void> Function(Database, SyncOp) stockMove() {
  return (db, op) async {
    final p = op.payload;
    final itemUid = p['item_uid'] as String?;
    var itemId = asInt(p['item_id']);
    if (itemUid != null && itemUid.isNotEmpty) {
      final r = await db.query('items', columns: ['id'], where: 'uid = ?', whereArgs: [itemUid], limit: 1);
      if (r.isNotEmpty) itemId = (r.first['id'] as num).toInt();
    }
    final delta = asDouble(p['delta']);
    await db.rawUpdate('UPDATE items SET stock = stock + ? WHERE id = ?', [delta, itemId]);
    await db.insert('stock_moves', {
      'item_id': itemId,
      'delta': delta,
      'reason': p['reason'] ?? 'adjust',
      'at': op.createdAt,
      'note': 'op:${op.opId}',
    });
  };
}

/// دفعة عميل اتسجلت على جهاز تاني: بتتضاف هنا وبتتوزّع على الفواتير المستحقة
/// بنفس ترتيب الجهاز اللي دفع، فالرصيد يبقى زي ما هو على الجهازين.
Future<void> Function(Database, SyncOp) paymentRecord() {
  return (db, op) async {
    final p = op.payload;
    final uid = (p['uid'] as String?) ?? op.rowId;
    final dup = await db.query('payments', where: 'uid = ?', whereArgs: [uid], limit: 1);
    if (dup.isNotEmpty) return;
    var customerId = await _idByUid(db, 'customers', p['customer_uid']);
    customerId ??= asInt(p['customer_id']);
    if (customerId == 0) return; // العميل مش موجود على الجهاز ده
    final invoiceId =
        await _idByUid(db, 'invoices', p['invoice_uid']) ?? (p['invoice_id'] as num?)?.toInt();
    final amount = asInt(p['amount']);
    await db.insert('payments', {
      'uid': uid,
      'customer_id': customerId,
      'invoice_id': invoiceId,
      'amount': amount,
      'method': p['method'] ?? 'cash',
      'paid_at': (p['paid_at'] as String?) ?? op.createdAt,
      'note': '',
      'device_id': op.deviceId,
      'hlc': op.hlc,
    });
    var left = amount;
    final dues = await db.query('invoices',
        where: 'customer_id = ? AND status = ?',
        whereArgs: [customerId, 'due'],
        orderBy: 'issued_at ASC');
    for (final row in dues) {
      if (left <= 0) break;
      final total = (row['total'] as num?)?.toInt() ?? 0;
      final paid = (row['paid'] as num?)?.toInt() ?? 0;
      final due = (total - paid).clamp(0, total);
      if (due <= 0) continue;
      final take = left >= due ? due : left;
      final newPaid = paid + take;
      await db.update('invoices', {
        'paid': newPaid,
        'status': newPaid >= total ? 'paid' : 'due',
      }, where: 'id = ?', whereArgs: [row['id']]);
      left -= take;
    }
  };
}

/// فاتورة شراء اتسجلت على جهاز تاني: المخزون وآخر سعر شراء بيتحدّثوا هنا كمان.
Future<void> Function(Database, SyncOp) purchaseSave() {
  return (db, op) async {
    final p = op.payload;
    final uid = (p['uid'] as String?) ?? op.rowId;
    final dup = await db.query('purchases', where: 'uid = ?', whereArgs: [uid], limit: 1);
    if (dup.isNotEmpty) return;
    final id = await db.insert('purchases', {
      'uid': uid,
      'supplier': p['supplier'] ?? '',
      'at': (p['at'] as String?) ?? op.createdAt,
      'total': asInt(p['total']),
      'paid': asInt(p['paid']),
      'method': p['method'] ?? 'cash',
      'note': p['note'] ?? '',
      'created_at': op.createdAt,
      'device_id': op.deviceId,
      'hlc': op.hlc,
    });
    for (final raw in (p['lines'] as List? ?? const [])) {
      final l = (raw as Map).cast<String, dynamic>();
      final itemId = await _idByUid(db, 'items', l['item_uid']);
      await db.insert('purchase_lines', {
        'purchase_id': id,
        'item_id': itemId,
        'name': l['name'] ?? '',
        'qty': asDouble(l['qty']),
        'unit_cost': asInt(l['unit_cost']),
      });
      if (itemId == null) continue;
      final qty = asDouble(l['qty']);
      await db.rawUpdate('UPDATE items SET stock = stock + ?, buy_price = ? WHERE id = ?',
          [qty, asInt(l['unit_cost']), itemId]);
      await db.insert('stock_moves', {
        'item_id': itemId,
        'delta': qty,
        'reason': 'purchase',
        'at': op.createdAt,
        'note': 'op:${op.opId}',
      });
    }
  };
}

Future<void> Function(Database, SyncOp) expenseSave() {
  return (db, op) async {
    final p = op.payload;
    final uid = (p['uid'] as String?) ?? op.rowId;
    final dup = await db.query('expenses', where: 'uid = ?', whereArgs: [uid], limit: 1);
    if (dup.isNotEmpty) return;
    await db.insert('expenses', {
      'uid': uid,
      'category': p['category'] ?? '',
      'amount': asInt(p['amount']),
      'paid_at': (p['paid_at'] as String?) ?? op.createdAt,
      'method': p['method'] ?? 'cash',
      'note': p['note'] ?? '',
      'device_id': op.deviceId,
      'hlc': op.hlc,
    });
  };
}

Future<void> Function(Database, SyncOp) shiftStart() {
  return (db, op) async {
    final p = op.payload;
    final uid = (p['uid'] as String?) ?? op.rowId;
    final dup = await db.query('shifts', where: 'uid = ?', whereArgs: [uid], limit: 1);
    if (dup.isNotEmpty) return;
    await db.insert('shifts', {
      'uid': uid,
      'opened_at': (p['opened_at'] as String?) ?? op.createdAt,
      'opening_cash': asInt(p['opening_cash']),
      'expected_cash': 0,
      'cashier': p['cashier'] ?? '',
      'note': p['note'] ?? '',
      'device_id': op.deviceId,
      'hlc': op.hlc,
    });
  };
}

Future<void> Function(Database, SyncOp) shiftClose() {
  return (db, op) async {
    final p = op.payload;
    final id = await _idByUid(db, 'shifts', p['uid'] ?? op.rowId);
    if (id == null) return;
    await db.update('shifts', {
      'closed_at': (p['closed_at'] as String?) ?? op.createdAt,
      'counted_cash': asInt(p['counted_cash']),
      'expected_cash': asInt(p['expected_cash']),
      'hlc': op.hlc,
    }, where: 'id = ?', whereArgs: [id]);
  };
}

/// إعدادات المحل: بتتطبق على صف المحل الموجود على الجهاز، مش بتنشئ صف جديد
/// (المحل صف واحد، والـuid بتاعه بيختلف من جهاز للتاني).
Future<void> Function(Database, SyncOp) storeSave() {
  return (db, op) async {
    final rows = await db.query('stores', limit: 1);
    if (rows.isEmpty) return;
    final localHlc = (rows.first['hlc'] as num?)?.toInt() ?? 0;
    if (op.hlc < localHlc) return;
    final p = Map<String, dynamic>.from(op.payload)
      ..remove('id')
      ..remove('uid')
      ..remove('handler')
      // ربط الجهاز بحسابه شأن محلي: مستند محل جديد بيتبعت باسم فاضي، وممنوع
      // يغيّر ربط الجهاز ده.
      ..remove('cloud_uid')
      ..remove('owner_pin_hash')
      ..remove('owner_pin_salt')
      ..remove('owner_pin_attempts')
      ..remove('owner_pin_locked_until');
    // اسم فاضي مش معلومة: مستند المحل بيتعمل باسم فاضي عند أول دخول، وممنوع
    // يمسح اسم محل حقيقي على جهاز فيه بيانات.
    if (((p['name'] as String?) ?? '').isEmpty) {
      final localName = (rows.first['name'] as String?) ?? '';
      if (localName.isNotEmpty) p.remove('name');
    }
    await db.update('stores', {...p, 'hlc': op.hlc},
        where: 'id = ?', whereArgs: [rows.first['id']]);
  };
}

Map<String, Future<void> Function(Database, SyncOp)> defaultHandlers([SyncEngine? engine]) => {
      'store.save': storeSave(),
      'invoice.issue': invoiceIssue(engine),
      'invoice.renumber': invoiceRenumber(),
      'stock.move': stockMove(),
      'payment.record': paymentRecord(),
      'purchase.save': purchaseSave(),
      'expense.save': expenseSave(),
      'shift.start': shiftStart(),
      'shift.close': shiftClose(),
    };

// ignore: unused_element
var _ = null;
