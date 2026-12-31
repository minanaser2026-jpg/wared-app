import 'dart:math' as math;
import 'package:flutter/material.dart';

/// لغة التصميم المتفق عليها: المرجع «Delivered everywhere».
/// أسود سينمائي، برتقالي واحد، أبيض، سيريف عربي (Amiri)، ليبلات مونو صغيرة، مسافات واسعة.
class Rc {
  static const bg = Color(0xFF050505);
  static const bgGlow = Color(0xFF1D1008);
  static const orange = Color(0xFFC9511F); // لون الليبلات في المرجع
  static const orangeHot = Color(0xFFE2622A); // لون الرقم الكبير
  static const orangeLite = Color(0xFFE8863F);
  static const white = Color(0xFFF5F3EF);
  static const grey = Color(0xFF8C8B87);
  static const hair = Color(0x1AF5F3EF);
  static const hairStrong = Color(0x33F5F3EF);
}

TextStyle serif(double size, Color c, {FontWeight w = FontWeight.w400, double h = 1.15, double ls = -0.4}) =>
    TextStyle(fontFamily: 'Amiri', fontFamilyFallback: const ['NotoArabic'], fontSize: size,
        fontWeight: w, height: h, letterSpacing: ls, color: c);

TextStyle mono(double size, Color c, {double ls = 1.6, FontWeight w = FontWeight.w400, double h = 1.2}) =>
    TextStyle(fontFamily: 'PlexMono', fontSize: size, fontWeight: w, height: h, letterSpacing: ls, color: c);

/// شبكة نقط برتقالية — ترجمة كرة المرجع، بتقف ورا الرقم البطل.
class DotField extends StatelessWidget {
  final double size;
  final double opacity;
  final Color color;
  const DotField({super.key, this.size = 300, this.opacity = 0.5, this.color = Rc.orangeHot});
  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: SizedBox(width: size, height: size, child: CustomPaint(painter: _DotPainter(color, opacity))),
      );
}

class _DotPainter extends CustomPainter {
  final Color color;
  final double opacity;
  _DotPainter(this.color, this.opacity);
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2;
    const gap = 7.0;
    final p = Paint();
    for (var y = 0.0; y < size.height; y += gap) {
      for (var x = 0.0; x < size.width; x += gap) {
        final d = (Offset(x, y) - c).distance / r;
        if (d > 1) continue;
        // كتلة على شكل قارة: النقط بتكثّف في ربع الكرة الشمالي الشرقي
        final a = math.atan2(y - c.dy, x - c.dx);
        final dense = 0.45 + 0.55 * math.pow((math.cos(a - 0.6) + 1) / 2, 1.6);
        final alpha = (opacity * (1 - d * 0.55) * dense).clamp(0.0, 1.0);
        if (alpha < 0.05) continue;
        p.color = color.withValues(alpha: alpha * 0.85);
        canvas.drawCircle(Offset(x, y), 1.25, p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotPainter old) => old.opacity != opacity || old.color != color;
}

/// إطار الشاشة: خطين رفيعين فوق وتحت + ليبلات مونو في الأركان، زي المرجع.
class RdPage extends StatelessWidget {
  final Widget child;
  final String? topLeft, topRight, bottomLeft, bottomRight;
  final int step, total;
  final bool frame;
  const RdPage({super.key, required this.child, this.topLeft, this.topRight,
      this.bottomLeft, this.bottomRight, this.step = 0, this.total = 0, this.frame = true});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0.45, -0.35),
          radius: 1.1,
          colors: [Color(0xFF160D06), Rc.bg, Rc.bg],
          stops: [0, 0.55, 1],
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: Column(
            children: [
              if (frame) ...[
                const SizedBox(height: 6),
                Row(children: [
                  if (topLeft != null) Text(topLeft!, style: mono(8, Rc.grey, ls: 2)),
                  const Spacer(),
                  if (topRight != null) Row(children: [
                    Container(width: 4, height: 4, decoration: const BoxDecoration(color: Rc.orangeHot, shape: BoxShape.circle)),
                    const SizedBox(width: 5),
                    Text(topRight!, style: mono(8, Rc.grey, ls: 2)),
                  ]),
                ]),
                const SizedBox(height: 8),
                Container(height: 1, color: Rc.hair),
              ],
              Expanded(child: child),
              if (frame) ...[
                Container(height: 1, color: Rc.hair),
                const SizedBox(height: 8),
                Row(children: [
                  Text(bottomLeft ?? '', style: mono(8, Rc.grey, ls: 2)),
                  const Spacer(),
                  if (total > 0)
                    Row(children: [
                      for (var i = 0; i < total; i++)
                        Container(
                          width: 14, height: 1.5,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          color: i == step ? Rc.orangeHot : Rc.hairStrong,
                        ),
                    ]),
                  const Spacer(),
                  Text(bottomRight ?? '', style: mono(8, Rc.grey, ls: 2)),
                ]),
                const SizedBox(height: 6),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// ليبل برتقالي صغير فوق العنوان.
class RdLabel extends StatelessWidget {
  final String text;
  final Color color;
  const RdLabel(this.text, {super.key, this.color = Rc.orange});
  @override
  Widget build(BuildContext context) => Text(text, style: mono(9, color, ls: 2.4, w: FontWeight.w500));
}

/// العنوان الكبير بالسيريف.
class RdTitle extends StatelessWidget {
  final String text;
  final double size;
  final Color color;
  final TextAlign align;
  const RdTitle(this.text, {super.key, this.size = 44, this.color = Rc.white, this.align = TextAlign.right});
  @override
  Widget build(BuildContext context) => Text(text, textAlign: align, style: serif(size, color, h: 1.02, ls: -0.6));
}

/// الرقم البطل: برتقالي ضخم + وحدة رمادية صغيرة.
class RdHeroNumber extends StatelessWidget {
  final String value;
  final String unit;
  final double size;
  final bool alignEnd;
  const RdHeroNumber({super.key, required this.value, required this.unit, this.size = 62, this.alignEnd = false});
  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: alignEnd ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(value, style: serif(size, Rc.orangeHot, h: 0.92, ls: -1.5)),
          Padding(
            padding: const EdgeInsets.only(bottom: 8, right: 8),
            child: Text(unit, style: mono(10, Rc.grey, ls: 1.4)),
          ),
        ],
      );
}

class RdRule extends StatelessWidget {
  final double gap;
  const RdRule({super.key, this.gap = 0});
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.symmetric(vertical: gap),
        child: Container(height: 1, color: Rc.hair),
      );
}

/// صف في قايمة: رقم مونو + عنوان سيريف + قيمة.
class RdLine extends StatelessWidget {
  final String title;
  final String? sub;
  final String? value;
  final String? tag;
  final Color? tagColor;
  final bool last;
  const RdLine({super.key, required this.title, this.sub, this.value, this.tag, this.tagColor, this.last = false});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(border: last ? null : const Border(bottom: BorderSide(color: Rc.hair))),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(title, style: serif(17, Rc.white, h: 1.2, ls: -0.2), maxLines: 1, overflow: TextOverflow.ellipsis)),
                if (tag != null) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      border: Border.all(color: (tagColor ?? Rc.orange).withValues(alpha: 0.55)),
                    ),
                    child: Text(tag!, style: mono(7.5, tagColor ?? Rc.orange, ls: 1.2)),
                  ),
                ],
              ]),
              if (sub != null) Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(sub!, style: mono(8.5, Rc.grey, ls: 1.1), maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ]),
          ),
          if (value != null) Text(value!, style: mono(11, Rc.white, ls: 0.6, w: FontWeight.w500)),
        ]),
      );
}

/// زر أساسي: برتقالي مصمت، حواف حادة، نص سيريف أسود.
class RdAction extends StatelessWidget {
  final String label;
  final bool outline;
  final bool small;
  const RdAction(this.label, {super.key, this.outline = false, this.small = false});
  @override
  Widget build(BuildContext context) => Container(
        height: small ? 40 : 54,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: outline ? Colors.transparent : Rc.orangeHot,
          border: outline ? Border.all(color: Rc.hairStrong) : null,
        ),
        child: Text(label, style: serif(small ? 14 : 18, outline ? Rc.white : const Color(0xFF120A05), w: FontWeight.w700, h: 1.0, ls: 0)),
      );
}

/// شريط تنقّل: ليبلات مونو صغيرة + شرطة برتقالي تحت النشط. مفيش أيقونات ولا كروت.
class RdNav extends StatelessWidget {
  final int active;
  const RdNav({super.key, this.active = 0});
  @override
  Widget build(BuildContext context) {
    const items = ['الرئيسية', 'الفواتير', 'إضافة', 'الأصناف', 'التقارير'];
    return Container(
      padding: const EdgeInsets.only(top: 12, bottom: 4),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: Rc.hair))),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (var i = 0; i < items.length; i++)
            Column(children: [
              Container(
                height: 1.5, width: 18,
                color: i == active ? Rc.orangeHot : Colors.transparent,
              ),
              const SizedBox(height: 8),
              Text(items[i], style: mono(9, i == active ? Rc.white : Rc.grey, ls: 0.8)),
            ]),
        ],
      ),
    );
  }
}

/// حقل إدخال بلا صندوق: خط سفلي فقط، زي تحرير سينمائي.
class RdInput extends StatelessWidget {
  final String label;
  final String? value;
  final String hint;
  final bool big;
  const RdInput({super.key, required this.label, required this.hint, this.value, this.big = false});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: mono(8.5, Rc.grey, ls: 1.6)),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.only(bottom: 9),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Rc.hairStrong))),
          child: Text(value ?? hint, style: serif(big ? 26 : 19, value == null ? Rc.grey : Rc.white, h: 1.1)),
        ),
      ]);
}
