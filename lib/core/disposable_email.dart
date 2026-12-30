import 'package:flutter/services.dart';

/// الإيميلات المؤقتة (temp-mail وأمثالها): بنرفضها عند إنشاء الحساب وعند
/// التحقق من خانة البريد، لأن صاحبها مايقدرش يسترجع حسابه ولا يأكد ملكيته.
///
/// القائمة متحفظة مع التطبيق من قائمة معروفة ومُصانة:
/// disposable-email-domains/disposable-email-domains
class DisposableEmail {
  static Set<String>? _domains;
  static bool _loading = false;

  /// بتحمّل القائمة مرة واحدة عند أول استخدام.
  static Future<void> ensureLoaded() async {
    if (_domains != null || _loading) return;
    _loading = true;
    try {
      final raw = await rootBundle.loadString('assets/disposable_domains.txt');
      _domains = {
        for (final line in raw.split('\n'))
          if (line.trim().isNotEmpty && !line.trim().startsWith('#'))
            line.trim().toLowerCase(),
      };
    } catch (_) {
      _domains = <String>{};
    } finally {
      _loading = false;
    }
  }

  /// هل الإيميل من نطاق مؤقت؟ بيتحقق من النطاق نفسه ومن نطاقاته الأب
  /// (مثلًا صب-دومين.temp-mail.org).
  static bool isDisposable(String email) {
    final at = email.lastIndexOf('@');
    if (at < 0 || at == email.length - 1) return false;
    final domain = email.substring(at + 1).trim().toLowerCase();
    if (domain.isEmpty) return false;
    final list = _domains;
    if (list == null || list.isEmpty) return false;
    if (list.contains(domain)) return true;
    // النطاقات الأب
    var d = domain;
    while (d.contains('.')) {
      d = d.substring(d.indexOf('.') + 1);
      if (list.contains(d)) return true;
    }
    return false;
  }
}
