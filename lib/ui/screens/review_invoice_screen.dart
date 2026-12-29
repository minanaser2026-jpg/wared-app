import 'package:flutter/material.dart';
import '../../app.dart';
import '../../core/format.dart';
import '../../core/tax.dart';
import '../../data/repo.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';
import 'invoice_saved_screen.dart';
import '../../services/system_insets.dart';
import '../transition/plasma_transition.dart';

class ReviewInvoiceScreen extends StatefulWidget {
  final InvoiceDraft draft;

  /// لو الفاتورة دي كانت مسودة محفوظة، بنشيلها أول ما تتسجل — مش لما المستخدم
  /// يرجع، لأن شاشة «تم الحفظ» بتقفل الطريق على الرجوع للشاشة اللي قبلها.
  final int? draftId;
  const ReviewInvoiceScreen({super.key, required this.draft, this.draftId});
  @override
  State<ReviewInvoiceScreen> createState() => _ReviewInvoiceScreenState();
}

class _ReviewInvoiceScreenState extends State<ReviewInvoiceScreen> {
  /// فاتورة العميل: لازم يختار بنفسه مدفوعة الآن ولا آجل — مفيش اختيار مبدئي،
  /// عشان ما تتسجلش فاتورة غير مدفوعة على إنها محصّلة من غير ما يقصد.
  /// الفاتورة النقدية (من غير عميل) بتبدأ «مدفوعة الآن» زي الأول.
  String? method;
  bool saving = false;
  String? error;

  static const methods = {
    'cash': ('مدفوعة الآن', 'payments'),
    'card': ('بطاقة — مدفوعة الآن', 'credit_card'),
    'credit': ('آجل — غير مدفوعة', 'schedule'),
  };

  bool get _isWalkIn =>
      (widget.draft.customerId ?? 0) == 0 || widget.draft.customerName == 'عميل نقدي';

  @override
  void initState() {
    super.initState();
    if (_isWalkIn) method = 'cash';
  }

  bool get _canSave => !saving && method != null;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = Pal.of(context);
    final prof = app.profile;
    final cur = prof.currencySymbol;
    final d = widget.draft;
    final totals = TaxEngine.compute(
        grossMinor: d.gross, rate: prof.vatRate, inclusive: app.store.taxInclusive);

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
                    title: 'مراجعة الفاتورة',
                    subtitle: '${app.profile.invoiceTitle} · ${arDate(DateTime.now())}',
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: WCard(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
                      child: SRow(
                        icon: 'person',
                        title: d.customerName,
                        subtitle: d.customerId == null ? 'بدون تسجيل' : 'عميل مسجّل',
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
                          for (var i = 0; i < d.lines.length; i++) ...[
                            if (i > 0) const WDivider(),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(d.lines[i].name, style: ts(14.5, 600, p.ink)),
                                        const SizedBox(height: 4),
                                        Text(iso('${moneyMinor(d.lines[i].unitPrice)} × ${qty(d.lines[i].qty)}'),
                                            style: ts(12.5, 500, p.ink2),
                                            textDirection: TextDirection.ltr),
                                      ],
                                    ),
                                  ),
                                  Money(d.lines[i].lineTotal, currency: cur, size: 15),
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
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                      child: Column(
                        children: [
                          const SizedBox(height: 10),
                          if (widget.draft.discount > 0) ...[
                            _calcRow('الخصم', -widget.draft.discount, cur),
                            const SizedBox(height: 10),
                          ],
                          _calcRow('الإجمالي قبل الضريبة', totals.subtotalMinor, cur),
                          const SizedBox(height: 10),
                          _calcRow(prof.vatLabel, totals.taxMinor, cur),
                          const SizedBox(height: 12),
                          Container(height: 1, color: p.line),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Text('الإجمالي', style: ts(17, 700, p.ink)),
                              const Spacer(),
                              Money(totals.totalMinor, currency: cur, size: 17, weight: 700),
                            ],
                          ),
                          const SizedBox(height: 14),
                          const WDivider(),
                          SRow(
                            icon: method == null ? 'help' : methods[method]!.$2,
                            iconKind: PillKind.ne,
                            title: 'طريقة الدفع',
                            subtitle: method == null ? 'اختر: مدفوعة الآن أم آجل' : methods[method]!.$1,
                            showChevron: true,
                            onTap: _pickMethod,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Text(error!, style: ts(12, 600, p.bad)),
                    ),
                ],
              ),
            ),
            BottomBar(
              child: Row(
                children: [
                  Expanded(
                    child: WBtn(
                        saving
                            ? 'جارٍ الحفظ…'
                            : (method == null ? 'اختر طريقة الدفع أولًا' : 'حفظ الفاتورة'),
                        key: const Key('btn_save_invoice'),
                        onPressed: _canSave ? _save : null),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _calcRow(String label, int amount, String cur) {
    final p = Pal.of(context);
    return Row(
      children: [
        Text(label, style: ts(13, 500, p.ink2)),
        const Spacer(),
        Money(amount, currency: cur, size: 14, weight: 600, color: p.ink),
      ],
    );
  }

  void _pickMethod() {
    final p = Pal.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + SystemInsets.bottomOf(context)),
        decoration: BoxDecoration(
          color: p.surf,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(T.rSheet)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('طريقة الدفع', style: ts(19, 600, p.ink)),
            const SizedBox(height: 8),
            for (final e in methods.entries)
              SRow(
                icon: e.value.$2,
                title: e.value.$1,
                trailing: method == e.key ? WSym('check', size: 22, color: p.ok) : null,
                onTap: () {
                  setState(() => method = e.key);
                  Navigator.of(context).pop();
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (method == null) {
      setState(() => error = 'اختر طريقة الدفع: مدفوعة الآن أم آجل.');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final app = AppScope.of(context);
      final inv = await app.repo.createInvoice(InvoiceDraft(
        lines: widget.draft.lines,
        customerId: widget.draft.customerId,
        customerName: widget.draft.customerName,
        paymentMethod: method!,
        // الخصم لازم يفضل مع الفاتورة لما تتحفظ (كان بيضيع هنا)
        discount: widget.draft.discount,
        discountType: widget.draft.discountType,
        discountValue: widget.draft.discountValue,
      ));
      final did = widget.draftId;
      if (did != null) await app.repo.deleteInvoiceDraft(did);
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
          PlasmaRoute(light: true, builder: (_) => InvoiceSavedScreen(invoiceId: inv.id)));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        saving = false;
        error = 'لم تُحفظ الفاتورة · $e';
      });
    }
  }
}
