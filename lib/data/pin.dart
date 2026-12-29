import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// أكواد الدخول: مفيش كود بيتخزن زي ما هو أبدًا.
/// بنحفظ بصمة (hash) مع ملح عشوائي لكل موظف، والمقارنة بتتم بالبصمة.
class PinCode {
  PinCode._();

  static final _rnd = Random.secure();

  /// ملح عشوائي ١٦ بايت بترميز base64.
  static String newSalt() {
    final bytes = List<int>.generate(16, (_) => _rnd.nextInt(256));
    return base64Url.encode(bytes);
  }

  /// كود عشوائي من عدد أرقام محدد، من غير ما يبدأ بصفر
  /// (عشان ما يبقاش فيه لبس لو حد كتبه في ورقة).
  static String generate(int digits) {
    final min = digits <= 1 ? 1 : pow(10, digits - 1).toInt();
    final max = pow(10, digits).toInt() - 1;
    return (min + _rnd.nextInt(max - min + 1)).toString();
  }

  /// بصمة الكود: sha256(الملح + الكود) بترميز hex.
  static String hash(String pin, String salt) =>
      sha256.convert(utf8.encode('$salt:$pin')).toString();

  /// مقارنة بوقت ثابت تقريبًا (بنلف على كل الحروف).
  static bool matches(String pin, String salt, String storedHash) {
    final h = hash(pin, salt);
    if (h.length != storedHash.length) return false;
    var diff = 0;
    for (var i = 0; i < h.length; i++) {
      diff |= h.codeUnitAt(i) ^ storedHash.codeUnitAt(i);
    }
    return diff == 0;
  }
}

/// نتيجة محاولة الدخول بالكود.
enum PinCheck {
  ok,
  wrong,
  locked,
  lockedNow,
  inactive,
  noPin,
  noSuchEmployee,
}

extension PinCheckText on PinCheck {
  String get message => switch (this) {
        PinCheck.ok => '',
        PinCheck.wrong => 'الكود غير صحيح.',
        PinCheck.locked => 'الحساب مقفل مؤقتًا. حاول بعد قليل.',
        PinCheck.lockedNow => 'محاولات كثيرة خاطئة. الحساب مقفل ٥ دقائق.',
        PinCheck.inactive => 'الحساب موقوف. راجع صاحب المحل.',
        PinCheck.noPin => 'لا يوجد كود دخول مضبوط لهذا الحساب.',
        PinCheck.noSuchEmployee => 'الموظف غير موجود.',
      };
}
