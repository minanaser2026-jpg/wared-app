import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:wared/theme/theme.dart';
import 'package:wared/theme/tokens.dart';
import 'package:wared/ui/widgets.dart';


// صور تصميم لإشعار التحديث — مش شاشات من التطبيق. بتترسم من نفس ألوان وخطوط
// التطبيق عشان مينا يختار شكل قبل ما نبنيه.
const notes = [
  'تحسين سرعة فتح الفواتير',
  'إصلاح اختفاء شعار المحل بعد إعادة التشغيل',
  'تنبيه عند نقص المخزون',
];

class Backdrop extends StatelessWidget {
  const Backdrop({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Container(
      color: p.bg,
      child: Column(
        children: [
          const SizedBox(height: 54),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Text('صباح الخير', style: ts(26, 700, p.ink)),
                const Spacer(),
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: p.surf,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: p.line),
                  ),
                  child: WSym('settings', size: 22, color: p.ink2),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Container(
              height: 150,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: p.hero,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('مبيعات اليوم', style: ts(12.5, 600, const Color(0xFF9DB0D8))),
                  const SizedBox(height: 6),
                  Text('0.00 ج.م', style: ts(30, 700, Colors.white)),
                  const Spacer(),
                  Text('لا مبيعات بعد اليوم', style: ts(12.5, 500, const Color(0xFF9DB0D8))),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// أ) شيت من تحت
class SheetDesign extends StatelessWidget {
  const SheetDesign({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Stack(
      children: [
        const Backdrop(),
        Positioned.fill(
          child: Container(color: const Color(0x66000000)),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            padding: const EdgeInsets.fromLTRB(22, 10, 22, 26),
            decoration: BoxDecoration(
              color: p.surf,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: p.line2,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: p.accSoft,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: WSym('system_update_alt', size: 26, color: p.acc),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('تحديث جديد متوفر', style: ts(18, 700, p.ink)),
                          const SizedBox(height: 3),
                          Text('الإصدار 1.0.4', style: ts(13, 500, p.ink3)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text('الجديد في هذا الإصدار', style: ts(13.5, 600, p.ink2)),
                const SizedBox(height: 10),
                for (final n in notes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          margin: const EdgeInsets.only(top: 7, left: 10),
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(color: p.acc, shape: BoxShape.circle),
                        ),
                        Expanded(child: Text(n, style: ts(14, 500, p.ink))),
                      ],
                    ),
                  ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    WSym('download', size: 18, color: p.ink3),
                    const SizedBox(width: 8),
                    Flexible(child: Text('حجم التحديث 1.4 ميجابايت', style: ts(13, 500, p.ink3))),
                  ],
                ),
                const SizedBox(height: 20),
                WBtn('تحديث الآن', onPressed: () {}),
                const SizedBox(height: 10),
                WBtn('لاحقًا', primary: false, height: 50, onPressed: () {}),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// ب) كارت في نص الشاشة
class DialogDesign extends StatelessWidget {
  const DialogDesign({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Stack(
      children: [
        const Backdrop(),
        Positioned.fill(child: Container(color: const Color(0x77000000))),
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 26),
            child: Container(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
              decoration: BoxDecoration(
                color: p.surf,
                borderRadius: BorderRadius.circular(26),
                boxShadow: const [
                  BoxShadow(color: Color(0x33000000), blurRadius: 40, offset: Offset(0, 18)),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: p.accSoft,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: WSym('system_update_alt', size: 32, color: p.acc),
                  ),
                  const SizedBox(height: 16),
                  Text('تحديث جديد متوفر', style: ts(19, 700, p.ink)),
                  const SizedBox(height: 6),
                  Text('الإصدار 1.0.4 · 1.4 ميجابايت', style: ts(13, 500, p.ink3)),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                    decoration: BoxDecoration(
                      color: p.surf2,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('الجديد في هذا الإصدار', style: ts(12.5, 600, p.ink2)),
                        const SizedBox(height: 8),
                        for (final n in notes)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 7),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  margin: const EdgeInsets.only(top: 7, left: 9),
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(color: p.acc, shape: BoxShape.circle),
                                ),
                                Expanded(child: Text(n, style: ts(13.5, 500, p.ink))),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  WBtn('تحديث الآن', onPressed: () {}),
                  const SizedBox(height: 8),
                  WBtn('لاحقًا', primary: false, height: 48, onPressed: () {}),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// ج) صفحة كاملة
class FullPageDesign extends StatelessWidget {
  const FullPageDesign({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Container(
      color: p.bg,
      child: Column(
        children: [
          const SizedBox(height: 40),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              children: [
                Container(
                  width: 84,
                  height: 84,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: p.acc,
                    borderRadius: BorderRadius.circular(26),
                    boxShadow: const [
                      BoxShadow(color: Color(0x402549FF), blurRadius: 34, offset: Offset(0, 16)),
                    ],
                  ),
                  child: WSym('system_update_alt', size: 40, color: p.accInk),
                ),
                const SizedBox(height: 22),
                Text('تحديث جديد متوفر', style: ts(24, 700, p.ink)),
                const SizedBox(height: 8),
                Text('الإصدار 1.0.4', style: ts(14, 500, p.ink3)),
              ],
            ),
          ),
          const SizedBox(height: 26),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
              decoration: BoxDecoration(
                color: p.surf,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: p.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('الجديد في هذا الإصدار', style: ts(14, 600, p.ink2)),
                  const SizedBox(height: 14),
                  for (final n in notes)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 22,
                            height: 22,
                            margin: const EdgeInsets.only(left: 10),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: p.okSoft, shape: BoxShape.circle),
                            child: WSym('check', size: 14, color: p.ok),
                          ),
                          Expanded(child: Text(n, style: ts(14.5, 500, p.ink))),
                        ],
                      ),
                    ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      WSym('download', size: 18, color: p.ink3),
                      const SizedBox(width: 8),
                      Flexible(child: Text('حجم التحديث 1.4 ميجابايت', style: ts(13, 500, p.ink3))),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 26),
            child: Column(
              children: [
                WBtn('تحديث الآن', onPressed: () {}),
                const SizedBox(height: 10),
                WBtn('لاحقًا', primary: false, height: 50, onPressed: () {}),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> loadFonts() async {
  final fonts = {
    'Rubik': 'assets/fonts/Rubik.ttf',
    'NotoSansArabic': 'assets/fonts/NotoSansArabic.ttf',
    'MSymbols': 'assets/fonts/MaterialSymbolsRounded.ttf',
  };
  for (final e in fonts.entries) {
    final loader = FontLoader(e.key)..addFont(rootBundle.load(e.value));
    await loader.load();
  }
}

void main() {
  setUpAll(loadFonts);

  Future<void> shot(WidgetTester t, String name, Widget w) async {
    t.view.physicalSize = const Size(412 * 3, 915 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      home: Directionality(textDirection: TextDirection.rtl, child: Scaffold(body: w)),
    ));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('goldens/${name}_412x915_day.png'));
  }

  testWidgets('تصميم أ — شيت من تحت', (t) => shot(t, 'design_update_a', const SheetDesign()));
  testWidgets('تصميم ب — كارت في النص', (t) => shot(t, 'design_update_b', const DialogDesign()));
  testWidgets('تصميم ج — صفحة كاملة', (t) => shot(t, 'design_update_c', const FullPageDesign()));
}
