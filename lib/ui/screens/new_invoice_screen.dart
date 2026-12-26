import 'package:flutter/material.dart';
import '../../app.dart';
import '../../core/format.dart';
import '../../core/tax.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';
import 'review_invoice_screen.dart';

class NewInvoiceScreen extends StatefulWidget {
  final Customer? customer;
  const NewInvoiceScreen({super.key, this.customer});
  @override
  State<NewInvoiceScreen> createState() => _NewInvoiceScreenState();
}

class _NewInvoiceScreenState extends State<NewInvoiceScreen> {
  final List<InvoiceLine> lines = [];
  Customer? customer;

  @override
  void initState() {
    super.initState();
    customer = widget.customer;
  }

  int get gross {
    var s = 0;
    for (final l in lines) {
      s += l.lineTotal;
    }
    return s;
  }

  double get totalQty {
    var q = 0.0;
    for (final l in lines) {
      q += l.qty;
    }
    return q;
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = Pal.of(context);
    final prof = app.profile;
    final cur = prof.currencySymbol;
    final totals = TaxEngine.compute(grossMinor: gross, rate: prof.vatRate, inclusive: app.store.taxInclusive);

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
                    title: 'فاتورة جديدة',
                    subtitle: '${app.profile.invoiceTitle} · ${arDate(DateTime.now())}',
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: WCard(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
                      child: SRow(
                        icon: 'person',
                        title: customer?.name ?? 'عميل نقدي',
                        subtitle: customer == null ? 'اضغط لتغيير العميل أو إضافته' : 'عميل مسجّل',
                        trailing: const WPill('تغيير'),
                        onTap: _pickCustomer,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: WCard(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 10, bottom: 2),
                            child: Row(
                              children: [
                                Text('الأصناف', style: ts(16, 600, p.ink)),
                                const Spacer(),
                                WPill('${iso('${lines.length}')} أصناف', kind: PillKind.ne),
                              ],
                            ),
                          ),
                          if (lines.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              child: Column(
                                children: [
                                  Text('لم تُضف أصنافًا بعد', style: ts(14, 600, p.ink2)),
                                  const SizedBox(height: 10),
                                  WBtn('إضافة صنف',
                                  key: const Key('btn_add_item_to_invoice'),
                                      icon: 'add', height: 46, expand: false, onPressed: _pickItem),
                                ],
                              ),
                            )
                          else
                            for (var i = 0; i < lines.length; i++) ...[
                              const WDivider(),
                              _lineRow(i),
                            ],
                          const WDivider(),
                          SRow(
                            icon: 'search',
                            iconKind: PillKind.ne,
                            title: 'ابحث بالاسم أو الباركود',
                            subtitle: 'أضف صنفًا من قائمة أصنافك',
                            onTap: _pickItem,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: WNote(
                      icon: 'verified_user',
                      text: app.store.taxInclusive
                          ? 'الأسعار تشمل ${prof.vatLabel}، وتُستخرج الضريبة من الإجمالي على مستوى الفاتورة.'
                          : 'الأسعار لا تشمل الضريبة، وتُضاف ${prof.vatLabel} إلى الإجمالي على مستوى الفاتورة.',
                    ),
                  ),
                ],
              ),
            ),
            BottomBar(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('الأصناف: ${iso('${lines.length}')} · الكمية: ${iso(qty(totalQty))}',
                              style: ts(11.5, 600, p.ink3)),
                          const SizedBox(height: 6),
                          Text(app.store.taxInclusive ? 'شامل الضريبة' : 'الضريبة تُضاف',
                              style: ts(11.5, 600, p.ink3)),
                        ],
                      ),
                      const Spacer(),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('الإجمالي', style: ts(11.5, 600, p.ink3)),
                          const SizedBox(height: 4),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(iso(moneyMinor(totals.totalMinor)),
                                  style: ts(31, 700, p.ink, spacing: -1.2),
                                  textDirection: TextDirection.ltr),
                              const SizedBox(width: 5),
                              Text(cur, style: ts(14, 600, p.ink2)),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  WBtn('مراجعة الفاتورة',
                      key: const Key('btn_review_invoice'),
                      icon: 'arrow_forward',
                      onPressed: lines.isEmpty
                          ? null
                          : () async {
                              final id = await Navigator.of(context).push<int>(
                                MaterialPageRoute(
                                  builder: (_) => ReviewInvoiceScreen(
                                    draft: InvoiceDraft(
                                      lines: List.of(lines),
                                      customerId: customer?.id,
                                      customerName: customer?.name ?? 'عميل نقدي',
                                    ),
                                  ),
                                ),
                              );
                              if (id != null && context.mounted) Navigator.of(context).pop(id);
                            }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _lineRow(int i) {
    final p = Pal.of(context);
    final l = lines[i];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.name, style: ts(14.5, 600, p.ink), maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 4),
                Text(iso('${moneyMinor(l.unitPrice)} × ${qty(l.qty)} = ${moneyMinor(l.lineTotal)}'),
                    style: ts(12.5, 500, p.ink2), textDirection: TextDirection.ltr),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _stepper(i),
        ],
      ),
    );
  }

  Widget _stepper(int i) {
    final p = Pal.of(context);
    final l = lines[i];
    return Row(
      children: [
        GestureDetector(
          onTap: () => _dec(i),
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: p.bg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: T.hair(p.brightness)),
            ),
            child: Center(child: WSym('remove', size: 20, color: p.ink)),
          ),
        ),
        SizedBox(
          width: 34,
          child: Text(iso(qty(l.qty)), textAlign: TextAlign.center, style: ts(15, 600, p.ink)),
        ),
        GestureDetector(
          onTap: () => setState(() => l.qty += 1),
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(color: p.acc, borderRadius: BorderRadius.circular(12)),
            child: Center(child: WSym('add', size: 20, color: p.accInk)),
          ),
        ),
      ],
    );
  }

  void _dec(int i) {
    if (lines[i].qty <= 1) {
      setState(() => lines.removeAt(i));
      return;
    }
    setState(() => lines[i].qty -= 1);
  }

  Future<void> _pickItem() async {
    final item = await showModalBottomSheet<Item>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const ItemPickerSheet(),
    );
    if (item == null) return;
    setState(() {
      final idx = lines.indexWhere((l) => l.itemId == item.id);
      if (idx >= 0) {
        lines[idx].qty += 1;
      } else {
        lines.add(InvoiceLine(itemId: item.id, name: item.name, qty: 1, unitPrice: item.sellPrice));
      }
    });
  }

  Future<void> _pickCustomer() async {
    final c = await showModalBottomSheet<Customer>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const CustomerPickerSheet(),
    );
    if (c == null) return;
    setState(() => customer = c);
  }
}

class ItemPickerSheet extends StatefulWidget {
  const ItemPickerSheet({super.key});
  @override
  State<ItemPickerSheet> createState() => _ItemPickerSheetState();
}

class _ItemPickerSheetState extends State<ItemPickerSheet> {
  String q = '';
  List<Item> items = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await AppScope.of(context).repo.items(query: q);
    if (!mounted) return;
    setState(() {
      items = r;
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final cur = AppScope.of(context).profile.currencySymbol;
    return DraggableScrollableSheet(
      initialChildSize: 0.8,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      expand: false,
      builder: (context, controller) => Container(
        decoration: BoxDecoration(
          color: p.surf,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(T.rSheet)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(color: p.line, borderRadius: BorderRadius.circular(2)),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text('إضافة صنف', style: ts(19, 600, p.ink)),
                  const SizedBox(height: 12),
                  WSearchField(
                    hint: 'ابحث بالاسم أو الباركود',
                    onChanged: (v) {
                      q = v;
                      _load();
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: loading
                  ? const Center(child: CircularProgressIndicator())
                  : items.isEmpty
                      ? const WEmpty(icon: 'inventory_2', title: 'لا أصناف', body: 'أضف أصنافك أولًا من شاشة الأصناف')
                      : ListView.separated(
                          controller: controller,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          itemCount: items.length,
                          separatorBuilder: (_, __) => const WDivider(),
                          itemBuilder: (_, i) {
                            final it = items[i];
                            return SRow(
                              icon: 'inventory_2',
                              iconKind: it.stockState == 'out'
                                  ? PillKind.bad
                                  : it.stockState == 'low'
                                      ? PillKind.warn
                                      : PillKind.acc,
                              title: it.name,
                              subtitle: 'المخزون: ${iso(qty(it.stock))} ${it.unit}',
                              trailing: Money(it.sellPrice, currency: cur, size: 15),
                              onTap: () => Navigator.of(context).pop(it),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

class CustomerPickerSheet extends StatefulWidget {
  const CustomerPickerSheet({super.key});
  @override
  State<CustomerPickerSheet> createState() => _CustomerPickerSheetState();
}

class _CustomerPickerSheetState extends State<CustomerPickerSheet> {
  String q = '';
  List<Customer> list = [];
  final _name = TextEditingController();
  final _phone = TextEditingController();
  bool adding = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await AppScope.of(context).repo.customers(query: q);
    if (!mounted) return;
    setState(() => list = r);
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final app = AppScope.of(context);
    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      expand: false,
      builder: (context, controller) => Container(
        decoration: BoxDecoration(
          color: p.surf,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(T.rSheet)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(color: p.line, borderRadius: BorderRadius.circular(2)),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text('اختيار العميل', style: ts(19, 600, p.ink)),
                  const SizedBox(height: 12),
                  if (!adding) ...[
                    WSearchField(
                      hint: 'ابحث بالاسم أو آخر أربعة أرقام',
                      onChanged: (v) {
                        q = v;
                        _load();
                      },
                    ),
                    const SizedBox(height: 10),
                    WBtn('عميل جديد',
                        icon: 'person_add', height: 46, onPressed: () => setState(() => adding = true)),
                  ] else ...[
                    TextField(
                      controller: _name,
                      decoration: const InputDecoration(hintText: 'اسم العميل'),
                      style: ts(15, 600, p.ink),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      textDirection: TextDirection.ltr,
                      decoration: const InputDecoration(hintText: 'رقم الهاتف'),
                      style: ts(15, 600, p.ink),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: WBtn('حفظ العميل', height: 46, onPressed: () async {
                            if (_name.text.trim().isEmpty) return;
                            final c = Customer(
                                storeId: app.store.id, name: _name.text.trim(), phone: _phone.text.trim());
                            await app.repo.saveCustomer(c);
                            if (!context.mounted) return;
                            Navigator.of(context).pop(c);
                          }),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: WBtn('إلغاء',
                              primary: false, height: 46, onPressed: () => setState(() => adding = false)),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: list.isEmpty
                  ? const WEmpty(icon: 'person', title: 'لا عملاء بعد', body: 'أضف عميلًا لتتابع أرصدته')
                  : ListView.separated(
                      controller: controller,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      itemCount: list.length + 1,
                      separatorBuilder: (_, __) => const WDivider(),
                      itemBuilder: (_, i) {
                        if (i == list.length) {
                          return SRow(
                            icon: 'person',
                            iconKind: PillKind.ne,
                            title: 'عميل نقدي',
                            subtitle: 'بدون تسجيل',
                            onTap: () => Navigator.of(context)
                                .pop(Customer(storeId: app.store.id, name: 'عميل نقدي')),
                          );
                        }
                        final c = list[i];
                        return SRow(
                          leading: WAvatar(c.name),
                          title: c.name,
                          subtitle: c.phone.isEmpty ? 'بلا رقم' : phoneFmt(c.phone, app.store.country),
                          onTap: () => Navigator.of(context).pop(c),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
