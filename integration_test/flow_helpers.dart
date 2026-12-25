import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:wared/main.dart' as app;

/// أدوات مشتركة لكل ملفات الاختبار: تشغيل التطبيق، الضغط على نص، تعبئة حقل، رجوع.
class Flow {
  final String tag;
  final List<String> failures = [];
  Flow(this.tag);

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
  }

  /// يستنى لحد ما عنصر يظهر (بحد أقصى ثواني محددة) بدل ما يفترض إن الشاشة جاهزة.
  Future<bool> waitFor(WidgetTester t, Finder f, {int seconds = 20}) async {
    for (var i = 0; i < seconds * 5; i++) {
      if (f.evaluate().isNotEmpty) return true;
      await t.pump(const Duration(milliseconds: 200));
    }
    return f.evaluate().isNotEmpty;
  }

  Future<bool> tap(WidgetTester t, List<String> labels, {String? step}) async {
    for (final l in labels) {
      final f = find.text(l);
      if (f.evaluate().isNotEmpty) {
        await t.tap(f.first, warnIfMissed: false);
        await settle(t);
        return true;
      }
    }
    failures.add('${step ?? ''}: مفيش أي من $labels');
    return false;
  }

  Future<bool> fill(WidgetTester t, String label, String value, {String? step}) async {
    final f = find.widgetWithText(TextField, label);
    if (f.evaluate().isEmpty) {
      failures.add('${step ?? ''}: حقل "$label" مش موجود');
      return false;
    }
    await t.enterText(f.first, value);
    await t.pump(const Duration(milliseconds: 200));
    return true;
  }

  Future<void> back(WidgetTester t) async {
    try {
      await t.pageBack();
      await settle(t);
      return;
    } catch (_) {}
    for (final l in ['رجوع', 'arrow_back']) {
      final f = find.text(l);
      if (f.evaluate().isNotEmpty) {
        await t.tap(f.first, warnIfMissed: false);
        await settle(t);
        return;
      }
    }
  }

  /// تشغيل التطبيق. fresh = يمسح قاعدة البيانات (أول تشغيل حقيقي) ويعمل الأونبوردنج وبيانات المحل.
  Future<void> boot(WidgetTester t, {bool fresh = true, String storeName = 'بقالة النور'}) async {
    if (fresh) {
      try {
        final dir = await getDatabasesPath();
        await deleteDatabase(p.join(dir, 'wared.db'));
      } catch (e) {
        failures.add('مسح قاعدة البيانات: $e');
      }
    }
    app.main();
    await settle(t);
    for (var i = 0; i < 4; i++) {
      if (find.text('التالي').evaluate().isNotEmpty) {
        await t.tap(find.text('التالي').first, warnIfMissed: false);
        await settle(t);
      }
    }
    if (find.text('ابدأ الآن').evaluate().isNotEmpty || find.text('تخطي').evaluate().isNotEmpty) {
      await tap(t, ['ابدأ الآن', 'تخطي'], step: 'أونبوردنج');
    }
    if (find.widgetWithText(TextField, 'اسم المحل').evaluate().isNotEmpty) {
      await fill(t, 'اسم المحل', storeName, step: 'بيانات المحل');
      await fill(t, 'رقم الهاتف', '01000000000');
      await fill(t, 'العنوان', 'شارع الجمهورية، المنيا');
      await tap(t, ['ابدأ', 'حفظ البيانات'], step: 'حفظ بيانات المحل');
      await waitFor(t, find.text('فاتورة جديدة'), seconds: 20);
    }
  }

  void verify() {
    expect(failures, isEmpty, reason: '$tag — خطوات فشلت:\n${failures.join('\n')}');
  }
}
