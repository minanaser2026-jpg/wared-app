import 'package:flutter/material.dart';
import '../../app.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../nav_metrics.dart';
import '../widgets.dart';
import 'import_items_screen.dart';
import 'item_detail_screen.dart';
import 'new_item_screen.dart';
import '../transition/plasma_transition.dart';

class ItemsScreen extends StatefulWidget {
  final ValueChanged<int> onNavigate;
  const ItemsScreen({super.key, required this.onNavigate});
  @override
  State<ItemsScreen> createState() => _ItemsScreenState();
}

class _ItemsScreenState extends State<ItemsScreen> {
  int filter = 0;
  String q = '';
  List<Item> items = [];
  bool loading = true;
  static const labels = ['الكل', 'قاربت على النفاد', 'نفدت'];
  static const keys = ['all', 'low', 'out'];

  /// زي قايمة الفواتير: بنبني ٤٠ صنف في المرة وبنزوّد مع التمرير.
  final ScrollController _scroll = ScrollController();
  int _shown = 40;

  @override
  void initState() {
    super.initState();
    _load();
    _scroll.addListener(() {
      if (!_scroll.hasClients) return;
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400 &&
          _shown < items.length) {
        setState(() => _shown = (_shown + 40).clamp(0, items.length));
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final r = await AppScope.of(context).repo.items(query: q, filter: keys[filter]);
    if (!mounted) return;
    setState(() {
      items = r;
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final app = AppScope.of(context);
    final cur = app.profile.currencySymbol;
    final lowCount = items.where((i) => i.stockState != 'ok').length;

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
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('الأصناف', style: ts(26, 700, p.ink, spacing: -0.6)),
                      const SizedBox(height: 4),
                      Text('${iso('${items.length}')} صنفًا · ${iso('$lowCount')} للمتابعة',
                          style: ts(12.5, 500, p.ink3)),
                    ],
                  ),
                ),
                WIconBtn('add', onPressed: _add),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: WSearchField(
              hint: 'ابحث بالاسم أو الباركود',
              onChanged: (v) {
                q = v;
                _load();
              },
            ),
          ),
          const SizedBox(height: 12),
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
          const SizedBox(height: 12),
          if (loading)
            const Padding(padding: EdgeInsets.all(30), child: LinearProgressIndicator(minHeight: 2))
          else if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: WCard(
                child: WEmpty(
                  icon: 'inventory',
                  title: q.isEmpty ? 'لا أصناف بعد' : 'لا صنف بهذا الاسم',
                  body: q.isEmpty ? 'أضف أصنافك لتبدأ إصدار الفواتير' : 'جرّب اسمًا آخر',
                  primaryLabel: q.isEmpty ? 'إضافة صنف' : null,
                  onPrimary: q.isEmpty ? _add : null,
                  secondaryLabel: q.isEmpty ? 'استيراد من ملف' : null,
                  onSecondary: q.isEmpty
                      ? () async {
                          await Navigator.of(context).push(
                              PlasmaRoute(builder: (_) => const ImportItemsScreen()));
                          _load();
                        }
                      : null,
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
                    for (var i = 0; i < (_shown < items.length ? _shown : items.length); i++) ...[
                      if (i > 0) const WDivider(),
                      SRow(
                        icon: 'inventory',
                        iconKind: items[i].stockState == 'out'
                            ? PillKind.bad
                            : items[i].stockState == 'low'
                                ? PillKind.warn
                                : PillKind.acc,
                        title: items[i].name,
                        subtitle: 'المخزون: ${iso(qty(items[i].stock))} ${items[i].unit}',
                        trailing: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Money(items[i].sellPrice, currency: cur, size: 15),
                            const SizedBox(height: 5),
                            WPill(
                              items[i].stockState == 'out'
                                  ? 'نفد'
                                  : items[i].stockState == 'low'
                                      ? 'باقٍ ${iso(qty(items[i].stock))}'
                                      : 'متوفر',
                              kind: items[i].stockState == 'out'
                                  ? PillKind.bad
                                  : items[i].stockState == 'low'
                                      ? PillKind.warn
                                      : PillKind.ok,
                            ),
                          ],
                        ),
                        onTap: () async {
                          await Navigator.of(context).push(
                              PlasmaRoute(builder: (_) => ItemDetailScreen(id: items[i].id)));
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

  Future<void> _add() async {
    await Navigator.of(context).push(PlasmaRoute(builder: (_) => const NewItemScreen()));
    _load();
  }
}
