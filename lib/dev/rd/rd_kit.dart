import 'package:flutter/material.dart';
import '../../ui/widgets.dart';

/// مدرستين للتجديد: أ = ليل وذهبي (عمق داكن)، ب = عاج وزجاج (فاتح دافي).
enum RdSchool { a, b }

class Rd {
  final Color bg, bg2, surf, surf2, ink, ink2, ink3, line, acc, accSoft, gold, goldSoft, ok, bad, warn;
  final List<Color> hero;
  final Color heroInk;
  const Rd._(this.bg, this.bg2, this.surf, this.surf2, this.ink, this.ink2, this.ink3,
      this.line, this.acc, this.accSoft, this.gold, this.goldSoft, this.ok, this.bad, this.warn,
      this.hero, this.heroInk);

  static const a = Rd._(
    Color(0xFF0A0B0F), Color(0xFF101319), Color(0xFF14171E), Color(0xFF1A1E27),
    Color(0xFFF7F3E9), Color(0xFFA8A395), Color(0xFF6E6A5F),
    Color(0xFF23262E), Color(0xFFE3B341), Color(0xFF2A2415), Color(0xFFE3B341), Color(0xFF3A3119),
    Color(0xFF4FBE8C), Color(0xFFE2705F), Color(0xFFD8A04A),
    [Color(0xFF241B0C), Color(0xFF16120C), Color(0xFF0F1015)], Color(0xFFF7F3E9),
  );

  static const b = Rd._(
    Color(0xFFF4EFE4), Color(0xFFFBF8F1), Color(0xFFFFFFFF), Color(0xFFF7F2E7),
    Color(0xFF17130D), Color(0xFF6B6355), Color(0xFF9A9183),
    Color(0xFFE6DECC), Color(0xFFB23A2A), Color(0xFFF6E2DC), Color(0xFFB98A2E), Color(0xFFF3E7CC),
    Color(0xFF1F7A54), Color(0xFFB23A2A), Color(0xFFB07A1E),
    [Color(0xFFFFFFFF), Color(0xFFFBF6EC), Color(0xFFF1E8D6)], Color(0xFF17130D),
  );

  static Rd of(RdSchool s) => s == RdSchool.a ? a : b;
  bool get dark => bg.computeLuminance() < 0.3;
}

TextStyle rdT(double size, FontWeight w, Color c, {double h = 1.25, double ls = 0}) => TextStyle(
      fontFamily: 'Rubik',
      fontFamilyFallback: const ['NotoArabic'],
      fontSize: size,
      fontWeight: w,
      height: h,
      letterSpacing: ls,
      color: c,
    );

/// وهج دائري ورا العنصر البطل.
class RdGlow extends StatelessWidget {
  final Color color;
  final double size;
  final double opacity;
  const RdGlow({super.key, required this.color, this.size = 420, this.opacity = 0.30});
  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [
              color.withValues(alpha: opacity),
              color.withValues(alpha: opacity * 0.35),
              color.withValues(alpha: 0),
            ], stops: const [0, 0.45, 1]),
          ),
        ),
      );
}

/// البطاقة البطلة: تدرج + حد رفيع + ظل.
class RdHeroCard extends StatelessWidget {
  final Rd p;
  final Widget child;
  final EdgeInsets pad;
  final double radius;
  final bool glow;
  const RdHeroCard({super.key, required this.p, required this.child,
      this.pad = const EdgeInsets.fromLTRB(22, 22, 22, 22), this.radius = 30, this.glow = true});
  @override
  Widget build(BuildContext context) => Container(
        padding: pad,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: p.hero),
          border: Border.all(color: p.dark ? const Color(0x1FFFFFFF) : const Color(0x14000000)),
          boxShadow: [
            BoxShadow(
              color: p.dark ? const Color(0x66000000) : const Color(0x1A3A2A10),
              blurRadius: 30,
              offset: const Offset(0, 14),
            ),
            if (glow)
              BoxShadow(color: p.gold.withValues(alpha: p.dark ? 0.10 : 0.16), blurRadius: 48, spreadRadius: -6),
          ],
        ),
        child: child,
      );
}

class RdCard extends StatelessWidget {
  final Rd p;
  final Widget child;
  final EdgeInsets pad;
  final double radius;
  const RdCard({super.key, required this.p, required this.child,
      this.pad = const EdgeInsets.all(18), this.radius = 24});
  @override
  Widget build(BuildContext context) => Container(
        padding: pad,
        decoration: BoxDecoration(
          color: p.surf,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: p.line),
          boxShadow: p.dark
              ? const [BoxShadow(color: Color(0x40000000), blurRadius: 18, offset: Offset(0, 8))]
              : const [BoxShadow(color: Color(0x0F3A2A10), blurRadius: 18, offset: Offset(0, 8))],
        ),
        child: child,
      );
}

class RdTopBar extends StatelessWidget {
  final Rd p;
  final String title;
  final bool back;
  final String? action;
  const RdTopBar({super.key, required this.p, required this.title, this.back = false, this.action});
  @override
  Widget build(BuildContext context) => Row(children: [
        if (back)
          Container(
            width: 40, height: 40,
            decoration: BoxDecoration(color: p.surf2, borderRadius: BorderRadius.circular(14), border: Border.all(color: p.line)),
            child: WSym('arrow_forward', size: 20, color: p.ink),
          ),
        if (back) const SizedBox(width: 12),
        Expanded(child: Text(title, style: rdT(20, FontWeight.w700, p.ink))),
        if (action != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(color: p.accSoft, borderRadius: BorderRadius.circular(99)),
            child: Text(action!, style: rdT(12, FontWeight.w600, p.dark ? p.acc : p.acc)),
          ),
      ]);
}

class RdSection extends StatelessWidget {
  final Rd p;
  final String text;
  final String? trailing;
  const RdSection({super.key, required this.p, required this.text, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(children: [
          Container(width: 4, height: 16, decoration: BoxDecoration(color: p.gold, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 8),
          Text(text, style: rdT(15, FontWeight.w700, p.ink)),
          const Spacer(),
          if (trailing != null) Text(trailing!, style: rdT(12, FontWeight.w500, p.ink3)),
        ]),
      );
}

class RdRow extends StatelessWidget {
  final Rd p;
  final String icon;
  final String title;
  final String? sub;
  final String? value;
  final Color? valueColor;
  final bool chevron;
  const RdRow({super.key, required this.p, required this.icon, required this.title,
      this.sub, this.value, this.valueColor, this.chevron = false});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: p.surf,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: p.line),
        ),
        child: Row(children: [
          Container(
            width: 42, height: 42,
            decoration: BoxDecoration(color: p.surf2, borderRadius: BorderRadius.circular(14)),
            child: WSym(icon, size: 21, color: p.ink2),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: rdT(15, FontWeight.w600, p.ink), maxLines: 1, overflow: TextOverflow.ellipsis),
              if (sub != null) Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(sub!, style: rdT(12, FontWeight.w400, p.ink3), maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ]),
          ),
          if (value != null) Text(value!, style: rdT(15, FontWeight.w700, valueColor ?? p.ink)),
          if (chevron) Padding(
            padding: const EdgeInsets.only(right: 6),
            child: WSym('chevron_left', size: 18, color: p.ink3),
          ),
        ]),
      );
}

class RdButton extends StatelessWidget {
  final Rd p;
  final String label;
  final String? icon;
  final bool soft;
  const RdButton({super.key, required this.p, required this.label, this.icon, this.soft = false});
  @override
  Widget build(BuildContext context) => Container(
        height: 58,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: soft ? null : LinearGradient(colors: p.dark
              ? [const Color(0xFFF0D48A), const Color(0xFFD9A93F)]
              : [const Color(0xFF1B1610), const Color(0xFF2E2519)]),
          color: soft ? p.surf2 : null,
          border: soft ? Border.all(color: p.line) : null,
          boxShadow: soft ? null : [BoxShadow(color: p.gold.withValues(alpha: 0.28), blurRadius: 26, offset: const Offset(0, 10))],
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (icon != null) ...[WSym(icon, size: 20, color: soft ? p.ink : (p.dark ? const Color(0xFF1B1408) : const Color(0xFFF7F3E9))), const SizedBox(width: 8)],
          Text(label, style: rdT(16, FontWeight.w700, soft ? p.ink : (p.dark ? const Color(0xFF1B1408) : const Color(0xFFF7F3E9)))),
        ]),
      );
}

class RdField extends StatelessWidget {
  final Rd p;
  final String label;
  final String hint;
  final String? value;
  final bool big;
  const RdField({super.key, required this.p, required this.label, required this.hint, this.value, this.big = false});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(label, style: rdT(13, FontWeight.w600, p.ink2)),
        ),
        Container(
          height: big ? 66 : 56,
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: p.surf,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: p.line),
          ),
          child: Text(value ?? hint, style: rdT(big ? 20 : 15, value == null ? FontWeight.w400 : FontWeight.w600, value == null ? p.ink3 : p.ink)),
        ),
      ]);
}

class RdNavBar extends StatelessWidget {
  final Rd p;
  final int index;
  const RdNavBar({super.key, required this.p, this.index = 0});
  @override
  Widget build(BuildContext context) {
    const items = [('home', 'الرئيسية'), ('receipt_long', 'الفواتير'), ('', ''), ('inventory', 'الأصناف'), ('monitoring', 'التقارير')];
    return Container(
      height: 72,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: p.dark ? p.surf.withValues(alpha: 0.96) : Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: p.line),
        boxShadow: [BoxShadow(color: p.dark ? const Color(0x66000000) : const Color(0x143A2A10), blurRadius: 22, offset: const Offset(0, 10))],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          for (var i = 0; i < items.length; i++)
            if (i == 2)
              Container(
                width: 54, height: 54,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(colors: p.dark
                      ? [const Color(0xFFF0D48A), const Color(0xFFD9A93F)]
                      : [const Color(0xFF1B1610), const Color(0xFF33291A)]),
                  boxShadow: [BoxShadow(color: p.gold.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 6))],
                ),
                child: WSym('add', size: 26, color: p.dark ? const Color(0xFF1B1408) : const Color(0xFFF7F3E9)),
              )
            else
              Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                WSym(items[i].$1, size: 23, color: i == index ? p.gold : p.ink3, fill: i == index ? 1 : 0),
                const SizedBox(height: 3),
                Text(items[i].$2, style: rdT(10, i == index ? FontWeight.w700 : FontWeight.w500, i == index ? p.gold : p.ink3)),
              ]),
        ],
      ),
    );
  }
}

/// خلفية الشاشة: تدرج + وهج.
class RdBg extends StatelessWidget {
  final Rd p;
  final Widget child;
  final Color? glow;
  const RdBg({super.key, required this.p, required this.child, this.glow});
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [p.bg2, p.bg]),
        ),
        child: Stack(children: [
          Positioned(top: -170, left: -120, child: RdGlow(color: glow ?? p.gold, opacity: p.dark ? 0.20 : 0.16)),
          Positioned(bottom: -220, right: -140, child: RdGlow(color: glow ?? p.gold, size: 460, opacity: p.dark ? 0.10 : 0.10)),
          child,
        ]),
      );
}
