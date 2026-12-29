import 'package:flutter/material.dart';
import '../../app.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';
import 'new_item_screen.dart';
import '../transition/plasma_transition.dart';

class ItemDetailScreen extends StatefulWidget {
  final int id;
  const ItemDetailScreen({super.key, required this.id});
  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen> {
  Item? item;
  List<StockMove> moves = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = AppScope.of(context).repo;
    final i = await r.item(widget.id);
    final m = await r.moves(widget.id);
    if (!mounted) return;
    setState(() {
      item = i;
      moves = m;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final it = item;
    if (it == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final margin = it.sellPrice - it.buyPrice;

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
                    title: it.name,
                    subtitle: 'حركة الصنف · آخر 30 يومًا',
                    actions: [
                      WIconBtn('edit', onPressed: () async {
                        await Navigator.of(context).push(
                            PlasmaRoute(builder: (_) => NewItemScreen(existing: it)));
                        _load();
                      }),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: WCard(
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('المخزون الحالي', style: ts(12, 600, p.ink3)),
                                  const SizedBox(height: 6),
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.baseline,
                                    textBaseline: TextBaseline.alphabetic,
                                    children: [
                                      Text(iso(qty(it.stock)),
                                          style: ts(34, 700, p.ink, spacing: -1.2),
                                          textDirection: TextDirection.ltr),
                                      const SizedBox(width: 5),
                                      Text(it.unit, style: ts(13, 600, p.ink2)),
                                    ],
                                  ),
                                ],
                              ),
                              const Spacer(),
                              WPill(
                                it.stockState == 'out'
                                    ? 'نفد'
                                    : it.stockState == 'low'
                                        ? 'قارب على النفاد'
                                        : 'متوفر',
                                kind: it.stockState == 'out'
                                    ? PillKind.bad
                                    : it.stockState == 'low'
                                        ? PillKind.warn
                                        : PillKind.ok,
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Container(height: 1, color: p.line),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              _stat('سعر البيع', moneyMinor(it.sellPrice), p.ink),
                              _stat('سعر الشراء', moneyMinor(it.buyPrice), p.ink),
                              _stat('هامش الربح', moneyMinor(margin), margin >= 0 ? p.ok : p.bad),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        Text('حركة الصنف', style: ts(19, 600, p.ink)),
                        const Spacer(),
                        Text('${iso('${moves.length}')} حركة', style: ts(12, 600, p.ink3)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: WCard(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                      child: moves.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.symmetric(vertical: 18),
                              child: Text('لا حركة في هذه الفترة', style: ts(13, 500, p.ink3)),
                            )
                          : Column(
                              children: [
                                for (var i = 0; i < moves.length; i++)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 10),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Column(
                                          children: [
                                            Container(
                                              width: 9,
                                              height: 9,
                                              margin: const EdgeInsets.only(top: 5),
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: moves[i].delta > 0 ? p.ok : p.line,
                                              ),
                                            ),
                                            if (i != moves.length - 1)
                                              Container(width: 2, height: 28, color: p.line),
                                          ],
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Text(
                                                      moves[i].reason == 'sale'
                                                          ? 'بيع'
                                                          : moves[i].reason == 'return'
                                                              ? 'مرتجع'
                                                              : 'إضافة مخزون',
                                                      style: ts(14.5, 600, p.ink)),
                                                  const Spacer(),
                                                  Text(
                                                    '${moves[i].delta > 0 ? '+' : '−'}${qty(moves[i].delta.abs())}',
                                                    style: ts(15, 700, moves[i].delta > 0 ? p.ok : p.bad),
                                                    textDirection: TextDirection.ltr,
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 3),
                                              Text(arDateTime(moves[i].at), style: ts(12.5, 500, p.ink2)),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            ),
            BottomBar(
              child: WBtn('إضافة كمية للمخزون', icon: 'add', onPressed: _addStock),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stat(String label, String value, Color color) => Expanded(
        child: Column(
          children: [
            Text(value, style: ts(15, 700, color), textDirection: TextDirection.ltr),
            const SizedBox(height: 4),
            Text(label, style: ts(11.5, 500, Pal.of(context).ink3)),
          ],
        ),
      );

  Future<void> _addStock() async {
    final c = TextEditingController();
    final p = Pal.of(context);
    final ok = await showDialog<bool>(
      useSafeArea: true,
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surf,
        title: Text('إضافة كمية', style: ts(17, 700, p.ink)),
        content: TextField(
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textDirection: TextDirection.ltr,
          decoration: const InputDecoration(hintText: 'الكمية'),
          style: ts(15, 600, p.ink),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إضافة')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final v = double.tryParse(c.text.trim());
    if (v == null || v == 0) return;
    await AppScope.of(context).repo.adjustStock(widget.id, v, 'purchase', note: 'إضافة يدوية');
    _load();
  }
}
