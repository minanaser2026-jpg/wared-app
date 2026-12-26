import 'package:flutter/material.dart';
import '../../app.dart';
import '../../core/format.dart';
import '../../core/import_items.dart';
import '../../data/models.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';

class ImportItemsScreen extends StatefulWidget {
  const ImportItemsScreen({super.key});
  @override
  State<ImportItemsScreen> createState() => _ImportItemsScreenState();
}

class _ImportItemsScreenState extends State<ImportItemsScreen> {
  final _text = TextEditingController();
  List<ParsedItem> parsed = [];
  bool analyzing = false;
  bool saved = false;
  int savedCount = 0;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final app = AppScope.of(context);
    final cur = app.profile.currencySymbol;
    final ok = parsed.where((e) => e.ok).toList();
    final bad = parsed.where((e) => !e.ok).toList();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 20),
                children: [
                  const WHeader(
                    title: 'استيراد الأصناف',
                    subtitle: 'الصق محتوى ملف الأصناف (إكسل أو نص)',
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20),
                    child: WNote(
                      icon: 'verified',
                      text: 'الأعمدة بالترتيب: الاسم، الوحدة، سعر البيع، سعر الشراء، الكمية، حد التنبيه، الباركود. الاسم وسعر البيع إلزاميان. يُراجع كل صف قبل الحفظ، ولا يُحفظ أي صنف فيه خطأ.',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Container(
                      decoration: BoxDecoration(
                        color: p.surf,
                        borderRadius: BorderRadius.circular(T.rField),
                        border: Border.all(color: T.hair(p.brightness)),
                      ),
                      padding: const EdgeInsets.all(14),
                      child: TextField(
                        controller: _text,
                        minLines: 5,
                        maxLines: 10,
                        style: ts(13, 500, p.ink),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          hintText: 'زيت عافية 1 لتر, لتر, 48, 40, 24, 3, 6221031\nسكر 1 كجم, كجم, 37, 30, 10, 2,',
                          hintStyle: ts(12, 500, p.ink3),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        Expanded(
                          child: WBtn('تحليل المحتوى', height: 48, onPressed: () {
                            setState(() {
                              parsed = parseItemsText(_text.text);
                              saved = false;
                            });
                          }),
                        ),
                      ],
                    ),
                  ),
                  if (parsed.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        children: [
                          Text('نتيجة التحليل', style: ts(19, 600, p.ink)),
                          const Spacer(),
                          WPill('${iso('${ok.length}')} صالح', kind: PillKind.ok),
                          const SizedBox(width: 6),
                          if (bad.isNotEmpty) WPill('${iso('${bad.length}')} يحتاج تصحيح', kind: PillKind.bad),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: WCard(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                        child: Column(
                          children: [
                            for (var i = 0; i < parsed.length; i++) ...[
                              if (i > 0) const WDivider(),
                              SRow(
                                icon: parsed[i].ok ? 'check_circle' : 'error',
                                iconKind: parsed[i].ok ? PillKind.ok : PillKind.bad,
                                title: parsed[i].name.isEmpty ? 'صف ${parsed[i].line}' : parsed[i].name,
                                subtitle: parsed[i].ok
                                    ? '${parsed[i].unit} · بيع ${moneyMinor(parsed[i].sell)} · شراء ${moneyMinor(parsed[i].buy)} · ${qty(parsed[i].stock)}'
                                    : parsed[i].error!,
                                trailing: parsed[i].ok
                                    ? WPill('صف ${iso('${parsed[i].line}')}', kind: PillKind.ne)
                                    : null,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: WNote(
                        icon: 'info',
                        text: bad.isEmpty
                            ? 'كل الصفوف صالحة. اضغط حفظ لإضافتها إلى أصنافك.'
                            : 'الصفوف التي تحتوي على أخطاء لن تُحفظ. صحّحها في الملف ثم أعد اللصق.',
                      ),
                    ),
                    if (saved) ...[
                      const SizedBox(height: 12),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Text('تم حفظ ${iso('$savedCount')} صنفًا',
                            style: ts(13, 600, p.ok)),
                      ),
                    ],
                  ],
                ],
              ),
            ),
            BottomBar(
              child: WBtn(
                'حفظ ${iso('${ok.length}')} صنفًا',
                onPressed: (ok.isEmpty || saved) ? null : _save,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    final app = AppScope.of(context);
    final ok = parsed.where((e) => e.ok).toList();
    for (final e in ok) {
      await app.repo.saveItem(Item(
        storeId: app.store.id,
        name: e.name,
        unit: e.unit,
        sellPrice: e.sell,
        buyPrice: e.buy,
        stock: e.stock,
        lowStock: e.low,
        barcode: e.barcode,
      ));
    }
    if (!mounted) return;
    setState(() {
      saved = true;
      savedCount = ok.length;
    });
  }
}
