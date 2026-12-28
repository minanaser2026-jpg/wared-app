import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../services/exports.dart';

/// نسخة احتياطية من بيانات المحل في ملف واحد يقدر المستخدم يحفظه أو يبعته لنفسه.
///
/// التصدير بيقرا كل الجداول المحلية ويكتب ملف JSON مقروء، وفيه رأس واضح
/// (اسم التطبيق، صيغة النسخة، وقت التصدير، اسم المحل) قبل البيانات.
/// الاستيراد بيقرا نفس الملف، ويتحقق منه الأول، وبيرجّع البيانات من غير ما
/// يمسح اللي موجود (بيضيف ويحدّث)، ومش بيرجّع رقم الفاتورة لورا.
abstract class BackupService {
  Future<List<Map<String, dynamic>>> exportTables(List<String> tables);
  Future<void> importTables(Map<String, List<Map<String, dynamic>>> data);
}

/// الجداول اللي بتدخل في النسخة (كل شغل المحل، من غير طوابير المزامنة).
const List<String> kBackupTables = [
  'stores',
  'customers',
  'items',
  'invoices',
  'invoice_lines',
  'payments',
  'stock_moves',
  'suppliers',
  'purchases',
  'purchase_lines',
  'expenses',
  'shifts',
  'employees',
  'audit_log',
];

/// ملف النسخة بعد التحقق منه: بيانات كل جدول على حدة.
class ParsedBackup {
  final String storeName;
  final DateTime? exportedAt;
  final Map<String, List<Map<String, dynamic>>> tables;

  const ParsedBackup({
    required this.storeName,
    required this.exportedAt,
    required this.tables,
  });

  int countOf(String table) => tables[table]?.length ?? 0;

  int get totalRows => tables.values.fold(0, (sum, rows) => sum + rows.length);

  bool get isEmpty => totalRows == 0;
}

/// الملف مش ملف نسخة من وارد ون (أو تالف). الرسالة بالعربي للعرض للمستخدم.
class BackupFormatException implements Exception {
  final String message;
  const BackupFormatException(this.message);

  @override
  String toString() => message;
}

int _asInt(Object? v) => v is int ? v : (v is num ? v.toInt() : 0);

/// بيقرا نص ملف النسخة ويتحقق منه. بيرمي [BackupFormatException] لو الملف
/// مش نسخة صالحة، وبيرجّع [ParsedBackup] لو سليم.
ParsedBackup parseBackupJson(String raw) {
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (_) {
    throw const BackupFormatException('الملف ده مش ملف نسخة من وارد ون.');
  }
  if (decoded is! Map) {
    throw const BackupFormatException('الملف ده مش ملف نسخة من وارد ون.');
  }
  final format = decoded['format'];
  if (format is! String || !format.startsWith('wared-backup-')) {
    throw const BackupFormatException('الملف ده مش ملف نسخة من وارد ون.');
  }
  final tablesRaw = decoded['tables'];
  if (tablesRaw is! List) {
    throw const BackupFormatException('الملف ناقص، مفيش فيه بيانات.');
  }
  final tables = <String, List<Map<String, dynamic>>>{};
  for (final entry in tablesRaw) {
    if (entry is! Map) continue;
    final name = entry['table'];
    if (name is! String || !kBackupTables.contains(name)) continue;
    final rows = entry['rows'];
    if (rows is! List) continue;
    final out = <Map<String, dynamic>>[];
    for (final row in rows) {
      if (row is Map) {
        out.add(row.map((k, v) => MapEntry(k.toString(), v)));
      }
    }
    tables[name] = out;
  }
  if (tables.values.every((r) => r.isEmpty)) {
    throw const BackupFormatException('الملف مفيهوش أي بيانات محلك.');
  }
  DateTime? at;
  final exportedAt = decoded['exported_at'];
  if (exportedAt is String) at = DateTime.tryParse(exportedAt);
  final storeName = decoded['store_name'];
  return ParsedBackup(
    storeName: storeName is String ? storeName : '',
    exportedAt: at,
    tables: tables,
  );
}

/// بيبني محتوى النسخة كنص JSON. دالة نقية عشان تتختبر من غير ملفات.
String buildBackupJson({
  required List<Map<String, dynamic>> tables,
  required String storeName,
  required DateTime exportedAt,
}) {
  final payload = {
    'app': 'وارد',
    'format': 'wared-backup-1',
    'store_name': storeName,
    'exported_at': exportedAt.toIso8601String(),
    'tables': tables,
  };
  return const JsonEncoder.withIndent('  ').convert(payload);
}

class LocalBackupService implements BackupService {
  final Database db;
  LocalBackupService(this.db);

  @override
  Future<List<Map<String, dynamic>>> exportTables(List<String> tables) async {
    final out = <Map<String, dynamic>>[];
    for (final t in tables) {
      final rows = await db.query(t);
      out.add({
        'table': t,
        'count': rows.length,
        'rows': rows.map((r) => r.map((k, v) => MapEntry(k, v))).toList(),
      });
    }
    return out;
  }

  /// بينسخ ملف النسخة في مجلد عام يشوفه المستخدم (Download/WARED ONE)
  /// ويرجّع المسار الظاهر له.
  Future<String> savePublicCopy(File f, {String? name}) async {
    return Exports.saveToDownloads(
      name: name ?? f.uri.pathSegments.last,
      mime: 'application/json',
      bytes: await f.readAsBytes(),
    );
  }

  /// بيكتب ملف النسخة في مجلد التطبيق ويرجّع مساره.
  Future<File> exportFile({required String storeName, DateTime? now}) async {
    final tables = await exportTables(kBackupTables);
    final at = now ?? DateTime.now();
    final json = buildBackupJson(tables: tables, storeName: storeName, exportedAt: at);
    final stamp = '${at.year}'
        '${at.month.toString().padLeft(2, '0')}'
        '${at.day.toString().padLeft(2, '0')}-'
        '${at.hour.toString().padLeft(2, '0')}'
        '${at.minute.toString().padLeft(2, '0')}';
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/wared-backup-$stamp.json');
    await file.writeAsString(json, flush: true);
    return file;
  }

  @override
  Future<void> importTables(Map<String, List<Map<String, dynamic>>> data) async {
    await db.transaction((tx) async {
      for (final entry in data.entries) {
        for (final row in entry.value) {
          await tx.insert(entry.key, row, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
    });
  }

  /// بيرجّع المحل لحالته وقت النسخة، وبيرجّع عدد الصفوف لكل جدول.
  ///
  /// - الجداول اللي في النسخة بتتبدّل بالكامل: الصفوف اللي في النسخة تتحفظ،
  ///   واللي مش فيها بتتشال — ده معنى «استرجاع نسخة».
  /// - جداول مش في النسخة (طابور المزامنة والمسودات) مبتلمسش.
  /// - بي ignore أي عمود مش موجود في الجدول (نسخة من إصدار أحدث أو أقدم).
  /// - رقم آخر فاتورة ميرجعش لورا، وإلا أرقام الفواتير تتكرر.
  Future<Map<String, int>> restore(ParsedBackup backup) async {
    final counts = <String, int>{};
    await db.transaction((tx) async {
      final current = await tx.query('stores',
          columns: ['invoice_seq'], where: 'id = ?', whereArgs: [1], limit: 1);
      final currentSeq = current.isEmpty ? 0 : _asInt(current.first['invoice_seq']);

      // نفضّي الجداول اللي في النسخة الأول (الأبناء قبل الآباء عشان المفاتيح
      // الأجنبية)، وبعدين نحط صفوف النسخة.
      final present = backup.tables.keys.toList();
      for (final table in present.reversed) {
        await tx.delete(table);
      }

      for (final entry in backup.tables.entries) {
        final info = await tx.rawQuery('PRAGMA table_info(${entry.key})');
        final allowed = info.map((c) => c['name'].toString()).toSet();
        var saved = 0;
        for (final row in entry.value) {
          final clean = <String, Object?>{};
          for (final kv in row.entries) {
            if (allowed.contains(kv.key)) clean[kv.key] = kv.value;
          }
          if (clean.isEmpty) continue;
          await tx.insert(entry.key, clean, conflictAlgorithm: ConflictAlgorithm.replace);
          saved++;
        }
        counts[entry.key] = saved;
      }

      final stores = backup.tables['stores'];
      final restoredSeq =
          (stores != null && stores.isNotEmpty) ? _asInt(stores.first['invoice_seq']) : 0;
      if (restoredSeq < currentSeq) {
        await tx.update('stores', {'invoice_seq': currentSeq},
            where: 'id = ?', whereArgs: [1]);
      }
    });
    return counts;
  }
}
