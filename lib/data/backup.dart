import 'package:sqflite/sqflite.dart';

/// مكان محجوز لميزة **تصدير/استيراد نسخة احتياطية**.
///
/// ⚠️ الميزة دي **مش مبنية** ومحتاجة موافقة مينا الأول — الطبقة بس محجوزة
/// عشان لما تتبني ما نغيّرش التصميم. مفيش أي زرار ولا شاشة بتستدعيها.
///
/// الخطة لما تتعتمد:
/// - التصدير: يقرا كل الجداول من القاعدة المحلية ويطلع ملف JSON موقّع،
///   والاستيراد يتحقق من الإصدار قبل ما يكتب أي صف.
/// - لازم تشتغل والجهاز offline، ومش بتلمس `sync_ops` (التاريخ بيتحسب من جديد
///   من الصفوف المستوردة).
abstract class BackupService {
  Future<List<Map<String, dynamic>>> exportTables(List<String> tables);
  Future<void> importTables(Map<String, List<Map<String, dynamic>>> data);
}

/// تنفيذ مبدئي جاهز للتوصيل بعد الموافقة (مابيتنادىش من أي مكان دلوقتي).
class LocalBackupService implements BackupService {
  final Database db;
  LocalBackupService(this.db);

  @override
  Future<List<Map<String, dynamic>>> exportTables(List<String> tables) async {
    final out = <Map<String, dynamic>>[];
    for (final t in tables) {
      final rows = await db.query(t);
      out.add({'table': t, 'rows': rows});
    }
    return out;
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
