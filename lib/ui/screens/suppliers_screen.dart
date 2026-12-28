import 'package:flutter/material.dart';

import '../../app.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';

/// الموردين وأرصدتهم: الرصيد = الافتتاحي + المشتريات − المدفوع.
/// الموجب يعني إن المحل مدين للمورد.
class SuppliersScreen extends StatefulWidget {
  const SuppliersScreen({super.key});

  @override
  State<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends State<SuppliersScreen> {
  String q = '';
  List<Supplier> list = [];
  Map<int, int> balances = {};
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = AppScope.of(context).repo;
    final l = await r.suppliers(query: q);
    final b = await r.supplierBalances();
    if (!mounted) return;
    setState(() {
      list = l;
      balances = b;
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cur = app.profile.currencySymbol;
    final total = list.fold<int>(0, (a, s) => a + (balances[s.id] ?? 0));

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 30),
            children: [
              WHeader(
                title: 'الموردين',
                subtitle: '${iso('${list.length}')} موردًا · مستحق لهم '
                    '${iso(moneyMinor(total))} $cur',
                actions: [WIconBtn('person_add', key: const Key('supplier_add'), onPressed: () => _edit())],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: WSearchField(
                  hint: 'ابحث بالاسم أو آخر أربعة أرقام',
                  onChanged: (v) {
                    q = v;
                    _load();
                  },
                ),
              ),
              const SizedBox(height: 14),
              if (loading)
                const Padding(
                    padding: EdgeInsets.all(30), child: LinearProgressIndicator(minHeight: 2))
              else if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: WCard(
                    child: WEmpty(
                      icon: 'local_shipping',
                      title: 'لا موردين بعد',
                      body: 'سجّل موردًا عشان تتابع مشترياتك وحسابه',
                      primaryLabel: 'إضافة مورد',
                      onPrimary: () => _edit(),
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
                        for (var i = 0; i < list.length; i++) ...[
                          if (i > 0) const WDivider(),
                          SRow(
                            key: Key('supplier_row_${list[i].id}'),
                            leading: WAvatar(list[i].name),
                            title: list[i].name,
                            subtitle: list[i].phone.isEmpty
                                ? 'بلا رقم'
                                : iso(phoneFmt(list[i].phone, app.store.country)),
                            trailing: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Money(balances[list[i].id] ?? 0, currency: cur, size: 15),
                                const SizedBox(height: 5),
                                (balances[list[i].id] ?? 0) > 0
                                    ? const WPill('له عندنا', kind: PillKind.warn)
                                    : const WPill('مسدد', kind: PillKind.ok),
                              ],
                            ),
                            onTap: () => _edit(list[i]),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// إضافة مورد جديد أو تعديل مورد موجود.
  Future<void> _edit([Supplier? supplier]) async {
    final name = TextEditingController(text: supplier?.name ?? '');
    final phone = TextEditingController(text: supplier?.phone ?? '');
    final opening = TextEditingController(
        text: supplier == null || supplier.openingBalance == 0
            ? ''
            : (supplier.openingBalance / 100).toStringAsFixed(2));
    final p = Pal.of(context);
    final app = AppScope.of(context);
    final ok = await showDialog<bool>(
      useSafeArea: true,
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surf,
        // على الشاشات الصغيرة الكيبورد بيغطي آخر حقل، فالمحتوى بيتزحلق
        // عشان الرصيد الافتتاحي يبقى ممكن توصله.
        scrollable: true,
        title: Text(supplier == null ? 'مورد جديد' : 'تعديل المورد',
            style: ts(17, 700, p.ink)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('supplier_name'),
              controller: name,
              style: ts(15, 600, p.ink),
              decoration: const InputDecoration(hintText: 'اسم المورد'),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('supplier_phone'),
              controller: phone,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              style: ts(15, 600, p.ink),
              decoration: const InputDecoration(hintText: 'رقم الهاتف'),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('supplier_opening'),
              controller: opening,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: ts(15, 600, p.ink),
              decoration: const InputDecoration(hintText: 'رصيد افتتاحي (اختياري)'),
            ),
          ],
        ),
        actions: [
          TextButton(
              key: const Key('supplier_cancel'),
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          TextButton(
              key: const Key('supplier_save'),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('حفظ')),
        ],
      ),
    );
    // ignore: avoid_print
    print('SUPPLIER> dialog ok=$ok name="${name.text}" phone="${phone.text}"');
    if (ok != true || name.text.trim().isEmpty) return;
    final openingMinor =
        ((double.tryParse(opening.text.trim().replaceAll(',', '.')) ?? 0) * 100).round();
    try {
      final id = await app.repo.saveSupplier(Supplier(
        id: supplier?.id ?? 0,
        storeId: app.store.id,
        name: name.text.trim(),
        phone: phone.text.trim(),
        note: supplier?.note ?? '',
        openingBalance: openingMinor,
        createdAt: supplier?.createdAt,
      ));
      // ignore: avoid_print
      print('SUPPLIER> saved id=$id store=${app.store.id} opening=$openingMinor');
    } catch (e, st) {
      // ignore: avoid_print
      print('SUPPLIER> save failed: $e\n$st');
    }
    await _load();
    // ignore: avoid_print
    print('SUPPLIER> reloaded count=${list.length}');
  }
}
