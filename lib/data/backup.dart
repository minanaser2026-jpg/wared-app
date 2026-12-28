import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../services/exports.dart';

/// نسخة احتياطية من بيانات المحل في ملف واحد يقدر المستخدم يحفظه أو يبعته لنفسه.
///
/// التصدير بيقرا كل الجداول المحلية ويكتب ملف JSON مقروء، وفيه رأس واضح
/// (اسم التطبيق، صيغة النسخة، وقت التصدير، اسم المحل) قبل البيانات.
/// الاستيراد لسه مش مبني — مينا ما طلبهوش.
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
  'purchases',
  'purchase_lines',
  'expenses',
  'shifts',
  'employees',
  'audit_log',
];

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
}
