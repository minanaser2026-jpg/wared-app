import 'package:flutter/material.dart';
import 'rd_kit.dart';

/// لوحة أرقام داخل الشاشة (مفيش كيبورد نظام). أرقام لاتينية مونو زي المرجع.
class RdPad extends StatelessWidget {
  const RdPad({super.key});
  @override
  Widget build(BuildContext context) {
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', 'لصق', '0', '⌫'];
    return Column(
      children: [
        for (var r = 0; r < 4; r++)
          Container(
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: Rc.hair))),
            child: Row(
              children: [
                for (var i = 0; i < 3; i++)
                  Expanded(
                    child: Container(
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        border: i < 2 ? const Border(left: BorderSide(color: Rc.hair)) : null,
                      ),
                      child: keys[r * 3 + i] == '⌫'
                          ? const Icon(Icons.backspace_outlined, size: 17, color: Rc.grey)
                          : Text(keys[r * 3 + i],
                              style: keys[r * 3 + i] == 'لصق'
                                  ? mono(9, Rc.grey, ls: 1.4)
                                  : serif(26, Rc.white, h: 1.0, ls: 0)),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// خانات الكود: شرطات سفلية فقط.
class RdSlots extends StatelessWidget {
  final int filled;
  final int total;
  const RdSlots({super.key, this.filled = 0, this.total = 6});
  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (var i = 0; i < total; i++)
            Column(children: [
              Text(i < filled ? '•' : '', style: serif(30, Rc.orangeHot, h: 0.8)),
              Container(
                width: 34, height: 1.5,
                color: i < filled ? Rc.orangeHot : Rc.hairStrong,
              ),
            ]),
        ],
      );
}
