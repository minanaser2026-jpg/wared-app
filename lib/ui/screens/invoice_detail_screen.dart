import 'package:flutter/material.dart';
import '../../app.dart';
import '../widgets/owner_pin.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';
import 'new_invoice_screen.dart';
import 'receipt_screen.dart';

class InvoiceDetailScreen extends StatefulWidget {
  final int id;
  const InvoiceDetailScreen({super.key, required this.id});
  @override
  State<InvoiceDetailScreen> createState() => _InvoiceDetailScreenState();
}

class _InvoiceDetailScreenState extends State<InvoiceDetailScreen> {
  Invoice? inv;
  List<InvoiceLine> lines = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = AppScope.of(context).repo;
    final i = await r.invoice(widget.id);
    final l = await r.lines(widget.id);
    if (!mounted) return;
    setState(() {
      inv = i;
      lines = l;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final app = AppScope.of(context);
    final cur = app.profile.currencySymbol;
    final prof = app.profile;
    final i = inv;
    if (i == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    final statusPill = i.status == 'returned'
        ? const WPill('مرتجعة', kind: PillKind.bad)
        : i.status == 'due'
            ? const WPill('آجلة', kind: PillKind.warn)
            : const WPill('مدفوعة', kind: PillKind.ok);
    final methodLabel =
        i.paymentMethod == 'cash' ? 'نقدي' : i.paymentMethod == 'card' ? 'بطاقة' : 'آجل';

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
                    title: 'فاتورة ${i.number}',
                    subtitle: arDateTime(i.issuedAt),
                    actions: [
                      WIconBtn('receipt',
                          onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => ReceiptScreen(invoiceId: i.id)))),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                        children: [statusPill, const SizedBox(width: 8), WPill(methodLabel, kind: PillKind.ne)]),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: WCard(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
                      child: SRow(
                        leading: WAvatar(i.customerName),
                        title: i.customerName,
                        subtitle: i.customerId == null ? 'بدون تسجيل' : 'عميل مسجّل',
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
                          for (var k = 0; k < lines.length; k++) ...[
                            if (k > 0) const WDivider(),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(lines[k].name, style: ts(14.5, 600, p.ink)),
                                        const SizedBox(height: 4),
                                        Text(iso('${moneyMinor(lines[k].unitPrice)} × ${qty(lines[k].qty)}'),
                                            style: ts(12.5, 500, p.ink2),
                                            textDirection: TextDirection.ltr),
                                      ],
                                    ),
                                  ),
                                  Money(lines[k].lineTotal, currency: cur, size: 15),
                                ],
                              ),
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
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                      child: Column(
                        children: [
                          if (i.status == 'returned') ...[
                            Text(
                                'أُرجعت كاملة${i.returnedAt == null ? '' : ' في ${arDate(i.returnedAt!)}'}',
                                style: ts(12.5, 600, p.bad)),
                            const SizedBox(height: 12),
                          ],
                          Row(
                            children: [
                              Text('الإجمالي قبل الضريبة', style: ts(13, 500, p.ink2)),
                              const Spacer(),
                              Money(i.subtotal, currency: cur, size: 14),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Text(prof.taxLabelFor(i.taxRate), style: ts(13, 500, p.ink2)),
                              const Spacer(),
                              Money(i.tax, currency: cur, size: 14),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Container(height: 1, color: p.line),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Text('الإجمالي', style: ts(17, 700, p.ink)),
                              const Spacer(),
                              Money(i.total, currency: cur, size: 17, weight: 700),
                            ],
                          ),
                          if (i.status == 'due') ...[
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Text('المدفوع', style: ts(13, 500, p.ink2)),
                                const Spacer(),
                                Money(i.paid, currency: cur, size: 14),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // تلات أزرار في صف واحد: على شاشة ضيقة (360dp) النص كان بيتقص
            // («الإيصا…»)، فقلّلنا الهامش الداخلي وحجم الأيقونة والأزرار بقت
            // أعرض شوية للزرار الأساسي، والصف بيقعد فوق شريط النظام بالهامش الكامل.
            BottomBar(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: WBtn('إرجاع',
                        primary: false,
                        height: 52,
                        pad: 10,
                        onPressed: i.status == 'returned' ? null : () => _return(i)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: WBtn('نسخ',
                        primary: false,
                        height: 52,
                        pad: 10,
                        icon: 'content_copy',
                        onPressed: () => _duplicate(lines)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 14 ~/ 10,
                    child: WBtn('الإيصال',
                        height: 52,
                        pad: 10,
                        icon: 'receipt',
                        onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => ReceiptScreen(invoiceId: i.id)))),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// نسخ فاتورة قديمة: نفس الأصناف والكميات والأسعار في فاتورة جديدة.
  void _duplicate(List<InvoiceLine> lines) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => NewInvoiceScreen(initialLines: lines),
    ));
  }

  Future<void> _return(Invoice i) async {
    final app = AppScope.of(context);
    // الإرجاع مش مسموح للموظف ده: بيتطلب كود صاحب المحل في اللحظة.
    if (!app.canReturn) {
      final ok = await askOwnerPin(context,
          reason: 'إرجاع الفواتير مش من صلاحيات الجلسة دي. صاحب المحل يأكد بكوده.');
      if (!ok) return;
    }
    final reason = TextEditingController();
    final p = Pal.of(context);
    final ok = await showDialog<bool>(
      useSafeArea: true,
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surf,
        title: Text('إرجاع الفاتورة ${i.number}', style: ts(17, 700, p.ink)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('يعود المخزون كما كان وتُسجّل الفاتورة مرتجعة.', style: ts(13, 500, p.ink2)),
            const SizedBox(height: 12),
            TextField(
              controller: reason,
              decoration: const InputDecoration(hintText: 'سبب الإرجاع'),
              style: ts(14, 600, p.ink),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('تأكيد الإرجاع')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await AppScope.of(context).repo.returnInvoice(i.id, reason: reason.text.trim());
    _load();
  }
}
