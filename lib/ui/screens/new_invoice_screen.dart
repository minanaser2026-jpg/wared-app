import 'dart:async';
import 'package:flutter/material.dart';
import '../../app.dart';
import '../../core/format.dart';
import '../../core/tax.dart';
import '../../data/models.dart';
import '../../data/permissions.dart';
import '../../data/repo.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';
import 'new_item_screen.dart';
import 'review_invoice_screen.dart';
import '../../services/system_insets.dart';
import 'scan_screen.dart';
import '../transition/plasma_transition.dart';

class NewInvoiceScreen extends StatefulWidget {
  final Customer? customer;

  /// مسودة محفوظة بنكملها. لو موجودة، الشاشة بتفتح على نفس الأصناف والخصم،
  /// ولما الفاتورة تتسجل المسودة بتتشال.
  final InvoiceDraftRow? draftRow;

  /// لما تبدأ من فاتورة قديمة («نسخ فاتورة») بناخد نفس الأصناف والعميل.
  final List<InvoiceLine>? initialLines;
  const NewInvoiceScreen({super.key, this.customer, this.initialLines, this.draftRow});
  @override
  State<NewInvoiceScreen> createState() => _NewInvoiceScreenState();
}

class _NewInvoiceScreenState extends State<NewInvoiceScreen> {
  final List<InvoiceLine> lines = [];
  Customer? customer;

  /// الخصم على الفاتورة: نسبة أو مبلغ، والمبلغ المحسوب بالقرش.
  String discountType = 'amount'; // amount | percent
  double discountValue = 0;
  int get discountMinor {
    if (discountValue <= 0) return 0;
    final d = discountType == 'percent'
        ? (gross * (discountValue / 100)).round()
        : (discountValue * 100).round();
    return d > gross ? gross : d;
  }

  @override
  void initState() {
    super.initState();
    final d = widget.draftRow;
    if (d != null) {
      // بنكمل مسودة: نفس العميل والأصناف والخصم اللي اتكتبوا قبل كده.
      customer = d.customerId == 0
          ? null
          : Customer(id: d.customerId, name: d.customerName);
      lines.addAll(d.lines);
      discountType = d.discountType;
      discountValue = d.discountValue;
      return;
    }
    customer = widget.customer;
    final init = widget.initialLines;
    if (init != null && init.isNotEmpty) {
      for (final l in init) {
        lines.add(InvoiceLine(
            itemId: l.itemId, name: l.name, qty: l.qty, unitPrice: l.unitPrice, note: l.note));
      }
    }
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

  Future<void> _pickDiscount() async {
    final p = Pal.of(context);
    final cur = AppScope.of(context).profile.currencySymbol;
    final ctrl = TextEditingController(
        text: discountValue <= 0
            ? ''
            : (discountType == 'percent'
                ? (discountValue == discountValue.roundToDouble()
                    ? discountValue.round().toString()
                    : discountValue.toString())
                : discountValue.toStringAsFixed(2)));
    var type = discountType;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: Container(
            padding: EdgeInsets.fromLTRB(20, 18, 20, 18 + SystemInsets.bottomOf(ctx)),
            decoration: BoxDecoration(
              color: p.surf,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(T.rSheet)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('الخصم على الفاتورة', style: ts(18, 700, p.ink)),
                const SizedBox(height: 14),
                Row(
                  children: [
                    for (final e in {'amount': 'مبلغ $cur', 'percent': 'نسبة %'}.entries) ...[
                      Expanded(
                        child: GestureDetector(
                          key: Key('discount_type_${e.key}'),
                          onTap: () => setSheet(() => type = e.key),
                          child: Container(
                            height: 44,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: type == e.key ? p.acc : p.bg,
                              borderRadius: BorderRadius.circular(T.rBtnSm),
                              border: Border.all(
                                  color: type == e.key ? p.acc : T.hair(p.brightness)),
                            ),
                            child: Text(e.value,
                                style: ts(13.5, 600, type == e.key ? p.accInk : p.ink)),
                          ),
                        ),
                      ),
                      if (e.key == 'amount') const SizedBox(width: 10),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('discount_value'),
                  controller: ctrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  textAlign: TextAlign.right,
                  decoration: InputDecoration(
                    hintText: type == 'percent' ? 'مثال: 10' : 'مثال: 5.00',
                    suffixText: type == 'percent' ? '%' : cur,
                  ),
                ),
                const SizedBox(height: 14),
                WBtn('تطبيق الخصم', onPressed: () async {
                  final v = double.tryParse(ctrl.text.trim().replaceAll(',', '.')) ?? 0;
                  final value = v < 0 ? 0.0 : v;
                  // خصم فوق ١٠٪ من موظف من غير الصلاحية: بيتحوّل لطلب موافقة
                  // ويتقفل لحد ما صاحب المحل يقرر — مش بيتنفّذ على طول.
                  if (type == 'percent' && value > 10) {
                    final repo = AppScope.of(context).repo;
                    final perms = await repo.permissionsOf(repo.currentEmployeeId);
                    if (!perms.contains(Perm.discountOver10)) {
                      await repo.requestApproval(
                        kind: 'discount',
                        amount: 0,
                        note: 'خصم ${value.toStringAsFixed(0)}٪ على الفاتورة',
                      );
                      if (!ctx.mounted) return;
                      Navigator.of(ctx).pop();
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('الخصم فوق ١٠٪ محتاج موافقة صاحب المحل — اتبعت طلب.'),
                        ),
                      );
                      return;
                    }
                  }
                  setState(() {
                    discountType = type;
                    discountValue = value;
                  });
                  Navigator.of(ctx).pop();
                }),
                const SizedBox(height: 8),
                WBtn('بدون خصم',
                    primary: false,
                    onPressed: () {
                      setState(() {
                        discountValue = 0;
                      });
                      Navigator.of(ctx).pop();
                    }),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = Pal.of(context);
    final prof = app.profile;
    final cur = prof.currencySymbol;
    final totals = TaxEngine.compute(
        grossMinor: gross - discountMinor,
        rate: prof.vatRate,
        inclusive: app.store.taxInclusive);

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
                  if (discountMinor > 0)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Text('الخصم', style: ts(12, 600, p.ink3)),
                          const SizedBox(width: 6),
                          Text(
                              discountType == 'percent'
                                  ? '${iso(percent(discountValue))}%'
                                  : iso(moneyMinor(discountMinor)),
                              style: ts(12, 700, p.ok)),
                          const Spacer(),
                          Text('- ${iso(moneyMinor(discountMinor))} $cur',
                              style: ts(12, 700, p.ok)),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: () => setState(() {
                              discountValue = 0;
                            }),
                            child: WSym('close', size: 16, color: p.ink3),
                          ),
                        ],
                      ),
                    ),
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
                          const SizedBox(height: 6),
                          GestureDetector(
                            key: const Key('btn_discount'),
                            onTap: _pickDiscount,
                            child: Text(
                                discountMinor > 0 ? 'تعديل الخصم' : '+ إضافة خصم',
                                style: ts(12.5, 700, p.acc)),
                          ),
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
                                PlasmaRoute(
                                  light: true,
                                  builder: (_) => ReviewInvoiceScreen(
                                    draftId: widget.draftRow?.id,
                                    draft: InvoiceDraft(
                                      lines: List.of(lines),
                                      customerId: customer?.id,
                                      customerName: customer?.name ?? 'عميل نقدي',
                                      discount: discountMinor,
                                      discountType: discountType,
                                      discountValue: discountValue,
                                    ),
                                  ),
                                ),
                              );
                              if (id != null && context.mounted) Navigator.of(context).pop(id);
                            }),
                  const SizedBox(height: 10),
                  WBtn(
                    widget.draftRow == null ? 'احفظها وكمّلها بعدين' : 'حدّث المسودة',
                    key: const Key('btn_save_draft'),
                    icon: 'bookmark',
                    primary: false,
                    height: 50,
                    onPressed: lines.isEmpty ? null : _saveDraft,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// بيحفظ الفاتورة كمسودة ويرجع للفواتير، عشان يكملها في وقت تاني.
  Future<void> _saveDraft() async {
    final app = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final d = InvoiceDraft(
      lines: List.of(lines),
      customerId: customer?.id,
      customerName: customer?.name ?? 'عميل نقدي',
      discount: discountMinor,
      discountType: discountType,
      discountValue: discountValue,
    );
    final savedId = await app.repo.saveInvoiceDraft(d, id: widget.draftRow?.id);
    debugPrint('DRAFT> saved id=$savedId lines=${d.lines.length} total=${d.gross}');
    if (!mounted) return;
    messenger.showSnackBar(const SnackBar(
        content: Text('اتحفظت كمسودة — هتلاقيها فوق في قايمة الفواتير')));
    Navigator.of(context).pop();
  }

  /// تعديل سطر: الكمية والسعر. أي تطبيق فواتير بيسمح بتعديل سعر السطر.
  /// تعديل سطر: الكمية والسعر والملاحظة.
  ///
  /// الحقول بقت جوه شيت Stateful بيملك الـcontrollers بتاعته: قبل كده كانت
  /// بتتعمل في الشاشة وتتقفل (dispose) بمجرد ما الشيت يقفل، والحقل لسه بيتشال
  /// بحركة الإغلاق، فكان بيطلع خطأ إطار أحمر (_dependents.isEmpty).
  Future<void> _editLine(int i) async {
    final l = lines[i];
    final r = await showModalBottomSheet<({double qty, int price, String note})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _LineEditSheet(line: l),
    );
    if (r == null || !mounted) return;
    setState(() {
      if (r.qty > 0) l.qty = r.qty;
      if (r.price >= 0) l.unitPrice = r.price;
      l.note = r.note;
    });
  }

  Widget _lineRow(int i) {
    final p = Pal.of(context);
    final l = lines[i];
    return InkWell(
      onTap: () => _editLine(i),
      child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.name, style: ts(14.5, 600, p.ink), maxLines: 1, overflow: TextOverflow.ellipsis),
                if (l.note.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(l.note, style: ts(12, 500, p.ink3), maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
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
    // «عميل نقدي» بيرجع بمعرّف صفر — يبقى الفاتورة بدون عميل مسجّل، مش مربوطة برقم صفر.
    setState(() => customer = c.id == 0 ? null : c);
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
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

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

  /// صنف جديد من غير ما تسيب الفاتورة: بنفتح شاشة الصنف، وأول ما ترجع
  /// الشيت بيعيد التحميل فالصنف الجديد يبان ويتضاف للفاتورة على طول.
  Future<void> _createItem() async {
    await Navigator.of(context).push(PlasmaRoute(builder: (_) => const NewItemScreen()));
    if (!mounted) return;
    setState(() => loading = true);
    await _load();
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
        // الكيبورد كان بيغطي نتائج البحث، فالمستخدم ما كانش بيشوف الاقتراحات
        // إلا بعد ما يقفل الكيبورد (اللي هو «الإرسال»). دلوقتي الشيت بيقصر
        // فوق الكيبورد والنتايج بتظهر وهو بيكتب.
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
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
                    onScan: () async {
                      final code = await scanBarcode(context, title: 'امسح باركود الصنف');
                      if (code == null) return null;
                      // لو الباركود لصنف موجود، بنضيفه على طول ونقفل الشيت.
                      final it = await AppScope.of(context).repo.itemByBarcode(code);
                      if (!context.mounted) return null;
                      if (it != null) {
                        Navigator.of(context).pop(it);
                        return null;
                      }
                      // مفيش صنف بالباركود ده: بنكتبه في البحث عشان المستخدم يشوف
                      // إن مفيش حاجة بيه ويعمل صنف جديد.
                      return code;
                    },
                    onChanged: (v) {
                      q = v;
                      // اقتراحات فورية أثناء الكتابة (مهلة قصيرة بس عشان ما نضربش
                      // قاعدة البيانات مع كل حرف).
                      _debounce?.cancel();
                      _debounce = Timer(const Duration(milliseconds: 180), () {
                        if (mounted) _load();
                      });
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: loading
                  ? const Center(child: CircularProgressIndicator())
                  : items.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const WEmpty(icon: 'inventory', title: 'لا أصناف',
                                  body: 'أضف صنفك الأول من هنا، وهتلاقيه في الشيت على طول'),
                              const SizedBox(height: 16),
                              WBtn('صنف جديد', key: const Key('btn_new_item_in_sheet'), icon: 'add',
                                  onPressed: _createItem),
                            ],
                          ),
                        )
                      : ListView.separated(
                          controller: controller,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          itemCount: items.length,
                          separatorBuilder: (_, __) => const WDivider(),
                          itemBuilder: (_, i) {
                            final it = items[i];
                            return SRow(
                              icon: 'inventory',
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
                            // المعرّف الجديد هو اللي بيرجع للفاتورة. قبل كده كان بيرجع بكائن
                            // معرّفه صفر، فالفاتورة تتسجل على عميل مش موجود والرصيد يفضل صفر.
                            final newId = await app.repo.saveCustomer(c);
                            if (!context.mounted) return;
                            Navigator.of(context).pop(
                                Customer(id: newId, storeId: app.store.id, name: c.name, phone: c.phone));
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

/// شيت تعديل السطر: الكمية والسعر والملاحظة، وبيملك حقوله بنفسه.
class _LineEditSheet extends StatefulWidget {
  final InvoiceLine line;
  const _LineEditSheet({required this.line});
  @override
  State<_LineEditSheet> createState() => _LineEditSheetState();
}

class _LineEditSheetState extends State<_LineEditSheet> {
  late final TextEditingController qc;
  late final TextEditingController pc;
  late final TextEditingController nc;

  @override
  void initState() {
    super.initState();
    qc = TextEditingController(text: qty(widget.line.qty));
    pc = TextEditingController(text: moneyMinor(widget.line.unitPrice));
    nc = TextEditingController(text: widget.line.note);
  }

  @override
  void dispose() {
    qc.dispose();
    pc.dispose();
    nc.dispose();
    super.dispose();
  }

  void _save() {
    final nq = double.tryParse(qc.text.trim().replaceAll(',', '.'));
    final np = double.tryParse(pc.text.trim().replaceAll(',', '.'));
    Navigator.of(context).pop((
      qty: nq == null || nq <= 0 ? widget.line.qty : nq,
      price: np == null || np < 0 ? widget.line.unitPrice : (np * 100).round(),
      note: nc.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        padding: EdgeInsets.fromLTRB(20, 18, 20, 18 + SystemInsets.bottomOf(context)),
        decoration: BoxDecoration(
          color: p.surf,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(T.rSheet)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.line.name, style: ts(17, 700, p.ink)),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('line_qty'),
                    controller: qc,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'الكمية'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    key: const Key('line_price'),
                    controller: pc,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'سعر الوحدة'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('line_note'),
              controller: nc,
              maxLength: 60,
              decoration: const InputDecoration(
                  labelText: 'ملاحظة على السطر (اختياري)',
                  hintText: 'مثال: بدون سكر — وزن ٢ كيلو',
                  counterText: ''),
            ),
            const SizedBox(height: 8),
            WBtn('حفظ', onPressed: _save),
          ],
        ),
      ),
    );
  }
}
