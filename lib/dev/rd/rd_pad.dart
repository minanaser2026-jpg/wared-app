import 'package:flutter/material.dart';
import 'rd_kit.dart';

/// لوحة أرقام داخل الشاشة (مفيش كيبورد نظام).
class RdPad extends StatelessWidget {
  final Rd p;
  final Color? ink;
  const RdPad({super.key, required this.p, this.ink});
  @override
  Widget build(BuildContext context) {
    const keys = ['١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩', 'لصق', '٠', '⌫'];
    final c = ink ?? p.ink;
    return Column(
      children: [
        for (var r = 0; r < 4; r++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < 3; i++)
                  Builder(builder: (_) {
                    final k = keys[r * 3 + i];
                    final isNum = k.length == 1 && k != '⌫';
                    return Container(
                      width: 96,
                      height: 54,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isNum ? p.surf : Colors.transparent,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: isNum ? p.line : Colors.transparent),
                      ),
                      child: k == '⌫'
                          ? Icon(Icons.backspace_outlined, size: 20, color: p.ink3)
                          : Text(k,
                              style: rdT(isNum ? 22 : 13, isNum ? FontWeight.w600 : FontWeight.w500,
                                  isNum ? c : p.ink3)),
                    );
                  }),
              ],
            ),
          ),
      ],
    );
  }
}

/// نقط الكود.
class RdDots extends StatelessWidget {
  final Rd p;
  final int filled;
  final int total;
  const RdDots({super.key, required this.p, this.filled = 0, this.total = 6});
  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < total; i++)
            Container(
              width: 16, height: 16,
              margin: const EdgeInsets.symmetric(horizontal: 7),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < filled ? p.gold : Colors.transparent,
                border: Border.all(color: i < filled ? p.gold : p.ink3, width: 1.6),
              ),
            ),
        ],
      );
}
