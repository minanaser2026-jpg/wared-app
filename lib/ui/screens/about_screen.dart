import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:package_info_plus/package_info_plus.dart';

import '../../legal/legal.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';
import 'privacy_screen.dart';
import 'support_screen.dart';
import 'terms_screen.dart';
import '../../services/system_insets.dart';
import '../nav_metrics.dart';
import '../transition/plasma_transition.dart';

/// «عن التطبيق» — بيانات التطبيق والإصدار وجهة الاتصال والروابط القانونية
/// وما الجديد في هذا الإصدار. كل الأرقام بتتقرأ من التطبيق نفسه أو من
/// ملف التغييرات في المستودع، ومفيش أي بيانات مخترعة.
class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});
  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  String? version; // 1.0.1
  String? buildNo; // 23
  List<String> notes = const [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final info = await PackageInfo.fromPlatform();
      version = info.version;
      buildNo = '';
      final raw = await rootBundle.loadString('assets/changelog.json');
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final entries = (data['entries'] as List?) ?? const [];
      Map<String, dynamic>? chosen;
      for (final e in entries) {
        final m = e as Map<String, dynamic>;
        if (m['version'] == info.version) {
          chosen = m;
          break;
        }
      }
      if (chosen == null && entries.isNotEmpty) {
        chosen = entries.first as Map<String, dynamic>;
      }
      final n = (chosen?['notes'] as List?) ?? const [];
      notes = n.map((e) => e.toString()).toList();
    } catch (_) {
      // لو المعلومة مش متاحة، الشاشة بتكمل من غيرها ومفيش أرقام مزيفة
    }
    if (!mounted) return;
    setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final year = DateTime.now().year;
    final vline = [if (version != null) version, if (buildNo != null && buildNo!.isNotEmpty) '($buildNo)'].join(' ');

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 30),
          children: [
            const WHeader(title: 'عن التطبيق', subtitle: 'وارد ون · فواتير ومخزون للمحلات الصغيرة'),
            // قراءة المقاسات وقت الفحص بس (نسخة تُبنى بعلامة INSETS_DEBUG).
            if (const bool.fromEnvironment('INSETS_DEBUG'))
              Padding(
                padding: EdgeInsets.fromLTRB(20, 8, 20, 0 + SystemInsets.scrollBottom(context, extra: 0)),
                child: WCard(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('فحص المقاسات', style: ts(14, 700, Pal.of(context).ink)),
                        const SizedBox(height: 6),
                        Text('هامش شريط النظام من النظام: ${SystemInsets.navBottom.value.toStringAsFixed(1)}',
                            style: ts(12.5, 500, Pal.of(context).ink2)),
                        Text('فتحة العرض: ${SystemInsets.cutoutBottom.value.toStringAsFixed(1)}',
                            style: ts(12.5, 500, Pal.of(context).ink2)),
                        Text('ارتفاع شريط التطبيق المقيس: ${NavHeightScope.measured.value.toStringAsFixed(1)}',
                            style: ts(12.5, 500, Pal.of(context).ink2)),
                        Text('قيمة Flutter: ${MediaQuery.viewPaddingOf(context).bottom.toStringAsFixed(1)}',
                            style: ts(12.5, 500, Pal.of(context).ink2)),
                        Text('الهامش المستخدم: ${SystemInsets.bottomOf(context).toStringAsFixed(1)}',
                            style: ts(12.5, 500, Pal.of(context).ink2)),
                      ],
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: WCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const BrandMark(size: 44),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('وارد ون', style: ts(22, 700, p.ink)),
                              const SizedBox(height: 2),
                              Text(
                                vline.isEmpty ? 'الإصدار غير متاح' : 'الإصدار $vline',
                                style: ts(13, 500, p.ink2),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'تطبيق لإصدار الفواتير وإدارة المخزون والعملاء والمصروفات والورديات للمحلات الصغيرة. '
                      'يعمل على الجهاز من غير إنترنت، ويمكن مزامنة بيانات المحل بين أجهزته عند تسجيل الدخول.',
                      style: ts(13.5, 500, p.ink2, height: 1.8),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: WCard(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                child: Column(
                  children: [
                    if (kDeveloperName.trim().isNotEmpty) ...[
                      SRow(
                        icon: 'badge',
                        iconKind: PillKind.ne,
                        title: 'المطوّر',
                        subtitle: kDeveloperName,
                      ),
                      const WDivider(),
                    ],
                    SRow(
                      icon: 'mail',
                      iconKind: PillKind.ne,
                      title: 'البريد الإلكتروني',
                      subtitle: kSupportEmail,
                    ),
                    const WDivider(),
                    SRow(
                      icon: 'help',
                      iconKind: PillKind.ne,
                      title: 'الدعم والمساعدة',
                      subtitle: 'الأسئلة الشائعة وطلب المساعدة',
                      showChevron: true,
                      onTap: () => Navigator.of(context)
                          .push(PlasmaRoute(builder: (_) => const SupportScreen())),
                    ),
                    const WDivider(),
                    SRow(
                      icon: 'privacy_tip',
                      iconKind: PillKind.ne,
                      title: 'سياسة الخصوصية',
                      showChevron: true,
                      onTap: () => Navigator.of(context)
                          .push(PlasmaRoute(builder: (_) => const PrivacyScreen())),
                    ),
                    const WDivider(),
                    SRow(
                      icon: 'gavel',
                      iconKind: PillKind.ne,
                      title: 'شروط الاستخدام',
                      showChevron: true,
                      onTap: () => Navigator.of(context)
                          .push(PlasmaRoute(builder: (_) => const TermsScreen())),
                    ),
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
                    Text('ما الجديد', style: ts(16, 700, p.ink)),
                    const SizedBox(height: 4),
                    Text(
                      version == null ? 'تغييرات هذا الإصدار' : 'تغييرات الإصدار $version',
                      style: ts(12, 500, p.ink3),
                    ),
                    const SizedBox(height: 12),
                    if (loading)
                      Text('جارٍ التحميل…', style: ts(13, 500, p.ink2))
                    else if (notes.isEmpty)
                      Text('لا توجد تغييرات مسجّلة لهذا الإصدار.',
                          style: ts(13, 500, p.ink2))
                    else
                      for (final n in notes)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Container(
                                  width: 6,
                                  height: 6,
                                  decoration:
                                      BoxDecoration(color: p.acc, shape: BoxShape.circle),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(n,
                                    style: ts(13, 500, p.ink2, height: 1.7)),
                              ),
                            ],
                          ),
                        ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Text(
                '© $year وارد ون. جميع الحقوق محفوظة.',
                textAlign: TextAlign.center,
                style: ts(12, 500, p.ink3),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
