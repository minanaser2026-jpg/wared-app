import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app.dart';
import '../../legal/legal.dart';
import '../../legal/legal_content.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';
import 'privacy_screen.dart';
import 'terms_screen.dart';
import '../../services/system_insets.dart';
import '../transition/plasma_transition.dart';

/// الدعم والمساعدة — تواصل، حذف الحساب، وأسئلة شائعة من واقع التطبيق.
class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 30),
          children: [
            const WHeader(title: 'الدعم والمساعدة', subtitle: 'وارد ون · مساعدة في أي مشكلة'),
            Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 12 + SystemInsets.scrollBottom(context, extra: 0)),
              child: WCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('تواصل معنا', style: ts(16, 700, p.ink)),
                    const SizedBox(height: 8),
                    Text(kSupportIntro,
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
                    Text(kDeleteIntro, style: ts(13.5, 500, p.ink2, height: 1.8)),
                    const SizedBox(height: 6),
                    Text(kDeleteWeb, style: ts(13.5, 500, p.ink2, height: 1.8)),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
              child: Text('أسئلة شائعة', style: ts(19, 600, p.ink)),
            ),
            const SizedBox(height: 8),
            for (final q in kSupportFaq)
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
            // تشخيص المشاكل: بينسخ آخر سبب فشل للمزامنة عشان يتبعت للدعم.
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: WCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('لو المزامنة بتفشل', style: ts(15, 700, p.ink)),
                    const SizedBox(height: 6),
                    Text('انسخ التفاصيل وابعتها لنا، وهنعرف السبب بالظبط.',
                        style: ts(13, 500, p.ink2, height: 1.7)),
                    const SizedBox(height: 10),
                    WBtn('نسخ تفاصيل آخر مزامنة',
                        key: const Key('support_copy_sync'),
                        height: 44,
                        primary: false,
                        onPressed: () async {
                          final c = AppScope.of(context).sync;
                          final raw = c.lastFailureRaw;
                          final txt = raw.isEmpty
                              ? 'آخر مزامنة: ${c.lastSyncAt ?? 'لا يوجد'} · بدون أخطاء مسجلة'
                              : 'آخر خطأ مزامنة: $raw';
                          await Clipboard.setData(ClipboardData(text: txt));
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                              content: Text('تم نسخ التفاصيل')));
                        }),
                  ],
                ),
              ),
            ),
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
                          PlasmaRoute<void>(builder: (_) => const PrivacyScreen())),
                    ),
                    const WDivider(),
                    SRow(
                      icon: 'description',
                      title: 'شروط الاستخدام',
                      showChevron: true,
                      onTap: () => Navigator.of(context).push(
                          PlasmaRoute<void>(builder: (_) => const TermsScreen())),
                    ),
                    const WDivider(),
                    SRow(
                      icon: 'code',
                      title: 'تراخيص البرامج مفتوحة المصدر',
                      showChevron: true,
                      onTap: () => showLicensePage(
                        context: context,
                        applicationName: 'وارد ون',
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
