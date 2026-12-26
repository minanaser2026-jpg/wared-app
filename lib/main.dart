import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'app.dart';
import 'dev/walk_seed.dart';
import 'services/notifications.dart';

/// بناء مسار adb (--dart-define=WALK=true): بيفعّل الـsemantics عشان uiautomator
/// يشوف عناصر الشاشة، وبيزرع بيانات حقيقية في قاعدة البيانات. مقفول في أي بناء عادي.
const bool kWalkMode = bool.fromEnvironment('WALK');

Future<void> main() {
  runZonedGuarded(() async {
  WidgetsFlutterBinding.ensureInitialized();
  // أي استثناء في الواجهة أو في مهمة غير متزامنة يتطبع في اللوج بصيغة ثابتة،
  // عشان الفحص على المحاكي يشوف السبب الحقيقي بدل شاشة فاضية.
  FlutterError.onError = (d) {
    FlutterError.presentError(d);
    debugPrint('FLUTTER-ERROR: ${d.exceptionAsString()}');
  };
  if (kWalkMode) SemanticsBinding.instance.ensureSemantics();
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
  runApp(WaredApp(state: state));
  }, (e, st) => debugPrint('ZONE-ERROR: $e'));
}
