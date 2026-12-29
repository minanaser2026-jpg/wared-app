import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// انتقال الشاشات الموحّد: بلازما ناعمة تحت المحتوى + ذوبان تدريجي.
///
/// مفتاح واحد بثلاث حالات، وده المكان الوحيد اللي بيتغيّر:
///   on      — الانتقال الكامل (٦٢٠ مللي) وهو الافتراضي.
///   reduced — نسخة أرخص للأجهزة الضعيفة: ٣٥٠ مللي، من غير تضبيب.
///   off     — الشاشات تفتح زي الأول فوراً من غير أي انتقال (سلوك 1.0.22).
const PlasmaMode kPlasmaMode = PlasmaMode.off;

enum PlasmaMode { on, reduced, off }

/// مدة الانتقال. بتتغيّر في بناء الإثبات بس (--dart-define=TRANSITION_MS).
const int kTransitionMs = int.fromEnvironment('TRANSITION_MS', defaultValue: 620);
final Duration kPlasmaForward = Duration(milliseconds: kTransitionMs);
final Duration kPlasmaReverse = Duration(milliseconds: (kTransitionMs * 0.72).round());

/// تدفّق البيع (فاتورة ← دفع ← رجوع) أقصر عشان الكاشير ما يحسّش ببطء.
const Duration kPlasmaLightForward = Duration(milliseconds: 350);
const Duration kPlasmaLightReverse = Duration(milliseconds: 280);

/// مسار بيستخدم نفس سلوك MaterialPageRoute بالحرف، والفارق الوحيد المدة.
class PlasmaRoute<T> extends MaterialPageRoute<T> {
  PlasmaRoute({
    required super.builder,
    super.settings,
    super.fullscreenDialog,
    super.maintainState,
    this.light = false,
  });

  /// مسار تدفّق البيع: نفس الحركة بمدة أقصر.
  final bool light;

  static bool get _systemSaysInstant =>
      WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations;

  @override
  Duration get transitionDuration => _systemSaysInstant || kPlasmaMode == PlasmaMode.off
      ? Duration.zero
      : light
          ? kPlasmaLightForward
          : kPlasmaForward;

  @override
  Duration get reverseTransitionDuration => _systemSaysInstant || kPlasmaMode == PlasmaMode.off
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

/// الانتقال.
///
/// قاعدة الأداء: مفيش أي شجرة حيّة بتترسم كل إطار.
///  - الشاشة الخارجة بتتصوّر صورة مرة واحدة (RepaintBoundary.toImage بنصف
///    الدقة) وشجرتها الحية بتتخفي، والصورة الثابتة هي اللي بتكبر وتضبب وتذوب.
///    تضبيب صورة نصف دقة أرخص بمرات من تضبيب شجرة حيّة.
///  - الشاشة الداخلة بتفضل مركّبة على تصميمها النهائي، وبتتكشف بطبقة قص
///    وشفافية واحدة — من غير تضبيب ومن غير إعادة بناء عناصرها.
///  - البلازما بترسم مرة واحدة، واللي بيتحرك هو شفافيتها بس.
class _PlasmaTransition extends StatefulWidget {
  const _PlasmaTransition({
    required this.enter,
    required this.exit,
    required this.child,
    this.light = false,
  });

  final Animation<double> enter;
  final Animation<double> exit;
  final Widget child;
  final bool light;

  @override
  State<_PlasmaTransition> createState() => _PlasmaTransitionState();
}

class _PlasmaTransitionState extends State<_PlasmaTransition> {
  final GlobalKey _boundaryKey = GlobalKey();
  ui.Image? _frozen;
  bool _capturing = false;

  @override
  void initState() {
    super.initState();
    widget.exit.addStatusListener(_onExitStatus);
    widget.enter.addStatusListener(_onEnterStatus);
  }

  @override
  void dispose() {
    widget.exit.removeStatusListener(_onExitStatus);
    widget.enter.removeStatusListener(_onEnterStatus);
    _frozen?.dispose();
    super.dispose();
  }

  void _onExitStatus(AnimationStatus s) {
    // الشاشة دي اتغطت: نجمّد صورتها مرة واحدة.
    if (s == AnimationStatus.forward) _capture();
    if (s == AnimationStatus.dismissed) _release();
  }

  void _onEnterStatus(AnimationStatus s) {
    // رجوع لشاشة كانت متغطية: نرجّع الشجرة الحية.
    if (s == AnimationStatus.dismissed) _release();
  }

  void _release() {
    if (_frozen == null) return;
    final img = _frozen;
    _frozen = null;
    if (mounted) setState(() {});
    img?.dispose();
  }

  Future<void> _capture() async {
    if (_capturing || _frozen != null) return;
    final ro = _boundaryKey.currentContext?.findRenderObject();
    if (ro is! RenderRepaintBoundary) return;
    _capturing = true;
    try {
      // دقة منخفضة: كفاية للذوبان، وبتخفّض تكلفة التضبيب لحوالي عُشر البكسلات.
      final img = await ro.toImage(pixelRatio: 0.35);
      if (!mounted) {
        img.dispose();
        return;
      }
      setState(() => _frozen = img);
    } catch (_) {
      // لو التصوير فشل، بنكمل بالشجرة الحية — مش بنكسر الانتقال.
    } finally {
      _capturing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([widget.enter, widget.exit]),
      builder: (context, _) {
        final e = widget.enter.value.clamp(0.0, 1.0);
        final x = widget.exit.value.clamp(0.0, 1.0);

        // الداخلة بتبدأ في آخر ٥٥٪ من المدة: الشاشتين بيتقاطعوا بدل ما
        // واحدة تستبدل التانية.
        final inT = ((e - 0.45) / 0.55).clamp(0.0, 1.0);
        final inEase = Curves.easeOutCubic.transform(inT);

        final frozen = _frozen;
        final covering = x > 0.001;

        // لو الشاشة دي بتتغطى وصورتها جاهزة: الصورة الثابتة هي اللي بتتحرك.
        if (covering && frozen != null) {
          return _FrozenView(image: frozen, progress: x, light: widget.light);
        }

        // غير كده: الشاشة الحية بتتكشف بطبقة قص وشفافية واحدة.
        final plasma = _bell(e);
        Widget content = Stack(
          fit: StackFit.expand,
          children: [
            if (e < 0.999)
              Positioned.fill(
                child: IgnorePointer(
                  child: Opacity(opacity: plasma, child: const _PlasmaField()),
                ),
              ),
            Opacity(
              opacity: inEase.clamp(0.0, 1.0),
              child: _Reveal(
                progress: inEase,
                child: RepaintBoundary(key: _boundaryKey, child: widget.child),
              ),
            ),
          ],
        );
        return content;
      },
    );
  }
}

/// كشف الشاشة الداخلة: قص من فوق لتحت + رفعة صغيرة، من غير تضبيب
/// ومن غير أي إعادة بناء لجوه الشاشة.
class _Reveal extends StatelessWidget {
  const _Reveal({required this.progress, required this.child});

  final double progress;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (progress >= 0.999) return child;
    final lift = 18.0 * (1 - progress);
    return ClipRect(
      clipper: _RevealClipper(progress),
      child: Transform.translate(offset: Offset(0, lift), child: child),
    );
  }
}

class _RevealClipper extends CustomClipper<Rect> {
  const _RevealClipper(this.progress);

  final double progress;

  @override
  Rect getClip(Size size) {
    final h = size.height * progress.clamp(0.0, 1.0);
    return Rect.fromLTWH(0, 0, size.width, h);
  }

  @override
  bool shouldReclip(_RevealClipper old) => old.progress != progress;
}

/// الشاشة الخارجة المجمّدة: صورة ثابتة بتكبر ٣٪ وتضبب بالتدريج وتذوب.
/// التضبيب بيحصل على صورة نصف الدقة نفسها، فتكلفته ربع تكلفة تضبيب
/// الشاشة الكاملة، وبعدها بتتكبر — أنعم وأرخص.
class _FrozenView extends StatelessWidget {
  const _FrozenView({
    required this.image,
    required this.progress,
    required this.light,
  });

  final ui.Image image;
  final double progress;
  final bool light;

  @override
  Widget build(BuildContext context) {
    final x = progress.clamp(0.0, 1.0);
    final sigma = light ? 0.0 : 4.0 * x * x;
    Widget view = RawImage(
      image: image,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.low,
    );
    if (sigma > 0.1) {
      view = ImageFiltered(
        imageFilter: ui.ImageFilter.blur(
          sigmaX: sigma,
          sigmaY: sigma,
          tileMode: TileMode.decal,
        ),
        child: view,
      );
    }
    return Opacity(
      opacity: (1 - x * x).clamp(0.0, 1.0),
      child: Transform.scale(scale: 1 + 0.03 * x, child: view),
    );
  }
}

/// شدة البلازما: صفر في الأول، خفيفة في النص الأول، قمة عند ٦٥٪، وصفر في الآخر.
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

/// حقل البلازما: أربع بقع لون ناعمة، بترسم مرة واحدة ومابتترسمش تاني —
/// اللي بيتحرك هو شفافيتها بس.
class _PlasmaField extends StatelessWidget {
  const _PlasmaField();

  @override
  Widget build(BuildContext context) {
    return const RepaintBoundary(
      child: CustomPaint(painter: _PlasmaPainter(), size: Size.infinite),
    );
  }
}

class _PlasmaPainter extends CustomPainter {
  const _PlasmaPainter();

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

    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFF7F8FC),
    );

    for (var i = 0; i < _blobs.length; i++) {
      final (color, cx, cy, r) = _blobs[i];
      final center = Offset(cx * w, cy * h);
      final radius = r * w;
      paint.shader = ui.Gradient.radial(
        center,
        radius,
        [
          color.withValues(alpha: 0.40),
          color.withValues(alpha: 0.15),
          color.withValues(alpha: 0.0),
        ],
        const [0.0, 0.42, 1.0],
      );
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(_PlasmaPainter old) => false;
}

/// مسافة صغيرة بين القيم — مستخدمة في الاختبارات.
double plasmaBellForTest(double t) => _bell(t);

/// للاختبارات: هل القيمة دي بتخلي الانتقال شغال؟
bool plasmaMotionEnabled() => kPlasmaMode != PlasmaMode.off;

/// للاختبارات: أقصى مسافة صعود للمحتوى الداخل.
const double kPlasmaRisePx = 18;
final double kPlasmaMaxBlurSigma = math.max(0.0, 4.0);
