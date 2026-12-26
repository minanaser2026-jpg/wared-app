import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:image/image.dart' as img;

/// بناء أوامر الطابعة الحرارية (ESC/POS) للإيصال.
///
/// بنبعت الإيصال كصورة نقطية (raster) مش نص: الطابعات الحرارية الرخيصة غالبًا
/// مبتوصلش الحروف العربية ببعضها، والصورة بتضمن إن الإيصال يطلع بنفس الشكل
/// المعتمد بالظبط على أي طابعة، عربي من اليمين للشمال وبالخط الصح.
class EscPos {
  EscPos._();

  /// عدد النقاط في السطر: ورق ٥٨ مم = ٣٨٤ نقطة، ورق ٨٠ مم = ٥٧٦ نقطة.
  static const int dots58 = 384;
  static const int dots80 = 576;

  static int dotsFor(int paperMm) => paperMm >= 80 ? dots80 : dots58;

  static const int _esc = 0x1B;
  static const int _gs = 0x1D;

  /// يحوّل صورة الإيصال (PNG) لأوامر ESC/POS جاهزة للإرسال للطابعة.
  static Uint8List fromPng(
    Uint8List png, {
    int paperMm = 80,
    int copies = 1,
    int threshold = 168,
  }) {
    final dots = dotsFor(paperMm);
    final bitmap = bitmapFromPng(png, paperMm: paperMm, threshold: threshold);
    final out = BytesBuilder(copy: false);
    // تهيئة الطابعة
    out.add([_esc, 0x40]);
    for (var c = 0; c < (copies < 1 ? 1 : copies); c++) {
      out.add(_raster(bitmap, dots));
      out.add([_esc, 0x64, 0x04]); // تغذية ٤ سطور قبل القص
    }
    out.add([_gs, 0x56, 0x42, 0x00]); // قص جزئي
    return out.toBytes();
  }

  /// صورة أبيض/أسود بعرض الطابعة بالظبط (النقاط السوداء = 1).
  static Bitmap bitmapFromPng(Uint8List png, {int paperMm = 80, int threshold = 168}) {
    final dots = dotsFor(paperMm);
    final src = img.decodePng(png) ?? img.decodeImage(png);
    if (src == null) throw 'مش قادر أقرا صورة الإيصال';
    var g = img.grayscale(src.clone());
    if (g.width > dots) {
      g = img.copyResize(g, width: dots, interpolation: img.Interpolation.average);
    }
    final w = dots;
    final h = g.height;
    final rows = <Uint8List>[];
    final rowBytes = (w + 7) >> 3;
    for (var y = 0; y < h; y++) {
      final row = Uint8List(rowBytes);
      final offset = (w - g.width) >> 1; // توسيط أفقي لو الصورة أضيق من الورق
      for (var x = 0; x < g.width; x++) {
        final px = g.getPixel(x, y);
        final lum = (px.r * 0.299 + px.g * 0.587 + px.b * 0.114);
        if (lum < threshold) {
          final tx = x + offset;
          row[tx >> 3] |= 0x80 >> (tx & 7);
        }
      }
      rows.add(row);
    }
    return Bitmap(w, h, rows);
  }

  static Uint8List _raster(Bitmap b, int dots) {
    final rowBytes = b.rowBytes;
    final out = BytesBuilder(copy: false);
    // بنقسّم لشرايح أقصى ارتفاعها ٢٥٥ سطر (حد الأمر نفسه)
    const maxBand = 255;
    for (var start = 0; start < b.height; start += maxBand) {
      final count = (start + maxBand > b.height) ? b.height - start : maxBand;
      out.add([
        _gs, 0x76, 0x30, 0x00, // GS v 0 m=0
        rowBytes & 0xFF, (rowBytes >> 8) & 0xFF,
        count & 0xFF, (count >> 8) & 0xFF,
      ]);
      for (var i = 0; i < count; i++) {
        out.add(b.rows[start + i]);
      }
    }
    return out.toBytes();
  }
}

/// صورة نقطية أحادية اللون جاهزة للطابعة.
/// نسخة جاهزة للخلفية: بناء أوامر الطابعة (فك الصورة وتصغيرها وتحويلها لنقط)
/// بياخد وقت، فبنعمله في خيط تاني عشان الشاشة ما تتقطعش.
Future<Uint8List> escposInBackground(Uint8List png, int paperMm) =>
    compute(_escposJob, <String, Object>{'png': png, 'mm': paperMm});

Uint8List _escposJob(Map<String, Object> args) =>
    EscPos.fromPng(args['png'] as Uint8List, paperMm: args['mm'] as int);

class Bitmap {
  final int width;
  final int height;
  final List<Uint8List> rows;
  Bitmap(this.width, this.height, this.rows);
  int get rowBytes => (width + 7) >> 3;
  bool isBlack(int x, int y) => (rows[y][x >> 3] & (0x80 >> (x & 7))) != 0;
}
