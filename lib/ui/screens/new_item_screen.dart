import 'package:flutter/material.dart';
import '../../app.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';

class NewItemScreen extends StatefulWidget {
  final Item? existing;
  const NewItemScreen({super.key, this.existing});
  @override
  State<NewItemScreen> createState() => _NewItemScreenState();
}

class _NewItemScreenState extends State<NewItemScreen> {
  final name = TextEditingController();
  final sell = TextEditingController();
  final buy = TextEditingController();
  final stock = TextEditingController();
  final low = TextEditingController();
  final barcode = TextEditingController();
  String unit = 'قطعة';
  static const units = ['قطعة', 'كجم', 'لتر', 'علبة', 'كرتونة'];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      name.text = e.name;
      sell.text = (e.sellPrice / 100).toStringAsFixed(2);
      buy.text = (e.buyPrice / 100).toStringAsFixed(2);
      stock.text = qty(e.stock);
      low.text = qty(e.lowStock);
      barcode.text = e.barcode;
      unit = e.unit;
    }
  }

  int get sellMinor => ((double.tryParse(sell.text.trim()) ?? 0) * 100).round();
  int get buyMinor => ((double.tryParse(buy.text.trim()) ?? 0) * 100).round();
  int get margin => sellMinor - buyMinor;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final app = AppScope.of(context);
    final cur = app.profile.currencySymbol;
    final valid = name.text.trim().isNotEmpty && sellMinor > 0;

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
                    title: widget.existing == null ? 'صنف جديد' : 'تعديل الصنف',
                    actions: [WIconBtn('close', onPressed: () => Navigator.of(context).pop())],
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: WCard(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: TextField(
                              controller: name,
                              onChanged: (_) => setState(() {}),
                              style: ts(15, 600, p.ink),
                              decoration: InputDecoration(
                                labelText: 'اسم الصنف',
                                labelStyle: ts(12, 600, p.ink3),
                                border: InputBorder.none,
                              ),
                            ),
                          ),
                          const WDivider(),
                          SRow(
                            icon: 'straighten',
                            iconKind: PillKind.ne,
                            title: 'الوحدة',
                            subtitle: unit,
                            showChevron: true,
                            onTap: _pickUnit,
                          ),
                          const WDivider(),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: sell,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    textDirection: TextDirection.ltr,
                                    onChanged: (_) => setState(() {}),
                                    style: ts(15, 600, p.ink),
                                    decoration: InputDecoration(
                                      labelText: 'سعر البيع',
                                      labelStyle: ts(12, 600, p.ink3),
                                      border: InputBorder.none,
                                      suffixText: cur,
                                    ),
                                  ),
                                ),
                                Container(width: 1, height: 34, color: p.line2),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: TextField(
                                    controller: buy,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    textDirection: TextDirection.ltr,
                                    onChanged: (_) => setState(() {}),
                                    style: ts(15, 600, p.ink),
                                    decoration: InputDecoration(
                                      labelText: 'سعر الشراء',
                                      labelStyle: ts(12, 600, p.ink3),
                                      border: InputBorder.none,
                                      suffixText: cur,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const WDivider(),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: stock,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    textDirection: TextDirection.ltr,
                                    style: ts(15, 600, p.ink),
                                    decoration: InputDecoration(
                                      labelText: 'الكمية الحالية',
                                      labelStyle: ts(12, 600, p.ink3),
                                      border: InputBorder.none,
                                    ),
                                  ),
                                ),
                                Container(width: 1, height: 34, color: p.line2),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: TextField(
                                    controller: low,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    textDirection: TextDirection.ltr,
                                    style: ts(15, 600, p.ink),
                                    decoration: InputDecoration(
                                      labelText: 'حد التنبيه',
                                      labelStyle: ts(12, 600, p.ink3),
                                      border: InputBorder.none,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const WDivider(),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: TextField(
                              controller: barcode,
                              textDirection: TextDirection.ltr,
                              style: ts(15, 600, p.ink),
                              decoration: InputDecoration(
                                labelText: 'الباركود (اختياري)',
                                labelStyle: ts(12, 600, p.ink3),
                                border: InputBorder.none,
                                suffixIcon: WSym('barcode_scanner', size: 22, color: p.ink3),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
                      decoration: BoxDecoration(
                        color: margin < 0 ? p.badSoft : p.okSoft,
                        borderRadius: BorderRadius.circular(T.rField),
                      ),
                      child: Row(
                        children: [
                          WSym(margin < 0 ? 'trending_down' : 'trending_up',
                              size: 22, color: margin < 0 ? p.bad : p.ok),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              margin < 0
                                  ? 'هامش سالب · سعر الشراء أعلى من سعر البيع'
                                  : 'هامش الربح ${iso(moneyMinor(margin))} $cur · ${iso(percent(sellMinor == 0 ? 0 : margin / sellMinor * 100))} من سعر البيع',
                              style: ts(12, 600, margin < 0 ? p.bad : p.ok),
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
              child: WBtn(widget.existing == null ? 'حفظ الصنف' : 'حفظ التعديل',
                  key: const Key('btn_save_item'),
                  onPressed: valid ? _save : null),
            ),
          ],
        ),
      ),
    );
  }

  void _pickUnit() {
    final p = Pal.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.viewPaddingOf(context).bottom),
        decoration: BoxDecoration(
          color: p.surf,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(T.rSheet)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('الوحدة', style: ts(19, 600, p.ink)),
            const SizedBox(height: 8),
            for (final u in units)
              SRow(
                title: u,
                trailing: u == unit ? WSym('check', size: 22, color: p.ok) : null,
                onTap: () {
                  setState(() => unit = u);
                  Navigator.of(context).pop();
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    final app = AppScope.of(context);
    final e = widget.existing;
    final item = Item(
      id: e?.id ?? 0,
      storeId: app.store.id,
      name: name.text.trim(),
      unit: unit,
      sellPrice: sellMinor,
      buyPrice: buyMinor,
      stock: double.tryParse(stock.text.trim()) ?? 0,
      lowStock: double.tryParse(low.text.trim()) ?? 0,
      barcode: barcode.text.trim(),
    );
    await app.repo.saveItem(item);
    if (!mounted) return;
    Navigator.of(context).pop();
  }
}
