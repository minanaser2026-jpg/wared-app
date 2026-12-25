import 'models.dart';
import 'repo.dart';

/// استعلامات إضافية للتقارير والمصاريف والوردية والسجل
extension RepoReports on Repo {
  Future<List<Expense>> expensesBetween(DateTime from, DateTime to) async {
    final rows = await db.query('expenses',
        where: 'paid_at >= ? AND paid_at < ?',
        whereArgs: [from.toIso8601String(), to.toIso8601String()],
        orderBy: 'paid_at DESC');
    return rows.map(Expense.fromMap).toList();
  }

  Future<Map<String, int>> expensesByCategory(DateTime from, DateTime to) async {
    final rows = await db.rawQuery('''
      SELECT category, COALESCE(SUM(amount),0) s FROM expenses
      WHERE paid_at >= ? AND paid_at < ? GROUP BY category ORDER BY s DESC
    ''', [from.toIso8601String(), to.toIso8601String()]);
    return {
      for (final r in rows) (r['category'] as String): (r['s'] as num).toInt(),
    };
  }

  Future<int> expensesTotal(DateTime from, DateTime to) async {
    final r = await db.rawQuery(
        'SELECT COALESCE(SUM(amount),0) s FROM expenses WHERE paid_at >= ? AND paid_at < ?',
        [from.toIso8601String(), to.toIso8601String()]);
    return (r.first['s'] as num).toInt();
  }

  Future<List<AuditEntry>> auditLog({String entity = 'all', String query = '', int limit = 100}) async {
    final where = <String>[];
    final args = <Object?>[];
    if (entity != 'all') {
      where.add('entity = ?');
      args.add(entity);
    }
    if (query.isNotEmpty) {
      where.add('(detail LIKE ? OR action LIKE ?)');
      args..add('%$query%')..add('%$query%');
    }
    final rows = await db.query('audit_log',
        where: where.isEmpty ? null : where.join(' AND '),
        whereArgs: args,
        orderBy: 'at DESC, id DESC', // ترتيب ثابت لو أكتر من صف بنفس التوقيت
        limit: limit);
    return rows.map(AuditEntry.fromMap).toList();
  }

  /// مبيعات نافذة زمنية مقسّمة بطريقة الدفع (للوردية)
  Future<Map<String, int>> salesSplit(DateTime from, DateTime to) async {
    final rows = await db.rawQuery('''
      SELECT payment_method m, COALESCE(SUM(total),0) s, COUNT(*) c FROM invoices
      WHERE issued_at >= ? AND issued_at < ? AND status != 'returned'
      GROUP BY payment_method
    ''', [from.toIso8601String(), to.toIso8601String()]);
    var cash = 0, card = 0, count = 0;
    for (final r in rows) {
      final s = (r['s'] as num).toInt();
      count += (r['c'] as num).toInt();
      if (r['m'] == 'cash') {
        cash += s;
      } else if (r['m'] == 'card') {
        card += s;
      }
    }
    return {'cash': cash, 'card': card, 'count': count};
  }

  Future<int> returnsCount(DateTime from, DateTime to) async {
    final r = await db.rawQuery('''
      SELECT COUNT(*) c FROM invoices WHERE returned_at >= ? AND returned_at < ?
    ''', [from.toIso8601String(), to.toIso8601String()]);
    return r.first['c'] as int;
  }

  Future<int> lastMonthExpenses() async {
    final now = DateTime.now();
    final from = DateTime(now.year, now.month - 1, 1);
    final to = DateTime(now.year, now.month, 1);
    return expensesTotal(from, to);
  }
}
