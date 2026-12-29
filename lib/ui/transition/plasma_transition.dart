import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// انتقال الشاشات الموحّد: بلازما ناعمة + صعود المحتوى.
///
/// مفتاح واحد بس لإيقاف الانتقال بالكامل لو عمل مشكلة على جهاز قديم:
/// غيّر [kPlasmaTransitions] لـ false، وبترجع الشاشات تفتح زي الأول
/// من غير أي تعديل تاني في أي ملف.
const bool kPlasmaTransitions = true;

/// مدد الانتقال. قصيرة عن قصد: ده تنقّل بين شاشات مش عرض.
const Duration kPlasmaForward = Duration(milliseconds: 420);
const Duration kPlasmaReverse = Duration(milliseconds: 300);

/// مسار بيستخدم نفس سلوك MaterialPageRoute بالحرف، والفرق الوحيد إن
/// مدة الانتقال بقت من هنا بدل ٣٠٠ مللي الثابتة.
class PlasmaRoute<T> extends MaterialPageRoute<T> {
  PlasmaRoute({
    required super.builder,
    super.settings,
    super.fullscreenDialog,
    super.maintainState,
  });

  @override
  Duration get transitionDuration => kPlasmaForward;

  @override
  Duration get reverseTransitionDuration => kPlasmaReverse;
}

/// الانتقال نفسه، مسجّل مرة واحدة في الثيم فبيشتغل على كل المسارات.
class PlasmaPageTransitionsBuilder extends PageTransitionsBuilder {
  const PlasmaPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (!kPlasmaTransitions) return child;
    return _PlasmaTransition(
      enter: animation,
      exit: secondaryAnimation,
      child: child,
    );
  }
}

class _PlasmaTransition extends StatelessWidget {
  const _PlasmaTransition({
    required this.enter,
    required this.exit,
    required this.child,
  });

  final Animation<double> enter;
  final Animation<double> exit;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([enter, exit]),
      child: child,
      builder: (context, built) {
        final e = Curves.easeOutCubic.transform(enter.value.clamp(0.0, 1.0));
        final x = Curves.easeInCubic.transform(exit.value.clamp(0.0, 1.0));

        // الشاشة الداخلة بتصعد مكانها وتوضح، والشاشة اللي بتتغطى بتكبر
        // شوية وتفقد وضوحها. الاتنين في نفس الأداة عشان الاتجاهين متطابقين.
        final opacity = (e * (1 - 0.9 * x)).clamp(0.0, 1.0);
        final scale = (1 - 0.015 * (1 - e)) * (1 + 0.035 * x);
        final blur = (3.0 * x + 2.2 * (1 - e)).clamp(0.0, 3.5);
        final rise = 24.0 * (1 - e);

        // البلازما بتطلع وتهدى مع نص الانتقال، وبعدها الشاشة بتقف على
        // سطحها العادي — مفيش أي لون فوق المحتوى بعد ما الانتقال يخلص.
        final p = x > 0.001 ? x : (1 - e);
        final plasma = (math.sin(math.pi * p) * 0.55).clamp(0.0, 1.0);

        Widget content = built!;
        if (blur > 0.05) {
          content = ImageFiltered(
            imageFilter: ui.ImageFilter.blur(
              sigmaX: blur,
              sigmaY: blur,
              tileMode: TileMode.decal,
            ),
            child: content,
          );
        }
        if (rise > 0.5) {
          content = Transform.translate(offset: Offset(0, rise), child: content);
        }
        if (scale != 1.0) {
          content = Transform.scale(scale: scale, child: content);
        }
        if (opacity < 0.999) {
          content = Opacity(opacity: opacity, child: content);
        }

        if (plasma < 0.01) return content;
        return Stack(
          fit: StackFit.expand,
          children: [
            content,
            IgnorePointer(
              child: Opacity(
                opacity: plasma,
                child: RepaintBoundary(child: _PlasmaField(t: p)),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// حقل البلازما: أربع بقع لون ناعمة بتتحرك ببطء، مرسومة بجريدنتات دائرية
/// من غير صور ولا شيدرز، عشان تشتغل بسلاسة على أجهزة متوسطة.
class _PlasmaField extends StatelessWidget {
  const _PlasmaField({required this.t});

  final double t;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _PlasmaPainter(t), size: Size.infinite);
  }
}

class _PlasmaPainter extends CustomPainter {
  _PlasmaPainter(this.t);

  final double t;

  static const _blobs = <(Color, double, double, double)>[
    // اللون، مركز أفقي، مركز رأسي، نصف القطر كنسبة من العرض
    (Color(0xFF2549FF), 0.24, 0.30, 0.95),
    (Color(0xFF7C5CFF), 0.78, 0.22, 0.85),
    (Color(0xFF23C4A7), 0.62, 0.78, 0.90),
    (Color(0xFFFFB020), 0.18, 0.84, 0.75),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width;
    final h = size.height;
    final paint = Paint();

    for (var i = 0; i < _blobs.length; i++) {
      final (color, cx, cy, r) = _blobs[i];
      // حركة دائرية بسيطة: كل بقعة بتبدأ من مكان مختلف وبتلف بسرعة مختلفة.
      final phase = t * math.pi * 2 + i * math.pi / 2;
      final dx = math.sin(phase) * 0.06 * w;
      final dy = math.cos(phase * 0.9) * 0.05 * h;
      final center = Offset(cx * w + dx, cy * h + dy);
      final radius = r * w * (0.92 + 0.08 * math.sin(phase * 0.7));

      paint.shader = ui.Gradient.radial(
        center,
        radius,
        [
          color.withValues(alpha: 0.55),
          color.withValues(alpha: 0.18),
          color.withValues(alpha: 0.0),
        ],
        const [0.0, 0.45, 1.0],
      );
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(_PlasmaPainter old) => old.t != t;
}
