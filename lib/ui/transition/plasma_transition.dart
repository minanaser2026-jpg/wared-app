import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// انتقال الشاشات الموحّد: بلازما ناعمة تحت المحتوى + صعود وكشف متدرّج.
///
/// مفتاح واحد بثلاث حالات، وده المكان الوحيد اللي بيتغيّر:
///   on      — الانتقال الكامل (٤٢٠ مللي، ضباب كامل) وهو الافتراضي.
///   reduced — نسخة أرخص للأجهزة الضعيفة: ٢٤٠ مللي، من غير ضباب متحرّك
///             (كبر وخفوت + البلازما زي ما هي). نفس التصميم بتكلفة أقل.
///   off     — الشاشات تفتح زي الأول من غير أي انتقال.
const PlasmaMode kPlasmaMode = PlasmaMode.on;

enum PlasmaMode { on, reduced, off }

/// مدد الانتقال. قصيرة عن قصد: ده تنقّل بين شاشات مش عرض.
///
/// [kTransitionMs] بيتغيّر في بناء الإثبات بس (--dart-define=TRANSITION_MS)
/// عشان نقدر نصوّر لحظات الانتقال على جهاز حقيقي بالزمن الحقيقي. البناء
/// العادي دايمًا ٤٢٠.
const int kTransitionMs = int.fromEnvironment('TRANSITION_MS', defaultValue: 620);

/// مدة الانتقال الكامل. بتتغيّر في بناء الإثبات بس (تباطؤ للتصوير).
final Duration kPlasmaForward = Duration(milliseconds: kTransitionMs);
final Duration kPlasmaReverse = Duration(milliseconds: (kTransitionMs * 0.72).round());

/// تدفّق البيع (فاتورة ← دفع ← رجوع) بيستخدم نسخة أخف وأسرع عشان الكاشير
/// ما يحسّش بأي تعطيل وهو بيرد على عميل.
const Duration kPlasmaLightForward = Duration(milliseconds: 350);
const Duration kPlasmaLightReverse = Duration(milliseconds: 280);

/// مسار بيستخدم نفس سلوك MaterialPageRoute بالحرف، والفرق الوحيد إن
/// مدة الانتقال بقت من هنا بدل ٣٠٠ مللي الثابتة.
class PlasmaRoute<T> extends MaterialPageRoute<T> {
  PlasmaRoute({
    required super.builder,
    super.settings,
    super.fullscreenDialog,
    super.maintainState,
    this.light = false,
  });

  /// مسار تدفّق البيع: نفس الحركة بضباب أخف ومدة ٢٤٠ مللي.
  final bool light;

  static bool get _systemSaysInstant =>
      WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations;

  @override
  Duration get transitionDuration => _systemSaysInstant
      ? Duration.zero
      : light
          ? kPlasmaLightForward
          : kPlasmaForward;

  @override
  Duration get reverseTransitionDuration => _systemSaysInstant
      ? Duration.zero
      : light
          ? kPlasmaLightReverse
          : kPlasmaReverse;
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
    if (kPlasmaMode == PlasmaMode.off) return child;
    // إعداد أندرويد «إزالة الحركة» بيتحترم بالحرف: الشاشة تظهر فوراً.
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;
    final light = route is PlasmaRoute && (route as PlasmaRoute).light;
    return _PlasmaTransition(
      enter: animation,
      exit: secondaryAnimation,
      light: light || kPlasmaMode == PlasmaMode.reduced,
      child: child,
    );
  }
}

class _PlasmaTransition extends StatelessWidget {
  const _PlasmaTransition({
    required this.enter,
    required this.exit,
    required this.child,
    this.light = false,
  });

  final Animation<double> enter;
  final Animation<double> exit;
  final Widget child;

  /// النسخة الخفيفة: مفيش ضباب متحرّك، والحركة كلها كبر وخفوت وصعود.
  final bool light;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([enter, exit]),
      child: child,
      builder: (context, built) {
        final e = enter.value.clamp(0.0, 1.0);
        final x = exit.value.clamp(0.0, 1.0);

        // الداخلة بتبدأ متأخرة (آخر ٥٥٪ من المدة) عشان الشاشتين يتقاطعوا
        // في نفس الوقت بدل ما واحدة تستبدل التانية.
        final inT = ((e - 0.45) / 0.55).clamp(0.0, 1.0);
        final inEase = Curves.easeOutCubic.transform(inT);

        // الخارجة: بتفضل باينة وتذوب بالتدريج على المدة كلها.
        // الخفوت منحنى طويل (مش تربيعي سريع)، والتضبيب بيوصل قمته في الآخر.
        final outOpacity = 1 - x * x;
        final outBlur = 10.0 * x * x * x;

        final opacity = (inEase * outOpacity).clamp(0.0, 1.0);
        final rise = 26.0 * (1 - inEase);
        final blurIn = light ? 0.0 : 5.0 * (1 - inEase);
        final blurOut = light ? 0.0 : outBlur;
        final blur = math.max(blurIn, blurOut);
        final scale = 1 + 0.03 * x;

        // كشف متدرّج من فوق لتحت مع صعود المحتوى.
        final sweep = enter.status == AnimationStatus.forward && e < 0.999 && x < 0.001;

        Widget content = built!;
        if (blur > 0.06) {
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
        if (sweep) {
          content = ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (r) {
              // حد الكشف بينزل من ٤٥٪ لآخر الشاشة، بحرف ناعم عرضه ١٨٪.
              final edge = 0.45 + 0.75 * e;
              final a = (edge - 0.18).clamp(0.0, 1.0);
              final b = edge.clamp(0.0, 1.0);
              return LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: const [Colors.white, Colors.white, Colors.transparent],
                stops: [0.0, a, b],
              ).createShader(r);
            },
            child: content,
          );
        }
        if (opacity < 0.999) {
          content = Opacity(opacity: opacity, child: content);
        }

        // البلازما: تحت المحتوى، منحنى جرس — تطلع من صفر بهدوء، تفضل خفيفة
        // في النص الأول، قمتها عند ٦٥٪ من المدة، وبعدها تهدى مع وضوح
        // الشاشة الجديدة. مفيش أي وميض لون في البداية.
        final showPlasma = e < 0.995 && x < 0.001;
        final plasma = _bell(e);
        if (!showPlasma) return content;
        return Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: Opacity(opacity: plasma, child: _PlasmaField(t: e)),
                ),
              ),
            ),
            content,
          ],
        );
      },
    );
  }
}

/// شدة البلازما على مدى الانتقال: صفر في الأول، قمة عند ٦٥٪، وصفر في الآخر.
double _bell(double t) {
  const peakAt = 0.65;
  if (t <= 0 || t >= 1) return 0;
  if (t < peakAt) {
    final k = t / peakAt;
    return 0.9 * k * k;
  }
  final k = (t - peakAt) / (1 - peakAt);
  return 0.9 * (1 - k) * (1 - k);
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
    (Color(0xFF2549FF), 0.16, 0.72, 1.05),
    (Color(0xFF6E5BFF), 0.88, 0.55, 0.95),
    (Color(0xFF23C4A7), 0.55, 0.10, 0.85),
    (Color(0xFFFF9DB0), 0.95, 0.95, 0.70),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width;
    final h = size.height;
    final paint = Paint();

    // أرضية فاتحة جداً عشان البلازما تبان ناعمة مش بقع متقطعة.
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFF7F8FC),
    );

    for (var i = 0; i < _blobs.length; i++) {
      final (color, cx, cy, r) = _blobs[i];
      final phase = t * math.pi * 1.4 + i * math.pi / 2;
      final dx = math.sin(phase) * 0.05 * w;
      final dy = math.cos(phase * 0.85) * 0.04 * h;
      final center = Offset(cx * w + dx, cy * h + dy);
      final radius = r * w * (0.95 + 0.06 * math.sin(phase * 0.6));

      paint.shader = ui.Gradient.radial(
        center,
        radius,
        [
          color.withValues(alpha: 0.42),
          color.withValues(alpha: 0.16),
          color.withValues(alpha: 0.0),
        ],
        const [0.0, 0.42, 1.0],
      );
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(_PlasmaPainter old) => old.t != t;
}
