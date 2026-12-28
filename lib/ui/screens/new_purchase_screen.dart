import 'package:flutter/material.dart';
import '../../app.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';

class _DraftLine {
  final Item item;
  double qty;
  final TextEditingController cost;
  _DraftLine(this.item, this.qty, this.cost);
  int get unitCost => ((double.tryParse(cost.text.trim()) ?? 0) * 100).round();
  int get total => (unitCost * qty).round();
}

class NewPurchaseScreen extends StatefulWidget {
  const NewPurchaseScreen({super.key});
  @override
  State<NewPurchaseScreen> createState() => _NewPurchaseScreenState();
}

class _NewPurchaseScreenState extends State<NewPurchaseScreen> {
  final supplier = TextEditingController();
  final note = TextEditingController();
  final List<_DraftLine> lines = [];
  List<Item> items = [];
  bool saving = false;

  @override
  void initState() {
    super.initState();
    // بعد أول إطار: عشان قراءة المخزن تحتاج الـcontext جاهز
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadItems());
  }

  Future<void> _loadItems() async {
    final rows = await AppScope.of(context).repo.items();
    if (!mounted) return;
    setState(() => items = rows);
  }

  int get total => lines.fold<int>(0, (a, l) => a + l.total);

  Future<void> _addItem() async {
    final picked = await showModalBottomSheet<Item>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ItemPicker(items: items),
    );
    if (picked == null || !mounted) return;
    setState(() {
      lines.add(_DraftLine(picked, 1, TextEditingController(text: (picked.buyPrice / 100).toStringAsFixed(2))));
    });
  }

  Future<void> _save() async {
    if (lines.isEmpty || saving) return;
    setState(() => saving = true);
    final app = AppScope.of(context);
    final nav = Navigator.of(context);
    try {
      await app.repo.savePurchase(
        Purchase(supplier: supplier.text.trim(), note: note.text.trim()),
        [
          for (final l in lines)
            PurchaseLine(itemId: l.item.id, name: l.item.name, qty: l.qty, unitCost: l.unitCost),
        ],
      );
      nav.pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => saving = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('تعذّر حفظ فاتورة الشراء · $e')));
      }
    }
  }

  /// قائمة الموردين + إضافة مورد جديد بالاسم.
  Future<void> _pickSupplier() async {
    final app = AppScope.of(context);
    final p = Pal.of(context);
    final list = await app.repo.suppliers();
    if (!mounted) return;
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: p.surf,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 12),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
              child: Text('اختر المورد', style: ts(16, 700, p.ink)),
            ),
            ListTile(
              key: const Key('supplier_none'),
              leading: WSym('block', size: 20, color: p.ink3),
              title: Text('بدون مورد', style: ts(14.5, 600, p.ink)),
              onTap: () => Navigator.pop(ctx, ''),
            ),
            for (final s in list)
              ListTile(
                key: Key('supplier_pick_${s.id}'),
                leading: WAvatar(s.name),
                title: Text(s.name, style: ts(14.5, 600, p.ink)),
                subtitle: s.phone.isEmpty ? null : Text(s.phone, style: ts(12.5, 500, p.ink2)),
                onTap: () => Navigator.pop(ctx, s.name),
              ),
            ListTile(
              key: const Key('supplier_new'),
              leading: WSym('add', size: 20, color: p.acc),
              title: Text('مورد جديد', style: ts(14.5, 700, p.acc)),
              onTap: () => Navigator.pop(ctx, '__new__'),
            ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    if (picked != '__new__') {
      setState(() => supplier.text = picked);
      return;
    }
    final nameCtrl = TextEditingController(text: supplier.text.trim());
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surf,
        title: Text('اسم المورد', style: ts(16, 700, p.ink)),
        content: TextField(
          key: const Key('supplier_new_name'),
          controller: nameCtrl,
          autofocus: true,
          style: ts(15, 600, p.ink),
          decoration: const InputDecoration(hintText: 'اسم المورد'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          TextButton(
              key: const Key('supplier_new_save'),
              onPressed: () => Navigator.pop(ctx, nameCtrl.text.trim()),
              child: const Text('حفظ')),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    setState(() => supplier.text = name);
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
                  const WHeader(title: 'فاتورة شراء جديدة', subtitle: 'بتزوّد المخزون وتحدّث تكلفة الصنف'),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: WCard(
                      child: Column(
                        children: [
                          // المورد بيتختار من قائمة الموردين (أو يتكتب اسم جديد)،
                          // عشان حسابه يتحسب على مورد واحد مش على نصوص مختلفة.
                          InkWell(
                            key: const Key('purchase_supplier'),
                            onTap: _pickSupplier,
                            child: InputDecorator(
                              decoration: const InputDecoration(labelText: 'المورد (اختياري)'),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      supplier.text.trim().isEmpty
                                          ? 'اختر موردًا'
                                          : supplier.text.trim(),
                                      style: ts(15, 600, supplier.text.trim().isEmpty ? p.ink3 : p.ink),
                                    ),
                                  ),
                                  WSym('expand_more', size: 20, color: p.ink3),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: note,
                            decoration: const InputDecoration(labelText: 'ملاحظة (اختياري)'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        Text('الأصناف', style: ts(17, 600, p.ink)),
                        const SizedBox(width: 8),
                        WPill('${lines.length}', kind: PillKind.gh),
                        const Spacer(),
                        WBtn('إضافة صنف', icon: 'add', height: 40, expand: false, onPressed: _addItem),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (lines.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20),
                      child: WEmpty(
                        icon: 'inventory',
                        title: 'لا توجد أصناف في الفاتورة',
                        body: 'اضغط «إضافة صنف» واختر الأصناف التي استلمتها من المورّد.',
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: WCard(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                        child: Column(
                          children: [
                            for (var i = 0; i < lines.length; i++) ...[
                              if (i > 0) const WDivider(),
                              _lineRow(i, cur),
                            ],
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            BottomBar(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('الإجمالي', style: ts(11.5, 500, p.ink3)),
                        Money(total, currency: cur, size: 18, weight: 700),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  WBtn(
                    saving ? 'جارٍ الحفظ…' : 'حفظ فاتورة الشراء',
                    key: const Key('btn_save_purchase'),
                    expand: false,
                    onPressed: lines.isEmpty || saving ? null : _save,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _lineRow(int i, String cur) {
    final p = Pal.of(context);
    final l = lines[i];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(l.item.name, style: ts(14, 600, p.ink))),
              GestureDetector(
                onTap: () => setState(() => lines.removeAt(i)),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: WSym('close', size: 18, color: Color(0xFFB3261E)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              _stepper(l),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  key: Key('purchase_cost_$i'),
                  controller: l.cost,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  textDirection: TextDirection.ltr,
                  style: ts(14, 600, p.ink),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'تكلفة الوحدة',
                    suffixText: cur,
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Money(l.total, currency: cur, size: 14, weight: 600),
            ],
          ),
        ],
      ),
    );
  }

  Widget _stepper(_DraftLine l) {
    final p = Pal.of(context);
    return Container(
      decoration: BoxDecoration(
        color: p.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: T.hair(p.brightness)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: () => setState(() => l.qty = (l.qty - 1).clamp(1, 9999)),
            child: const Padding(padding: EdgeInsets.all(8), child: WSym('remove', size: 18)),
          ),
          SizedBox(
            width: 34,
            child: Text(iso(qty(l.qty)), textAlign: TextAlign.center, style: ts(14, 600, p.ink)),
          ),
          GestureDetector(
            onTap: () => setState(() => l.qty += 1),
            child: const Padding(padding: EdgeInsets.all(8), child: WSym('add', size: 18)),
          ),
        ],
      ),
    );
  }
}

class _ItemPicker extends StatefulWidget {
  final List<Item> items;
  const _ItemPicker({required this.items});
  @override
  State<_ItemPicker> createState() => _ItemPickerState();
}

class _ItemPickerState extends State<_ItemPicker> {
  String q = '';
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final list = widget.items
        .where((e) => q.isEmpty || e.name.contains(q) || e.barcode.contains(q))
        .toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                autofocus: false,
                onChanged: (v) => setState(() => q = v.trim()),
                decoration: const InputDecoration(hintText: 'ابحث بالاسم أو الباركود'),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView(
                children: [
                  for (final it in list)
                    ListTile(
                      title: Text(it.name, style: ts(14, 600, p.ink)),
                      subtitle: Text('المخزون: ${qty(it.stock)} · آخر تكلفة ${moneyMinor(it.buyPrice)}',
                          style: ts(12, 500, p.ink3)),
                      onTap: () => Navigator.of(context).pop(it),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
