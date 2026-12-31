// معاينة رأس السنة ٢٠٢٧ — شاشات حقيقية بالكود، مش صور.
// مدخل منفصل للتطبيق: flutter run -t lib/dev/ny2027_preview.dart --dart-define=NY_VARIANT=1
// 1 = زجاج وذهبي، 2 = أرقام ٢٠٢٧ كبيرة، 3 = كونفيتي، 4 = حملة أورورا، 5 = شاشة الافتتاح
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const int kVariant = int.fromEnvironment('NY_VARIANT', defaultValue: 1);

// ألوان التطبيق نفسها
const _navy = Color(0xFF0A1120);
const _navy2 = Color(0xFF101C36);
const _blue = Color(0xFF2549FF);
const _gold = Color(0xFFD6AF36);
const _goldSoft = Color(0xFFE8C86A);
const _cream = Color(0xFFF6F2E8);
const _paper = Color(0xFFF6F4EF);
const _ink = Color(0xFF101418);
const _vermilion = Color(0xFFE23A17);

TextStyle _t(double size, int w, Color c,
        {double h = 1.25, double sp = 0}) =>
    TextStyle(
      fontFamily: 'Rubik',
      fontSize: size,
      height: h,
      letterSpacing: sp,
      color: c,
      fontWeight: FontWeight.values[(w ~/ 100) - 1],
      fontFeatures: const [FontFeature.tabularFigures()],
    );

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Color(0xFF05070C),
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  runApp(const NyPreview());
}

class NyPreview extends StatelessWidget {
  const NyPreview({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'وارد ون',
      locale: const Locale('ar'),
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox(),
      ),
      home: switch (kVariant) {
        2 => const _BigNumerals(),
        3 => const _ConfettiHome(),
        4 => const _AuroraCampaign(),
        5 => const _SplashPreview(),
        _ => const _GlassGold(),
      },
    );
  }
}

// ───────────────────────── أجزاء مشتركة ─────────────────────────

class _Header extends StatelessWidget {
  final Color ink;
  final Color sub;
  final Color badge;
  const _Header({required this.ink, required this.sub, required this.badge});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('صباح الخير', style: _t(34, 700, ink, h: 1.1)),
              const SizedBox(height: 6),
              Row(children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(color: badge, shape: BoxShape.circle),
                ),
                const SizedBox(width: 8),
                Text('بقالة النور', style: _t(20, 500, sub)),
              ]),
            ],
          ),
        ),
        _RoundIcon(icon: Icons.settings_outlined, ink: ink, surface: sub),
        const SizedBox(width: 10),
        _RoundIcon(icon: Icons.qr_code_2_rounded, ink: ink, surface: sub),
      ],
    );
  }
}

class _RoundIcon extends StatelessWidget {
  final IconData icon;
  final Color ink;
  final Color surface;
  const _RoundIcon({required this.icon, required this.ink, required this.surface});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: surface.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: surface.withValues(alpha: 0.16)),
      ),
      child: Icon(icon, size: 22, color: ink.withValues(alpha: 0.9)),
    );
  }
}

class _Stat {
  final String label;
  final String value;
  const _Stat(this.label, this.value);
}

class _StatsRow extends StatelessWidget {
  final List<_Stat> stats;
  final Color ink;
  final Color sub;
  final Color line;
  const _StatsRow({
    required this.stats,
    required this.ink,
    required this.sub,
    required this.line,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < stats.length; i++) ...[
          if (i > 0)
            Container(width: 1, height: 34, color: line.withValues(alpha: 0.5)),
          Expanded(
            child: Column(
              children: [
                Text(stats[i].value,
                    style: _t(19, 700, ink), textAlign: TextAlign.center),
                const SizedBox(height: 4),
                Text(stats[i].label,
                    style: _t(12, 500, sub), textAlign: TextAlign.center),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _BottomBar extends StatelessWidget {
  final Color surface;
  final Color active;
  final Color idle;
  const _BottomBar({
    required this.surface,
    required this.active,
    required this.idle,
  });

  @override
  Widget build(BuildContext context) {
    const items = [
      (Icons.home_rounded, 'الرئيسية'),
      (Icons.receipt_long_rounded, 'الفواتير'),
      (Icons.inventory_2_outlined, 'الأصناف'),
      (Icons.insights_rounded, 'التقارير'),
    ];
    return Container(
      height: 72,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          for (var i = 0; i < items.length; i++)
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(items[i].$1, size: 23, color: i == 0 ? active : idle),
                const SizedBox(height: 4),
                Text(items[i].$2,
                    style: _t(11, 500, i == 0 ? active : idle, h: 1)),
              ],
            ),
        ],
      ),
    );
  }
}

class _Cta extends StatelessWidget {
  final String label;
  final LinearGradient gradient;
  final Color ink;
  final Color? border;
  const _Cta({
    required this.label,
    required this.gradient,
    required this.ink,
    this.border,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 62,
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(20),
        border: border == null ? null : Border.all(color: border!, width: 1),
        boxShadow: [
          BoxShadow(
            color: gradient.colors.first.withValues(alpha: 0.30),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.add_rounded, color: ink, size: 24),
          const SizedBox(width: 10),
          Text(label, style: _t(19, 600, ink)),
        ],
      ),
    );
  }
}

// ───────────────────────── ١) زجاج وذهبي ─────────────────────────

class _GlassGold extends StatefulWidget {
  const _GlassGold();
  @override
  State<_GlassGold> createState() => _GlassGoldState();
}

class _GlassGoldState extends State<_GlassGold>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 7),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF05070C),
      body: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          return Stack(
            children: [
              // خلفية: تدرج داكن + وهج دهبي بيتحرك ببطء
              Positioned.fill(
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF070A11), Color(0xFF0A1120), Color(0xFF0B0A07)],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: -180 + 30 * math.sin(t * 2 * math.pi),
                left: -120 + 40 * math.cos(t * 2 * math.pi),
                child: Container(
                  width: 520,
                  height: 520,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [
                      _gold.withValues(alpha: 0.20),
                      _gold.withValues(alpha: 0.0),
                    ]),
                  ),
                ),
              ),
              SafeArea(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 14, 22, 0),
                      child: _Header(
                          ink: _cream, sub: _goldSoft, badge: _gold),
                    ),
                    const SizedBox(height: 20),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                        child: Column(
                          children: [
                            _glassHero(t),
                            const SizedBox(height: 14),
                            _glassStrip(),
                            const SizedBox(height: 14),
                            _Cta(
                              label: 'فاتورة جديدة',
                              gradient: const LinearGradient(
                                colors: [_goldSoft, _gold, Color(0xFFB98F22)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              ink: const Color(0xFF20180A),
                            ),
                            const SizedBox(height: 18),
                            Row(children: [
                              Expanded(
                                  child: _miniCard(
                                      'أصناف قاربت على النفاد', '٣', _gold)),
                              const SizedBox(width: 12),
                              Expanded(
                                  child: _miniCard('فواتير غير محصّلة', '٠',
                                      _cream.withValues(alpha: 0.75))),
                            ]),
                          ],
                        ),
                      ),
                    ),
                    _BottomBar(
                      surface: const Color(0xFF0E1526),
                      active: _gold,
                      idle: _cream.withValues(alpha: 0.45),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _glassHero(double t) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: Stack(
        children: [
          // الأصل: صورة الدهب بتصب في الأرقام، مستخدمة كطبقة خلفية خفيفة
          Positioned.fill(
            child: Opacity(
              opacity: 0.16,
              child: Image.asset('assets/ny2027/gold.webp',
                  fit: BoxFit.cover, alignment: Alignment.topCenter),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    _navy.withValues(alpha: 0.55),
                    _navy.withValues(alpha: 0.92),
                  ],
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: _gold.withValues(alpha: 0.34)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: _gold.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _gold.withValues(alpha: 0.4)),
                      ),
                      child: Text('مباشر', style: _t(12, 600, _goldSoft)),
                    ),
                    const Spacer(),
                    Text('مبيعات اليوم',
                        style: _t(14, 500, _cream.withValues(alpha: 0.72))),
                  ],
                ),
                const SizedBox(height: 14),
                // اللمعة الدهبية اللي بتعدي على الكارت
                ShaderMask(
                  blendMode: BlendMode.srcATop,
                  shaderCallback: (rect) {
                    final dx = rect.width * (t * 2 - 0.5);
                    return LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: const [
                        _cream,
                        _cream,
                        Color(0xFFFFF6D8),
                        _cream,
                        _cream,
                      ],
                      stops: [
                        (dx / rect.width - 0.18).clamp(0.0, 1.0),
                        (dx / rect.width - 0.06).clamp(0.0, 1.0),
                        (dx / rect.width).clamp(0.0, 1.0),
                        (dx / rect.width + 0.06).clamp(0.0, 1.0),
                        (dx / rect.width + 0.18).clamp(0.0, 1.0),
                      ],
                    ).createShader(rect);
                  },
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('0.00', style: _t(52, 700, _cream, h: 1.0)),
                      const SizedBox(width: 8),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text('ج.م',
                            style: _t(16, 500,
                                _cream.withValues(alpha: 0.65))),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text('لا مبيعات بعد اليوم',
                    style: _t(13, 400, _cream.withValues(alpha: 0.55))),
                const SizedBox(height: 18),
                Container(height: 1, color: _gold.withValues(alpha: 0.22)),
                const SizedBox(height: 16),
                const _StatsRow(
                  stats: [
                    _Stat('محصّل', '0.00'),
                    _Stat('مستحق', '0.00'),
                    _Stat('متأخر', '0.00'),
                  ],
                  ink: _cream,
                  sub: Color(0x99F6F2E8),
                  line: _gold,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _glassStrip() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _gold.withValues(alpha: 0.20)),
      ),
      child: Row(
        children: [
          const Icon(Icons.auto_awesome, size: 18, color: _goldSoft),
          const SizedBox(width: 10),
          Expanded(
            child: Text('نهنئكم بحلول العام الميلادي الجديد 2027',
                style: _t(14, 500, _cream.withValues(alpha: 0.92))),
          ),
        ],
      ),
    );
  }

  Widget _miniCard(String label, String value, Color accent) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: _t(26, 700, accent)),
          const SizedBox(height: 6),
          Text(label,
              style: _t(12, 500, _cream.withValues(alpha: 0.55), h: 1.4)),
        ],
      ),
    );
  }
}

// ───────────────────────── ٢) أرقام ٢٠٢٧ كبيرة ─────────────────────────

class _BigNumerals extends StatefulWidget {
  const _BigNumerals();
  @override
  State<_BigNumerals> createState() => _BigNumeralsState();
}

class _BigNumeralsState extends State<_BigNumerals>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF060708),
      body: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = Curves.easeInOut.transform(_c.value);
          return Stack(
            children: [
              // الأصل: بوستر drawbar. الأسود بيتشال بـ screen فالأرقام بس اللي تبان
              Positioned(
                top: -40 + 18 * t,
                left: -30 - 12 * t,
                right: -30 - 12 * t,
                child: Opacity(
                  opacity: 0.55 + 0.12 * t,
                  child: Image.asset(
                    'assets/ny2027/drawbar.webp',
                    fit: BoxFit.fitWidth,
                    alignment: Alignment.topCenter,
                    color: Colors.white,
                    colorBlendMode: BlendMode.screen,
                  ),
                ),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        const Color(0xFF060708).withValues(alpha: 0.55),
                        const Color(0xFF060708),
                      ],
                      stops: const [0.0, 0.34, 0.62],
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 14, 22, 0),
                      child: _Header(
                          ink: _cream, sub: _goldSoft, badge: _gold),
                    ),
                    const Spacer(),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 0),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0B0D12),
                          borderRadius: BorderRadius.circular(26),
                          border: Border.all(color: _gold.withValues(alpha: 0.28)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: _cream.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child:
                                    Text('مباشر', style: _t(12, 600, _cream)),
                              ),
                              const Spacer(),
                              Text('مبيعات اليوم',
                                  style: _t(14, 500,
                                      _cream.withValues(alpha: 0.6))),
                            ]),
                            const SizedBox(height: 12),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text('0.00', style: _t(54, 700, _cream, h: 1)),
                                const SizedBox(width: 8),
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Text('ج.م',
                                      style: _t(16, 500,
                                          _cream.withValues(alpha: 0.6))),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Container(height: 1, color: _gold.withValues(alpha: 0.20)),
                            const SizedBox(height: 16),
                            const _StatsRow(
                              stats: [
                                _Stat('محصّل', '0.00'),
                                _Stat('مستحق', '0.00'),
                                _Stat('متأخر', '0.00'),
                              ],
                              ink: _cream,
                              sub: Color(0x8CF6F2E8),
                              line: _gold,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: _Cta(
                        label: 'فاتورة جديدة',
                        gradient: const LinearGradient(
                          colors: [_cream, Color(0xFFEDE5D2)],
                        ),
                        ink: const Color(0xFF0A0B0D),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _BottomBar(
                      surface: const Color(0xFF0C0E14),
                      active: _gold,
                      idle: _cream.withValues(alpha: 0.4),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ───────────────────────── ٣) كونفيتي ─────────────────────────

class _ConfettiHome extends StatefulWidget {
  const _ConfettiHome();
  @override
  State<_ConfettiHome> createState() => _ConfettiHomeState();
}

class _ConfettiHomeState extends State<_ConfettiHome>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 9),
  )..repeat();
  final _rnd = math.Random(7);
  late final List<_Piece> _pieces = List.generate(58, (i) => _Piece.spawn(_rnd, i));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _paper,
      body: Stack(
        children: [
          // الأصل: دايرة vermilion، مستخدمة كعلامة مائية خفيفة
          Positioned(
            top: -110,
            left: -90,
            child: Opacity(
              opacity: 0.10,
              child: ClipOval(
                child: Image.asset('assets/ny2027/vermilion.webp',
                    width: 340, height: 340, fit: BoxFit.cover),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 14, 22, 0),
                  child: _Header(ink: _ink, sub: _vermilion, badge: _vermilion),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
                    child: Column(
                      children: [
                        _banner(),
                        const SizedBox(height: 14),
                        _hero(),
                        const SizedBox(height: 14),
                        Row(children: [
                          Expanded(child: _mini('محصّل', '0.00', _vermilion)),
                          const SizedBox(width: 12),
                          Expanded(child: _mini('مستحق', '0.00', _blue)),
                          const SizedBox(width: 12),
                          Expanded(child: _mini('متأخر', '0.00', _ink)),
                        ]),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: _Cta(
                    label: 'فاتورة جديدة',
                    gradient: const LinearGradient(
                      colors: [_vermilion, Color(0xFFB92C0F)],
                    ),
                    ink: _cream,
                  ),
                ),
                const SizedBox(height: 16),
                _BottomBar(
                  surface: Colors.white,
                  active: _vermilion,
                  idle: const Color(0xFF8A8F98),
                ),
              ],
            ),
          ),
          // كونفيتي فوق كل حاجة، مش بيمنع اللمس
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, _) => CustomPaint(
                  painter: _ConfettiPainter(_pieces, _c.value),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _banner() {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
      decoration: BoxDecoration(
        color: _vermilion.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _vermilion.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: [
          ClipOval(
            child: Image.asset('assets/ny2027/vermilion.webp',
                width: 44, height: 44, fit: BoxFit.cover),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('نهنئكم بحلول العام الميلادي الجديد',
                    style: _t(15, 600, _ink, h: 1.3)),
                const SizedBox(height: 2),
                Text('كل عام وأنتم بخير — 2027',
                    style: _t(12, 400, _ink.withValues(alpha: 0.55))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _hero() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: _ink.withValues(alpha: 0.06),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Text('مبيعات اليوم', style: _t(14, 500, _ink.withValues(alpha: 0.6))),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: _vermilion.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text('مباشر', style: _t(12, 600, _vermilion)),
            ),
          ]),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('0.00', style: _t(50, 700, _ink, h: 1)),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Text('ج.م',
                    style: _t(15, 500, _ink.withValues(alpha: 0.5))),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text('لا مبيعات بعد اليوم',
              style: _t(12, 400, _ink.withValues(alpha: 0.45))),
        ],
      ),
    );
  }

  Widget _mini(String label, String value, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _ink.withValues(alpha: 0.05)),
      ),
      child: Column(
        children: [
          Text(value, style: _t(18, 700, accent)),
          const SizedBox(height: 4),
          Text(label, style: _t(11, 500, _ink.withValues(alpha: 0.55))),
        ],
      ),
    );
  }
}

class _Piece {
  final double x; // 0..1
  final double delay; // 0..1
  final double speed;
  final double size;
  final double spin;
  final Color color;
  final int shape; // 0 مستطيل، 1 دايرة، 2 مثلث
  _Piece(this.x, this.delay, this.speed, this.size, this.spin, this.color,
      this.shape);

  factory _Piece.spawn(math.Random r, int i) {
    const palette = [
      Color(0xFFE23A17),
      Color(0xFFD6AF36),
      Color(0xFF2549FF),
      Color(0xFFF0B429),
      Color(0xFF101418),
    ];
    return _Piece(
      r.nextDouble(),
      r.nextDouble(),
      0.7 + r.nextDouble() * 0.9,
      7 + r.nextDouble() * 9,
      (r.nextDouble() - 0.5) * 8,
      palette[i % palette.length],
      i % 3,
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  final List<_Piece> pieces;
  final double t;
  _ConfettiPainter(this.pieces, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..style = PaintingStyle.fill;
    for (final piece in pieces) {
      final phase = (t * piece.speed + piece.delay) % 1.0;
      // أول دورة: انفجار من النص، بعد كده نزول هادي
      final burst = t < 0.35;
      final dx = burst
          ? size.width * (0.5 + (piece.x - 0.5) * 2.2 * phase)
          : size.width * piece.x;
      final dy = burst
          ? size.height * 0.42 + (phase * phase) * size.height * 0.75
          : -40 + phase * (size.height + 80);
      if (dy < -30 || dy > size.height + 30) continue;
      p.color = piece.color.withValues(alpha: burst ? 0.95 : 0.80);
      canvas.save();
      canvas.translate(dx, dy);
      canvas.rotate(piece.spin * t * 6.283 + phase * 3);
      final s = piece.size * (burst ? 1.0 : 0.85);
      switch (piece.shape) {
        case 0:
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset.zero, width: s, height: s * 0.6),
              const Radius.circular(2),
            ),
            p,
          );
        case 1:
          canvas.drawCircle(Offset.zero, s * 0.35, p);
        default:
          final path = Path()
            ..moveTo(0, -s * 0.4)
            ..lineTo(s * 0.4, s * 0.3)
            ..lineTo(-s * 0.4, s * 0.3)
            ..close();
          canvas.drawPath(path, p);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) => old.t != t;
}

// ───────────────────────── ٤) حملة أورورا ─────────────────────────

class _AuroraCampaign extends StatefulWidget {
  const _AuroraCampaign();
  @override
  State<_AuroraCampaign> createState() => _AuroraCampaignState();
}

class _AuroraCampaignState extends State<_AuroraCampaign>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 16),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0F18),
      body: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = Curves.easeInOut.transform(_c.value);
          return Column(
            children: [
              // الأصل: أرقام البرتقالي المتدرجة، بتتحرك ببطء (Ken Burns)
              SizedBox(
                height: 430,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipRect(
                      child: Transform.scale(
                        scale: 1.08 + 0.08 * t,
                        child: Transform.translate(
                          offset: Offset(0, -18 * t),
                          child: Image.asset('assets/ny2027/orange.webp',
                              fit: BoxFit.cover, alignment: Alignment.topCenter),
                        ),
                      ),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            const Color(0xFF0B0F18).withValues(alpha: 0.55),
                            Colors.transparent,
                            const Color(0xFF0B0F18).withValues(alpha: 0.92),
                          ],
                          stops: const [0.0, 0.45, 1.0],
                        ),
                      ),
                    ),
                    SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(22, 14, 22, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: _cream,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(Icons.receipt_long_rounded,
                                    size: 18, color: Color(0xFF0B0F18)),
                              ),
                              const SizedBox(width: 10),
                              Text('وارد ون', style: _t(16, 600, _cream)),
                            ]),
                            const Spacer(),
                            Text('العام الميلادي الجديد',
                                style: _t(30, 700, _cream, h: 1.15)),
                            const SizedBox(height: 6),
                            Text('نهنئكم من وارد ون — 2027',
                                style: _t(14, 400,
                                    _cream.withValues(alpha: 0.8))),
                            const SizedBox(height: 18),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Container(
                  decoration: const BoxDecoration(
                    color: Color(0xFF0B0F18),
                    borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                  ),
                  child: Column(
                    children: [
                      const SizedBox(height: 18),
                      Container(
                        width: 44,
                        height: 4,
                        decoration: BoxDecoration(
                          color: _cream.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF121826),
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(
                                      color: _gold.withValues(alpha: 0.22)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(children: [
                                      Text('مبيعات اليوم',
                                          style: _t(14, 500,
                                              _cream.withValues(alpha: 0.6))),
                                      const Spacer(),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 5),
                                        decoration: BoxDecoration(
                                          color: _gold.withValues(alpha: 0.14),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child:
                                            Text('مباشر', style: _t(12, 600, _goldSoft)),
                                      ),
                                    ]),
                                    const SizedBox(height: 12),
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Text('0.00',
                                            style: _t(48, 700, _cream, h: 1)),
                                        const SizedBox(width: 8),
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(bottom: 7),
                                          child: Text('ج.م',
                                              style: _t(15, 500,
                                                  _cream.withValues(alpha: 0.55))),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 16),
                                    Container(
                                        height: 1,
                                        color: _gold.withValues(alpha: 0.18)),
                                    const SizedBox(height: 16),
                                    const _StatsRow(
                                      stats: [
                                        _Stat('محصّل', '0.00'),
                                        _Stat('مستحق', '0.00'),
                                        _Stat('متأخر', '0.00'),
                                      ],
                                      ink: _cream,
                                      sub: Color(0x8CF6F2E8),
                                      line: _gold,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                              _Cta(
                                label: 'فاتورة جديدة',
                                gradient: const LinearGradient(
                                  colors: [_cream, Color(0xFFEDE5D2)],
                                ),
                                ink: const Color(0xFF0B0F18),
                              ),
                              const SizedBox(height: 8),
                            ],
                          ),
                        ),
                      ),
                      _BottomBar(
                        surface: const Color(0xFF121826),
                        active: _gold,
                        idle: _cream.withValues(alpha: 0.4),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ───────────────────────── ٥) شاشة الافتتاح ─────────────────────────

class _SplashPreview extends StatefulWidget {
  const _SplashPreview();
  @override
  State<_SplashPreview> createState() => _SplashPreviewState();
}

class _SplashPreviewState extends State<_SplashPreview>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF07080A),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // الأصل: كأس بيصب دهب في أرقام 2027
          Image.asset('assets/ny2027/gold.webp',
              fit: BoxFit.cover, alignment: Alignment.topCenter),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0xFF07080A).withValues(alpha: 0.35),
                  Colors.transparent,
                  const Color(0xFF07080A).withValues(alpha: 0.92),
                  const Color(0xFF07080A),
                ],
                stops: const [0.0, 0.35, 0.72, 1.0],
              ),
            ),
          ),
          SafeArea(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Container(
                  width: 34,
                  height: 3,
                  decoration: BoxDecoration(
                    color: _gold,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 22),
                Text('وارد ون', style: _t(38, 700, _cream, h: 1.1)),
                const SizedBox(height: 10),
                Text('نهنئكم بحلول العام الميلادي الجديد',
                    style: _t(16, 400, _cream.withValues(alpha: 0.8))),
                const SizedBox(height: 6),
                Text('2027', style: _t(15, 600, _goldSoft, sp: 3)),
                const SizedBox(height: 46),
                AnimatedBuilder(
                  animation: _c,
                  builder: (context, _) => Opacity(
                    opacity: 0.35 + 0.45 * _c.value,
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: _cream.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 56),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
