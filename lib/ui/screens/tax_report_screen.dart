import 'package:flutter/material.dart';
import '../../app.dart';
import '../../core/format.dart';
import '../../data/reports_repo.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';

class TaxReportScreen extends StatefulWidget {
  const TaxReportScreen({super.key});
  @override
  State<TaxReportScreen> createState() => _TaxReportScreenState();
}

class _TaxReportScreenState extends State<TaxReportScreen> {
  bool loading = true;
  int outputTax = 0, inputTax = 0, net = 0, invoices = 0;
  bool periodClosed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final app = AppScope.of(context);
    final r = app.repo;
    final now = DateTime.now();
    final from = DateTime(now.year, now.month, 1);
    final to = DateTime(now.year, now.month + 1, 1);
    final out = await r.taxForPeriod(from, to);
    final expenses = await r.expensesBetween(from, to);
    // ضريبة المشتريات: من المصاريف المسجّلة كبضاعة إن وُجدت ضريبة مدخلة
    var input = 0;
    final rate = app.profile.vatRate;
    for (final e in expenses) {
      if (e.category == 'بضاعة') {
        final part = ((e.amount * rate) / (1 + rate)).round();
        input = input + part;
      }
    }
    final invs = await r.invoices();
    final count = invs.where((i) => !i.issuedAt.isBefore(from) && i.issuedAt.isBefore(to)).length;
    if (!mounted) return;
    setState(() {
      outputTax = out;
      inputTax = input;
      net = out - input;
      invoices = count;
      periodClosed = DateTime.now().isAfter(to);
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final app = AppScope.of(context);
    final prof = app.profile;
    final cur = prof.currencySymbol;
    final now = DateTime.now();
    final from = DateTime(now.year, now.month, 1);
    final to = DateTime(now.year, now.month + 1, 1);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 30),
          children: [
            WHeader(
              title: 'تقرير الضريبة',
              subtitle: '${monthLabel(now)} · ${periodClosed ? 'جاهز للتقديم' : 'الفترة لم تنتهِ'}',
            ),
            if (loading)
              const Padding(padding: EdgeInsets.all(30), child: LinearProgressIndicator(minHeight: 2))
            else ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: WCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${prof.vatLabel} المستحقة', style: ts(12.5, 600, p.ink3)),
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(iso(moneyMinor(net < 0 ? 0 : net)),
                              style: ts(36, 700, p.ink, spacing: -1.2),
                              textDirection: TextDirection.ltr),
                          const SizedBox(width: 6),
                          Text(cur, style: ts(14, 600, p.ink2)),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Container(height: 1, color: p.line),
                      const SizedBox(height: 12),
                      _row('ضريبة المبيعات', outputTax, cur, p),
                      const SizedBox(height: 10),
                      _row('ضريبة المشتريات (بضاعة)', -inputTax, cur, p),
                      const SizedBox(height: 12),
                      Container(height: 1, color: p.line),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Text('الصافي المستحق', style: ts(17, 700, p.ink)),
                          const Spacer(),
                          Money(net < 0 ? 0 : net, currency: cur, size: 17, weight: 700),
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
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                  child: Column(
                    children: [
                      SRow(
                        icon: 'percent',
                        title: prof.vatLabel,
                        subtitle: 'نوع التقرير',
                        trailing: WPill(prof.name, kind: PillKind.ne),
                      ),
                      const WDivider(),
                      SRow(
                        icon: 'date_range',
                        iconKind: PillKind.ne,
                        title: 'الفترة',
                        subtitle: '${arDateNum(from)} – ${arDateNum(to.subtract(const Duration(days: 1)))}',
                        trailing: periodClosed
                            ? const WPill('مكتملة', kind: PillKind.ok)
                            : const WPill('غير مكتملة', kind: PillKind.warn),
                      ),
                      const WDivider(),
                      SRow(
                        icon: 'receipt_long',
                        title: 'الفواتير الداخلة',
                        subtitle: '${iso('$invoices')} فاتورة',
                        trailing: const WPill('محلية', kind: PillKind.ne),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: WNote(
                  icon: 'verified_user',
                  text: 'الأرقام محسوبة من فواتير هذا الجهاز. ضريبة المشتريات تُحسب من المصاريف المسجّلة في بند «بضاعة» فقط — فواتير شاشة المشتريات مش بتدخل في ضريبة المدخلات لحد ما نضيف خانة ضريبة لكل صنف. سجّل فاتورة الشراء كمصروف لو محتاج ضريبتها في التقرير.',
                ),
              ),
              const SizedBox(height: 12),
              if (!periodClosed)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20),
                  child: WNote(
                    icon: 'schedule',
                    text: 'الفترة لم تنتهِ بعد، والأرقام قابلة للتغيّر حتى نهاية الشهر.',
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _row(String label, int amount, String cur, Pal p) => Row(
        children: [
          Text(label, style: ts(13, 500, p.ink2)),
          const Spacer(),
          Money(amount, currency: cur, size: 14, weight: 600),
        ],
      );
}
