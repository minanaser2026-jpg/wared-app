import 'package:flutter_test/flutter_test.dart';
import 'package:wared/core/format.dart';

void main() {
  test('تنسيق المبالغ: منزلتان وفاصل آلاف', () {
    expect(money(2.45), '2.45');
    expect(money(245), '245.00');
    expect(money(3480), '3,480.00');
    expect(money(1234567.891), '1,234,567.89');
    expect(money(-45), '−45.00');
    expect(moneyMinor(24500), '245.00');
  });

  test('النسب والتواريخ', () {
    expect(percent(14), '14%');
    expect(percent(12.5), '12.5%');
    final d = DateTime(2026, 12, 25, 11, 20);
    expect(arDate(d), '25 ديسمبر 2026');
    expect(arDateNum(d), '25/12/2026');
    expect(arTime(d), '11:20 ص');
    expect(arTime(DateTime(2026, 1, 1, 15, 5)), '3:05 م');
  });

  test('الهاتف وعزل الأرقام', () {
    expect(phoneFmt('01005551122', 'eg'), '0100 555 1122');
    expect(phoneFmt('551234567', 'sa'), '+966 55 123 4567');
    expect(iso('245'), '\u2066245\u2069');
  });
}
