import 'package:flutter/material.dart';

import '../../../app.dart';
import '../../../core/format.dart';
import '../../../theme/theme.dart';
import '../../../theme/tokens.dart';
import '../../widgets.dart';

/// تقارير الإدارة: أرقام حقيقية من قاعدة البيانات، بدون أي تقديرات.
class AdminReportsScreen extends StatefulWidget {
  const AdminReportsScreen({super.key});

  @override
  State<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends State<AdminReportsScreen> {
  int period = 0; // 0 اليوم · 1 الأسبوع · 2 الشهر
  int sales = 0;
  int profit = 0;
  int tax = 0;
  List<Map<String, Object?>> top = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  (DateTime, DateTime) get _range {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (period == 0) return (today, today.add(const Duration(days: 1)));
    if (period == 1) {
      return (today.subtract(const Duration(days: 6)), today.add(const Duration(days: 1)));
    }
    return (DateTime(now.year, now.month, 1), DateTime(now.year, now.month + 1, 1));
  }

  Future<void> _load() async {
    final r = AppScope.of(context).repo;
    final (from, to) = _range;
    final s = await r.rangeSales(from, to);
    final pr = await r.rangeProfit(from, to);
    final tx = await r.taxForPeriod(from, to);
    final tp = await r.topItems(from, to, limit: 5);
    if (!mounted) return;
    setState(() {
      sales = s;
      profit = pr;
      tax = tx;
      top = tp;
      loading = false;
    });
  }

  Future<void> _setPeriod(int i) async {
    setState(() {
      period = i;
      loading = true;
    });
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
        children: [
          Row(
            children: [
              Text('التقارير', style: ts(22, 800, p.ink)),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: p.surf2,
              borderRadius: BorderRadius.circular(T.rPill),
              border: Border.all(color: T.hair(p.brightness)),
            ),
            child: Row(
              children: [
                for (var i = 0; i < 3; i++)
                  Expanded(
                    child: GestureDetector(
                      key: Key('rep_period_$i'),
                      onTap: () => _setPeriod(i),
                      child: Container(
                        height: 36,
                        decoration: BoxDecoration(
                          color: period == i ? p.surf : Colors.transparent,
                          borderRadius: BorderRadius.circular(T.rPill),
                          boxShadow: period == i ? T.sh2(p.brightness) : null,
                        ),
                        child: Center(
                          child: Text(
                            ['اليوم', '٧ أيام', 'الشهر'][i],
                            style: ts(12.5, period == i ? 700 : 500,
                                period == i ? p.ink : p.ink2),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            WCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('المبيعات', style: ts(12.5, 600, p.ink2)),
                  const SizedBox(height: 6),
                  Money(sales, size: 26, weight: 800, color: p.ink),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('الربح', style: ts(11.5, 600, p.ink2)),
                            const SizedBox(height: 4),
                            Money(profit, size: 16, weight: 800, color: p.ok),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('الضريبة', style: ts(11.5, 600, p.ink2)),
                            const SizedBox(height: 4),
                            Money(tax, size: 16, weight: 800, color: p.ink),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text('الأكثر بيعًا', style: ts(15, 700, p.ink)),
            const SizedBox(height: 10),
            if (top.isEmpty)
              WCard(
                child: Text('مفيش مبيعات في الفترة دي لسه.',
                    style: ts(12.5, 500, p.ink2)),
              )
            else
              WCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: Column(
                  children: [
                    for (var i = 0; i < top.length; i++) ...[
                      if (i > 0) const WDivider(),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        child: Row(
                          children: [
                            Text('${iso('${i + 1}')}',
                                style: ts(12.5, 700, p.ink3)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '${top[i]['name'] ?? ''}',
                                style: ts(13, 600, p.ink),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text('${iso('${top[i]['qty'] ?? 0}')} قطعة',
                                style: ts(11.5, 500, p.ink2)),
                            const SizedBox(width: 10),
                            Money((top[i]['amount'] as int?) ?? 0,
                                size: 13, weight: 700, color: p.ink),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
