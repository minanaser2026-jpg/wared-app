import 'package:flutter/material.dart';
import '../../app.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';
import 'new_purchase_screen.dart';
import '../transition/plasma_transition.dart';

class PurchasesScreen extends StatefulWidget {
  const PurchasesScreen({super.key});
  @override
  State<PurchasesScreen> createState() => _PurchasesScreenState();
}

class _PurchasesScreenState extends State<PurchasesScreen> {
  List<Purchase> list = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rows = await AppScope.of(context).repo.purchases();
    if (!mounted) return;
    setState(() {
      list = rows;
      loading = false;
    });
  }

  int get monthTotal {
    final now = DateTime.now();
    return list
        .where((e) => e.at.year == now.year && e.at.month == now.month)
        .fold<int>(0, (a, e) => a + e.total);
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final cur = AppScope.of(context).profile.currencySymbol;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 20),
                children: [
                  const WHeader(title: 'المشتريات', subtitle: 'فواتير الشراء من الموردين'),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: WCard(
                      child: Row(
                        children: [
                          Text('مشتريات الشهر', style: ts(13, 500, p.ink2)),
                          const Spacer(),
                          Money(monthTotal, currency: cur, size: 18, weight: 700),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (loading)
                    const Padding(
                      padding: EdgeInsets.all(30),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (list.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20),
                      child: WEmpty(
                        icon: 'shopping_cart',
                        title: 'لا توجد فواتير شراء بعد',
                        body: 'سجّل فاتورة الشراء لما تستلم بضاعة، والمخزون هيزيد تلقائيًا.',
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: WCard(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                        child: Column(
                          children: [
                            for (var i = 0; i < list.length; i++) ...[
                              if (i > 0) const WDivider(),
                              SRow(
                                icon: 'shopping_cart',
                                iconKind: PillKind.warn,
                                title: list[i].supplier.isEmpty ? 'شراء بدون مورد' : list[i].supplier,
                                subtitle: arDate(list[i].at),
                                trailing: Money(list[i].total, currency: cur, size: 15),
                                onTap: () async {
                                  await Navigator.of(context).push(PlasmaRoute(
                                      builder: (_) => PurchaseDetailScreen(id: list[i].id)));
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
            ),
            BottomBar(
              child: WBtn('فاتورة شراء جديدة',
                  icon: 'add',
                  key: const Key('btn_new_purchase'),
                  onPressed: () async {
                    await Navigator.of(context)
                        .push(PlasmaRoute(builder: (_) => const NewPurchaseScreen()));
                    _load();
                  }),
            ),
          ],
        ),
      ),
    );
  }
}

class PurchaseDetailScreen extends StatefulWidget {
  final int id;
  const PurchaseDetailScreen({super.key, required this.id});
  @override
  State<PurchaseDetailScreen> createState() => _PurchaseDetailScreenState();
}

class _PurchaseDetailScreenState extends State<PurchaseDetailScreen> {
  Purchase? pu;
  List<PurchaseLine> lines = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = AppScope.of(context).repo;
    final all = await repo.purchases();
    final l = await repo.purchaseLines(widget.id);
    Purchase? found;
    for (final e in all) {
      if (e.id == widget.id) found = e;
    }
    if (!mounted) return;
    setState(() {
      pu = found;
      lines = l;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final cur = AppScope.of(context).profile.currencySymbol;
    final e = pu;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: e == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.only(bottom: 20),
                children: [
                  WHeader(title: e.supplier.isEmpty ? 'فاتورة شراء' : e.supplier, subtitle: arDate(e.at)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: WCard(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                      child: Column(
                        children: [
                          for (var i = 0; i < lines.length; i++) ...[
                            if (i > 0) const WDivider(),
                            SRow(
                              icon: 'inventory',
                              title: lines[i].name,
                              subtitle: '${qty(lines[i].qty)} × ${moneyMinor(lines[i].unitCost)}',
                              trailing: Money(lines[i].total, currency: cur, size: 15),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: WCard(
                      child: Row(
                        children: [
                          Text('إجمالي الفاتورة', style: ts(14, 600, p.ink)),
                          const Spacer(),
                          Money(e.total, currency: cur, size: 18, weight: 700),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
