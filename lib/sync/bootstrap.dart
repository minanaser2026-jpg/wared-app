import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'engine.dart';
import 'payloads.dart';

/// الرفع الأول: بيحوّل الصفوف المحلية اللي عمرها ما اتزامنت لعمليات في الـoutbox
/// بنفس الشكل اللي الحفظ العادي كان هيرفعه.
///
/// ليه ده موجود: `SyncEngine.sync()` بيدفع اللي في الـoutbox بس، والـoutbox
/// بيتملا وقت الحفظ. أي صف اتكتب والتطبيق مش مربوط بالسحابة عمره ما دخل
/// الطابور، فأول دخول بيلاقي طابور فاضي والسحابة تفضل فاضية للأبد.
class BootstrapUpload {
  final Database db;
  final SyncEngine engine;

  /// سلسلة الجهاز اللي بتتحط في عمليات الفواتير.
  final String series;

  BootstrapUpload(this.db, this.engine, {String? series})
      : series = series ?? (engine.series.isEmpty ? 'A' : engine.series);

  static const int batchSize = 50;

  /// عدد الصفوف المحلية اللي هتترفع — بيتعرض للمستخدم قبل ما يوافق.
  Future<int> countRows() async {
    var n = 0;
    for (final t in _plan.keys) {
      final r = await db.rawQuery('SELECT COUNT(*) AS n FROM $t');
      n += (r.isEmpty ? 0 : (r.first['n'] as num?)?.toInt()) ?? 0;
    }
    return n;
  }

  /// جدول -> (الترتيب الزمني، هل هو عملية append-only)
  static const Map<String, String> _plan = {
    'customers': 'created_at',
    'items': 'created_at',
    'suppliers': 'created_at',
    'invoices': 'issued_at',
    'payments': 'paid_at',
    'stock_moves': 'at',
    'expenses': 'paid_at',
    'purchases': 'at',
    'shifts': 'opened_at',
  };

  /// بيبني كل العمليات ويحطها في الطابور. إعادة التشغيل بنفس المعرّفات = no-op.
  Future<int> enqueueAll() async {
    final itemUid = await _uidMap('items');
    final custUid = await _uidMap('customers');
    final invUid = await _uidMap('invoices');
    var made = 0;

    for (final entry in _plan.entries) {
      final table = entry.key;
      final orderCol = entry.value;
      final rows = await db.query(table, orderBy: '$orderCol ASC, id ASC');
      for (final row in rows) {
        var uid = (row['uid'] as String?) ?? '';
        if (uid.isEmpty) {
          // صف قديم من قبل ما الهوية تتعمل: بنولّدها بنفس قاعدة `uidFor`.
          // فيه جداول (زي stock_moves) مفيهاش عمود uid أصلاً، فبنستخدم
          // المعرّف المولّد للعملية بس من غير ما نكتبه في الصف.
          final id = (row['id'] as num?)?.toInt();
          if (id == null) continue;
          uid = '${engine.deviceId}-$table-$id';
          if (await _tableHasUid(table)) {
            await db.update(table, {'uid': uid}, where: 'id = ?', whereArgs: [id]);
          }
        }
        final deleted = row['deleted_at'] != null;
        String kind;
        Map<String, dynamic> payload;
        String tbl = table;
        String rowId = uid;

        if (deleted) {
          kind = 'delete';
          payload = {'handler': '${table}_delete'};
        } else {
          switch (table) {
            case 'customers':
            case 'items':
            case 'suppliers':
              kind = 'upsert';
              payload = _rowPayload(row, uid);
              break;
            case 'invoices':
              kind = 'op';
              payload = await _invoicePayload(row, uid, itemUid, custUid);
              break;
            case 'payments':
              kind = 'op';
              payload = paymentRecordPayload(
                uid: uid,
                customerUid: custUid[(row['customer_id'] as num?)?.toInt()] ?? '',
                invoiceUid: invUid[(row['invoice_id'] as num?)?.toInt()],
                customerId: (row['customer_id'] as num?)?.toInt() ?? 0,
                invoiceId: (row['invoice_id'] as num?)?.toInt(),
                amount: (row['amount'] as num?)?.toInt() ?? 0,
                method: (row['method'] as String?) ?? 'cash',
                paidAt: (row['paid_at'] as String?) ?? '',
              );
              break;
            case 'stock_moves':
              kind = 'op';
              final iUid = itemUid[(row['item_id'] as num?)?.toInt()] ?? '';
              final at = (row['at'] as String?) ?? '';
              rowId = '$iUid-$at';
              payload = stockMovePayload(
                itemUid: iUid,
                itemId: (row['item_id'] as num?)?.toInt() ?? 0,
                delta: (row['delta'] as num?) ?? 0,
                reason: (row['reason'] as String?) ?? '',
                note: (row['note'] as String?) ?? '',
              );
              break;
            case 'expenses':
              kind = 'op';
              payload = expenseSavePayload(
                uid: uid,
                category: (row['category'] as String?) ?? '',
                amount: (row['amount'] as num?)?.toInt() ?? 0,
                paidAt: (row['paid_at'] as String?) ?? '',
                method: (row['method'] as String?) ?? 'cash',
                note: (row['note'] as String?) ?? '',
              );
              break;
            case 'purchases':
              kind = 'op';
              payload = await _purchasePayload(row, uid, itemUid);
              break;
            case 'shifts':
              kind = 'op';
              final closedAt = row['closed_at'] as String?;
              payload = (closedAt == null || closedAt.isEmpty)
                  ? shiftStartPayload(
                      uid: uid,
                      openedAt: (row['opened_at'] as String?) ?? '',
                      openingCash: (row['opening_cash'] as num?)?.toInt() ?? 0,
                      cashier: (row['cashier'] as String?) ?? '',
                      note: (row['note'] as String?) ?? '',
                    )
                  : shiftClosePayload(
                      uid: uid,
                      closedAt: closedAt,
                      countedCash: (row['counted_cash'] as num?)?.toInt() ?? 0,
                      expectedCash: (row['expected_cash'] as num?)?.toInt() ?? 0,
                    );
              break;
            default:
              continue;
          }
        }

        final inserted = await _enqueue(kind: kind, tbl: tbl, rowId: rowId, payload: payload);
        if (inserted) made++;
      }
    }
    return made;
  }

  /// بيدفع اللي في الطابور على دفعات. بيرجّع عدد العمليات اللي اتأكدت.
  ///
  /// القاعدة: العملية ما تتعلّمش «اترفعت» غير بعد ما الدفعة تنجح. أي فشل بيوقف
  /// الرفع والباقي بيفضل في الطابور.
  Future<int> push({void Function(int done, int total)? onProgress}) async {
    final pending = await engine.outbox.pending();
    final total = pending.length;
    var done = 0;
    onProgress?.call(done, total);
    for (var i = 0; i < pending.length; i += batchSize) {
      final batch = pending.sublist(i, (i + batchSize).clamp(0, pending.length));
      final accepted = await engine.remote.pushOps(
          engine.actorUid.isEmpty ? batch : batch.map((o) => o.withActor(engine.actorUid)).toList());
      if (accepted.isNotEmpty) {
        await engine.outbox.markPushed(accepted.toList());
      }
      if (accepted.length != batch.length) {
        // فيه عمليات اترفضت: الباقي اتسجل، والمرفوضة تفضل في الطابور.
        done += accepted.length;
        onProgress?.call(done, total);
        throw StateError('اترفضت ${batch.length - accepted.length} عملية من ${batch.length}');
      }
      done += batch.length;
      onProgress?.call(done, total);
    }
    return done;
  }

  // ---------- داخلي ----------

  final Map<String, bool> _uidCol = {};

  /// هل الجدول فيه عمود uid؟ (بعض الجداول بتتعامل بالهوية المولّدة بس)
  Future<bool> _tableHasUid(String table) async {
    final cached = _uidCol[table];
    if (cached != null) return cached;
    final cols = await db.rawQuery('PRAGMA table_info($table)');
    final has = cols.any((c) => c['name'] == 'uid');
    _uidCol[table] = has;
    return has;
  }

  Future<Map<int, String>> _uidMap(String table) async {
    final rows = await db.query(table, columns: ['id', 'uid']);
    final out = <int, String>{};
    for (final r in rows) {
      final id = (r['id'] as num?)?.toInt();
      final uid = r['uid'] as String?;
      if (id != null && uid != null && uid.isNotEmpty) out[id] = uid;
    }
    return out;
  }

  Map<String, dynamic> _rowPayload(Map<String, dynamic> row, String uid) {
    final p = Map<String, dynamic>.from(row)..remove('id');
    p['uid'] = uid;
    return p;
  }

  Future<Map<String, dynamic>> _invoicePayload(
    Map<String, dynamic> row,
    String uid,
    Map<int, String> itemUid,
    Map<int, String> custUid,
  ) async {
    final id = (row['id'] as num?)?.toInt() ?? 0;
    final lineRows = await db.query('invoice_lines',
        where: 'invoice_id = ?', whereArgs: [id], orderBy: 'id ASC');
    final lines = <Map<String, dynamic>>[];
    for (final l in lineRows) {
      final iid = (l['item_id'] as num?)?.toInt();
      lines.add(invoiceLinePayload(
        itemUid: iid == null ? null : itemUid[iid],
        itemId: iid,
        name: (l['name'] as String?) ?? '',
        qty: (l['qty'] as num?) ?? 0,
        unitPrice: (l['unit_price'] as num?)?.toInt() ?? 0,
        lineTotal: (l['line_total'] as num?)?.toInt() ?? 0,
      ));
    }
    final cid = (row['customer_id'] as num?)?.toInt();
    return invoiceIssuePayload(
      uid: uid,
      series: series,
      seq: (row['seq'] as num?)?.toInt() ?? 0,
      customerUid: cid == null ? null : custUid[cid],
      customerId: cid,
      // الأعمدة دي مش متخزّنة محليًا؛ الإجمالي هو الحكم.
      discount: 0,
      discountType: 'amount',
      discountValue: 0,
      customerName: (row['customer_name'] as String?) ?? 'عميل نقدي',
      issuedAt: (row['issued_at'] as String?) ?? '',
      subtotal: (row['subtotal'] as num?)?.toInt() ?? 0,
      tax: (row['tax'] as num?)?.toInt() ?? 0,
      total: (row['total'] as num?)?.toInt() ?? 0,
      taxRate: (row['tax_rate'] as num?) ?? 0.14,
      taxInclusive: (row['tax_inclusive'] as num?)?.toInt() ?? 1,
      paid: (row['paid'] as num?)?.toInt() ?? 0,
      status: (row['status'] as String?) ?? 'paid',
      paymentMethod: (row['payment_method'] as String?) ?? 'cash',
      lines: lines,
    );
  }

  Future<Map<String, dynamic>> _purchasePayload(
    Map<String, dynamic> row,
    String uid,
    Map<int, String> itemUid,
  ) async {
    final id = (row['id'] as num?)?.toInt() ?? 0;
    final lineRows = await db.query('purchase_lines',
        where: 'purchase_id = ?', whereArgs: [id], orderBy: 'id ASC');
    final lines = <Map<String, dynamic>>[];
    for (final l in lineRows) {
      final iid = (l['item_id'] as num?)?.toInt();
      lines.add(purchaseLinePayload(
        itemUid: iid == null ? null : itemUid[iid],
        name: (l['name'] as String?) ?? '',
        qty: (l['qty'] as num?) ?? 0,
        unitCost: (l['unit_cost'] as num?)?.toInt() ?? 0,
      ));
    }
    return purchaseSavePayload(
      uid: uid,
      supplier: (row['supplier'] as String?) ?? '',
      at: (row['at'] as String?) ?? '',
      total: (row['total'] as num?)?.toInt() ?? 0,
      paid: (row['paid'] as num?)?.toInt() ?? 0,
      method: (row['method'] as String?) ?? 'cash',
      note: (row['note'] as String?) ?? '',
      lines: lines,
    );
  }

  /// معرّف ثابت من هوية الصف: إعادة التشغيل بتضرب في نفس المفتاح فمايتكررش.
  Future<bool> _enqueue({
    required String kind,
    required String tbl,
    required String rowId,
    required Map<String, dynamic> payload,
  }) async {
    final opId = 'bootstrap-$tbl-$rowId';
    final hlc = engine.hlc.next();
    final res = await db.insert(
      'outbox',
      {
        'op_id': opId,
        'device_id': engine.deviceId,
        'kind': kind,
        'tbl': tbl,
        'row_id': rowId,
        'payload': jsonEncode(payload),
        'hlc': hlc,
        'created_at': DateTime.now().toIso8601String(),
        'pushed': 0,
        'attempts': 0,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    return res != 0;
  }
}
