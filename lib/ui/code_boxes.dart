import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/theme.dart';
import '../theme/tokens.dart';
import 'widgets.dart';

/// خانات إدخال كود حديثة على نمط التطبيقات الكبيرة (تيك توك/جوجل):
/// أرقام على خط رفيع، الضغط على الصف بيفتح كيبورد الموبايل، واللصق بالضغط
/// المطول بيوزّع أرقام الكود على الخانات من الشمال لليمين.
class CodeBoxes extends StatefulWidget {
  const CodeBoxes({
    super.key,
    required this.length,
    required this.onCompleted,
    this.onChanged,
    this.autofocus = false,
    this.hasError = false,
  });

  final int length;
  final ValueChanged<String> onCompleted;
  final ValueChanged<String>? onChanged;
  final bool autofocus;
  final bool hasError;

  @override
  State<CodeBoxes> createState() => CodeBoxesState();
}

class CodeBoxesState extends State<CodeBoxes> {
  final TextEditingController controller = TextEditingController();
  final FocusNode focus = FocusNode();

  String get value => controller.text;

  @override
  void initState() {
    super.initState();
    controller.addListener(_onText);
    if (widget.autofocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openKeyboard();
      });
    }
  }

  void _onText() {
    final digits = controller.text.replaceAll(RegExp('[^0-9]'), '');
    if (digits != controller.text) {
      controller.value = TextEditingValue(
        text: digits,
        selection: TextSelection.collapsed(offset: digits.length),
      );
      return;
    }
    widget.onChanged?.call(digits);
    setState(() {});
    if (digits.length == widget.length) widget.onCompleted(digits);
  }

  /// فتح كيبورد الموبايل فورًا: تركيز على الحقل + أمر إظهار الكيبورد.
  void _openKeyboard() {
    focus.requestFocus();
    SystemChannels.textInput.invokeMethod<void>('TextInput.show');
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData('text/plain');
    final digits = (data?.text ?? '').replaceAll(RegExp('[^0-9]'), '');
    if (digits.isEmpty) return;
    final merged = controller.text + digits;
    final clipped = merged.length > widget.length ? merged.substring(0, widget.length) : merged;
    controller.value = TextEditingValue(
      text: clipped,
      selection: TextSelection.collapsed(offset: clipped.length),
    );
    _openKeyboard();
  }

  void clear() {
    controller.clear();
    _openKeyboard();
  }

  @override
  void dispose() {
    controller.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final text = controller.text;
    final active = text.length < widget.length ? text.length : widget.length - 1;

    return LayoutBuilder(builder: (ctx, box) {
      final n = widget.length;
      // المسافات والعرض بيتحسبوا من عرض الشاشة الفعلي، عشان ٦ خانات تدخل
      // جوه نفس هوامش باقي الشاشة على أي موبايل.
      final maxW = box.maxWidth.isFinite ? box.maxWidth : 320.0;
      final gap = n > 5 ? 12.0 : 26.0;
      final slot = ((maxW - (n - 1) * gap) / n).clamp(26.0, 56.0);
      final totalW = n * slot + (n - 1) * gap;

      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _openKeyboard,
        onLongPress: _pasteFromClipboard,
        child: SizedBox(
          width: totalW,
          height: 78,
          child: Stack(
            children: [
              // حقل نص حقيقي شفاف: بيفتح كيبورد النظام وبيستقبل الكتابة والمسح.
              IgnorePointer(
                child: SizedBox(
                  width: totalW,
                  height: 78,
                  child: TextField(
                    key: const Key('code_field'),
                    controller: controller,
                    focusNode: focus,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(widget.length),
                    ],
                    showCursor: false,
                    style: const TextStyle(color: Colors.transparent, fontSize: 1),
                    cursorColor: Colors.transparent,
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      counterText: '',
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ),
              // الخانات من الشمال لليمين مهما كانت لغة الواجهة.
              Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(n, (i) {
                    final filled = i < text.length;
                    final isActive = i == active;
                    return Container(
                      key: Key('code_box_$i'),
                      margin: EdgeInsets.only(left: i == 0 ? 0 : gap),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            height: 50,
                            width: slot,
                            child: Center(
                              child: filled
                                  ? Text(text[i], style: ts(26, 700, p.ink))
                                  : (isActive && !widget.hasError)
                                      ? Container(width: 2.5, height: 30, color: p.acc)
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
            ],
          ),
        ),
      );
    });
  }
}
