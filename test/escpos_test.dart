import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:wared/services/escpos.dart';

/// صورة إيصال تجريبية: خلفية بيضا وخطوط سودا ومساحات بأحجام مختلفة.
Uint8List samplePng({int w = 576, int h = 300}) {
  final im = img.Image(width: w, height: h);
  img.fill(im, color: img.ColorRgb8(255, 255, 255));
  // عنوان عريض
  img.fillRect(im, x1: w ~/ 3, y1: 10, x2: 2 * w ~/ 3, y2: 30, color: img.ColorRgb8(0, 0, 0));
  // سطور نص
  for (var y = 60; y < 200; y += 22) {
    img.fillRect(im, x1: 20, y1: y, x2: w - 20, y2: y + 8, color: img.ColorRgb8(20, 20, 20));
  }
  // رمز مربع في النص
  img.fillRect(im, x1: w ~/ 2 - 40, y1: 220, x2: w ~/ 2 + 40, y2: 290, color: img.ColorRgb8(0, 0, 0));
  return Uint8List.fromList(img.encodePng(im));
}

/// يفك أوامر ESC/POS ويرجّع الصورة اللي الطابعة هتطبعها.
class Decoded {
  final int widthDots;
  final List<Uint8List> rows;
  final int feeds;
  final bool cut;
  final int inits;
  Decoded(this.widthDots, this.rows, this.feeds, this.cut, this.inits);
  bool isBlack(int x, int y) => (rows[y][x >> 3] & (0x80 >> (x & 7))) != 0;
}

Decoded decode(Uint8List bytes) {
  var i = 0;
  var widthDots = 0;
  final rows = <Uint8List>[];
  var feeds = 0;
  var cut = false;
  var inits = 0;
  while (i < bytes.length) {
    if (bytes[i] == 0x1B && bytes[i + 1] == 0x40) {
      inits++;
      i += 2;
    } else if (bytes[i] == 0x1B && bytes[i + 1] == 0x64) {
      feeds += bytes[i + 2];
      i += 3;
    } else if (bytes[i] == 0x1D && bytes[i + 1] == 0x56) {
      cut = true;
      i += 4;
    } else if (bytes[i] == 0x1D && bytes[i + 1] == 0x76 && bytes[i + 2] == 0x30) {
      final xL = bytes[i + 4], xH = bytes[i + 5];
      final yL = bytes[i + 6], yH = bytes[i + 7];
      final rowBytes = xL | (xH << 8);
      final count = yL | (yH << 8);
      widthDots = rowBytes * 8;
      var p = i + 8;
      for (var r = 0; r < count; r++) {
        rows.add(Uint8List.sublistView(bytes, p, p + rowBytes));
        p += rowBytes;
      }
      i = p;
    } else {
      i++;
    }
  }
  return Decoded(widthDots, rows, feeds, cut, inits);
}

void main() {
  test('٨٠ مم: عرض السطر ٥٧٦ نقطة والأوامر مظبوطة', () {
    final png = samplePng();
    final bytes = EscPos.fromPng(png, paperMm: 80);
    final d = decode(bytes);
    expect(d.inits, 1, reason: 'أمر تهيئة واحد');
    expect(d.widthDots, 576);
    expect(d.rows.length, greaterThan(100));
    expect(d.feeds, greaterThan(0));
    expect(d.cut, isTrue);
  });

  test('٥٨ مم: عرض السطر ٣٨٤ نقطة', () {
    final d = decode(EscPos.fromPng(samplePng(), paperMm: 58));
    expect(d.widthDots, 384);
    expect(d.rows.length, greaterThan(100));
  });

  test('الصورة اللي الطابعة هتطبعها هي نفس صورة الإيصال بالظبط', () {
    final png = samplePng();
    final b = EscPos.bitmapFromPng(png, paperMm: 80);
    final d = decode(EscPos.fromPng(png, paperMm: 80));
    expect(d.widthDots, b.width);
    expect(d.rows.length, b.height);
    var diff = 0;
    for (var y = 0; y < b.height; y++) {
      for (var x = 0; x < b.width; x++) {
        if (d.isBlack(x, y) != b.isBlack(x, y)) diff++;
      }
    }
    expect(diff, 0, reason: 'كل نقطة في مكانها');
  });

  test('صورتين في نفس الأمر = نسختين متطابقتين', () {
    final one = decode(EscPos.fromPng(samplePng(), paperMm: 80, copies: 1));
    final two = decode(EscPos.fromPng(samplePng(), paperMm: 80, copies: 2));
    expect(two.rows.length, one.rows.length * 2);
    expect(two.inits, 1, reason: 'التهيئة مرة واحدة بس');
    expect(two.cut, isTrue);
  });

  test('صورة أعرض من الورق بتتصغّر لعرض الطابعة', () {
    final wide = samplePng(w: 1200, h: 200);
    final d = decode(EscPos.fromPng(wide, paperMm: 58));
    expect(d.widthDots, 384);
  });

  test('الأسطر الطويلة بتتقسم شرايح أقصى ٢٥٥ سطر', () {
    final tall = samplePng(w: 576, h: 900);
    final bytes = EscPos.fromPng(tall, paperMm: 80);
    // كل شريحة بتبدأ بـ GS v 0
    var bands = 0;
    for (var i = 0; i + 2 < bytes.length; i++) {
      if (bytes[i] == 0x1D && bytes[i + 1] == 0x76 && bytes[i + 2] == 0x30) bands++;
    }
    expect(bands, greaterThanOrEqualTo(4));
    expect(decode(bytes).rows.length, greaterThanOrEqualTo(800));
  });
}
