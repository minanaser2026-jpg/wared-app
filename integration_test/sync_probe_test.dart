import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:wared/app.dart';
import 'package:wared/main.dart' as app;

/// تحقيق المزامنة: بيسجّل حساب جديد على المشروع الحقيقي، بيعمل مزامنة،
/// وبيطبع سبب الفشل الخام بالحرف — عشان نعرف الكود الحقيقي مش الرسالة العامة.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('مزامنة حقيقية بحساب جديد: نطبع سبب الفشل الخام', (t) async {
    app.main();
    await t.pump(const Duration(seconds: 4));
    await t.pumpAndSettle();

    final stamp = DateTime.now().millisecondsSinceEpoch;
    final mail = 'syncprobe.$stamp@waredproof.com';
    const pass = 'Wared!2026probe';

    final state = AppScope.of(t.element(find.byType(Scaffold).first));
    final c = state.sync;

    final created = await c.signUp(mail, pass);
    debugPrint('PROBE-SIGNUP> $created');
    await t.pump(const Duration(seconds: 3));

    debugPrint('PROBE-EMAIL> ${c.email}');

    // مزامنة كاملة زي ما الزرار بيعمل
    await c.syncNow();
    await t.pump(const Duration(seconds: 2));

    debugPrint('PROBE-OUTCOME> ${c.outcome}');
    debugPrint('PROBE-MESSAGE> ${c.failureMessage}');
    debugPrint('PROBE-RAW> ${c.lastFailureRaw.isEmpty ? '(none)' : c.lastFailureRaw}');
    debugPrint('PROBE-PUSHED> ${c.pushed} PULLED> ${c.pulled}');

    // مزامنة تانية — لو الفشل متكرر هيبان بنفس النص
    await c.syncNow();
    await t.pump(const Duration(seconds: 2));
    debugPrint('PROBE-RAW2> ${c.lastFailureRaw.isEmpty ? '(none)' : c.lastFailureRaw}');

    debugPrint('PROBE-DONE');
    app.walkSemantics?.dispose();
    app.walkSemantics = null;
  });
}
