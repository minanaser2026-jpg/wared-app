import 'dart:convert';
import 'dart:math';

/// دولة العمل — قواعد مصر والسعودية (مواصفات وارد 7.2 / 7.3)
enum Country { eg, sa }

class CountryProfile {
  final Country country;
  const CountryProfile(this.country);

  static const eg = CountryProfile(Country.eg);
  static const sa = CountryProfile(Country.sa);

  bool get isEgypt => country == Country.eg;
  String get code => isEgypt ? 'eg' : 'sa';
  String get currencySymbol => isEgypt ? 'ج.م' : 'ر.س';
  String get currencyIso => isEgypt ? 'EGP' : 'SAR';
  String get name => isEgypt ? 'مصر' : 'السعودية';
  String get dialCode => isEgypt ? '+20' : '+966';
  double get vatRate => isEgypt ? 0.14 : 0.15;
  String get vatLabel => isEgypt ? 'ضريبة القيمة المضافة 14%' : 'ضريبة القيمة المضافة 15%';

  /// اسم مستند البيع (B2B) حسب بلد المحل — مصر: «فاتورة إلكترونية» (مصطلح مصلحة
  /// الضرائب المصرية)، السعودية: «فاتورة ضريبية». نصوص بس، مفيش أي تغيير في الحساب.
  String get invoiceTitle => isEgypt ? 'فاتورة إلكترونية' : 'فاتورة ضريبية';

  /// اسم مستند المستهلك (B2C) — مصر: «إيصال إلكتروني»، السعودية: «فاتورة ضريبية مبسطة».
  String get receiptTitle => isEgypt ? 'إيصال إلكتروني' : 'فاتورة ضريبية مبسطة';

  /// صياغة محلية للمبالغ والحالات — نصوص بس، مفيش أي تغيير في الحساب.
  String get totalLabel => isEgypt ? 'الإجمالي' : 'الإجمالي شامل الضريبة';
  String get balanceLabel => isEgypt ? 'الرصيد المستحق' : 'المبلغ المستحق';
  String get dueShortLabel => isEgypt ? 'المستحق' : 'المستحق عليك';
  String get paidLabel => isEgypt ? 'مسدد' : 'مدفوع';
  String get taxShortLabel => isEgypt ? 'الضريبة 14%' : 'الضريبة 15%';

  /// اسم الضريبة بنسبة الفاتورة نفسها — الفاتورة القديمة تحتفظ بنسبتها لو
  /// المحل غيّر بلده بعد كده، عشان الرقم المطبوع يطابق النسبة المكتوبة.
  String taxLabelFor(double rate) => 'ضريبة القيمة المضافة ${(rate * 100).round()}%';
  String taxShortFor(double rate) => 'الضريبة ${(rate * 100).round()}%';
  String get customersDueTitle => isEgypt ? 'مستحقات على العملاء' : 'مبالغ مستحقة على العملاء';
  String get taxAuthority => isEgypt ? 'مصلحة الضرائب المصرية' : 'هيئة الزكاة والضريبة والجمارك';
  int get vatNumberLength => isEgypt ? 9 : 15;
  int get weekStart => isEgypt ? DateTime.saturday : DateTime.sunday;
  String get timezone => isEgypt ? 'Africa/Cairo' : 'Asia/Riyadh';

  static CountryProfile of(String code) => code == 'sa' ? sa : eg;
}

class InvoiceTotals {
  final int subtotalMinor;
  final int taxMinor;
  final int totalMinor;
  final double rate;
  const InvoiceTotals(this.subtotalMinor, this.taxMinor, this.totalMinor, this.rate);
}

class TaxEngine {
  /// الضريبة تُحسب على مستوى الفاتورة لا الصنف (مواصفات 6.4).
  static InvoiceTotals compute({
    required int grossMinor,
    required double rate,
    required bool inclusive,
  }) {
    if (inclusive) {
      final net = (grossMinor / (1 + rate)).round();
      return InvoiceTotals(net, grossMinor - net, grossMinor, rate);
    }
    final tax = (grossMinor * rate).round();
    return InvoiceTotals(grossMinor, tax, grossMinor + tax, rate);
  }

  /// رمز التحقق TLV/Base64: اسم البائع · الرقم الضريبي · الطابع الزمني · الإجمالي · الضريبة
  static String qrPayload({
    required String sellerName,
    required String vatNumber,
    required DateTime issuedAt,
    required int totalMinor,
    required int taxMinor,
  }) {
    final fields = <String>[
      sellerName,
      vatNumber,
      _isoUtc(issuedAt),
      (totalMinor / 100).toStringAsFixed(2),
      (taxMinor / 100).toStringAsFixed(2),
    ];
    final out = <int>[];
    for (var i = 0; i < fields.length; i++) {
      final bytes = utf8.encode(fields[i]);
      final len = min(bytes.length, 255);
      out.add(i + 1);
      out.add(len);
      out.addAll(bytes.take(len));
    }
    return base64.encode(out);
  }

  static String _isoUtc(DateTime d) {
    final u = d.toUtc();
    String p(int v, [int w = 2]) => v.toString().padLeft(w, '0');
    return '${p(u.year, 4)}-${p(u.month)}-${p(u.day)}T${p(u.hour)}:${p(u.minute)}:${p(u.second)}Z';
  }

  static bool validVat(String raw, CountryProfile p) {
    final d = raw.replaceAll(RegExp(r'\D'), '');
    if (p.isEgypt) return d.length == 9;
    return d.length == 15 && d.startsWith('3');
  }

  static bool validPhone(String raw, CountryProfile p) {
    final d = raw.replaceAll(RegExp(r'\D'), '');
    if (p.isEgypt) return d.length == 11 && d.startsWith('01');
    return (d.length == 9 && d.startsWith('5')) || (d.length == 12 && d.startsWith('966'));
  }
}
