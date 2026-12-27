import 'dart:async';

import 'package:flutter/material.dart';
import '../../app.dart';
import '../../services/updater.dart';
import '../../core/format.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../nav_metrics.dart';
import '../widgets.dart';
import 'expense_sheet.dart';
import 'invoices_screen.dart';
import 'new_invoice_screen.dart';
import 'new_item_screen.dart';
import 'settings_screen.dart';
import 'update_screen.dart';

class HomeScreen extends StatefulWidget {
  final ValueChanged<int> onNavigate;
  const HomeScreen({super.key, required this.onNavigate});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int sales = 0, yesterday = 0, count = 0, due = 0, low = 0;
  /// تفصيل رقم المبيعات: المحصّل النهارده، المستحق من فواتير النهارده، والمتأخر من أيام فاتت.
  int collected = 0, dueNow = 0, overdue = 0;
  bool loading = true;
  /// إصدار أحدث معروف — بيعرض سطر ثابت في الرئيسية عشان التحديث ما يضيعش.
  UpdateInfo? upd;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = AppScope.of(context).repo;
    final s = await r.salesToday();
    final y = await r.salesYesterday();
    final c = await r.countToday();
    final d = await r.totalDue();
    final l = await r.lowStockCount();
    final col = await r.collectedToday();
    final dn = await r.dueToday();
    final od = await r.overdue();
    if (!mounted) return;
    setState(() {
      sales = s;
      yesterday = y;
      count = c;
      due = d;
      low = l;
      collected = col;
      dueNow = dn;
      overdue = od;
      loading = false;
    });
    // فحص التحديث في الخلفية: لو فيه أحدث، السطر يظهر لوحده.
    unawaited(() async {
      try {
        final u = await Updater.check();
        if (!mounted) return;
        if (u != null && u.isNewer && (u.hasPatch || u.hasApk)) {
          setState(() => upd = u);
        }
      } catch (_) {}
    }());
  }

  void _openUpdate() {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const UpdateScreen()))
        .then((_) => _load());
  }

  String get _greeting {
    final h = DateTime.now().hour;
    return h < 12 ? 'صباح الخير' : 'مساء الخير';
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.watch(context);
    final p = Pal.of(context);
    final store = app.store;
    final cur = app.profile.currencySymbol;
    final avg = count == 0 ? 0 : (sales / count).round();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: EdgeInsets.only(
          top: MediaQuery.of(context).padding.top + 8,
          // شريط التنقل السفلي ٧٢ + هامشه ١٠ + شريط النظام + مساحة تنفّس.
          bottom: NavHeightScope.bottomPadding(context)),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_greeting, style: ts(30, 700, p.ink, spacing: -0.6, height: 1.16)),
                      const SizedBox(height: 4),
                      Text(
                        store.name.isEmpty
                            ? 'أضف بيانات محلك من الإعدادات'
                            : '${store.name}${store.address.isEmpty ? '' : ' · ${store.address}'}',
                        style: ts(14, 500, p.ink2),
                      ),
                    ],
                  ),
                ),
                Semantics(
                  label: 'الإعدادات',
                  button: true,
                  child: WIconBtn('settings', key: const Key('btn_settings'), onPressed: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => const SettingsScreen()))),
                ),
                if (low > 0) ...[
                  const SizedBox(width: 8),
                  WIconBtn('inventory', onPressed: () => widget.onNavigate(3), badge: true),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                // حالة الربط حقيقية من المزامنة نفسها، مش تخمين.
                WSym(app.sync.email == null ? 'smartphone' : 'cloud_done',
                    size: 16, color: app.sync.email == null ? p.ok : p.acc),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    app.sync.email == null
                        ? 'البيانات محفوظة على هذا الجهاز · تعمل بلا إنترنت'
                        : 'تم ربط الحساب، والتزامن مفعّل، والبيانات محدّثة تلقائيًا',
                    style: ts(11.5, 600, app.sync.email == null ? p.ok : p.acc),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: _hero(p, cur, avg)),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                WBtn('فاتورة جديدة', icon: 'add', height: 56, onPressed: _newInvoice),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: WBtn('إضافة صنف',
                      key: const Key('btn_new_item'),
                          primary: false, icon: 'add_box', height: 52, onPressed: _newItem),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: WBtn('مصروف',
                          primary: false,
                          icon: 'payments',
                          height: 52,
                          onPressed: () => showExpenseSheet(context)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (upd != null) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: GestureDetector(
                onTap: _openUpdate,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  key: const Key('row_update_available'),
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  decoration: BoxDecoration(
                    color: p.accSoft,
                    borderRadius: BorderRadius.circular(T.rCard),
                    border: Border.all(color: p.acc.withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    children: [
                      WSym('system_update_alt', size: 22, color: p.acc),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('يتوفر إصدار جديد ${upd!.version}',
                                style: ts(14, 700, p.ink)),
                            const SizedBox(height: 3),
                            Text('اضغط للتحديث — بياناتك ومحلك زي ما هما',
                                style: ts(11.5, 500, p.ink3)),
                          ],
                        ),
                      ),
                      Text('تحديث', style: ts(13.5, 700, p.acc)),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],
          Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: _alerts(p)),
          const SizedBox(height: 14),
        ],
      ),
    );
  }

  Widget _hero(Pal p, String cur, int avg) {
    final diff = yesterday == 0 ? null : ((sales - yesterday) / yesterday * 100);
    return WCard(
      radius: T.rHero,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      gradient: p.heroGrad,
      shadow: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('مبيعات اليوم', style: ts(12.5, 600, T.heroDim)),
              const Spacer(),
              const WPill('مباشر', kind: PillKind.gh),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(iso(moneyMinor(sales)),
                  style: ts(40, 700, Colors.white, spacing: -1.6), textDirection: TextDirection.ltr),
              const SizedBox(width: 6),
              Text(cur, style: ts(15, 600, T.heroDim)),
            ],
          ),
          const SizedBox(height: 8),
          if (loading)
            const SizedBox(height: 14, width: 120, child: LinearProgressIndicator(minHeight: 2))
          else if (diff == null)
            Text('لا مبيعات بعد اليوم', style: ts(12.5, 500, T.heroDim))
          else
            Row(
              children: [
                WSym(diff >= 0 ? 'trending_up' : 'trending_down',
                    size: 16, color: diff >= 0 ? const Color(0xFF8FE3BF) : const Color(0xFFFFB4A8)),
                const SizedBox(width: 5),
                Text(
                  '${iso(percent(diff.abs()))} ${diff >= 0 ? 'زيادة' : 'انخفاض'} مقارنة بالأمس',
                  style: ts(12.5, 600, diff >= 0 ? const Color(0xFF8FE3BF) : const Color(0xFFFFB4A8)),
                ),
              ],
            ),
          const SizedBox(height: 14),
          Container(height: 1, color: T.heroLine),
          const SizedBox(height: 12),
          // تفصيل الرقم: منين جت المبيعات وفين الباقي
          Row(
            children: [
              _heroSplit('محصّل', iso(moneyMinor(collected)), onTap: () => _openInvoices('paid')),
              Container(width: 1, height: 34, color: T.heroLine),
              _heroSplit('مستحق', iso(moneyMinor(dueNow)), onTap: () => _openInvoices('due')),
              Container(width: 1, height: 34, color: T.heroLine),
              _heroSplit('متأخر', iso(moneyMinor(overdue)), onTap: () => _openInvoices('due')),
            ],
          ),
          const SizedBox(height: 12),
          Container(height: 1, color: T.heroLine),
          const SizedBox(height: 12),
          Row(
            children: [
              _heroStat('عدد الفواتير', iso('$count')),
              Container(width: 1, height: 30, color: T.heroLine),
              _heroStat('متوسط الفاتورة', iso(moneyMinor(avg))),
            ],
          ),
        ],
      ),
    );
  }

  /// رقم صغير تحت رقم المبيعات، والضغط عليه يفتح الفواتير اللي وراه.
  Widget _heroSplit(String label, String value, {required VoidCallback onTap}) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          children: [
            Text(value, style: ts(13.5, 700, Colors.white), textDirection: TextDirection.ltr),
            const SizedBox(height: 3),
            Text(label, style: ts(11, 500, T.heroDim)),
          ],
        ),
      ),
    );
  }

  Future<void> _openInvoices(String filter) async {
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => InvoicesScreen(onNavigate: widget.onNavigate, initialFilter: filter)));
    _load();
  }

  Widget _heroStat(String label, String value) {
    return Expanded(
      child: Column(
        children: [
          Text(value, style: ts(15, 700, Colors.white), textDirection: TextDirection.ltr),
          const SizedBox(height: 4),
          Text(label, style: ts(11.5, 500, T.heroDim)),
        ],
      ),
    );
  }

  Widget _alerts(Pal p) {
    return WCard(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
      child: Column(
        children: [
          Row(
            children: [
              Text('تنبيهات', style: ts(16, 600, p.ink)),
              const Spacer(),
              GestureDetector(
                onTap: () => widget.onNavigate(3),
                child: Text('عرض الكل', style: ts(12.5, 600, p.acc2)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: LinearProgressIndicator(minHeight: 2),
            )
          else ...[
            if (low > 0)
              SRow(
                icon: 'inventory',
                iconKind: PillKind.bad,
                title: 'أصناف تحتاج متابعة',
                subtitle: '$low صنفًا قارب على النفاد أو نفد',
                trailing: const WPill('متابعة', kind: PillKind.bad),
                onTap: () => widget.onNavigate(3),
              ),
            if (low > 0) const WDivider(),
            if (due > 0)
              SRow(
                icon: 'account_balance_wallet',
                iconKind: PillKind.warn,
                title: AppScope.of(context).profile.customersDueTitle,
                subtitle: 'إجمالي غير محصّل',
                trailing: WPill(moneyMinor(due), kind: PillKind.warn),
                onTap: () => widget.onNavigate(1),
              )
            else
              SRow(
                icon: 'check_circle',
                iconKind: PillKind.ok,
                title: 'لا مستحقات',
                subtitle: 'كل الفواتير محصّلة',
                trailing: WPill(AppScope.of(context).profile.paidLabel, kind: PillKind.ok),
              ),
          ],
        ],
      ),
    );
  }

  Future<void> _newInvoice() async {
    final id = await Navigator.of(context)
        .push<int>(MaterialPageRoute(builder: (_) => const NewInvoiceScreen()));
    if (id != null) _load();
  }

  Future<void> _newItem() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NewItemScreen()));
    _load();
  }
}
