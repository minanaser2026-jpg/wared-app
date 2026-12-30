import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/theme.dart';
import '../theme/tokens.dart';
import 'widgets.dart';

/// خانات إدخال كود حديثة: مربعات حقيقية قابلة للضغط، الضغط عليها بيفتح
/// كيبورد الموبايل نفسه، واللصق بيوزّع أرقام الكود على الخانات بالترتيب،
/// والمسح بيرجّع آخر رقم. كل الرسم بلون وخطوط التطبيق.
class CodeBoxes extends StatefulWidget {
  const CodeBoxes({
    super.key,
    required this.length,
    required this.onCompleted,
    this.onChanged,
    this.autofocus = true,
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
        if (mounted) focus.requestFocus();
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

  /// تفريغ الخانات بعد كود غلط.
  void clear() {
    controller.clear();
    focus.requestFocus();
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData('text/plain');
    final digits = (data?.text ?? '').replaceAll(RegExp('[^0-9]'), '');
    if (digits.isEmpty) return;
    final merged = (controller.text + digits);
    final clipped = merged.length > widget.length ? merged.substring(0, widget.length) : merged;
    controller.value = TextEditingValue(
      text: clipped,
      selection: TextSelection.collapsed(offset: clipped.length),
    );
    focus.requestFocus();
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
    final boxW = 48.0;
    final totalW = widget.length * boxW + (widget.length - 1) * 34;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => focus.requestFocus(),
      // الضغط المطول بيلصق الكود من الحافظة وبيوزّع أرقامه على الخانات.
      onLongPress: _pasteFromClipboard,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // حقل نص حقيقي شفاف: هو اللي بيفتح كيبورد النظام. مقفول على اللمس
          // عن قصد، عشان الضغط والضغط المطول يتعاملوا معاهم فوقه في مكان واحد.
          IgnorePointer(
            child: SizedBox(
            width: totalW,
            height: 54,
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
          IgnorePointer(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(widget.length, (i) {
                final filled = i < text.length;
                final isActive = i == active;
                return Container(
                  key: Key('code_box_$i'),
                  margin: EdgeInsets.only(left: i == 0 ? 0 : 34),
                  child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: 46,
                      width: 44,
                      child: Center(
                        child: filled
                            ? Text(text[i], style: ts(28, 700, p.ink))
                            : (isActive && !widget.hasError)
                                ? Container(
                                    width: 2.5,
                                    height: 30,
                                    color: p.acc,
                                  )
                                : const SizedBox.shrink(),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      height: 2,
                      width: 48,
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
    );
  }
}
