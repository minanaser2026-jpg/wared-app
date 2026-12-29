import 'package:flutter/material.dart';
import '../../app.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';
import 'new_invoice_screen.dart';
import '../transition/plasma_transition.dart';

class CustomerDetailScreen extends StatefulWidget {
  final int id;
  const CustomerDetailScreen({super.key, required this.id});
  @override
  State<CustomerDetailScreen> createState() => _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends State<CustomerDetailScreen> {
  Customer? customer;
  int balance = 0;
  List<Invoice> invoices = [];
  List<Payment> payments = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = AppScope.of(context).repo;
    final c = await r.customer(widget.id);
    final b = await r.balance(widget.id);
    final all = await r.invoices();
    final pays = await r.payments(widget.id);
    if (!mounted) return;
    setState(() {
      customer = c;
      balance = b;
      invoices = all.where((i) => i.customerId == widget.id).toList();
      payments = pays;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final app = AppScope.of(context);
    final cur = app.profile.currencySymbol;
    final c = customer;
    if (c == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    final entries = <List<Object>>[];
    for (final i in invoices) {
      entries.add([i.issuedAt, 'فاتورة ${i.number}', -i.total, 'invoice']);
    }
    for (final pay in payments) {
      entries.add([pay.paidAt, 'دفعة', pay.amount, 'payment']);
    }
    entries.sort((a, b) => (b[0] as DateTime).compareTo(a[0] as DateTime));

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
                    title: c.name,
                    subtitle:
                        '${c.phone.isEmpty ? 'بلا رقم' : phoneFmt(c.phone, app.store.country)} · عميل منذ ${c.createdAt.year}',
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: WCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(app.profile.balanceLabel, style: ts(12, 600, p.ink3)),
                                  const SizedBox(height: 6),
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.baseline,
                                    textBaseline: TextBaseline.alphabetic,
                                    children: [
                                      Text(iso(moneyMinor(balance)),
                                          style: ts(34, 700, p.ink, spacing: -1.2),
                                          textDirection: TextDirection.ltr),
                                      const SizedBox(width: 5),
                                      Text(cur, style: ts(13, 600, p.ink2)),
                                    ],
                                  ),
                                ],
                              ),
                              const Spacer(),
                              balance > 0
                                  ? const WPill('مستحق', kind: PillKind.warn)
                                  : WPill(app.profile.paidLabel, kind: PillKind.ok),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: WBtn('تسجيل دفعة',
                                    primary: false, height: 46, onPressed: balance > 0 ? _pay : null),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: WBtn('فاتورة جديدة', height: 46, onPressed: () async {
                                  await Navigator.of(context).push(PlasmaRoute(
                                      builder: (_) => NewInvoiceScreen(customer: c)));
                                  _load();
                                }),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Text('كشف الحساب', style: ts(19, 600, p.ink)),
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: WCard(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                      child: entries.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.symmetric(vertical: 18),
                              child: Text('لا معاملات بعد', style: ts(13, 500, p.ink3)),
                            )
                          : Column(
                              children: [
                                for (var i = 0; i < entries.length; i++) ...[
                                  if (i > 0) const WDivider(),
                                  SRow(
                                    icon: entries[i][3] == 'payment' ? 'payments' : 'receipt_long',
                                    iconKind: entries[i][3] == 'payment' ? PillKind.ok : PillKind.acc,
                                    title: entries[i][1] as String,
                                    subtitle: arDate(entries[i][0] as DateTime),
                                    trailing: Text(
                                      iso('${entries[i][3] == 'payment' ? '+' : '−'}${moneyMinor((entries[i][2] as int).abs())}'),
                                      style: ts(15, 600, entries[i][3] == 'payment' ? p.ok : p.ink),
                                      textDirection: TextDirection.ltr,
                                    ),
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
              child: WBtn('تسجيل دفعة', icon: 'payments', onPressed: balance > 0 ? _pay : null),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pay() async {
    final amount = TextEditingController(text: (balance / 100).toStringAsFixed(2));
    final p = Pal.of(context);
    final app = AppScope.of(context);
    final ok = await showDialog<bool>(
      useSafeArea: true,
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surf,
        title: Text('تسجيل دفعة', style: ts(17, 700, p.ink)),
        content: TextField(
          controller: amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textDirection: TextDirection.ltr,
          style: ts(18, 700, p.ink),
          decoration: InputDecoration(suffixText: app.profile.currencySymbol),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          TextButton(key: const Key('btn_save_dialog'), onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final v = double.tryParse(amount.text.trim());
    if (v == null || v <= 0) return;
    await app.repo.recordPayment(Payment(
      storeId: app.store.id,
      customerId: widget.id,
      amount: (v * 100).round(),
    ));
    _load();
  }
}
