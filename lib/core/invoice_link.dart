import 'dart:convert';
import 'dart:io' show ZLibCodec;

/// لينك فاتورة مقروءة على صفحة ثابتة (نفس مستضيف الصفحات القانونية).
///
/// الرمز اللي على الإيصال مش نص ولا base64 مشفّر: هو لينك لمحتوى صفحة
/// بتفتح على أي موبايل وتعرض الفاتورة كاملة (المحل، الرقم، التاريخ،
/// الأصناف، الضريبة، الإجمالي، حالة الدفع) وزر واتساب للمحل.
/// البيانات كلها جوه اللينك نفسه — مفيش سيرفر ولا تسجيل ولا تخزين.
class InvoiceLink {
  InvoiceLink._();

  /// نفس أساس الروابط القانونية (docs على GitHub Pages).
  static const String base = 'https://minanaser2026-jpg.github.io/wared-app';

  static String get pageUrl => '$base/r.html';

  /// بتبني اللينك الكامل بالبيانات جواه.
  static String build({
    required String storeName,
    required String invoiceNumber,
    required DateTime issuedAt,
    required int subtotalMinor,
    required int taxMinor,
    required int totalMinor,
    required int paidMinor,
    required String status,
    String phone = '',
    String address = '',
    int discountMinor = 0,
    String currency = 'ج.م',
    List<({String name, double qty, int unitPrice, String note})> items = const [],
  }) {
    final parts = <String>[
      // صيغة ٣: حقول مختصرة وأرقام بالقروش، وبعدها ضغط zlib عشان الرمز يبقى
      // أقل كثافة ويظهر نضيف على الإيصال.
      '3',
      _clean(storeName.isEmpty ? 'وارد ون' : storeName),
      _clean(invoiceNumber),
      '${issuedAt.year}${_two(issuedAt.month)}${_two(issuedAt.day)}',
      '$totalMinor',
      '$taxMinor',
      '$discountMinor',
      '$paidMinor',
      status == 'paid' ? 'p' : (status == 'due' ? 'd' : 'o'),
      _clean(phone),
      _clean(address),
      _clean(currency),
      items
          .map((i) => '${_clean(i.name)}:${_num(i.qty)}:${i.unitPrice}'
              '${i.note.isEmpty ? '' : ':${_clean(i.note)}'}')
          .join(';'),
    ];
    final payload = parts.join('~');
    final packed = ZLibCodec(level: 9).encode(utf8.encode(payload));
    final encoded = 'z${base64Url.encode(packed).replaceAll('=', '')}';
    return '$pageUrl#$encoded';
  }

  static String _two(int v) => v.toString().padLeft(2, '0');

  /// الكمية من غير أصفار زيادة: 2 بدل 2.0
  static String _num(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  /// الفواصل بتبوّظ التقسيم، فبنشيلها من النصوص.
  static String _clean(String s) => s.replaceAll('~', ' ').replaceAll(';', ' ').replaceAll(':', ' ').trim();
}
