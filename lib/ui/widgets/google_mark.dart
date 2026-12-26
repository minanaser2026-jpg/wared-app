import 'package:flutter/material.dart';

/// علامة «جوجل» الرسمية (أربع قطع ملوّنة) — مسارات الـSVG الرسمي بمقاس 48×48،
/// مرسومة بـPath عشان تطلع حادّة على أي مقاس من غير أي ملف صورة.
class GoogleMark extends StatelessWidget {
  final double size;
  const GoogleMark({super.key, this.size = 20});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GooglePainter()),
    );
  }
}

class _GooglePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 48.0;
    canvas.save();
    canvas.scale(k, k);
    final paint = Paint()..isAntiAlias = true;
    for (final e in [
      (_red, const Color(0xFFEA4335)),
      (_blue, const Color(0xFF4285F4)),
      (_yellow, const Color(0xFFFBBC05)),
      (_green, const Color(0xFF34A853)),
    ]) {
      paint.color = e.$2;
      canvas.drawPath(e.$1, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

final Path _red = Path()
  ..moveTo(24.000, 9.500)
  ..cubicTo(27.540, 9.500, 30.710, 10.720, 33.210, 13.100)
  ..lineTo(40.060, 6.250)
  ..cubicTo(35.900, 2.380, 30.470, 0.000, 24.000, 0.000)
  ..cubicTo(14.620, 0.000, 6.510, 5.380, 2.560, 13.220)
  ..lineTo(10.540, 19.410)
  ..cubicTo(12.430, 13.720, 17.740, 9.500, 24.000, 9.500)
  ..close();

final Path _blue = Path()
  ..moveTo(46.980, 24.550)
  ..cubicTo(46.980, 22.980, 46.830, 21.460, 46.600, 20.000)
  ..lineTo(24.000, 20.000)
  ..lineTo(24.000, 29.020)
  ..lineTo(36.940, 29.020)
  ..cubicTo(36.360, 31.980, 34.680, 34.500, 32.160, 36.200)
  ..lineTo(39.890, 42.200)
  ..cubicTo(44.400, 38.020, 46.980, 31.840, 46.980, 24.550)
  ..close();

final Path _yellow = Path()
  ..moveTo(10.530, 28.590)
  ..cubicTo(10.050, 27.140, 9.770, 25.600, 9.770, 24.000)
  ..cubicTo(9.770, 22.400, 10.040, 20.860, 10.530, 19.410)
  ..lineTo(2.550, 13.220)
  ..cubicTo(0.920, 16.460, 0.000, 20.120, 0.000, 24.000)
  ..cubicTo(0.000, 27.880, 0.920, 31.540, 2.560, 34.780)
  ..lineTo(10.530, 28.590)
  ..close();

final Path _green = Path()
  ..moveTo(24.000, 48.000)
  ..cubicTo(30.480, 48.000, 35.930, 45.870, 39.890, 42.190)
  ..lineTo(32.160, 36.190)
  ..cubicTo(30.010, 37.640, 27.240, 38.490, 24.000, 38.490)
  ..cubicTo(17.740, 38.490, 12.430, 34.270, 10.530, 28.580)
  ..lineTo(2.550, 34.770)
  ..cubicTo(6.510, 42.620, 14.620, 48.000, 24.000, 48.000)
  ..close();
