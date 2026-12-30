import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/theme.dart';
import '../theme/tokens.dart';
import 'widgets.dart';

/// صف خانات الكود على نمط التطبيقات الكبيرة: رقم كبير فوق خط رفيع، والخانة
/// النشطة ليها خط ومؤشر بلون التطبيق. الكتابة من الكيبورد الخاص بالشاشة،
/// والضغط المطول على الصف بيلصق الكود من الحافظة ويوزّع أرقامه من الشمال.
class CodeBoxes extends StatelessWidget {
  const CodeBoxes({
    super.key,
    required this.length,
    required this.value,
    required this.onPasted,
    this.hasError = false,
  });

  final int length;
  final String value;
  final ValueChanged<String> onPasted;
  final bool hasError;

  Future<void> _paste(BuildContext context) async {
    final data = await Clipboard.getData('text/plain');
    final digits = (data?.text ?? '').replaceAll(RegExp('[^0-9]'), '');
    if (digits.isEmpty) return;
    final merged = value + digits;
    onPasted(merged.length > length ? merged.substring(0, length) : merged);
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final text = value;
    final active = text.length < length ? text.length : length - 1;

    return LayoutBuilder(builder: (ctx, box) {
      // العرض والمسافات بيتحسبوا من عرض الشاشة الفعلي، عشان ٦ خانات تدخل
      // جوه نفس هوامش باقي الشاشة على أي موبايل.
      final maxW = box.maxWidth.isFinite ? box.maxWidth : 320.0;
      final gap = length > 5 ? 14.0 : 26.0;
      final slot = ((maxW - (length - 1) * gap) / length).clamp(26.0, 56.0);
      final totalW = length * slot + (length - 1) * gap;

      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPress: () => _paste(context),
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
                              : (isActive && !hasError)
                                  ? Container(width: 2.5, height: 26, color: p.acc)
                                  : const SizedBox.shrink(),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        height: 2,
                        width: slot,
                        decoration: BoxDecoration(
                          color: hasError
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
