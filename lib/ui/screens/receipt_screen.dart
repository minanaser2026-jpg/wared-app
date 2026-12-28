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
import '../../services/exports.dart';
import '../../core/format.dart';
import '../../core/invoice_link.dart';
import '../../main.dart' show kWalkMode;
import '../../services/escpos.dart';
import '../../services/printer.dart';
import '../../data/models.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';
import '../../services/system_insets.dart';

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
  bool _printing = false;
  bool _qrLogged = false;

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

    // رمز الإيصال: لو الفاتورة قديمة ورمزها المتخزن مش لينك، بنولّد لينك صفحة
    // الفاتورة من بيانات الفاتورة نفسها وقت العرض — من غير ما نلمس المتخزن.
    final qrData = i == null
        ? ''
        : (i.qr.startsWith('http')
            ? i.qr
            : InvoiceLink.build(
                storeName: store.name.isEmpty ? 'وارد ون' : store.name,
                invoiceNumber: i.seq.toString(),
                issuedAt: i.issuedAt,
                subtotalMinor: i.subtotal,
                taxMinor: i.tax,
                totalMinor: i.total,
                paidMinor: i.paid,
                status: i.status,
                phone: store.phone,
                address: store.address,
                discountMinor: i.discount,
                currency: prof.currencySymbol,
                items: [
                  for (final l in lines)
                    (name: l.name, qty: l.qty, unitPrice: l.unitPrice, note: l.note),
                ],
              ));
    if (qrData.isNotEmpty && !_qrLogged) {
      _qrLogged = true;
      debugPrint('RECEIPT-QR> ${qrData.replaceAll("\n", " | ")}');
    }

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
              padding: EdgeInsets.fromLTRB(20, 4, 20, 30 + SystemInsets.scrollBottom(context, extra: 24)),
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
                              Expanded(
                                flex: 5,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(l.name, style: ts(11.5, 500, inkColor)),
                                    if (l.note.isNotEmpty)
                                      Text(l.note,
                                          style: ts(10, 500, dim),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis),
                                  ],
                                ),
                              ),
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
                      if (i.discount > 0)
                        _kv('الخصم', '- ${iso(moneyMinor(i.discount))}', inkColor, dim),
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
                      if (qrData.isNotEmpty)
                        QrImageView(data: qrData, size: 96, backgroundColor: paper, padding: EdgeInsets.all(5)),
                      const SizedBox(height: 10),
                      // سطر واحد كبير بدل سطرين صغيرين: على ورق ٥٨ مم الحروف
                      // الصغيرة بتطلع غير مقروءة على الطابعة الحرارية.
                      Text('امسح الرمز لمعرفة تفاصيل الفاتورة',
                          textAlign: TextAlign.center,
                          style: ts(12.5, 600, const Color(0xFF4B5563))),
                    ],
                  ),
                ),
                ),
                const SizedBox(height: 14),
                WBtn(
                  _printing ? 'جارٍ الطباعة…' : 'طباعة الإيصال',
                  icon: 'print',
                  key: const Key('btn_print_thermal'),
                  onPressed: _exporting || _printing ? null : _printThermal,
                ),
                const SizedBox(height: 10),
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
                WBtn(
                  'طباعة عبر النظام (واي فاي)',
                  primary: false,
                  icon: 'cloud_sync',
                  height: 48,
                  key: const Key('btn_print_system'),
                  onPressed: _exporting || _printing ? null : _printSystem,
                ),
                const SizedBox(height: 10),
                const WNote(
                  icon: 'info',
                  text: 'الطباعة على الطابعة الحرارية بالبلوتوث. لو الطابعة على الواي فاي استخدم «طباعة عبر النظام».',
                ),
                // زر الفحص فقط — بيحفظ أوامر الطابعة في ملف عشان نتأكد منها من غير
                // طابعة حقيقية. مش ظاهر في أي نسخة عادية (kWalkMode ثابت وقت البناء).
                if (kWalkMode) ...[
                  const SizedBox(height: 10),
                  WBtn('حفظ أوامر الطابعة (فحص)',
                      primary: false,
                      icon: 'download',
                      height: 44,
                      key: const Key('btn_dump_escpos'),
                      onPressed: _printing ? null : _dumpEscPos),
                ],
              ],
            ),
    );
  }

  /// ياخد صورة الإيصال من الشاشة نفسها (RepaintBoundary) ويحطها في PDF بمقاس ورق
  /// ٨٠ مم. الطريقة دي بتضمن إن العربي يطلع صح بنفس شكل الشاشة بالظبط.
  /// صورة الإيصال بعرض الطابعة بالنقاط بالظبط: بنصوّر الشاشة بنسبة تكبير
  /// تخلي عرض الورق = عرض الطابعة، فالنص يطلع حاد من غير تصغير يضيّع الحروف.
  Future<Uint8List?> _printPng(int paperMm) async {
    final ctx = _paperKey.currentContext;
    final boundary = ctx?.findRenderObject() as RenderRepaintBoundary?;
    final logical = boundary?.size.width ?? 380;
    final dots = EscPos.dotsFor(paperMm).toDouble();
    final pr = (dots / logical).clamp(1.0, 6.0);
    return _paperPng(pixelRatio: pr);
  }

  /// طباعة على الطابعة الحرارية بالبلوتوث (ESC/POS). لو لا توجد طابعة محفوظة،
  /// بيفتح اختيار الطابعة المقترنة بالتليفون.
  Future<void> _printThermal() async {
    final app = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _printing = true);
    try {
      var mac = app.store.printerMac;
      if (mac.isEmpty) {
        final picked = await _pickPrinter();
        if (picked == null) return;
        mac = picked.mac;
        final st = app.store;
        st.printerMac = picked.mac;
        st.printerName = picked.name;
        await app.updateStore(st);
      }
      final png = await _printPng(app.store.paperMm);
      if (png == null) throw 'تعذّر تحضير الإيصال';
      final bytes = await escposInBackground(png, app.store.paperMm);
      final ok = await PrinterService.send(bytes, mac: mac);
      if (!ok) throw 'لا يوجد اتصال بالطابعة';
      messenger.showSnackBar(const SnackBar(content: Text('اتبعث الإيصال للطابعة')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(
          content: Text(e == 'لا يوجد اتصال بالطابعة'
              ? 'لا يوجد اتصال بالطابعة. اتأكد إنها شغالة ومقترنة بتليفونك.'
              : 'تعذّرت طباعة الإيصال · $e')));
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  /// طباعة عبر نظام الجهاز — أي طابعة واي فاي أو شبكة معرّفة على التليفون.
  Future<void> _printSystem() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _printing = true);
    try {
      final f = await _buildPdf();
      if (f == null) throw 'تعذّر تحضير الإيصال';
      final bytes = await f.readAsBytes();
      final ok = await PrinterService.systemPrint(bytes,
          jobName: 'إيصال ${inv!.number}');
      if (!ok) throw 'اتقفلت شاشة الطباعة';
    } catch (e) {
      messenger.showSnackBar(
          SnackBar(content: Text('تعذّر فتح الطباعة · $e')));
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  /// شاشة اختيار الطابعة من الطابعات المقترنة بالتليفون.
  Future<BtPrinter?> _pickPrinter() async {
    final list = await PrinterService.paired();
    if (!mounted) return null;
    if (list.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'لا توجد طابعة مقترنة بهاتفك. اقترن بالطابعة من إعدادات البلوتوث أولًا.')));
      return null;
    }
    return showModalBottomSheet<BtPrinter>(
      context: context,
      builder: (ctx) {
        final p = Pal.of(ctx);
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Text('اختار الطابعة', style: ts(15, 700, p.ink)),
              const SizedBox(height: 6),
              for (final d in list)
                ListTile(
                  key: Key('pick_printer_${d.mac}'),
                  leading: const WSym('print', size: 20),
                  title: Text(d.name, style: ts(13.5, 600, p.ink)),
                  subtitle: Text(d.mac, style: ts(11, 500, p.ink3)),
                  onTap: () => Navigator.of(ctx).pop(d),
                ),
              const SizedBox(height: 10),
            ],
          ),
        );
      },
    );
  }

  /// فحص فقط: بيحفظ أوامر ESC/POS الحقيقية لإيصال حقيقي في ملف، وبيطبع
  /// مقاس الصورة اللي الطابعة هتطبعها.
  Future<void> _dumpEscPos() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final dir = await getApplicationDocumentsDirectory();
      for (final mm in [58, 80]) {
        final png = await _printPng(mm);
        if (png == null) throw 'تعذّر تحضير الإيصال';
        final bytes = await escposInBackground(png, mm);
        final b = EscPos.bitmapFromPng(png, paperMm: mm);
        final f = File('${dir.path}/wared-receipt-${inv!.number}-$mm.escpos');
        await f.writeAsBytes(bytes, flush: true);
        debugPrint('ESCPOS-BYTES MM=$mm BYTES=${bytes.length} DOTS=${b.width} ROWS=${b.height}');
      }
      messenger.showSnackBar(SnackBar(content: Text('اتحفظ في: ${dir.path}')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('تعذّر حفظ أوامر الطابعة · $e')));
    }
  }

  Future<Uint8List?> _paperPng({double pixelRatio = 3}) async {
    final ctx = _paperKey.currentContext;
    if (ctx == null) return null;
    final boundary = ctx.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: pixelRatio);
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
        // في مجلد عام يشوفه من «الملفات» أو واتساب أو الطباعة.
        final bytes = await f.readAsBytes();
        final where = await Exports.saveToDownloads(
          name: 'wared-receipt-${inv!.number}.pdf',
          mime: 'application/pdf',
          bytes: bytes,
        );
        messenger.showSnackBar(SnackBar(content: Text('اتحفظ في: $where')));
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('تعذّر حفظ نسخة الإيصال · $e')));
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
