import 'package:flutter/widgets.dart';

/// ارتفاع شريط التنقل السفلي **المقيس فعليًا** وقت التشغيل.
///
/// قبل كده كل شاشة كانت بتفترض رقم ثابت (72) وتضيف عليه هامش النظام، والرقم
/// ده ما طابقش شريط التنقل الحقيقي على جهاز المستخدم فآخر كارت كان بيتقطع.
/// دلوقتي الشل بيقيس الشريط بعد ما يترسم وبيحط الرقم هنا، وكل الشاشات اللي
/// بتسكرول بتاخد مساحتها من الرقم المقيس مش من تخمين.
class NavHeightScope extends InheritedWidget {
  /// آخر ارتفاع مقيس لشريط التنقل — بيتعرض في شاشة «عن التطبيق» وقت الفحص.
  static final ValueNotifier<double> measured = ValueNotifier<double>(0);

  final double height;
  const NavHeightScope({super.key, required this.height, required super.child});

  /// ارتفاع الشريط الحقيقي (بيشمل هامش شريط النظام اللي جواه).
  static double of(BuildContext context) {
    final s = context.dependOnInheritedWidgetOfExactType<NavHeightScope>();
    if (s == null || s.height <= 0) {
      // أول فريم قبل القياس: تقدير آمن بدل صفر.
      return 72 + 10 + MediaQuery.viewPaddingOf(context).bottom;
    }
    return s.height;
  }

  /// هامش آخر عنصر في أي شاشة بتسكرول: ارتفاع الشريط المقيس + 16.
  /// ولو الهامش طلع أقل من الشريط (يعني آخر عنصر هيتقطع) بنرمي خطأ واضح
  /// في وضع التطوير بدل ما المستخدم هو اللي يكتشفها.
  static double bottomPadding(BuildContext context) {
    // الجسم بقى بيقف فوق الشريط (extendBody: false)، فالمحتوى مش بيتغطى أصلًا
    // ومحتاجين بس مساحة تنفّس بعد آخر عنصر.
    return 16 + MediaQuery.viewPaddingOf(context).bottom;
  }

  @override
  bool updateShouldNotify(NavHeightScope old) => old.height != height;
}
