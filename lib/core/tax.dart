import 'dart:convert';
import 'dart:math';

import 'countries.dart';

/// دولة العمل — جدول الدول الحقيقي في core/countries.dart.
/// الكلاس ده واجهة متوافقة مع الكود القديم: نفس الأسماء اللي كانت بتستخدم
/// قبل كده، بس القيم بقت من الجدول بدل شرطين لمصر والسعودية.
enum Country { eg, sa }

class CountryProfile {
  final CountrySpec spec;
  const CountryProfile(this.spec);

  static const eg = CountryProfile(kEgypt);
  static const sa = CountryProfile(kSaudi);

  bool get isEgypt => spec.code == 'eg';
  bool get isSaudi => spec.code == 'sa';
  String get code => spec.code;
  String get currencySymbol => spec.currencySymbol;
  String get currencyIso => spec.currencyIso;
  String get name => spec.name;
  String get dialCode => spec.dialCode;
  double get vatRate => spec.vatRate;
  String get vatLabel => spec.vatLabel;
  String get invoiceTitle => spec.invoiceTitle;
  String get receiptTitle => spec.receiptTitle;

  /// صياغة محلية للمبالغ والحالات — نصوص بس، مفيش أي تغيير في الحساب.
  String get totalLabel => isEgypt ? 'الإجمالي' : 'الإجمالي شامل الضريبة';
  String get balanceLabel => isEgypt ? 'الرصيد المستحق' : 'المبلغ المستحق';
  String get dueShortLabel => isEgypt ? 'المستحق' : 'المستحق عليك';
  String get paidLabel => isEgypt ? 'مسدد' : 'مدفوع';
  String get taxShortLabel => taxShortFor(vatRate);

  /// اسم الضريبة بنسبة الفاتورة نفسها — الفاتورة القديمة تحتفظ بنسبتها لو
  /// المحل غيّر بلده بعد كده، عشان الرقم المطبوع يطابق النسبة المكتوبة.
  String taxLabelFor(double rate) =>
      rate <= 0 ? 'لا توجد ضريبة' : '${spec.taxName} ${(rate * 100).round()}%';
  String taxShortFor(double rate) =>
      rate <= 0 ? 'لا ضريبة' : 'الضريبة ${(rate * 100).round()}%';
  String get customersDueTitle => isEgypt ? 'مستحقات على العملاء' : 'مبالغ مستحقة على العملاء';
  String get taxAuthority => spec.taxAuthority;
  int get vatNumberLength => spec.vatNumberLength;
  int get weekStart => spec.weekStart;
  String get timezone => spec.timezone;

  /// من كود الدولة؛ أي كود غير مدعوم بيرجع للدولة الافتراضية (مصر).
  static CountryProfile of(String code) => CountryProfile(countryFor(code) ?? kDefaultCountry);

  static CountryProfile ofSpec(CountrySpec s) => CountryProfile(s);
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
