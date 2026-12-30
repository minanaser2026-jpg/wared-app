import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/theme.dart';
import '../theme/tokens.dart';
import 'widgets.dart';

/// صف خانات الكود على نمط التطبيقات الكبيرة: رقم كبير فوق خط رفيع، والخانة
/// النشطة ليها خط ومؤشر بلون التطبيق. الكتابة من الكيبورد الخاص بالشاشة،
/// والضغط المطول على الصف بيلصق الكود من الحافظة ويوزّع أرقامه من الشمال.
class CodeBoxes extends StatefulWidget {
  const CodeBoxes({
    super.key,
    required this.length,
    required this.value,
    required this.onPasted,
    this.hasError = false,
    this.onFeedback,
  });

  final int length;
  final String value;
  final ValueChanged<String> onPasted;
  final bool hasError;

  /// رسالة قصيرة للمستخدم: «تم اللصق» أو إن الحافظة مفيهاش كود.
  final ValueChanged<String>? onFeedback;

  @override
  State<CodeBoxes> createState() => _CodeBoxesState();
}

class _CodeBoxesState extends State<CodeBoxes> {
  /// ضغط مطول بنديره بنفسنا بدل ما نعتمد على الـgesture arena: جوه قائمة
  /// بتتحرك، الـscroll بيسرق الإيماءة وأول حركة صغيرة بتلغي الضغط المطول —
  /// وده اللي كان بيخلي اللصق مايشتغلش على تليفون مينا.
  Timer? _timer;
  Offset? _down;

  static const _holdMs = 420;
  static const _slop = 26.0;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startHold(PointerDownEvent e) {
    _down = e.position;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: _holdMs), _askPaste);
  }

  /// الضغط المطول بيعرض اختيار «لصق» — اللصق نفسه بيحصل بضغطة من المستخدم،
  /// زي أي خانة نص عادية. مفيش لصق تلقائي.
  Future<void> _askPaste() async {
    if (!mounted) return;
    final box = context.findRenderObject() as RenderBox?;
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (box == null || overlay == null) return;
    final topLeft = box.localToGlobal(Offset.zero, ancestor: overlay);
    final bottomRight = box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay);
    // القائمة بتتفتح تحت الخانات في النص، مش فوقهم — عشان تبان كاملة
    // ومتتقصش من حرف الشاشة.
    final anchor = Rect.fromCenter(
      center: Offset((topLeft.dx + bottomRight.dx) / 2, bottomRight.dy + 10),
      width: 1,
      height: 1,
    );
    final position = RelativeRect.fromRect(anchor, Offset.zero & overlay.size);
    final p = Pal.of(context);
    final choice = await showMenu<String>(
      context: context,
      position: position,
      color: p.surf,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.rBtn)),
      items: [
        PopupMenuItem<String>(
          value: 'paste',
          height: 44,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              WSym('content_paste', size: 18, color: p.acc),
              const SizedBox(width: 8),
              Text('لصق', style: ts(14, 600, p.ink)),
            ],
          ),
        ),
      ],
    );
    if (choice == 'paste') await _paste();
  }

  void _move(PointerMoveEvent e) {
    final start = _down;
    if (start != null && (e.position - start).distance > _slop) {
      _timer?.cancel();
      _down = null;
    }
  }

  void _end() {
    _timer?.cancel();
    _down = null;
  }

  Future<void> _paste() async {
    if (!mounted) return;
    String raw = '';
    try {
      raw = (await Clipboard.getData('text/plain'))?.text ?? '';
    } catch (_) {
      raw = '';
    }
    final digits = _latinDigits(raw).replaceAll(RegExp('[^0-9]'), '');
    if (digits.isEmpty) {
      widget.onFeedback?.call('مفيش كود في الحافظة');
      return;
    }
    final filled = digits.length > widget.length ? digits.substring(0, widget.length) : digits;
    widget.onPasted(filled);
    widget.onFeedback?.call('تم اللصق');
  }

  /// الأرقام العربية (٠١٢…) والفارسية (۰۱۲…) بتتحوّل لأرقام لاتينية قبل
  /// الفلترة، لأن الكود اللي بيتنسخ من رسالة واتساب غالبًا بأرقام عربية.
  static String _latinDigits(String s) {
    final b = StringBuffer();
    for (final ch in s.split('')) {
      final c = ch.codeUnitAt(0);
      if (c >= 0x0660 && c <= 0x0669) {
        b.write(c - 0x0660);
      } else if (c >= 0x06F0 && c <= 0x06F9) {
        b.write(c - 0x06F0);
      } else {
        b.write(ch);
      }
    }
    return b.toString();
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final text = widget.value;
    final length = widget.length;
    final active = text.length < length ? text.length : length - 1;

    return LayoutBuilder(builder: (ctx, box) {
      // العرض والمسافات بيتحسبوا من عرض الشاشة الفعلي، عشان ٦ خانات تدخل
      // جوه نفس هوامش باقي الشاشة على أي موبايل.
      final maxW = box.maxWidth.isFinite ? box.maxWidth : 320.0;
      final gap = length > 5 ? 14.0 : 26.0;
      final slot = ((maxW - (length - 1) * gap) / length).clamp(26.0, 56.0);
      final totalW = length * slot + (length - 1) * gap;

      return Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _startHold,
        onPointerMove: _move,
        onPointerUp: (_) => _end(),
        onPointerCancel: (_) => _end(),
        child: SizedBox(
          width: totalW,
          height: 58,
          // الأرقام من الشمال لليمين مهما كانت لغة الواجهة.
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(length, (i) {
                final filled = i < text.length;
                final isActive = i == active;
                return Container(
                  key: Key('code_box_$i'),
                  margin: EdgeInsets.only(left: i == 0 ? 0 : gap),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: 40,
                        width: slot,
                        child: Center(
                          child: filled
                              ? Text(text[i], style: ts(26, 700, p.ink))
                              : (isActive && !widget.hasError)
                                  ? Container(width: 2.5, height: 26, color: p.acc)
                                  : const SizedBox.shrink(),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        height: 2,
                        width: slot,
                        decoration: BoxDecoration(
                          color: widget.hasError
                              ? p.bad
                              : isActive
                                  ? p.acc
                                  : p.line,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
        ),
      );
    });
  }
}
