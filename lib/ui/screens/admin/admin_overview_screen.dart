import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app.dart';
import '../../../core/format.dart';
import '../../../data/models.dart';
import '../../../data/reports_repo.dart';
import '../../../theme/theme.dart';
import '../../../theme/tokens.dart';
import '../../nav_metrics.dart';
import '../../widgets.dart';
import 'admin_devices_screen.dart';

/// نظرة عامة على المحل: مبيعات اليوم، الوردية الحالية، الفريق، وآخر نشاط.
/// كل رقم هنا مقروء من قاعدة البيانات الحقيقية — مفيش أرقام تجريبية.
class AdminOverviewScreen extends StatefulWidget {
  const AdminOverviewScreen({super.key});

  @override
  State<AdminOverviewScreen> createState() => _AdminOverviewScreenState();
}

class _AdminOverviewScreenState extends State<AdminOverviewScreen> {
  int sales = 0;
  int invoices = 0;
  int employees = 0;
  int active = 0;
  Shift? shift;
  List<AuditEntry> activity = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = AppScope.of(context).repo;
    final now = DateTime.now();
    final from = DateTime(now.year, now.month, now.day);
    final list = await repo.invoicesBetween(from, now);
    final emps = await repo.employees();
    final sh = await repo.openShift();
    final act = await repo.auditLog();
    if (!mounted) return;
    setState(() {
      sales = list.fold<int>(0, (a, i) => a + i.total);
      invoices = list.length;
      employees = emps.length;
      active = emps.where((e) => e.active).length;
      shift = sh;
      activity = act.take(6).toList();
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final store = AppScope.of(context).store;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: p.dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: p.dark ? Brightness.dark : Brightness.light,
        // شريط التنقل السفلي بنفس لون الصفحة: من غير كده النظام بيرسمه أسود
        // لأن الـAnnotatedRegion ده بيستبدل الستايل العام كله.
        systemNavigationBarColor: p.bg,
        systemNavigationBarDividerColor: p.bg,
        systemNavigationBarIconBrightness:
            p.dark ? Brightness.light : Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      ),
      child: RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: EdgeInsets.fromLTRB(18, 14, 18, NavHeightScope.bottomPadding(context)),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('لوحة الإدارة', style: ts(22, 800, p.ink)),
                    const SizedBox(height: 3),
                    Text(
                      store.name.isEmpty ? 'محلّك' : store.name,
                      style: ts(12.5, 500, p.ink2),
                    ),
                  ],
                ),
              ),
              WIconBtn('devices', onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const AdminDevicesScreen()),
                  )),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: p.accSoft,
                  borderRadius: BorderRadius.circular(T.rPill),
                ),
                child: Text('لصاحب المحل فقط', style: ts(11, 700, p.acc)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _StatCard(
                  icon: 'payments',
                  label: 'مبيعات اليوم',
                  child: Money(sales, size: 20, weight: 800, color: p.ink),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatCard(
                  icon: 'receipt_long',
                  label: 'عدد الفواتير',
                  child: Text(iso('$invoices'), style: ts(20, 800, p.ink)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _StatCard(
                  icon: 'point_of_sale',
                  label: 'الوردية الحالية',
                  child: Text(
                    shift == null ? 'مقفولة' : 'مفتوحة',
                    style: ts(17, 800, shift == null ? p.ink2 : p.ok),
                  ),
                  note: shift == null ? 'ابدأ وردية من شاشة الوردية' : 'الكاشير: ${shift!.cashier}',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatCard(
                  icon: 'groups',
                  label: 'الفريق',
                  child: Text('${iso('$active')} من ${iso('$employees')}',
                      style: ts(17, 800, p.ink)),
                  note: 'موظفون نشطون',
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text('آخر نشاط', style: ts(15, 700, p.ink)),
          const SizedBox(height: 10),
          if (loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (activity.isEmpty)
            WCard(
              child: Row(
                children: [
                  WIt('history', kind: PillKind.ne),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text('مفيش نشاط مسجّل لسه. أول فاتورة أو تعديل هيظهر هنا.',
                        style: ts(12.5, 500, p.ink2)),
                  ),
                ],
              ),
            )
          else
            WCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Column(
                children: [
                  for (var i = 0; i < activity.length; i++) ...[
                    if (i > 0) const WDivider(),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      child: Row(
                        children: [
                          WIt(_iconFor(activity[i]), kind: _kindFor(activity[i])),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${activity[i].actor} ${activity[i].action}',
                                  style: ts(13, 600, p.ink),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${arTime(activity[i].at)} · ${activity[i].detail}',
                                  style: ts(11.5, 500, p.ink3),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
      ),
    );
  }

  static String _iconFor(AuditEntry e) => switch (e.entity) {
        'invoice' => 'receipt_long',
        'item' => 'inventory_2',
        'customer' => 'person',
        'expense' => 'payments',
        'payment' => 'account_balance_wallet',
        _ => 'history',
      };

  static PillKind _kindFor(AuditEntry e) => switch (e.entity) {
        'invoice' => PillKind.ok,
        'item' => PillKind.acc,
        _ => PillKind.ne,
      };

}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.label,
    required this.child,
    this.note,
  });

  final String icon;
  final String label;
  final Widget child;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return WCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              WSym(icon, size: 18, color: p.ink3),
              const SizedBox(width: 6),
              Expanded(
                child: Text(label,
                    style: ts(11.5, 600, p.ink2),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          const SizedBox(height: 8),
          child,
          if (note != null) ...[
            const SizedBox(height: 4),
            Text(note!,
                style: ts(11, 500, p.ink3),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
          ],
        ],
      ),
    );
  }
}
