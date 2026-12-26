import 'package:flutter/foundation.dart';

import '../app.dart';

/// خطّاف خاص ببناء المسار (WALK) فقط: بينفّذ عملية حساب حقيقية عبر نفس
/// الخدمة اللي الشاشة بتناديها (تسجيل دخول / حذف حساب)، ويطبع النتيجة في اللوج.
/// مقفول تمامًا في أي بناء عادي لأنه مش هيشتغل غير لو WALK=true وWALK_ACTION متحدّد.
class WalkHooks {
  static const String action = String.fromEnvironment('WALK_ACTION');
  static const String email = String.fromEnvironment('WALK_EMAIL');
  static const String pass = String.fromEnvironment('WALK_PASS');

  static Future<void> run(AppState state) async {
    if (action.isEmpty) return;
    final c = state.sync;
    debugPrint('WALK-ACTION start=$action email=$email');
    if (action == 'signin') {
      final ok = await c.signIn(email, pass);
      debugPrint('WALK-ACTION signin=$ok err=${c.error ?? "-"} user=${c.email ?? "-"}');
    } else if (action == 'delete') {
      final ok = await c.signIn(email, pass);
      debugPrint('WALK-ACTION signin=$ok err=${c.error ?? "-"} user=${c.email ?? "-"}');
      await Future<void>.delayed(const Duration(seconds: 12));
      final err = await c.deleteAccountAndCloud();
      debugPrint('WALK-ACTION delete=${err ?? "OK"} user=${c.email ?? "-"}');
    }
  }
}
