import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:wared/main.dart' as app;

/// اختبار دخان: يفتح التطبيق على المحاكي ويتأكد إن أول شاشة ظهرت.
/// الغرض منه فصل مشاكل البيئة (محاكي/تثبيت) عن مشاكل الاختبار الكامل.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    try {
      final dir = await getDatabasesPath();
      await deleteDatabase(p.join(dir, 'wared.db'));
    } catch (_) {}
  });

  testWidgets('التطبيق بيفتح ويوصل لشاشة الأونبوردنج', (tester) async {
    try {
      await binding.convertFlutterSurfaceToImage();
      await tester.pump();
    } catch (_) {}

    app.main();
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }

    // أول تشغيل: الشاشة الافتتاحية أو الأونبوردنج لازم يكون فيها نص عربي ظاهر
    final hasText = find.byType(Text).evaluate().isNotEmpty;
    expect(hasText, isTrue, reason: 'مفيش أي نص على الشاشة بعد فتح التطبيق');
  });
}
