import 'package:flutter/material.dart';
import '../../app.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../nav_metrics.dart';
import '../widgets.dart';
import 'invoice_detail_screen.dart';
import 'new_invoice_screen.dart';
import '../../services/system_insets.dart';
import '../transition/plasma_transition.dart';

class InvoicesScreen extends StatefulWidget {
  final ValueChanged<int> onNavigate;

  /// الفلتر اللي القائمة تبدأ بيه (من كروت الرئيسية: مدفوعة / آجلة).
  final String initialFilter;
  const InvoicesScreen({super.key, required this.onNavigate, this.initialFilter = 'all'});
  @override
  State<InvoicesScreen> createState() => InvoicesScreenState();
}

/// الحالة عامة عشان الشِل يقدر يطلب إعادة تحميل القائمة لما المستخدم يرجع للتاب.
class InvoicesScreenState extends State<InvoicesScreen> {
  int filter = 0;
  String query = '';
  bool loading = true;
  List<Invoice> list = [];
  /// الفواتير اللي لسه ما اتعملتش — المستخدم حفظها وكمّلها بعدين.
  List<InvoiceDraftRow> drafts = [];
  int todaySales = 0, todayCount = 0;
  static const labels = ['الكل', 'مدفوعة', 'آجلة', 'مرتجعة'];
  static const keys = ['all', 'paid', 'due', 'returned'];

  /// بنعرض ٤٠ فاتورة في المرة وبنزوّد لما تنزل لتحت: القوايم الطويلة كانت
  /// بتبني كل الصفوف مرة واحدة، وده اللي بيعمل تقطيع في التمرير.
  final ScrollController _scroll = ScrollController();
  int _shown = 40;

  @override
  void initState() {
    super.initState();
    final i = keys.indexOf(widget.initialFilter);
    if (i >= 0) filter = i;
    _load();
    _scroll.addListener(() {
      if (!_scroll.hasClients) return;
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400 &&
          _shown < list.length) {
        setState(() => _shown = (_shown + 40).clamp(0, list.length));
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// إعادة قراءة القائمة من قاعدة البيانات (بتتنادى لما التاب يتفتح من جديد،
  /// عشان الفاتورة اللي اتسجلت في تاب تاني تظهر من غير ما المستخدم يقفل التطبيق).
  Future<void> reload() => _load();

  Future<void> _load() async {
    final r = AppScope.of(context).repo;
    final l = await r.invoices(filter: keys[filter], query: query);
    final dr = await r.invoiceDrafts();
    debugPrint('DRAFT> list count=${dr.length} filter=${keys[filter]} query=$query');
    final s = await r.salesToday();
    final c = await r.countToday();
    if (!mounted) return;
    setState(() {
      list = l;
      drafts = dr;
      todaySales = s;
      todayCount = c;
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final app = AppScope.of(context);
    final cur = app.profile.currencySymbol;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        controller: _scroll,
        padding: EdgeInsets.only(
          top: MediaQuery.of(context).padding.top + 8,
          // شريط التنقل السفلي ٧٢ + هامشه ١٠ + شريط النظام + مساحة تنفّس.
          bottom: NavHeightScope.bottomPadding(context)),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(child: Text('الفواتير', style: ts(26, 700, p.ink, spacing: -0.6))),
                WIconBtn('search', onPressed: _openSearch),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: WFilterChips(
              items: labels,
              index: filter,
              onChanged: (i) {
                setState(() => filter = i);
                _load();
              },
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: WCard(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('مبيعات اليوم', style: ts(12, 600, p.ink3)),
                      const SizedBox(height: 6),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(iso(moneyMinor(todaySales)),
                              style: ts(21, 700, p.ink, spacing: -0.7),
                              textDirection: TextDirection.ltr),
                          const SizedBox(width: 5),
                          Text(cur, style: ts(13, 600, p.ink2)),
                        ],
                      ),
                    ],
                  ),
                  const Spacer(),
                  WPill('${iso('$todayCount')} فاتورة', kind: PillKind.ne),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // المسودات: فوق القايمة عشان تبان أول ما يفتح الفواتير.
          if (drafts.isNotEmpty && query.isEmpty && filter == 0) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: WCard(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('مسودات محفوظة', style: ts(14.5, 700, p.ink)),
                        const Spacer(),
                        WPill(_arCount(drafts.length, 'مسودة واحدة', 'مسودتان', 'مسودات'),
                            kind: PillKind.warn),
                      ],
                    ),
                    const SizedBox(height: 6),
                    for (var i = 0; i < drafts.length; i++) ...[
                      if (i > 0) const WDivider(),
                      SRow(
                        icon: 'bookmark',
                        iconKind: PillKind.warn,
                        title: drafts[i].customerName,
                        subtitle:
                            '${_arCount(drafts[i].lines.length, 'صنف واحد', 'صنفان', 'أصناف')} · ${arTime(drafts[i].updatedAt)}',
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Money(drafts[i].gross, currency: cur, size: 15),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: () => _deleteDraft(drafts[i]),
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: WSym('delete_outline', size: 20, color: p.ink3),
                              ),
                            ),
                          ],
                        ),
                        onTap: () => _resumeDraft(drafts[i]),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (loading)
            const Padding(padding: EdgeInsets.all(30), child: LinearProgressIndicator(minHeight: 2))
          else if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: WCard(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: WEmpty(
                  icon: 'receipt_long',
                  title: query.isEmpty ? 'لا فواتير بعد' : 'لا توجد فاتورة بهذا الرقم',
                  body: query.isEmpty ? 'أول فاتورة تُصدرها ستظهر هنا' : 'جرّب رقمًا آخر',
                  primaryLabel: query.isEmpty ? 'فاتورة جديدة' : null,
                  onPrimary: query.isEmpty ? _newInvoice : null,
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: WCard(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                child: Column(
                  children: [
                    for (var i = 0; i < (_shown < list.length ? _shown : list.length); i++) ...[
                      if (i > 0) const WDivider(),
                      SRow(
                        icon: 'receipt_long',
                        iconKind: list[i].status == 'returned'
                            ? PillKind.bad
                            : list[i].status == 'due'
                                ? PillKind.warn
                                : PillKind.acc,
                        title: 'فاتورة ${iso(list[i].number)}',
                        subtitle: '${list[i].customerName} · ${arTime(list[i].issuedAt)}',
                        trailing: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Money(list[i].total, currency: cur, size: 15),
                            const SizedBox(height: 5),
                            WPill(
                              list[i].status == 'returned'
                                  ? 'مرتجعة'
                                  : list[i].status == 'due'
                                      ? 'آجلة'
                                      : 'مدفوعة',
                              kind: list[i].status == 'returned'
                                  ? PillKind.bad
                                  : list[i].status == 'due'
                                      ? PillKind.warn
                                      : PillKind.ok,
                            ),
                          ],
                        ),
                        onTap: () async {
                          await Navigator.of(context).push(
                              PlasmaRoute(builder: (_) => InvoiceDetailScreen(id: list[i].id)));
                          _load();
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _openSearch() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Container(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + SystemInsets.bottomOf(context)),
          decoration: BoxDecoration(
            color: Pal.of(context).surf,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(T.rSheet)),
          ),
          child: WSearchField(
            hint: 'ابحث برقم الفاتورة أو اسم العميل',
            onChanged: (v) {
              query = v;
              _load();
            },
          ),
        ),
      ),
    );
  }

  /// عدّ عربي مظبوط: واحد/اتنين/جمع — «1 أصناف» غلط.
  String _arCount(int n, String one, String two, String many) =>
      n == 1 ? one : (n == 2 ? two : '${iso('$n')} $many');

  /// بنفتح المسودة في شاشة الفاتورة بنفس أصنافها وخصمها.
  Future<void> _resumeDraft(InvoiceDraftRow d) async {
    await Navigator.of(context).push(PlasmaRoute(builder: (_) => NewInvoiceScreen(draftRow: d)));
    _load();
  }

  Future<void> _deleteDraft(InvoiceDraftRow d) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف المسودة؟'),
        content: const Text('المسودة دي هتتشال، والأصناف اللي فيها مش هتتحفظ.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('رجوع')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('حذف')),
        ],
      ),
    );
    if (ok != true) return;
    await AppScope.of(context).repo.deleteInvoiceDraft(d.id);
    _load();
  }

  Future<void> _newInvoice() async {
    await Navigator.of(context).push(PlasmaRoute(light: true, builder: (_) => const NewInvoiceScreen()));
    _load();
  }
}
