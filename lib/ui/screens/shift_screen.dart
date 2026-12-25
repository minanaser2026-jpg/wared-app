import 'package:flutter/material.dart';
import '../../app.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/reports_repo.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';

class ShiftScreen extends StatefulWidget {
  const ShiftScreen({super.key});
  @override
  State<ShiftScreen> createState() => _ShiftScreenState();
}

class _ShiftScreenState extends State<ShiftScreen> {
  Shift? shift;
  int cash = 0, card = 0, count = 0, returns = 0, expenses = 0;
  int counted = 0;
  final _counted = TextEditingController();
  bool loading = true;
  bool closed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final app = AppScope.of(context);
    final r = app.repo;
    var s = await r.openShift();
    if (s == null) {
      s = await r.startShift(cashier: 'المالك');
    }
    final now = DateTime.now();
    final split = await r.salesSplit(s.openedAt, now);
    final exp = await r.expensesTotal(s.openedAt, now);
    final ret = await r.returnsCount(s.openedAt, now);
    if (!mounted) return;
    setState(() {
      shift = s;
      cash = split['cash'] ?? 0;
      card = split['card'] ?? 0;
      count = split['count'] ?? 0;
      expenses = exp;
      returns = ret;
      loading = false;
    });
  }

  int get expected => (shift?.openingCash ?? 0) + cash - expenses;
  int get diff => counted - expected;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final app = AppScope.of(context);
    final cur = app.profile.currencySymbol;
    final s = shift;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 20),
                children: [
                  WHeader(
                    title: 'قفل الوردية',
                    subtitle: s == null
                        ? 'جارٍ التحميل'
                        : 'مفتوحة من ${arTime(s.openedAt)} · الكاشير: ${s.cashier.isEmpty ? 'المالك' : s.cashier}',
                  ),
                  if (loading)
                    const Padding(padding: EdgeInsets.all(30), child: CircularProgressIndicator())
                  else ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: WCard(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                        child: Column(
                          children: [
                            _row('رصيد افتتاحي', s!.openingCash, cur, p),
                            const SizedBox(height: 10),
                            _row('مبيعات نقدية', cash, cur, p),
                            const SizedBox(height: 10),
                            _row('مبيعات بالبطاقة', card, cur, p),
                            const SizedBox(height: 10),
                            _row('مصاريف مدفوعة', -expenses, cur, p),
                            const SizedBox(height: 12),
                            Container(height: 1, color: p.line),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Text('المتوقع في الدرج', style: ts(17, 700, p.ink)),
                                const Spacer(),
                                Money(expected, currency: cur, size: 17, weight: 700),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: WCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('النقد المعدود فعليًا', style: ts(12.5, 600, p.ink3)),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _counted,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              textDirection: TextDirection.ltr,
                              onChanged: (v) {
                                setState(() => counted = ((double.tryParse(v) ?? 0) * 100).round());
                              },
                              style: ts(32, 700, p.ink, spacing: -1.2),
                              decoration: InputDecoration(
                                hintText: '0.00',
                                border: InputBorder.none,
                                suffixText: cur,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
                              decoration: BoxDecoration(
                                color: counted == 0
                                    ? p.surf2
                                    : diff == 0
                                        ? p.okSoft
                                        : p.warnSoft,
                                borderRadius: BorderRadius.circular(T.rField),
                              ),
                              child: Text(
                                counted == 0
                                    ? 'أدخل المبلغ المعدود للمطابقة'
                                    : diff == 0
                                        ? 'لا يوجد فرق · الدرج مطابق للمتوقع'
                                        : 'فرق ${iso(moneyMinor(diff.abs()))} $cur ${diff > 0 ? 'زيادة' : 'أقل'} من المتوقع',
                                style: ts(
                                    12,
                                    600,
                                    counted == 0
                                        ? p.ink2
                                        : diff == 0
                                            ? p.ok
                                            : p.warn),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: WCard(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                        child: Column(
                          children: [
                            SRow(
                              icon: 'receipt_long',
                              title: 'فواتير الوردية',
                              subtitle: 'نقدي ${iso('$count')} فاتورة',
                              trailing: Money(cash + card, currency: cur, size: 15),
                            ),
                            const WDivider(),
                            SRow(
                              icon: 'undo',
                              iconKind: PillKind.warn,
                              title: 'المرتجعات',
                              subtitle: '${iso('$returns')} فاتورة مرتجعة',
                              trailing: WPill('${iso('$returns')}', kind: PillKind.warn),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            BottomBar(
              child: WBtn(
                closed ? 'تم قفل الوردية' : 'تأكيد قفل الوردية',
                onPressed: (s == null || closed || counted == 0) ? null : _close,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, int amount, String cur, Pal p) => Row(
        children: [
          Text(label, style: ts(13, 500, p.ink2)),
          const Spacer(),
          Money(amount, currency: cur, size: 14),
        ],
      );

  Future<void> _close() async {
    final app = AppScope.of(context);
    final s = shift;
    if (s == null) return;
    await app.repo.closeShift(Shift(
      id: s.id,
      storeId: s.storeId,
      openedAt: s.openedAt,
      openingCash: s.openingCash,
      expectedCash: expected,
      cashier: s.cashier,
    ), counted);
    if (!mounted) return;
    setState(() => closed = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('تم قفل الوردية · المتوقع ${moneyMinor(expected)} · المعدود ${moneyMinor(counted)}')),
    );
  }
}
