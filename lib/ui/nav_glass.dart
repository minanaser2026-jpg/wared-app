import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/theme.dart';
import '../theme/tokens.dart';
import '../services/system_insets.dart';
import 'widgets.dart';

/// نسخة شريط التنقل الزجاجي المطلوبة. بتتحدد وقت البناء:
///   flutter build apk --dart-define=NAVSTYLE=1
/// صفر = الشريط الحالي زي ما هو (وده الافتراضي في أي بناء عادي).
const int kNavStyle = int.fromEnvironment('NAVSTYLE');

/// شريط تنقل زجاجي بثلاث معالجات:
/// ١) زجاج هادي ووهج ثابت تحت التاب المفتوح.
/// ٢) وهج بيزحف من تاب لتاب مع حركة ناعمة.
/// ٣) زجاج أعمق ووهج نابض (بيكبر ويصغر) مع خط رفيع تحت اسم التاب.
class GlassNavBar extends StatefulWidget {
  final int index;
  final ValueChanged<int> onTap;
  final VoidCallback? onAdd;
  final int style;
  const GlassNavBar({
    super.key,
    required this.index,
    required this.onTap,
    this.onAdd,
    this.style = 1,
  });

  @override
  State<GlassNavBar> createState() => _GlassNavBarState();
}

class _GlassNavBarState extends State<GlassNavBar> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );

  @override
  void initState() {
    super.initState();
    if (widget.style == 3) _pulse.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant GlassNavBar old) {
    super.didUpdateWidget(old);
    if (widget.style == 3 && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (widget.style != 3 && _pulse.isAnimating) {
      _pulse.stop();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  static const _items = [
    ('home', 'الرئيسية'),
    ('receipt_long', 'الفواتير'),
    ('', ''),
    ('inventory', 'الأصناف'),
    ('monitoring', 'التقارير'),
  ];

  double get _blur => switch (widget.style) { 1 => 11, 2 => 15, _ => 20 };
  double get _fill => switch (widget.style) { 1 => 0.62, 2 => 0.46, _ => 0.34 };

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final dark = p.brightness == Brightness.dark;
    final glass = (dark ? Colors.white : Colors.white).withValues(alpha: dark ? _fill * 0.28 : _fill);
    final tint = dark ? const Color(0xFF0B1220).withValues(alpha: _fill) : Colors.white.withValues(alpha: _fill);

    return Padding(
      padding: EdgeInsets.only(left: 14, right: 14, bottom: SystemInsets.bottomOf(context) + 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(T.rNav),
          border: Border.all(
            color: dark ? Colors.white.withValues(alpha: 0.14) : Colors.white.withValues(alpha: 0.75),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: (dark ? Colors.black : const Color(0xFF0B1220)).withValues(alpha: 0.22),
              offset: const Offset(0, 18),
              blurRadius: 40,
              spreadRadius: -26,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(T.rNav),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: _blur, sigmaY: _blur),
            child: Container(
              height: 72,
              decoration: BoxDecoration(
                color: widget.style == 1 ? glass : tint,
                borderRadius: BorderRadius.circular(T.rNav),
                gradient: widget.style == 1
                    ? null
                    : LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          (dark ? Colors.white : Colors.white).withValues(alpha: dark ? 0.10 : 0.55),
                          (dark ? Colors.white : Colors.white).withValues(alpha: dark ? 0.02 : 0.22),
                        ],
                      ),
              ),
              child: LayoutBuilder(builder: (ctx, box) {
                final tabW = (box.maxWidth - 48) / 4;
                return Stack(
                  children: [
                    // وهج التاب المفتوح
                    if (widget.style == 1) _staticGlow(p, tabW),
                    if (widget.style == 2) _slidingGlow(p, tabW),
                    if (widget.style == 3) _pulsingGlow(p, tabW),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        for (var i = 0; i < _items.length; i++)
                          if (i == 2) _addButton(p) else _tab(p, i),
                      ],
                    ),
                  ],
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  /// موضع مركز التاب رقم i (بدون زر الإضافة).
  double _tabCenter(int i, double tabW) {
    if (i == 0) return tabW / 2 + 6;
    if (i == 1) return tabW * 1.5 + 6;
    if (i == 3) return tabW * 2.5 + 48 + 6;
    return tabW * 3.5 + 48 + 6;
  }

  Widget _glowBlob(Pal p, double size, {double opacity = 0.5}) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [
            p.acc.withValues(alpha: opacity),
            p.acc.withValues(alpha: 0),
          ]),
        ),
      );

  Widget _staticGlow(Pal p, double tabW) {
    return AnimatedPositioned(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      left: _tabCenter(widget.index, tabW) - 38,
      top: 14,
      child: IgnorePointer(child: _glowBlob(p, 76, opacity: 0.42)),
    );
  }

  Widget _slidingGlow(Pal p, double tabW) {
    return AnimatedPositioned(
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutQuint,
      left: _tabCenter(widget.index, tabW) - 44,
      top: 6,
      child: IgnorePointer(
        child: Container(
          width: 88,
          height: 60,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                p.acc.withValues(alpha: 0.30),
                p.acc.withValues(alpha: 0.06),
              ],
            ),
            boxShadow: [
              BoxShadow(color: p.acc.withValues(alpha: 0.35), blurRadius: 26, spreadRadius: -4),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pulsingGlow(Pal p, double tabW) {
    return AnimatedPositioned(
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      left: _tabCenter(widget.index, tabW) - 42,
      top: 8,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _pulse,
          builder: (_, __) {
            final t = Curves.easeInOut.transform(_pulse.value);
            return Transform.scale(
              scale: 0.92 + 0.16 * t,
              child: _glowBlob(p, 84, opacity: 0.30 + 0.22 * t),
            );
          },
        ),
      ),
    );
  }

  Widget _addButton(Pal p) {
    return Transform.translate(
      offset: const Offset(0, -8),
      child: GestureDetector(
        key: const Key('nav_tab_2'),
        onTap: widget.onAdd ?? () => widget.onTap(2),
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: p.acc,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.surf.withValues(alpha: 0.9), width: 3),
            boxShadow: [
              BoxShadow(
                color: p.acc.withValues(alpha: 0.45),
                offset: const Offset(0, 6),
                blurRadius: 18,
                spreadRadius: -4,
              ),
            ],
          ),
          child: Center(child: WSym('add', size: 22, color: p.accInk)),
        ),
      ),
    );
  }

  Widget _tab(Pal p, int i) {
    final on = i == widget.index;
    return Expanded(
      child: GestureDetector(
        key: Key('nav_tab_$i'),
        onTap: () => widget.onTap(i),
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedScale(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutBack,
              scale: on && widget.style != 1 ? 1.12 : 1.0,
              child: WSym(_items[i].$1,
                  size: 24, color: on ? p.acc : p.ink3, fill: on ? 1 : 0),
            ),
            const SizedBox(height: 3),
            Text(_items[i].$2,
                style: TextStyle(
                    fontSize: 10.5,
                    fontFamily: 'Rubik',
                    fontWeight: FontWeight.w600,
                    color: on ? p.acc : p.ink3)),
            if (widget.style == 3)
              AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                margin: const EdgeInsets.only(top: 3),
                height: 2,
                width: on ? 16 : 0,
                decoration: BoxDecoration(
                  color: p.acc,
                  borderRadius: BorderRadius.circular(2),
                  boxShadow: [BoxShadow(color: p.acc.withValues(alpha: 0.7), blurRadius: 8)],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
