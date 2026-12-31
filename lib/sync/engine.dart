import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'models.dart';
import 'outbox.dart';
import 'remote.dart';
import 'snapshot.dart';

/// محرك المزامنة: يدفع الـoutbox، يسحب الجديد، ويطبّق التغييرات محليًا.
///
/// قواعد التطبيق:
/// - `upsert` / `delete` (بيانات أساسية): آخر تعديل بيفوز حسب الـhlc، ولو اتساوى
///   بيفوز معرّف الجهاز الأكبر (ترتيب ثابت عند كل الأجهزة).
/// - `op` (فواتير، مخزون، دفعات، ورديات): بتتطبّق مرة واحدة بالـop_id، ومش بتتلغي
///   بترتيب زمني — لأن دي حركات مالية/مخزنية لازم تتراكم مش تتكتب فوق بعض.
class SyncEngine {
  final Database db;
  /// بيتغيّر بعد تسجيل الدخول (من NotConfiguredRemote لـFirestoreRemote).
  SyncRemote remote;
  final Outbox outbox;
  final Hlc hlc;

  /// معالجات العمليات الـappend-only، مسجّلة بالاسم: 'invoice.issue' مثلاً.
  /// مش final لأن المعالجات نفسها بتاخد المحرك (عشان تسجّل عملية محلية وقت
  /// الحل، زي تغيير رقم فاتورة بسبب تعارض).
  Map<String, Future<void> Function(Database db, SyncOp op)> handlers;

  String _lastOpId = '';

  /// أعلى hlc وصل من السحابة. السحب بيبدأ من هنا مش من ساعة الجهاز:
  /// الساعة المحلية بتتقدم بالتعديلات المحلية، فلو استخدمناها كنا بنسيب
  /// عمليات الأجهزة التانية اللي ساعتها أبطأ (اختبار جهازين كشف ده).
  int _pulledHlc = 0;
  bool _pulledLoaded = false;

  String deviceId = '';
  String series = 'A';

  /// حساب Firebase المسجّل على الجهاز دلوقتي — بيتحط من المتحكم بعد الدخول.
  /// صفوف التدقيق بتحمل `actor_uid` بيه عشان السيرفر يعرف مين كتبها.
  String actorUid = '';

  /// بيتنادى بعد أي تعديل محلي بيتسجل في الطابور — المزامنة التلقائية بتسمعه
  /// عشان ترفع بعد كل حفظ من غير ما المستخدم يدوس حاجة.
  void Function()? onLocalChange;

  SyncEngine({
    required this.db,
    required this.remote,
    required this.outbox,
    required this.hlc,
    Map<String, Future<void> Function(Database db, SyncOp op)>? handlers,
  }) : handlers = handlers ?? const {};

  Future<SyncResult> sync() async {
    // قبل السحب: لو الجهاز ده أقدم من الـsnapshot (جهاز جديد أو رجع بعد غياب)،
    // بيقرا الحالة الجاهزة بدل ما يعيد تشغيل تاريخ اتمسح أصلاً.
    var snapshotLoaded = 0;
    final info = await remote.snapshotInfo();
    if (info != null && info.watermark > 0 && info.watermark > hlc.value) {
      snapshotLoaded = await _loadSnapshot(info);
    }

    final pending = await outbox.pending();
    if (pending.isNotEmpty) {
      final accepted = await remote.pushOps(
          actorUid.isEmpty ? pending : pending.map((o) => o.withActor(actorUid)).toList());
      if (accepted.isNotEmpty) {
        await outbox.markPushed(accepted.toList());
      }
    }

    final state = await db.query('sync_state', where: 'id = 1', limit: 1);
    final lastOpId = (state.isEmpty ? '' : (state.first['last_op_id'] as String? ?? ''));
    if (!_pulledLoaded) {
      _pulledHlc = state.isEmpty ? 0 : ((state.first['pulled_hlc'] as num?)?.toInt() ?? 0);
      _pulledLoaded = true;
    }
    final incoming = await remote.pullOps(_pulledHlc, lastOpId);
    var applied = 0;
    var skipped = 0;
    for (final op in incoming) {
      final did = await apply(op);
      if (did) {
        applied++;
      } else {
        skipped++;
      }
      hlc.observe(op.hlc);
      // المؤشر بيتقدم بعمليات الأجهزة التانية بس. عمليات الجهاز نفسه ساعاتها
      // متقدّمة، ولو حرّكناها بيهم كنا بنتخطى عملية جهاز تاني ساعته أبطأ
      // ووصلت بعد كده — وده اللي كان بيضيّع صنف كامل بين جهازين.
      if (op.deviceId != deviceId && op.hlc > _pulledHlc) _pulledHlc = op.hlc;
    }
    if (incoming.isNotEmpty) {
      _lastOpId = incoming.last.opId;
    }
    await _saveState();
    // تسجيل مؤشر الجهاز — من غير كده بيتحسب ميت بعد ٣٠ يوم
    try {
      await remote.touchDevice(hlc.value);
    } catch (_) {}
    return SyncResult(
        pushed: pending.length,
        pulled: incoming.length,
        applied: applied,
        skipped: skipped,
        snapshotRows: snapshotLoaded);
  }

  /// بيحمّل صفوف الـsnapshot في الجداول المحلية كما هي (بيانات مادة).
  /// مابيستبدلش صف محلي أحدث: لو الصف الموجود عنده hlc أكبر، بيسيبه.
  Future<int> _loadSnapshot(SnapshotInfo info) async {
    var loaded = 0;
    for (final entry in info.chunks.entries) {
      final table = entry.key;
      if (entry.value <= 0) continue;
      List<Map<String, dynamic>> rows;
      try {
        rows = await remote.snapshotRows(table, chunks: entry.value);
      } catch (_) {
        continue; // جدول مش موجود عند النسخة دي — نتخطاه
      }
      for (final row in rows) {
        final id = row['id'];
        if (id == null) continue;
        final local = await db.query(table, where: 'id = ?', whereArgs: [id], limit: 1);
        final incomingHlc = (row['hlc'] as num?)?.toInt() ?? 0;
        if (local.isEmpty) {
          try {
            await db.insert(table, row, conflictAlgorithm: ConflictAlgorithm.replace);
            loaded++;
          } catch (_) {}
        } else {
          final localHlc = (local.first['hlc'] as num?)?.toInt() ?? 0;
          if (incomingHlc > localHlc) {
            try {
              await db.update(table, row, where: 'id = ?', whereArgs: [id]);
              loaded++;
            } catch (_) {}
          }
        }
      }
    }
    hlc.observe(info.watermark);
    if (info.watermark > _pulledHlc) _pulledHlc = info.watermark;
    await db.update('sync_state', {
      'last_hlc': info.watermark,
      'pulled_hlc': _pulledHlc,
      'last_op_id': '',
    });
    return loaded;
  }

  /// تطبيق عملية واحدة. بترجع false لو كانت متطبقة قبل كده.
  Future<bool> apply(SyncOp op) async {
    final already = await db.query('sync_ops', where: 'op_id = ?', whereArgs: [op.opId], limit: 1);
    if (already.isNotEmpty) return false;

    switch (op.kind) {
      case 'upsert':
        await _applyUpsert(op);
        break;
      case 'delete':
        await _applyDelete(op);
        break;
      case 'op':
        final h = handlers[op.payload['handler'] as String? ?? ''];
        if (h != null) await h(db, op);
        break;
      default:
        return false;
    }

    await db.insert('sync_ops', {'op_id': op.opId, 'applied_at': DateTime.now().toIso8601String()},
        conflictAlgorithm: ConflictAlgorithm.ignore);
    return true;
  }

  /// بيدوّر على الصف المحلي بالهوية العالمية أولًا، وبعدين بالـid القديم
  /// (توافق مع صفوف اتزامنت قبل وجود الـuid).
  Future<List<Map<String, Object?>>> _findByUid(String table, String rowId) async {
    final byUid = await db.query(table, where: 'uid = ?', whereArgs: [rowId], limit: 1);
    if (byUid.isNotEmpty) return byUid;
    if (int.tryParse(rowId) != null) {
      return db.query(table, where: 'id = ?', whereArgs: [rowId], limit: 1);
    }
    return const [];
  }

  Future<void> _applyUpsert(SyncOp op) async {
    final rows = await _findByUid(op.tbl, op.rowId);
    final payload = Map<String, dynamic>.from(op.payload)
      ..remove('id') // الـid محلي — ما بنفرضش id جهاز تاني على قاعدة محلية
      ..['uid'] = op.rowId;
    if (rows.isEmpty) {
      await db.insert(op.tbl, {...payload, 'hlc': op.hlc},
          conflictAlgorithm: ConflictAlgorithm.replace);
      return;
    }
    final localHlc = (rows.first['hlc'] as num?)?.toInt() ?? 0;
    final localDev = (rows.first['device_id'] as String?) ?? '';
    // آخر تعديل بيفوز؛ وعند التعادل الجهاز الأكبر معرّفًا بيكسب (ترتيب ثابت عند الجميع)
    final wins = op.hlc > localHlc || (op.hlc == localHlc && op.deviceId.compareTo(localDev) > 0);
    if (!wins) return;
    await db.update(op.tbl, {...payload, 'hlc': op.hlc},
        where: 'id = ?', whereArgs: [rows.first['id']]);
  }

  Future<void> _applyDelete(SyncOp op) async {
    final rows = await _findByUid(op.tbl, op.rowId);
    if (rows.isEmpty) return;
    final localHlc = (rows.first['hlc'] as num?)?.toInt() ?? 0;
    if (op.hlc < localHlc) return; // تعديل أحدث من الحذف بيكسب
    await db.update(op.tbl, {'deleted_at': op.createdAt, 'hlc': op.hlc},
        where: 'id = ?', whereArgs: [rows.first['id']]);
  }

  Future<void> _saveState() async {
    await db.update('sync_state', {
      'last_hlc': hlc.value,
      'pulled_hlc': _pulledHlc,
      'last_op_id': _lastOpId,
      'last_sync_at': DateTime.now().toIso8601String(),
    });
  }

  /// يبني عملية محلية جديدة ويسجّلها في الـoutbox (بيتنده من داخل نفس الـtransaction).
  Future<SyncOp> record({
    required String deviceId,
    required String kind,
    required String tbl,
    required String rowId,
    required Map<String, dynamic> payload,
    DatabaseExecutor? tx,
  }) async {
    final op = SyncOp(
      opId: '$deviceId-${hlc.next()}',
      deviceId: deviceId,
      kind: kind,
      tbl: tbl,
      rowId: rowId,
      payload: payload,
      hlc: hlc.value,
      createdAt: DateTime.now().toIso8601String(),
      actorUid: actorUid,
    );
    final target = tx ?? db;
    await target.insert(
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
    onLocalChange?.call();
    return op;
  }
}

/// ترميز/فك ترميز آمن لحمولة العملية.
Map<String, dynamic> decodePayload(Object? raw) {
  if (raw is String) return jsonDecode(raw) as Map<String, dynamic>;
  return (raw as Map).cast<String, dynamic>();
}
