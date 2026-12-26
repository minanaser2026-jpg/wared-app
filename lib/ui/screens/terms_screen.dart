import 'package:flutter/material.dart';

import '../../legal/legal.dart';
import '../../legal/legal_content.dart';
import 'legal_page.dart';

/// شروط الاستخدام — نفس النص المنشور على kTermsUrl بالحرف.
class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const LegalPage(
      title: 'شروط الاستخدام',
      updated: kLegalUpdated,
      intro: kTermsIntro,
      sections: kTermsSections,
      footer: LegalContact(email: kSupportEmail),
    );
  }
}
