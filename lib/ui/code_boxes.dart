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
    final boxW = widget.length > 5 ? 50.0 : 64.0;
    final totalW = widget.length * boxW + (widget.length - 1) * 10;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => focus.requestFocus(),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // حقل نص حقيقي شفاف: هو اللي بيفتح كيبورد النظام وبيستقبل اللصق والمسح.
          SizedBox(
            width: totalW,
            height: 70,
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
          IgnorePointer(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(widget.length, (i) {
                final filled = i < text.length;
                final isActive = i == active && !widget.hasError;
                return Container(
                  key: Key('code_box_$i'),
                  width: boxW,
                  height: 70,
                  margin: EdgeInsets.only(left: i == 0 ? 0 : 10),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isActive ? p.accSoft : p.surf,
                    borderRadius: BorderRadius.circular(T.rBtnSm),
                    border: Border.all(
                      color: widget.hasError
                          ? p.bad
                          : isActive
                              ? p.acc
                              : p.ink3.withValues(alpha: 0.45),
                      width: isActive || widget.hasError ? 2 : 1.4,
                    ),
                  ),
                  child: Text(
                    filled ? text[i] : '',
                    style: ts(26, 700, p.ink),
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
