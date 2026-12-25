import 'package:flutter/material.dart';
import '../../core/format.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';
import 'store_setup_screen.dart';

/// ٦.٢٢ – ٦.٢٥ الأونبوردنج: أربع خطوات
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _c = PageController();
  int i = 0;

  static const pages = [
    (
      'أصدر فاتورة في ثوانٍ',
      'فاتورة ضريبية مبسطة، إيصال، ورقم تحقق — كل ده من تليفونك بدون نت.',
      'ابدأ الآن',
      'receipt_long'
    ),
    (
      'المخزون يخبرك قبل أن ينفد',
      'كل صنف له رصيد وحد تنبيه، وحركة الصنف مسجّلة أولًا بأول.',
      'التالي',
      'inventory_2'
    ),
    (
      'أرباحك واضحة كل يوم',
      'مبيعات اليوم، الربح، المصاريف، وتقرير ضريبة جاهز في نهاية الشهر.',
      'التالي',
      'monitoring'
    ),
    (
      'يعمل معك ومع موظفيك',
      'الوردية تُقفل بمطابقة الدرج، وكل حركة على البيانات مسجّلة في سجل لا يُعدَّل.',
      'ابدأ الآن',
      'groups'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final last = i == pages.length - 1;
    return Scaffold(
      backgroundColor: const Color(0xFF0B1220),
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: const [Color(0xFF0B1220), Color(0xFF101C40), Color(0xFF1B2B6E)],
                  stops: const [0.0, 0.52, 1.0],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Row(
                    children: [
                      const BrandMark(size: 36, onDark: true),
                      const Spacer(),
                      if (!last)
                        GestureDetector(
                          onTap: _finish,
                          child: Text('تخطي',
                              style: ts(14, 500, Colors.white.withValues(alpha: 0.66))),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _c,
                    onPageChanged: (n) => setState(() => i = n),
                    itemCount: pages.length,
                    itemBuilder: (_, n) {
                      final pg = pages[n];
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 30),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 120,
                              height: 120,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(40),
                                border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
                              ),
                              child: WSym(pg.$4, size: 56, color: Colors.white, weight: 300),
                            ),
                            const SizedBox(height: 30),
                            Text(pg.$1,
                                textAlign: TextAlign.center,
                                style: ts(28, 700, Colors.white, spacing: -0.4, height: 1.3)),
                            const SizedBox(height: 12),
                            Text(pg.$2,
                                textAlign: TextAlign.center,
                                style: ts(14.5, 500, Colors.white.withValues(alpha: 0.72), height: 1.6)),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                  decoration: BoxDecoration(
                    color: p.surf,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(34)),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            for (var k = 0; k < pages.length; k++) ...[
                              Expanded(
                                child: Container(
                                  height: 4,
                                  decoration: BoxDecoration(
                                    color: k <= i ? p.acc : p.line,
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                ),
                              ),
                              if (k != pages.length - 1) const SizedBox(width: 6),
                            ],
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text('الخطوة ${iso('${i + 1}')} من ${iso('${pages.length}')}',
                            style: ts(11.5, 600, p.ink3)),
                        const SizedBox(height: 16),
                        WBtn(pages[i].$3, onPressed: () {
                          if (last) {
                            _finish();
                          } else {
                            _c.nextPage(
                                duration: const Duration(milliseconds: 240), curve: Curves.easeOut);
                          }
                        }),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _finish() {
    Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const StoreSetupScreen(firstRun: true)));
  }
}
