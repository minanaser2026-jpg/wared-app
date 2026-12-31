import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// حراسة على قواعد Firestore: الأخطاء اللي بتخلي جهاز موظف ما يقدرش يزامن
/// ما ترجعش تاني بصمت. الاختبار بيقرا ملف القواعد نفسه.
void main() {
  final rules = File('firestore.rules').readAsStringSync();

  test('صف التدقيق مسموح لأي عضو بجهاز — مش مربوط بصلاحية', () {
    // من غير السطر ده، كل عملية بيع على جهاز كاشير بتولّد صف تدقيق مرفوض،
    // والـbatch بيسقط كله والمزامنة تقف عند الجهاز ده للأبد.
    expect(rules.contains("tbl == 'audit_log' && isMember(storeId)"), isTrue,
        reason: 'tblAllowed لازم تسمح بـaudit_log بالعضوية');
    expect(rules.contains("tbl == 'audit_log' ? 'invoice.create'"), isFalse,
        reason: 'مايتربطش بصلاحية بيع: كل عملية بتكتب صف تدقيق');
  });

  test('صف التدقيق لازم يقول مين كتبه، والمكتوب يكون صاحب الحساب', () {
    expect(rules.contains("get('payload', {}).get('actor_uid', '')"), isTrue,
        reason: 'الـpayload لازم يتفحص على actor_uid');
    expect(rules.contains('== request.auth.uid'), isTrue);
  });

  test('مستند المحل يفضل لصاحب المحل بس — مفيش فتح للمدير', () {
    expect(rules.contains("tbl == 'stores'"), isFalse,
        reason: 'مفيش جدول stores في permForTbl: جهاز غير المالك ما يقدرش يرفع');
    // قاعدة تحديث مستند المحل نفسه لسه للمالك
    final start = rules.indexOf('match /stores/{storeId}');
    expect(start, greaterThan(-1));
    expect(rules.substring(start).contains('allow update: if isOwner(storeId);'), isTrue);
  });

  test('الكتابة على sync_ops لسه محتاجة جهاز وصلاحية الجدول', () {
    expect(rules.contains('tblAllowed(storeId, request.resource.data.get('), isTrue);
    expect(rules.contains('hasDevice()'), isTrue);
  });
}
