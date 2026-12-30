import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'app.dart';
import 'dev/walk_hooks.dart';
import 'dev/walk_seed.dart';
import 'services/notifications.dart';

/// بناء مسار adb (--dart-define=WALK=true): بيفعّل الـsemantics عشان uiautomator
/// يشوف عناصر الشاشة، وبيزرع بيانات حقيقية في قاعدة البيانات. مقفول في أي بناء عادي.
const bool kWalkMode = bool.fromEnvironment('WALK');

/// مقبض الـsemantics في بناء المسار (WALK) — بيتفرّج في آخر اختبار الجهاز.
SemanticsHandle? walkSemantics;

void main() {
  runZonedGuarded(() async {
  WidgetsFlutterBinding.ensureInitialized();
  // شريط الحالة وشريط التنقل السفلي بلون خلفية الصفحة نفسه، بدل الشريط
  // الرمادي اللي كان فوق وشريط أسود تحت. من غير edge-to-edge: التطبيق بيرسم
  // جوه المساحة الآمنة، والنظام بيلوّن الشريطين باللون اللي بنحدده هنا.
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Color(0xFFF5F6F8),
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
    systemNavigationBarColor: Color(0xFFF5F6F8),
    systemNavigationBarDividerColor: Color(0xFFF5F6F8),
    systemNavigationBarIconBrightness: Brightness.dark,
    systemNavigationBarContrastEnforced: false,
  ));
  // أي استثناء في الواجهة أو في مهمة غير متزامنة يتطبع في اللوج بصيغة ثابتة،
  // عشان الفحص على المحاكي يشوف السبب الحقيقي بدل شاشة فاضية.
  // بنطبع الخطأ وبعدين بنسلّمه للمعالج القديم (مهم في اختبارات الجهاز،
  // لأن إطار الاختبار بيعتمد على معالجه هو).
  final prevOnError = FlutterError.onError;
  FlutterError.onError = (d) {
    debugPrint('FLUTTER-ERROR: ${d.exceptionAsString()}');
    if (prevOnError != null) {
      prevOnError(d);
    } else {
      FlutterError.presentError(d);
    }
  };
  if (kWalkMode && walkSemantics == null) {
    // بنحتفظ بالمقبض عشان اختبارات الجهاز تقدر تفرجه في آخر الاختبار.
    // (لو main اتنادى تاني في نفس الاختبار منعملش مقبض جديد ونسيب الأول.)
    walkSemantics = SemanticsBinding.instance.ensureSemantics();
  }
  // فايربيز لازم يتهيأ من أول التشغيل: عشان الجلسة المحفوظة تبان (المزامنة تفضل
  // متصلة بعد إغلاق التطبيق) وعشان استقبال إشعارات FCM يشتغل.
  try {
    await Firebase.initializeApp();
  } catch (_) {
    // إعدادات ناقصة أو مفيش نت — التطبيق بيكمل شغال محلي
  }
  final state = AppState();
  await state.init();
  await Notifications.instance.init();
  if (kWalkMode) await WalkSeed.seedIfEmpty(state);
  if (kWalkMode) await WalkHooks.run(state);
  runApp(WaredApp(state: state));
  }, (e, st) => debugPrint('ZONE-ERROR: $e'));
}
