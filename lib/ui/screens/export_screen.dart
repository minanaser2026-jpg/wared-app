import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../app.dart';
import '../../core/export_tables.dart';
import '../../core/format.dart';
import '../../core/xlsx_writer.dart';
import '../../services/exports.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';

/// تصدير البيانات: ملف Excel حقيقي أو PDF، بيتحفظ في مجلد التنزيلات.
class ExportScreen extends StatefulWidget {
  const ExportScreen({super.key});

  @override
  State<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends State<ExportScreen> {
  final GlobalKey _pageKey = GlobalKey();

  /// الصفحة اللي بتترسم دلوقتي للتصدير (مخفية بره الشاشة).
  ExportTable? _rendering;
  int _pageNo = 1;
  int _pageCount = 1;
  bool busy = false;
  String? lastSaved;

  /// عدد الصفوف في صفحة PDF — بيدخل في مقاس A4 بخط مقروء.
  static const _rowsPerPage = 22;

  Future<ExportTable> _build(String kind) async {
    final app = AppScope.of(context);
    final r = app.repo;
    final now = DateTime.now();
    final from = DateTime(now.year, now.month, 1);
    final to = DateTime(now.year, now.month + 1, 1);
    switch (kind) {
      case 'customers':
        return customersTable(r);
      case 'suppliers':
        return suppliersTable(r);
      case 'stock':
        return stockTable(r);
      case 'profit':
        return profitTable(r, from, to);
      default:
        return invoicesTable(r, from, to);
    }
  }

  Future<void> _run(String kind, String format) async {
    if (busy) return;
    setState(() {
      busy = true;
      lastSaved = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      final table = await _build(kind);
      final now = DateTime.now();
      final name = exportFileName(kind, now, format == 'xlsx' ? 'xlsx' : 'pdf');
      if (format == 'xlsx') {
        final bytes = xlsxBytes(table);
        final where = await Exports.saveToDownloads(
            name: name, mime: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', bytes: bytes);
        setState(() => lastSaved = where);
      } else if (format == 'csv') {
        final where = await Exports.saveToDownloads(
            name: exportFileName(kind, now, 'csv'), mime: 'text/csv', bytes: csvBytes(table));
        setState(() => lastSaved = where);
      } else {
        final bytes = await _pdf(table);
        final where =
            await Exports.saveToDownloads(name: name, mime: 'application/pdf', bytes: bytes);
        setState(() => lastSaved = where);
      }
      messenger.showSnackBar(const SnackBar(content: Text('الملف اتحفظ في مجلد التنزيلات')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('تعذّر التصدير · $e')));
    } finally {
      if (mounted) setState(() { busy = false; _rendering = null; });
    }
  }

  /// بنقسّم الجدول صفحات، وبنرسم كل صفحة على ويدجت مخفي ونصوّره،
  /// وبعدين نحط الصور في PDF. كده العربي بيطلع صح ومظبوط مش حروف مقطّعة.
  Future<Uint8List> _pdf(ExportTable t) async {
    final chunks = <List<List<String>>>[];
    for (var i = 0; i < t.rows.length; i += _rowsPerPage) {
      chunks.add(t.rows.sublist(
          i, (i + _rowsPerPage) > t.rows.length ? t.rows.length : i + _rowsPerPage));
    }
    if (chunks.isEmpty) chunks.add(const []);

    final images = <Uint8List>[];
    for (var i = 0; i < chunks.length; i++) {
      setState(() {
        _pageNo = i + 1;
        _pageCount = chunks.length;
        _rendering = ExportTable(
          title: t.title,
          subtitle: t.subtitle,
          headers: t.headers,
          rows: chunks[i],
          summary: i == chunks.length - 1 ? t.summary : const [],
        );
      });
      await WidgetsBinding.instance.endOfFrame;
      await Future<void>.delayed(const Duration(milliseconds: 80));
      final png = await _capture();
      if (png != null) images.add(png);
    }

    final doc = pw.Document();
    for (final png in images) {
      doc.addPage(pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.all(18),
        build: (_) => pw.Image(pw.MemoryImage(png), fit: pw.BoxFit.contain),
      ));
    }
    final bytes = await doc.save();
    return Uint8List.fromList(bytes);
  }

  Future<Uint8List?> _capture() async {
    final ctx = _pageKey.currentContext;
    if (ctx == null) return null;
    final boundary = ctx.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2.5);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data?.buffer.asUint8List();
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                const WHeader(title: 'تصدير البيانات', subtitle: 'ملفات Excel و PDF بتتحفظ في التنزيلات'),
                if (busy)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20),
                    child: LinearProgressIndicator(minHeight: 2),
                  ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 30),
                    children: [
                      _card('الفواتير', 'كل فواتير الشهر: الأرقام والمدفوع والمتبقي', 'invoices'),
                      _card('العملاء', 'أسماء العملاء وأرقامهم وأرصدتهم', 'customers'),
                      _card('الموردين', 'الموردين وأرصدتهم', 'suppliers'),
                      _card('الأصناف والمخزون', 'الكميات وقيمة المخزون', 'stock'),
                      _card('الأرباح والهامش', 'المبيعات والتكلفة والربح والهامش', 'profit'),
                      if (lastSaved != null) ...[
                        const SizedBox(height: 8),
                        WNote(icon: 'check_circle', text: 'آخر ملف: $lastSaved'),
                      ],
                      const SizedBox(height: 10),
                      WNote(
                        icon: 'info',
                        text: 'ملف Excel بيفتح على الكمبيوتر والموبايل، وملف PDF للطباعة والمشاركة. '
                            'العربي بيطلع مظبوط في الاتنين.',
                      ),
                    ],
                  ),
                ),
              ],
            ),
            // صفحة PDF اللي بتترسم: بره الشاشة عشان المستخدم مايشوفهاش.
            if (_rendering != null)
              Positioned(
                left: -4000,
                top: 0,
                child: RepaintBoundary(
                  key: _pageKey,
                  child: _PdfPage(table: _rendering!, pageNo: _pageNo, pageCount: _pageCount),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _card(String title, String subtitle, String kind) {
    final p = Pal.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: WCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: ts(15.5, 700, p.ink)),
            const SizedBox(height: 4),
            Text(subtitle, style: ts(12.5, 500, p.ink3)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: WBtn('Excel',
                      key: Key('export_${kind}_xlsx'),
                      height: 42,
                      onPressed: busy ? null : () => _run(kind, 'xlsx')),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: WBtn('PDF',
                      key: Key('export_${kind}_pdf'),
                      height: 42,
                      primary: false,
                      onPressed: busy ? null : () => _run(kind, 'pdf')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// صفحة التقرير اللي بتتحول صورة وتحط في PDF — A4 بنسبة ٧٩٤×١١٢٣.
class _PdfPage extends StatelessWidget {
  final ExportTable table;
  final int pageNo;
  final int pageCount;
  const _PdfPage({required this.table, required this.pageNo, required this.pageCount});

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF0B1220);
    const ink3 = Color(0xFF8B94A6);
    const line = Color(0xFFECEEF3);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        width: 794,
        height: 1123,
        color: Colors.white,
        padding: const EdgeInsets.all(40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(table.title,
                style: const TextStyle(
                    fontFamily: 'Rubik', fontSize: 26, fontWeight: FontWeight.w700, color: ink)),
            if (table.subtitle.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(table.subtitle,
                  style: const TextStyle(fontFamily: 'Rubik', fontSize: 13, color: ink3)),
            ],
            const SizedBox(height: 18),
            Container(height: 2, color: ink),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final h in table.headers)
                  Expanded(
                    flex: 3,
                    child: Text(h,
                        style: const TextStyle(
                            fontFamily: 'Rubik',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: ink)),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Container(height: 1, color: line),
            for (final r in table.rows) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: [
                    for (final c in r)
                      Expanded(
                        flex: 3,
                        child: Text(c,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontFamily: 'Rubik', fontSize: 11.5, color: ink)),
                      ),
                  ],
                ),
              ),
              Container(height: 1, color: line),
            ],
            const Spacer(),
            if (table.summary.isNotEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                    color: const Color(0xFFF5F6F8), borderRadius: BorderRadius.circular(12)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final s in table.summary)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(s,
                            style: const TextStyle(
                                fontFamily: 'Rubik',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: ink)),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                Text('صفحة $pageNo من $pageCount',
                    style: const TextStyle(fontFamily: 'Rubik', fontSize: 10.5, color: ink3)),
                const Spacer(),
                Text(isoDate(DateTime.now()),
                    style: const TextStyle(fontFamily: 'Rubik', fontSize: 10.5, color: ink3)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
