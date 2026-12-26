import 'package:flutter/material.dart';

import '../../legal/legal.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';
import 'privacy_screen.dart';
import 'terms_screen.dart';

/// الدعم والمساعدة — تواصل، حذف الحساب، وأسئلة شائعة من واقع التطبيق.
class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 30),
          children: [
            const WHeader(title: 'الدعم والمساعدة', subtitle: 'وارد · نساعدك في أي مشكلة'),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: WCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('تواصل معنا', style: ts(16, 700, p.ink)),
                    const SizedBox(height: 8),
                    Text('ابعتلنا على الإيميل ده وهنرد عليك. اكتب نوع المشكلة وإصدار التطبيق.',
                        style: ts(13.5, 500, p.ink2, height: 1.8)),
                    const SizedBox(height: 6),
                    SelectableText(kSupportEmail, style: ts(14, 600, p.acc)),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: WCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('حذف الحساب والبيانات', style: ts(16, 700, p.ink)),
                    const SizedBox(height: 8),
                    Text(
                        'الحذف من جوه التطبيق: الإعدادات ← «حذف الحساب وكل البيانات». لو أنت مسجّل دخول، الحذف بيشمل الحساب والنسخة السحابية وبيانات الجهاز.',
                        style: ts(13.5, 500, p.ink2, height: 1.8)),
                    const SizedBox(height: 6),
                    Text('ولو مش قادر تدخل التطبيق، ابعت طلب حذف على نفس الإيميل من العنوان المسجّل في حسابك.',
                        style: ts(13.5, 500, p.ink2, height: 1.8)),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
              child: Text('أسئلة شائعة', style: ts(19, 600, p.ink)),
            ),
            const SizedBox(height: 8),
            for (final q in const [
              (
                'نسيت كلمة السر',
                'من شاشة «المزامنة» اكتب إيميلك واضغط «نسيت كلمة السر؟»، هيوصلك لينك على الإيميل تحدد منه كلمة سر جديدة.'
              ),
              (
                'أنقل بياناتي لجهاز تاني',
                'سجّل الدخول بنفس الحساب على الجهاز الجديد من شاشة «المزامنة»، وبعد أول مزامنة بيانات محلك بتنزل عليه.'
              ),
              (
                'المزامنة مش بتشتغل',
                'اتأكد إن فيه إنترنت، وإنك مسجّل دخول. شاشة «المزامنة» بتقول آخر مزامنة وكام عملية مستنية الرفع.'
              ),
              (
                'أطبع إيصال',
                'من شاشة الإيصال اختار الطباعة: بلوتوث حراري ٥٨ أو ٨٠ مم، أو طباعة النظام، أو حفظ نسخة. إعدادات الطابعة في الإعدادات ← الطابعة.'
              ),
              (
                'ألغي الاشتراك',
                'الإلغاء من حسابك في جوجل بلاي ← الاشتراكات. بياناتك بتفضل موجودة والاطلاع والتصدير بيفضلوا متاحين.'
              ),
            ])
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: WCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(q.$1, style: ts(14.5, 600, p.ink)),
                      const SizedBox(height: 6),
                      Text(q.$2, style: ts(13, 500, p.ink2, height: 1.8)),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: WCard(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                child: Column(
                  children: [
                    SRow(
                      icon: 'shield',
                      title: 'سياسة الخصوصية',
                      showChevron: true,
                      onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(builder: (_) => const PrivacyScreen())),
                    ),
                    const WDivider(),
                    SRow(
                      icon: 'description',
                      title: 'شروط الاستخدام',
                      showChevron: true,
                      onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(builder: (_) => const TermsScreen())),
                    ),
                    const WDivider(),
                    SRow(
                      icon: 'code',
                      title: 'تراخيص البرامج مفتوحة المصدر',
                      showChevron: true,
                      onTap: () => showLicensePage(
                        context: context,
                        applicationName: 'وارد',
                        applicationVersion: '1.0.1',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
