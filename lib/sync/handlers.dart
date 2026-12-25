import 'package:sqflite/sqflite.dart';

import 'engine.dart';
import 'models.dart';

/// معالجات العمليات الـappend-only.
/// المحرك بيمنع التطبيق المزدوج بالـop_id، والمعالج بيضمن إن الحركة نفسها
/// ما تتكررش (فواتير برقم السلسلة، حركات مخزون بـop_id).
Future<void> Function(Database, SyncOp) invoiceIssue() {
  return (db, op) async {
    final p = op.payload;
    final series = (p['series'] as String?) ?? op.deviceId.toUpperCase();
    final seq = (p['seq'] as num?)?.toInt() ?? 0;
    // رقم الفاتورة = سلسلة الجهاز + رقمه المتسلسل. مفيش تعارض ممكن.
    final already = await db.query('invoices',
        where: 'device_id = ? AND seq = ?', whereArgs: [op.deviceId, seq], limit: 1);
    if (already.isNotEmpty) return;
    final id = await db.insert('invoices', {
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
    for (final line in (p['lines'] as List? ?? const [])) {
      final l = (line as Map).cast<String, dynamic>();
      await db.insert('invoice_lines', {
        'invoice_id': id,
        'item_id': l['item_id'],
        'name': l['name'] ?? '',
        'qty': l['qty'] ?? 0,
        'unit_price': l['unit_price'] ?? 0,
        'line_total': l['line_total'] ?? 0,
      });
    }
    // خصم المخزون مرة واحدة بس (نفس الـop_id ما يتنفذش مرتين)
    for (final line in (p['lines'] as List? ?? const [])) {
      final l = (line as Map).cast<String, dynamic>();
      final qty = (l['qty'] as num?)?.toDouble() ?? 0;
      if (qty == 0) continue;
      await db.rawUpdate('UPDATE items SET stock = stock - ? WHERE id = ?', [qty, l['item_id'].toString()]);
      await db.insert('stock_moves', {
        'item_id': l['item_id'],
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
    final itemId = p['item_id'].toString();
    final delta = (p['delta'] as num).toDouble();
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
