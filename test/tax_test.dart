import 'package:flutter_test/flutter_test.dart';
import 'package:wared/core/tax.dart';

void main() {
  group('ضريبة القيمة المضافة', () {
    test('مصر 14% سعر شامل: 245.00 تشمل الضريبة', () {
      final t = TaxEngine.compute(grossMinor: 24500, rate: 0.14, inclusive: true);
      expect(t.totalMinor, 24500);
      expect(t.subtotalMinor, 21491);
      expect(t.taxMinor, 3009);
      expect(t.subtotalMinor + t.taxMinor, t.totalMinor);
    });

    test('السعودية 15% سعر شامل: 115.00', () {
      final t = TaxEngine.compute(grossMinor: 11500, rate: 0.15, inclusive: true);
      expect(t.totalMinor, 11500);
      expect(t.subtotalMinor, 10000);
      expect(t.taxMinor, 1500);
    });

    test('مصر 14% سعر غير شامل: 100.00 تصير 114.00', () {
      final t = TaxEngine.compute(grossMinor: 10000, rate: 0.14, inclusive: false);
      expect(t.subtotalMinor, 10000);
      expect(t.taxMinor, 1400);
      expect(t.totalMinor, 11400);
    });

    test('السعودية 15% سعر غير شامل: 100.00 تصير 115.00', () {
      final t = TaxEngine.compute(grossMinor: 10000, rate: 0.15, inclusive: false);
      expect(t.totalMinor, 11500);
    });

    test('التقريب منزلتين والفرق لا يضيع', () {
      final t = TaxEngine.compute(grossMinor: 1000, rate: 0.14, inclusive: true);
      expect(t.subtotalMinor + t.taxMinor, 1000);
      expect(t.subtotalMinor, 877);
      expect(t.taxMinor, 123);
    });

    test('معدلات كل بلد', () {
      expect(CountryProfile.eg.vatRate, 0.14);
      expect(CountryProfile.sa.vatRate, 0.15);
      expect(CountryProfile.eg.currencySymbol, 'ج.م');
      expect(CountryProfile.sa.currencySymbol, 'ر.س');
    });
  });
}
