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

Future<void> Function(Database, SyncOp) invoiceIssue() {
  return (db, op) async {
    final p = op.payload;
    final series = (p['series'] as String?) ?? op.deviceId.toUpperCase();
    final seq = (p['seq'] as num?)?.toInt() ?? 0;
    // رقم الفاتورة = سلسلة الجهاز + رقمه المتسلسل. مفيش تعارض ممكن.
    final invoiceUid = (p['uid'] as String?) ?? op.rowId;
    final already = await db.query('invoices',
        where: 'device_id = ? AND seq = ?', whereArgs: [op.deviceId, seq], limit: 1);
    if (already.isNotEmpty) return;
    final dup = await db.query('invoices', where: 'uid = ?', whereArgs: [invoiceUid], limit: 1);
    if (dup.isNotEmpty) return;
    final id = await db.insert('invoices', {
      'uid': invoiceUid,
      'seq': seq,
      'customer_id': p['customer_id'],
      'customer_name': p['customer_name'] ?? 'عميل نقدي',
      'issued_at': op.createdAt,
      'subtotal': p['subtotal'] ?? 0,
      'tax': p['tax'] ?? 0,
      'total': p['total'] ?? 0,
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

Map<String, Future<void> Function(Database, SyncOp)> defaultHandlers() => {
      'invoice.issue': invoiceIssue(),
      'stock.move': stockMove(),
    };

// ignore: unused_element
var _ = null;
