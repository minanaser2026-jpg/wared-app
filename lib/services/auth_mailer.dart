import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// بيبعت رسالة تأكيد الإيميل أو استعادة كلمة السر من عندنا (عربي، من نطاقنا)،
/// لأن فايربيز رافضة تعديل نص قوالبها على المشروع.
///
/// لو الدالة مش متظبطة أو وقعت، بيرجع false وبس — والمستخدم بياخد رسالة
/// فايربيز نفسها كخطة بديلة، عشان التسجيل ما يتقفلش أبداً.
class AuthMailer {
  /// رابط دالة Supabase، بيتحدد وقت البناء:
  ///   --dart-define=AUTH_MAIL_URL=https://xxxx.supabase.co/functions/v1/send-auth-email
  static const String endpoint = String.fromEnvironment('AUTH_MAIL_URL');

  static bool get configured => endpoint.isNotEmpty;

  static Future<bool> send(String email, {String mode = 'verify'}) async {
    if (!configured || email.isEmpty) return false;
    try {
      final res = await http
          .post(
            Uri.parse(endpoint),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'email': email, 'mode': mode}),
          )
          .timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) {
        debugPrint('AUTH-MAIL http ${res.statusCode}: ${res.body}');
        return false;
      }
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      return body['sent'] == true;
    } catch (e) {
      debugPrint('AUTH-MAIL failed: $e');
      return false;
    }
  }

  /// الإرسال مع الخطة البديلة: دالتنا الأول، ولو ما اشتغلتش رسالة فايربيز.
  /// بيرجّع 'ours' أو 'firebase' أو 'none'.
  static Future<String> sendWithFallback(User user, {String mode = 'verify'}) async {
    final mail = user.email ?? '';
    if (await send(mail, mode: mode)) return 'ours';
    try {
      await user.sendEmailVerification();
      return 'firebase';
    } catch (e) {
      debugPrint('AUTH-MAIL fallback failed: $e');
      return 'none';
    }
  }
}
