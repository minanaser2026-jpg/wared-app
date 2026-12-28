import 'dart:math' as math;
import 'dart:ui' show FontVariation;
import 'package:flutter/material.dart';
import '../core/format.dart';
import '../theme/theme.dart';
import '../theme/tokens.dart';
import '../services/system_insets.dart';

/// أيقونة Material Symbols Rounded (خط رموز بروابط حرفية)
class WSym extends StatelessWidget {
  final String name;
  final double size;
  final Color? color;
  final double fill;
  final double weight;
  const WSym(this.name, {super.key, this.size = 24, this.color, this.fill = 0, this.weight = 400});

  @override
  Widget build(BuildContext context) {
    final c = color ?? DefaultTextStyle.of(context).style.color ?? Pal.of(context).ink;
    return Text(
      name,
      textDirection: TextDirection.ltr,
      style: TextStyle(
        fontFamily: 'MSymbols',
        fontSize: size,
        height: 1,
        color: c,
        fontVariations: [
          FontVariation('FILL', fill),
          FontVariation('wght', weight),
          FontVariation('opsz', size),
        ],
        fontFeatures: const [FontFeature.enable('liga')],
      ),
    );
  }
}

class Ltr extends StatelessWidget {
  final String text;
  final TextStyle? style;
  const Ltr(this.text, {super.key, this.style});
  @override
  Widget build(BuildContext context) => Text(iso(text), style: style, textDirection: TextDirection.ltr);
}

/// مبلغ + عملة كعنصرين منفصلين
class Money extends StatelessWidget {
  final int minor;
  final double size;
  final int weight;
  final Color? color;
  final String currency;
  final bool showCurrency;
  final double currencySize;
  const Money(this.minor,
      {super.key,
      this.size = 15,
      this.weight = 600,
      this.color,
      this.currency = 'ج.م',
      this.showCurrency = true,
      this.currencySize = 13});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final c = color ?? p.ink;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(iso(moneyMinor(minor)), style: ts(size, weight, c, spacing: -0.3), textDirection: TextDirection.ltr),
        if (showCurrency) ...[
          const SizedBox(width: 4),
          Text(currency, style: ts(currencySize, 600, color ?? p.ink2)),
        ],
      ],
    );
  }
}

class WCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;
  final Color? color;
  final bool shadow;
  final Gradient? gradient;
  const WCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
    this.radius = T.rCard,
    this.onTap,
    this.color,
    this.shadow = true,
    this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final content = Container(
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? p.surf) : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: shadow ? T.sh(p.brightness) : null,
        border: Border.all(color: T.hair(p.brightness), width: 1),
      ),
      padding: padding,
      child: child,
    );
    if (onTap == null) return content;
    return GestureDetector(onTap: onTap, behavior: HitTestBehavior.opaque, child: content);
  }
}

enum PillKind { acc, ok, warn, bad, ne, gh }

class WPill extends StatelessWidget {
  final String text;
  final PillKind kind;
  final double? height;
  const WPill(this.text, {super.key, this.kind = PillKind.acc, this.height});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    late Color bg;
    late Color fg;
    switch (kind) {
      case PillKind.acc:
        bg = p.accSoft;
        fg = p.acc2;
        break;
      case PillKind.ok:
        bg = p.okSoft;
        fg = p.ok;
        break;
      case PillKind.warn:
        bg = p.warnSoft;
        fg = p.warn;
        break;
      case PillKind.bad:
        bg = p.badSoft;
        fg = p.bad;
        break;
      case PillKind.ne:
        bg = p.surf2;
        fg = p.ink2;
        break;
      case PillKind.gh:
        bg = Colors.white.withValues(alpha: 0.10);
        fg = Colors.white;
        break;
    }
    return Container(
      height: height ?? 26,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(T.rPill),
        border: kind == PillKind.ne ? Border.all(color: T.hair(p.brightness)) : null,
      ),
      child: Text(text, style: ts(11.5, 600, fg)),
    );
  }
}

class WIt extends StatelessWidget {
  final String icon;
  final PillKind kind;
  final double size;
  const WIt(this.icon, {super.key, this.kind = PillKind.acc, this.size = 44});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    late Color bg;
    late Color fg;
    switch (kind) {
      case PillKind.acc:
        bg = p.accSoft;
        fg = p.acc2;
        break;
      case PillKind.ok:
        bg = p.okSoft;
        fg = p.ok;
        break;
      case PillKind.warn:
        bg = p.warnSoft;
        fg = p.warn;
        break;
      case PillKind.bad:
        bg = p.badSoft;
        fg = p.bad;
        break;
      case PillKind.ne:
      case PillKind.gh:
        bg = p.surf2;
        fg = p.ink2;
        break;
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(T.rIt)),
      alignment: Alignment.center,
      child: WSym(icon, size: 24, color: fg),
    );
  }
}

class WBtn extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool primary;
  final String? icon;
  final double height;
  final bool expand;

  /// هامش داخلي أفقي — بينقص في الصفوف اللي فيها أكتر من زرار على شاشة ضيقة.
  final double pad;
  const WBtn(this.label,
      {super.key,
      this.onPressed,
      this.primary = true,
      this.icon,
      this.height = 56,
      this.expand = true,
      this.pad = 18});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final enabled = onPressed != null;
    final bg = primary ? p.acc : p.surf;
    final fg = primary ? p.accInk : p.ink;
    final child = Container(
      height: height,
      padding: EdgeInsets.symmetric(horizontal: pad),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(height <= 48 ? T.rBtnSm : T.rBtn),
        border: primary ? null : Border.all(color: T.hair(p.brightness)),
        boxShadow: primary
            // هالة خفيفة جوّه مساحة الزرار نفسها — مش وهج أزرق كبير بيغطي اللي تحته.
            ? const [BoxShadow(color: Color(0x332549FF), offset: Offset(0, 4), blurRadius: 10, spreadRadius: -6)]
            : T.sh(p.brightness),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            WSym(icon!, size: height <= 52 ? 20 : 24, color: fg),
            SizedBox(width: height <= 52 ? 6 : 10)
          ],
          Flexible(child: Text(label, style: ts(height <= 48 ? 14 : 16, 600, fg), maxLines: 1, overflow: TextOverflow.ellipsis)),
        ],
      ),
    );
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: GestureDetector(
        onTap: onPressed,
        child: expand ? SizedBox(width: double.infinity, child: child) : child,
      ),
    );
  }
}

class WSquareBtn extends StatelessWidget {
  final String icon;
  final VoidCallback? onPressed;
  final double size;
  final bool primary;
  const WSquareBtn(this.icon, {super.key, this.onPressed, this.size = 56, this.primary = false});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: primary ? p.acc : p.surf,
          borderRadius: BorderRadius.circular(T.rBtn),
          border: primary ? null : Border.all(color: T.hair(p.brightness)),
          boxShadow: T.sh(p.brightness),
        ),
        alignment: Alignment.center,
        child: WSym(icon, size: 24, color: primary ? p.accInk : p.ink),
      ),
    );
  }
}

class WIconBtn extends StatelessWidget {
  final String icon;
  final VoidCallback? onPressed;
  final bool badge;
  const WIconBtn(this.icon, {super.key, this.onPressed, this.badge = false});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: p.surf,
          borderRadius: BorderRadius.circular(T.rBtnSm),
          border: Border.all(color: T.hair(p.brightness)),
          boxShadow: T.sh(p.brightness),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            WSym(icon, size: 24, color: p.ink),
            if (badge)
              Positioned(
                top: 11,
                right: 12,
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(color: p.bad, shape: BoxShape.circle),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class SRow extends StatelessWidget {
  final String? icon;
  final PillKind iconKind;
  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showChevron;
  const SRow({
    super.key,
    this.icon,
    this.iconKind = PillKind.acc,
    this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.showChevron = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: [
            leading ?? (icon != null ? WIt(icon!, kind: iconKind) : const SizedBox.shrink()),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: ts(14.5, 600, p.ink), maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (subtitle != null) ...[
                    const SizedBox(height: 3),
                    Text(subtitle!, style: ts(12.5, 500, p.ink2), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 10), trailing!],
            if (showChevron) ...[
              const SizedBox(width: 6),
              WSym('chevron_left', size: 20, color: p.ink3),
            ],
          ],
        ),
      ),
    );
  }
}

class WDivider extends StatelessWidget {
  const WDivider({super.key});
  @override
  Widget build(BuildContext context) => Container(height: 1, color: Pal.of(context).line2);
}

class WField extends StatelessWidget {
  final String label;
  final String? value;
  final String hint;
  final String? icon;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool ltr;
  final String? helper;
  const WField({
    super.key,
    required this.label,
    this.value,
    this.hint = '',
    this.icon,
    this.trailing,
    this.onTap,
    this.ltr = false,
    this.helper,
  });

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final shown = (value == null || value!.isEmpty) ? hint : value!;
    final empty = value == null || value!.isEmpty;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label, style: ts(12, 600, p.ink3)),
                  const SizedBox(height: 4),
                  Text(
                    ltr && !empty ? iso(shown) : shown,
                    style: ts(15, 600, empty ? p.ink3 : p.ink),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (helper != null) ...[
                    const SizedBox(height: 6),
                    Text(helper!, style: ts(11.5, 500, p.ink3)),
                  ],
                ],
              ),
            ),
            if (icon != null) ...[const SizedBox(width: 8), WSym(icon!, size: 22, color: p.ink3)],
            if (trailing != null) trailing!,
          ],
        ),
      ),
    );
  }
}

class WSeg extends StatelessWidget {
  final List<String> items;
  final int index;
  final ValueChanged<int> onChanged;
  const WSeg({super.key, required this.items, required this.index, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: p.surf2, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(i),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(
                    color: i == index ? p.surf : Colors.transparent,
                    borderRadius: BorderRadius.circular(11),
                    boxShadow: i == index
                        ? const [BoxShadow(color: Color(0x1A0B1220), offset: Offset(0, 1), blurRadius: 3)]
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: Text(items[i], style: ts(12.5, 600, i == index ? p.ink : p.ink2)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class WFilterChips extends StatelessWidget {
  final List<String> items;
  final int index;
  final ValueChanged<int> onChanged;
  const WFilterChips({super.key, required this.items, required this.index, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            GestureDetector(
              onTap: () => onChanged(i),
              child: Container(
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: i == index ? p.acc : p.surf,
                  borderRadius: BorderRadius.circular(T.rPill),
                  border: i == index ? null : Border.all(color: T.hair(p.brightness)),
                ),
                child: Text(items[i], style: ts(12.5, 600, i == index ? p.accInk : p.ink2)),
              ),
            ),
            if (i != items.length - 1) const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

class WSearchField extends StatefulWidget {
  final String hint;
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;

  /// لو موجود، بيظهر زر كاميرا في آخر الحقل بيمسح باركود ويرجّع الكود.
  final Future<String?> Function()? onScan;
  const WSearchField(
      {super.key, required this.hint, required this.onChanged, this.controller, this.onScan});
  @override
  State<WSearchField> createState() => _WSearchFieldState();
}

class _WSearchFieldState extends State<WSearchField> {
  late TextEditingController c = widget.controller ?? TextEditingController();
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: p.surf,
        borderRadius: BorderRadius.circular(T.rField),
        border: Border.all(color: T.hair(p.brightness)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 15),
      child: Row(
        children: [
          WSym('search', size: 22, color: p.ink3),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: c,
              onChanged: widget.onChanged,
              style: ts(14, 500, p.ink),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: widget.hint,
                hintStyle: ts(14, 500, p.ink3),
              ),
            ),
          ),
          if (widget.onScan != null)
            IconButton(
              tooltip: 'امسح الباركود بالكاميرا',
              visualDensity: VisualDensity.compact,
              onPressed: () async {
                final code = await widget.onScan!();
                if (code == null) return;
                c.text = code;
                widget.onChanged(code);
              },
              icon: WSym('barcode_scanner', size: 22, color: p.acc),
            ),
        ],
      ),
    );
  }
}

class WEmpty extends StatelessWidget {
  final String icon;
  final String title;
  final String body;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  const WEmpty({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.primaryLabel,
    this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            WIconFrame(icon, size: 96, radius: 32),
            const SizedBox(height: 22),
            Text(title, style: ts(19, 600, p.ink), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 250),
              child: Text(body,
                  style: ts(14, 500, p.ink2, height: 1.5), textAlign: TextAlign.center),
            ),
            if (primaryLabel != null) ...[
              const SizedBox(height: 22),
              WBtn(primaryLabel!, onPressed: onPrimary, height: 50, expand: false),
            ],
            if (secondaryLabel != null) ...[
              const SizedBox(height: 10),
              WBtn(secondaryLabel!, onPressed: onSecondary, primary: false, height: 50, expand: false),
            ],
          ],
        ),
      ),
    );
  }
}

class WNote extends StatelessWidget {
  final String icon;
  final String text;
  const WNote({super.key, required this.icon, required this.text});
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
      decoration: BoxDecoration(color: p.surf2, borderRadius: BorderRadius.circular(T.rField)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WSym(icon, size: 22, color: p.ink2),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: ts(12, 500, p.ink2, height: 1.65))),
        ],
      ),
    );
  }
}

class WAvatar extends StatelessWidget {
  final String name;
  final double size;
  const WAvatar(this.name, {super.key, this.size = 44});
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final t = name.trim();
    final ch = t.isEmpty ? '؟' : t.substring(0, 1);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: p.accSoft, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Text(ch, style: ts(size * 0.33, 700, p.acc2)),
    );
  }
}

class WHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final bool back;
  const WHeader({super.key, required this.title, this.subtitle, this.actions = const [], this.back = true});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 20, right: 20, top: 8, bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (back)
            GestureDetector(
              key: const Key('btn_back'),
              onTap: () => Navigator.of(context).maybePop(),
              child: Container(
                width: 44,
                height: 44,
                margin: const EdgeInsets.only(left: 2),
                alignment: Alignment.center,
                child: WSym('arrow_forward', size: 24, color: p.ink),
              ),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: ts(26, 700, p.ink, spacing: -0.6, height: 1.16)),
                if (subtitle != null) ...[
                  const SizedBox(height: 5),
                  Text(subtitle!, style: ts(12.5, 500, p.ink3), maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ],
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

class BottomBar extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const BottomBar({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(20, 14, 20, 18)});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Container(
      decoration: BoxDecoration(
        color: p.surf,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(T.rSheet)),
        boxShadow: const [BoxShadow(color: Color(0x8C0B1220), offset: Offset(0, -14), blurRadius: 34, spreadRadius: -26)],
      ),
      // الهامش السفلي من النظام الحقيقي (SafeArea بتعتمد على MediaQuery اللي
      // بيرجّع صفر على جهاز المستخدم، فالأزرار كانت بتنزل تحت شريط التنقل).
      padding: EdgeInsets.fromLTRB(padding.left, padding.top, padding.right,
          padding.bottom + SystemInsets.bottomOf(context)),
      child: child,
    );
  }
}

class WBarChart extends StatelessWidget {
  final List<double> values;
  final List<String> labels;
  final int selected;
  const WBarChart({super.key, required this.values, required this.labels, this.selected = -1});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final maxV = values.isEmpty ? 1.0 : values.reduce(math.max).clamp(1, double.infinity);
    return SizedBox(
      height: 118,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++) ...[
            Expanded(
              child: Column(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: FractionallySizedBox(
                        heightFactor: (values[i] / maxV).clamp(0.04, 1.0),
                        widthFactor: 1,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: i == selected ? p.acc : p.chart2,
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(7)),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 7),
                  SizedBox(
                    height: 13,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(labels[i],
                          maxLines: 1,
                          softWrap: false,
                          style: ts(9.5, 600, i == selected ? p.ink : p.ink3)),
                    ),
                  ),
                ],
              ),
            ),
            if (i != values.length - 1) const SizedBox(width: 7),
          ],
        ],
      ),
    );
  }
}

/// إطار أيقونة موحّد: الإطار والأيقونة بنسبة متوازنة (الأيقونة ~٦٢٪ من الإطار)
/// والتوسيط بصري مش هندسي (الحرف بينزل شعرة تحت المركز، فبنرفعه لفوق شوية).
class WIconFrame extends StatelessWidget {
  final String icon;
  final double size;
  final Color? color;
  final Color? bg;
  final Color? border;
  final double radius;
  final double iconRatio;
  const WIconFrame(
    this.icon, {
    super.key,
    this.size = 112,
    this.color,
    this.bg,
    this.border,
    this.radius = 34,
    this.iconRatio = 0.62,
  });

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final glyph = size * iconRatio;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg ?? p.accSoft,
        borderRadius: BorderRadius.circular(radius),
        border: border == null ? null : Border.all(color: border!),
      ),
      child: Center(
        child: Transform.translate(
          offset: Offset(0, -glyph * 0.03),
          child: WSym(icon, size: glyph, color: color ?? p.acc2, weight: 300),
        ),
      ),
    );
  }
}

/// شعار وارد — العلامة الرسمية (إيصال أبيض داخل حاوية متدرجة)
class BrandMark extends StatelessWidget {
  final double size;
  final bool onDark;
  const BrandMark({super.key, this.size = 44, this.onDark = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: onDark ? T.launchGrad : T.brandGrad,
        borderRadius: BorderRadius.circular(size * 27 / 96),
        border: onDark ? Border.all(color: const Color(0x29FFFFFF)) : null,
      ),
      child: Center(
        child: SizedBox(
          width: size * 0.46,
          height: size * 0.52,
          child: CustomPaint(painter: _ReceiptPainter()),
        ),
      ),
    );
  }
}

class _ReceiptPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final paint = Paint()..color = Colors.white;
    final path = Path();
    final r = w * 0.16;
    const teeth = 4;
    final toothH = h * 0.10;
    final bodyH = h - toothH;
    path.addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, bodyH), Radius.circular(r)));
    final step = w / (teeth * 2 - 1);
    path.moveTo(0, bodyH);
    for (var i = 0; i < teeth * 2 - 1; i++) {
      final x0 = i * step;
      if (i.isEven) {
        path.lineTo(x0 + step * 0.5, bodyH + toothH);
        path.lineTo(x0 + step, bodyH);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
    final dash = Paint()..color = const Color(0xE60B1220);
    final dash2 = Paint()..color = const Color(0xFF2549FF);
    final bw = w * 0.52;
    final bh = h * 0.055;
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH((w - bw) / 2, h * 0.30, bw, bh), Radius.circular(bh / 2)), dash);
    final bw2 = w * 0.26;
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH((w - bw2) / 2, h * 0.47, bw2, bh), Radius.circular(bh / 2)), dash2);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// وردمارك «وارد» بوزن 900 وتباعد مضغوط
class Wordmark extends StatelessWidget {
  final double size;
  final Color? color;
  const Wordmark({super.key, this.size = 34, this.color});
  @override
  Widget build(BuildContext context) {
    return Text(
      'وارد ون',
      style: TextStyle(
        fontFamily: 'NotoArabic',
        fontSize: size,
        height: 1.1,
        letterSpacing: size * -0.019,
        color: color ?? Pal.of(context).ink,
        fontVariations: const [FontVariation('wght', 900)],
      ),
    );
  }
}
