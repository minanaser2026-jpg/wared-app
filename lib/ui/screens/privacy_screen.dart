import 'package:flutter/material.dart';
import '../../app.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final app = AppScope.of(context);
    const paras = [
      ('ما يُحفظ', 'كل بيانات محلك — الفواتير، العملاء، الأصناف، المخزون، المصروفات، الورديات — تُحفظ داخل قاعدة بيانات التطبيق على جهازك فقط.'),
      ('ما لا يُرسل', 'هذا الإصدار لا يرسل أي بيانات إلى أي خادم. لا حسابات سحابية، ولا تحليلات، ولا إعلانات، ولا تتبّع.'),
      ('الأذونات', 'لا يطلب التطبيق إذن الكاميرا أو الموقع أو جهات الاتصال.'),
      ('المشاركة', 'عند مشاركة إيصال أو تصدير ملف تختار أنت التطبيق الذي يستقبل الملف، ولا يُرسل شيء تلقائيًا.'),
      ('الحذف', 'من الإعدادات ← حذف الحساب وكل البيانات، تُحذف كل البيانات نهائيًا من الجهاز.'),
      ('التواصل', 'لأي استفسار عن الخصوصية تواصل معنا عبر بيانات الدعم المنشورة على صفحة التطبيق في Google Play.'),
    ];
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 30),
          children: [
            const WHeader(title: 'سياسة الخصوصية', subtitle: 'وارد · الإصدار 1.0.0'),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: WNote(
                icon: 'shield',
                text: 'هذه هي السياسة المعروضة داخل التطبيق. يجب أن يكون النص نفسه منشورًا على رابط عام قبل رفع التطبيق إلى Google Play.',
              ),
            ),
            const SizedBox(height: 14),
            for (final e in paras)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: WCard(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(e.$1, style: ts(16, 600, p.ink)),
                      const SizedBox(height: 8),
                      Text(e.$2, style: ts(13.5, 500, p.ink2, height: 1.7)),
                    ],
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text('المحل المسؤول: ${app.store.name.isEmpty ? 'غير محدد' : app.store.name}',
                  style: ts(12, 500, p.ink3)),
            ),
          ],
        ),
      ),
    );
  }
}
