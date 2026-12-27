import 'package:flutter/material.dart';

import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';
import '../../services/system_insets.dart';

/// صفحة قانونية محلية جوه التطبيق: عنوان، تاريخ تحديث، وأقسام قابلة للقراءة.
/// نفس النص المنشور على الرابط العام — مش نسخة مختصرة.
class LegalPage extends StatelessWidget {
  const LegalPage({
    super.key,
    required this.title,
    required this.updated,
    required this.intro,
    required this.sections,
    this.footer,
  });

  final String title;
  final String updated;
  final String intro;

  /// (عنوان القسم، فقرات، نقاط) — النقاط اختيارية.
  final List<(String, List<String>, List<String>)> sections;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 34),
          children: [
            WHeader(title: title, subtitle: 'وارد ون · آخر تحديث $updated'),
            Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 6 + SystemInsets.scrollBottom(context, extra: 0)),
              child: Text(intro, style: ts(13.5, 500, p.ink2, height: 1.75)),
            ),
            const SizedBox(height: 8),
            for (final s in sections)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: WCard(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.$1, style: ts(16, 700, p.ink)),
                      const SizedBox(height: 8),
                      for (final para in s.$2)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(para, style: ts(13.5, 500, p.ink2, height: 1.8)),
                        ),
                      for (final b in s.$3)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 9, left: 8),
                                child: Container(
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(color: p.acc, shape: BoxShape.circle),
                                ),
                              ),
                              Expanded(
                                child: Text(b, style: ts(13.5, 500, p.ink2, height: 1.8)),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            if (footer != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: footer!,
              ),
          ],
        ),
      ),
    );
  }
}

/// سطر تواصل قابل للنسخ/الضغط مش مطلوب — بنعرض الإيميل نص عادي.
class LegalContact extends StatelessWidget {
  const LegalContact({super.key, required this.email});
  final String email;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return WCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('التواصل', style: ts(16, 700, p.ink)),
          const SizedBox(height: 8),
          Text('لأي سؤال أو طلب بخصوص الخصوصية أو البيانات:',
              style: ts(13.5, 500, p.ink2, height: 1.8)),
          const SizedBox(height: 4),
          SelectableText(email, style: ts(14, 600, p.acc)),
        ],
      ),
    );
  }
}
