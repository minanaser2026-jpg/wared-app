import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// مقاسات النظام الحقيقية (شريط التنقل وفتحة الكاميرا) بالـdp.
///
/// Flutter بيرجّع `MediaQuery.viewPadding.bottom` صفر على جهاز المستخدم،
/// وده اللي كان بيخلي آخر كارت في التقارير وزر «حفظ المصروف» ينزلوا تحت
/// شريط التنقل. المصدر هنا هو نظام أندرويد نفسه، والقيمة بتتقرأ عند الفتح
/// وعند أي تغيير في الشكل (تدوير، تغيير شريط التنقل، فتح الكيبورد).
class SystemInsets {
  static const _ch = MethodChannel('wared/insets');

  /// آخر قيمة مقروءة من النظام (dp).
  static final ValueNotifier<double> navBottom = ValueNotifier<double>(0);
  static final ValueNotifier<double> cutoutBottom = ValueNotifier<double>(0);

  /// هل النظام رجّع رقم حقيقي (مش صفر)؟
  static bool get fromPlatform => navBottom.value > 0 || cutoutBottom.value > 0;

  static Future<void> refresh() async {
    try {
      final r = await _ch.invokeMapMethod<String, double>('systemInsets');
      if (r == null) return;
      navBottom.value = (r['navBottom'] ?? 0).toDouble();
      cutoutBottom.value = (r['cutoutBottom'] ?? 0).toDouble();
      if (kDebugMode) debugPrint('INSETS platform nav=${navBottom.value} cutout=${cutoutBottom.value}');
    } catch (e) {
      if (kDebugMode) debugPrint('INSETS read failed: $e');
    }
  }

  /// هامش أسفل أي قائمة بتسكرول: هامش النظام الحقيقي + مساحة إضافية.
  /// كل شاشة بتسكرول بتستخدم ده عشان آخر عنصر ما ينزلش تحت شريط النظام.
  static double scrollBottom(BuildContext context, {double extra = 24}) =>
      bottomOf(context) + extra;

  /// الهامش السفلي الآمن: أكبر قيمة بين النظام وFlutter.
  /// (لو النظام رجّع صفر بنرجع لقيمة Flutter، ولو الاتنين صفر يبقى صفر.)
  static double bottomOf(BuildContext context) {
    final media = MediaQuery.viewPaddingOf(context).bottom;
    final platform = navBottom.value > cutoutBottom.value ? navBottom.value : cutoutBottom.value;
    return platform > media ? platform : media;
  }
}
