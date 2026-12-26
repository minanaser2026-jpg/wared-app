import 'package:flutter/material.dart';

import '../../app.dart';
import '../../legal/legal.dart';
import '../../legal/legal_content.dart';
import 'legal_page.dart';

/// سياسة الخصوصية — نفس النص المنشور على kPrivacyUrl بالحرف.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final store = app.store.name.isEmpty ? 'غير محدد' : app.store.name;
    return LegalPage(
      title: 'سياسة الخصوصية',
      updated: kLegalUpdated,
      intro: kPrivacyIntro,
      sections: kPrivacySections,
      footer: Column(
        children: [
          const LegalContact(email: kSupportEmail),
          const SizedBox(height: 12),
          Text('المحل المسؤول: $store', style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }
}
