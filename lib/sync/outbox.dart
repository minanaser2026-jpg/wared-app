import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'models.dart';

/// سجل التعديلات المحلية اللي لسه ما اترفعتش للسحابة.
/// بيتكتب في نفس الـtransaction بتاعة التعديل نفسه، عشان ما يضيعش تعديل أبدًا.
class Outbox {
  final Database db;
  Outbox(this.db);

  Future<void> add(SyncOp op) async {
    await db.insert(
      'outbox',
      {
        'op_id': op.opId,
        'device_id': op.deviceId,
        'kind': op.kind,
        'tbl': op.tbl,
        'row_id': op.rowId,
        'payload': jsonEncode(op.payload),
        'hlc': op.hlc,
        'created_at': op.createdAt,
        'pushed': 0,
        'attempts': 0,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<List<SyncOp>> pending({int limit = 200}) async {
    final rows = await db.query('outbox',
        where: 'pushed = 0', orderBy: 'hlc ASC', limit: limit);
    return rows.map(_toOp).toList();
  }

  Future<void> markPushed(List<String> opIds) async {
    if (opIds.isEmpty) return;
    final batch = db.batch();
    for (final id in opIds) {
      batch.update('outbox', {'pushed': 1}, where: 'op_id = ?', whereArgs: [id]);
    }
    await batch.commit(noResult: true);
  }

  Future<int> pendingCount() async {
    final r = await db.rawQuery('SELECT COUNT(*) c FROM outbox WHERE pushed = 0');
    return (r.first['c'] as num).toInt();
  }

  SyncOp _toOp(Map<String, Object?> r) => SyncOp(
        opId: r['op_id'] as String,
        deviceId: r['device_id'] as String,
        kind: r['kind'] as String,
        tbl: r['tbl'] as String,
        rowId: r['row_id'] as String,
        payload: jsonDecode(r['payload'] as String) as Map<String, dynamic>,
        hlc: (r['hlc'] as num).toInt(),
        createdAt: r['created_at'] as String,
      );
}
