import 'package:flutter/material.dart';
import '../../app.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';
import 'customer_detail_screen.dart';
import '../transition/plasma_transition.dart';

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});
  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  int filter = 0;
  String q = '';
  List<Customer> list = [];
  Map<int, int> balances = {};
  /// سبب الحالة: آخر فاتورة للعميل (عشان «مسدد» ما تبقاش صفر جاف من غير تفسير).
  Map<int, String> reasons = {};
  bool loading = true;
  static const labels = ['الكل', 'عليهم مستحقات', 'مسددون'];
  static const keys = ['all', 'due', 'settled'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = AppScope.of(context).repo;
    final cur = AppScope.of(context).profile.currencySymbol;
    final l = await r.customers(query: q, filter: keys[filter]);
    final b = <int, int>{};
    final why = <int, String>{};
    for (final c in l) {
      final bal = await r.balance(c.id);
      b[c.id] = bal;
      if (bal > 0) {
        why[c.id] = 'عليه ${iso(moneyMinor(bal))} $cur لم تُحصّل بعد';
      } else {
        final last = await r.lastInvoice(c.id);
        why[c.id] = last == null
            ? 'مفيش فواتير بعد'
            : 'آخر فاتورة ${iso('${last.seq}')} محصّلة بالكامل';
      }
    }
    if (!mounted) return;
    setState(() {
      list = l;
      balances = b;
      reasons = why;
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cur = app.profile.currencySymbol;
    final totalDue = balances.values.fold<int>(0, (a, b) => a + b);

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 30),
            children: [
              WHeader(
                title: 'العملاء',
                subtitle: '${iso('${list.length}')} عميلًا · المستحق ${iso(moneyMinor(totalDue))} $cur',
                actions: [WIconBtn('person_add', onPressed: _add)],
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
              else if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: WCard(
                    child: WEmpty(
                      icon: 'person',
                      title: 'لا عملاء بعد',
                      body: 'أضف عميلًا لتتابع أرصدته وفواتيره',
                      primaryLabel: 'إضافة عميل',
                      onPrimary: _add,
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
                            leading: WAvatar(list[i].name),
                            title: list[i].name,
                            subtitle: reasons[list[i].id] ??
                                (list[i].phone.isEmpty
                                    ? 'بلا رقم'
                                    : iso(phoneFmt(list[i].phone, app.store.country))),
                            trailing: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Money(balances[list[i].id] ?? 0, currency: cur, size: 15),
                                const SizedBox(height: 5),
                                (balances[list[i].id] ?? 0) > 0
                                    ? const WPill('مستحق', kind: PillKind.warn)
                                    : const WPill('مسدد', kind: PillKind.ok),
                              ],
                            ),
                            onTap: () async {
                              await Navigator.of(context).push(PlasmaRoute(
                                  builder: (_) => CustomerDetailScreen(id: list[i].id)));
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
      ),
    );
  }

  Future<void> _add() async {
    final name = TextEditingController();
    final phone = TextEditingController();
    final p = Pal.of(context);
    final app = AppScope.of(context);
    final ok = await showDialog<bool>(
      useSafeArea: true,
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surf,
        title: Text('عميل جديد', style: ts(17, 700, p.ink)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              style: ts(15, 600, p.ink),
              decoration: const InputDecoration(hintText: 'الاسم'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: phone,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              style: ts(15, 600, p.ink),
              decoration: const InputDecoration(hintText: 'رقم الهاتف'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          TextButton(key: const Key('btn_save_dialog'), onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
        ],
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;
    await app.repo.saveCustomer(
        Customer(storeId: app.store.id, name: name.text.trim(), phone: phone.text.trim()));
    _load();
  }
}
