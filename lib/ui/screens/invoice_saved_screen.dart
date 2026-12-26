import 'package:flutter/material.dart';
import '../../app.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../shell.dart';
import '../widgets.dart';
import 'invoice_detail_screen.dart';
import 'new_invoice_screen.dart';
import 'receipt_screen.dart';

class InvoiceSavedScreen extends StatefulWidget {
  final int invoiceId;
  const InvoiceSavedScreen({super.key, required this.invoiceId});
  @override
  State<InvoiceSavedScreen> createState() => _InvoiceSavedScreenState();
}

class _InvoiceSavedScreenState extends State<InvoiceSavedScreen> {
  Invoice? inv;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final i = await AppScope.of(context).repo.invoice(widget.invoiceId);
    if (!mounted) return;
    setState(() => inv = i);
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final app = AppScope.of(context);
    final cur = app.profile.currencySymbol;
    final i = inv;
    return Scaffold(
      body: SafeArea(
        child: i == null
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 12, top: 8),
                      child: IconButton(
                        icon: WSym('close', size: 24, color: p.ink),
                        onPressed: () => Navigator.of(context).pushAndRemoveUntil(
                            MaterialPageRoute(builder: (_) => const Shell()), (r) => false),
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      children: [
                        Center(
                          child: Container(
                            width: 92,
                            height: 92,
                            decoration:
                                BoxDecoration(color: p.okSoft, borderRadius: BorderRadius.circular(32)),
                            child: Center(child: WSym('check', size: 46, color: p.ok, weight: 500)),
                          ),
                        ),
                        const SizedBox(height: 22),
                        Center(child: Text('تم حفظ الفاتورة', style: ts(26, 700, p.ink, spacing: -0.6))),
                        const SizedBox(height: 8),
                        Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('رقم الفاتورة ${iso(i.number)} · ', style: ts(13.5, 500, p.ink2)),
                              Money(i.total, currency: cur, size: 13.5, weight: 600, color: p.ink2),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Center(
                          child: Text('محفوظة على هذا الجهاز · ${arTime(i.issuedAt)}',
                              style: ts(12.5, 600, p.ok)),
                        ),
                        const SizedBox(height: 24),
                        WCard(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                          child: Column(
                            children: [
                              SRow(
                                icon: 'receipt',
                                title: 'الإيصال الحراري',
                                subtitle: 'حراري 80 مم · نسخة المستهلك',
                                showChevron: true,
                                onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute(builder: (_) => ReceiptScreen(invoiceId: i.id))),
                              ),
                              const WDivider(),
                              SRow(
                                icon: 'description',
                                title: 'عرض الفاتورة',
                                subtitle: 'نسخة كاملة بالبيانات القانونية',
                                showChevron: true,
                                onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute(builder: (_) => InvoiceDetailScreen(id: i.id))),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  BottomBar(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        WBtn('فاتورة جديدة', icon: 'add', onPressed: () async {
                          await Navigator.of(context).pushReplacement(
                              MaterialPageRoute(builder: (_) => const NewInvoiceScreen()));
                        }),
                        const SizedBox(height: 10),
                        WBtn('العودة إلى الرئيسية',
                            key: const Key('btn_back_home'),
                            primary: false, onPressed: () {
                          Navigator.of(context).pushAndRemoveUntil(
                              MaterialPageRoute(builder: (_) => const Shell()), (r) => false);
                        }),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
