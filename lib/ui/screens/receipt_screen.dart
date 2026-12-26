import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import '../../app.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';

class ReceiptScreen extends StatefulWidget {
  final int invoiceId;
  const ReceiptScreen({super.key, required this.invoiceId});
  @override
  State<ReceiptScreen> createState() => _ReceiptScreenState();
}

class _ReceiptScreenState extends State<ReceiptScreen> {
  Invoice? inv;
  List<InvoiceLine> lines = [];
  final GlobalKey _paperKey = GlobalKey();
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = AppScope.of(context).repo;
    final i = await r.invoice(widget.invoiceId);
    final l = await r.lines(widget.invoiceId);
    if (!mounted) return;
    setState(() {
      inv = i;
      lines = l;
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final store = app.store;
    final prof = app.profile;
    final i = inv;
    const paper = Color(0xFFFFFFFF);
    const inkColor = Color(0xFF0B1220);
    const dim = Color(0xFF5B6577);

    return Scaffold(
      backgroundColor: Pal.of(context).bg,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(72),
        child: SafeArea(
          child: WHeader(
            title: 'الإيصال',
            subtitle: 'حراري 80 مم · نسخة المستهلك',
            actions: const [],
          ),
        ),
      ),
      body: i == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 30),
              children: [
                RepaintBoundary(
                  key: _paperKey,
                  child: Container(
                  decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(20)),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(store.name.isEmpty ? 'محلي' : store.name,
                          style: ts(16, 700, inkColor), textAlign: TextAlign.center),
                      if (store.address.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(store.address, style: ts(11.5, 500, dim), textAlign: TextAlign.center),
                      ],
                      if (store.phone.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(iso(phoneFmt(store.phone, store.country)), style: ts(11.5, 500, dim)),
                      ],
                      if (store.vatNumber.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text('الرقم الضريبي ${iso(vatFmt(store.vatNumber, store.country))}',
                            style: ts(11.5, 500, dim)),
                      ],
                      const SizedBox(height: 12),
                      _dotted(dim),
                      const SizedBox(height: 10),
                      _kv('نوع المستند', prof.receiptTitle, inkColor, dim),
                      _kv('الرقم المسلسل', iso(i.number), inkColor, dim),
                      _kv('تاريخ الإصدار', arDateTime(i.issuedAt), inkColor, dim),
                      _kv('المشتري', i.customerName, inkColor, dim),
                      const SizedBox(height: 10),
                      _dotted(dim),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(flex: 5, child: Text('الصنف', style: ts(11, 600, dim))),
                          Expanded(
                              flex: 2,
                              child: Text('الكمية', style: ts(11, 600, dim), textAlign: TextAlign.center)),
                          Expanded(
                              flex: 3,
                              child: Text('القيمة', style: ts(11, 600, dim), textAlign: TextAlign.left)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      _dotted(dim),
                      for (final l in lines)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: [
                              Expanded(flex: 5, child: Text(l.name, style: ts(11.5, 500, inkColor))),
                              Expanded(
                                  flex: 2,
                                  child: Text(iso(qty(l.qty)),
                                      style: ts(11.5, 500, inkColor), textAlign: TextAlign.center)),
                              Expanded(
                                  flex: 3,
                                  child: Text(iso(moneyMinor(l.lineTotal)),
                                      style: ts(11.5, 500, inkColor),
                                      textAlign: TextAlign.left,
                                      textDirection: TextDirection.ltr)),
                            ],
                          ),
                        ),
                      const SizedBox(height: 6),
                      _dotted(dim),
                      const SizedBox(height: 8),
                      _kv('قبل الضريبة', iso(moneyMinor(i.subtotal)), inkColor, dim),
                      _kv(prof.taxShortFor(i.taxRate), iso(moneyMinor(i.tax)), inkColor, dim),
                      const SizedBox(height: 6),
                      Container(height: 1.4, color: inkColor),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Text(prof.totalLabel, style: ts(18, 700, inkColor)),
                          const Spacer(),
                          Row(
                            textDirection: TextDirection.ltr,
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(prof.currencySymbol, style: ts(13, 700, inkColor)),
                              const SizedBox(width: 5),
                              Text(iso(moneyMinor(i.total)), style: ts(18, 700, inkColor)),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text('طريقة الدفع', style: ts(11.5, 500, dim)),
                          const Spacer(),
                          Text(
                              i.paymentMethod == 'cash'
                                  ? 'نقدي'
                                  : i.paymentMethod == 'card'
                                      ? 'بطاقة'
                                      : 'آجل',
                              style: ts(11.5, 600, inkColor)),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (i.qr.isNotEmpty)
                        QrImageView(data: i.qr, size: 74, backgroundColor: paper, padding: EdgeInsets.zero),
                      const SizedBox(height: 8),
                      Text('امسح الرمز للتحقق من الإيصال',
                          style: ts(10.5, 500, const Color(0xFF8B94A6))),
                      const SizedBox(height: 10),
                      Text('شكرًا لتعاملكم معنا', style: ts(10, 500, const Color(0xFF8B94A6))),
                    ],
                  ),
                ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: WBtn(
                        _exporting ? 'جارٍ التحضير…' : 'مشاركة الإيصال',
                        icon: 'share',
                        key: const Key('btn_share_pdf'),
                        onPressed: _exporting ? null : () => _export(share: true),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: WBtn(
                        'حفظ نسخة',
                        primary: false,
                        icon: 'download',
                        key: const Key('btn_save_pdf'),
                        onPressed: _exporting ? null : () => _export(share: false),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const WNote(
                  icon: 'print',
                  text: 'الطباعة الحرارية تُضاف مع شاشة إقران الطابعة (مرحلة لاحقة). الإيصال الآن يُعرض كاملًا ورمزه جاهز.',
                ),
              ],
            ),
    );
  }

  /// ياخد صورة الإيصال من الشاشة نفسها (RepaintBoundary) ويحطها في PDF بمقاس ورق
  /// ٨٠ مم. الطريقة دي بتضمن إن العربي يطلع صح بنفس شكل الشاشة بالظبط.
  Future<Uint8List?> _paperPng() async {
    final ctx = _paperKey.currentContext;
    if (ctx == null) return null;
    final boundary = ctx.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 3);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data?.buffer.asUint8List();
  }

  Future<File?> _buildPdf() async {
    final png = await _paperPng();
    if (png == null) return null;
    final i = inv!;
    final doc = pw.Document();
    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat.roll80,
      margin: pw.EdgeInsets.zero,
      build: (_) => pw.Image(pw.MemoryImage(png), fit: pw.BoxFit.contain),
    ));
    final bytes = await doc.save();
    final dir = await getTemporaryDirectory();
    final name = 'wared-receipt-${i.number}.pdf';
    final f = File('${dir.path}/$name');
    await f.writeAsBytes(bytes, flush: true);
    return f;
  }

  Future<void> _export({required bool share}) async {
    setState(() => _exporting = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final f = await _buildPdf();
      if (f == null) throw 'تعذّر تحضير الإيصال';
      if (share) {
        await Share.shareXFiles([XFile(f.path, mimeType: 'application/pdf')],
            subject: 'إيصال ${inv!.number}', text: 'إيصال ${inv!.number} من ${AppScope.of(context).store.name}');
      } else {
        final dir = await getApplicationDocumentsDirectory();
        final saved = await f.copy('${dir.path}/wared-receipt-${inv!.number}.pdf');
        messenger.showSnackBar(SnackBar(content: Text('اتحفظ: ${saved.path}')));
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('مش قادر أحفظ نسخة الإيصال · $e')));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Widget _dotted(Color c) => LayoutBuilder(
        builder: (context, cons) {
          final count = (cons.maxWidth / 6).floor();
          return Row(
            children: List.generate(
                count, (_) => Expanded(child: Container(height: 1, color: c.withValues(alpha: 0.25)))),
          );
        },
      );

  Widget _kv(String k, String v, Color ink, Color dim) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Text(k, style: ts(11.5, 500, dim)),
            const Spacer(),
            Text(v, style: ts(11.5, 600, ink)),
          ],
        ),
      );
}
