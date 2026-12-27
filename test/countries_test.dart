import 'package:flutter_test/flutter_test.dart';
import 'package:wared/core/countries.dart';
import 'package:wared/core/tax.dart';

void main() {
  test('جدول الدول: مصر والسعودية بقيمهم الحقيقية', () {
    final eg = countryFor('eg')!;
    expect(eg.name, 'مصر');
    expect(eg.currencyIso, 'EGP');
    expect(eg.vatRate, 0.14);
    expect(eg.vatNumberLength, 9);
    expect(eg.dialCode, '+20');

    final sa = countryFor('SA')!; // بأي حالة أحرف
    expect(sa.name, 'السعودية');
    expect(sa.currencyIso, 'SAR');
    expect(sa.vatRate, 0.15);
    expect(sa.vatNumberLength, 15);
    expect(sa.dialCode, '+966');
    expect(sa.taxAuthority, 'هيئة الزكاة والضريبة والجمارك');
  });

  test('باقي الدول: نسب موثّقة من PwC', () {
    expect(countryFor('ae')!.vatRate, 0.05);
    expect(countryFor('bh')!.vatRate, 0.10);
    expect(countryFor('om')!.vatRate, 0.05);
    expect(countryFor('jo')!.vatRate, 0.16);
    expect(countryFor('lb')!.vatRate, 0.11);
    expect(countryFor('ma')!.vatRate, 0.20);
    expect(countryFor('tn')!.vatRate, 0.19);
    // دول ماعندهاش ضريبة قيمة مضافة مسجّلة
    expect(countryFor('qa')!.vatRate, 0);
    expect(countryFor('kw')!.vatRate, 0);
    expect(countryFor('ly')!.vatRate, 0);
    expect(countryFor('qa')!.vatLabel, 'لا توجد ضريبة قيمة مضافة');
  });

  test('الدولة غير المدعومة بترجع null، والملف بيرجع للافتراضي', () {
    expect(countryFor('us'), isNull);
    expect(countryFor(''), isNull);
    expect(countryFor(null), isNull);
    expect(CountryProfile.of('us').code, 'eg');
    expect(CountryProfile.of('sa').vatRate, 0.15);
    expect(CountryProfile.of('ae').currencySymbol, 'د.إ');
  });

  test('كود الدولة من اسم لغة الجهاز', () {
    expect(isoFromLocaleName('ar_SA'), 'sa');
    expect(isoFromLocaleName('ar-EG'), 'eg');
    expect(isoFromLocaleName('en_US'), 'us');
    expect(isoFromLocaleName('ar'), isNull);
    expect(isoFromLocaleName(''), isNull);
    expect(isoFromLocaleName(null), isNull);
  });

  test('الضريبة بتتحسب بنسبة البلد', () {
    final sa = CountryProfile.of('sa');
    final t = TaxEngine.compute(grossMinor: 11500, rate: sa.vatRate, inclusive: true);
    expect(t.totalMinor, 11500);
    expect(t.taxMinor, 1500);
    expect(t.subtotalMinor, 10000);
    final eg = CountryProfile.of('eg');
    final e = TaxEngine.compute(grossMinor: 11400, rate: eg.vatRate, inclusive: true);
    expect(e.taxMinor, 1400);
  });
}
