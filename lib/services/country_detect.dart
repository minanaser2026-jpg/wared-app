import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:ui' show PlatformDispatcher;

import 'package:http/http.dart' as http;

import '../core/countries.dart';

/// كشف دولة المستخدم أول ما يفتح التطبيق.
///
/// الترتيب المتفق عليه:
///   ١) منطقة الجهاز (locale) — شغالة بدون إنترنت وعلى طول.
///   ٢) لو منطقة الجهاز مش متاحة أو مش معروفة: مكان الشبكة (IP) كبديل،
///      وبيتنفّذ في الخلفية عشان مايعطّلش أول شاشة.
class CountryDetect {
  /// كود الدولة من منطقة الجهاز، من غير أي شبكة.
  static String? fromDevice() {
    try {
      final l = PlatformDispatcher.instance.locale;
      final c = l.countryCode;
      if (c != null && c.length == 2) return c.toLowerCase();
    } catch (_) {}
    try {
      return isoFromLocaleName(Platform.localeName); // ar_SA / en-US
    } catch (_) {}
    return null;
  }

  /// كود الدولة من مكان الشبكة. بيرجع null لو مفيش نت أو الخدمة ما ردّتش
  /// في الوقت المحدد — الكشف مش حاجة حرجة، التطبيق بيكمل عادي.
  static Future<String?> fromNetwork({Duration timeout = const Duration(seconds: 4)}) async {
    try {
      final r = await http
          .get(Uri.parse('https://ipapi.co/json/'), headers: {'Accept': 'application/json'})
          .timeout(timeout);
      if (r.statusCode != 200) return null;
      final j = jsonDecode(r.body);
      if (j is! Map) return null;
      final raw = j['country_code'] ?? j['country'];
      if (raw is! String || raw.length != 2) return null;
      return raw.toLowerCase();
    } catch (_) {
      return null;
    }
  }

  /// الدولة المدعومة المطابقة للكشف، أو null.
  static CountrySpec? specFromDevice() => countryFor(fromDevice());
}
