import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:wared/core/tax.dart';

String decode(String payload) {
  final bytes = base64.decode(payload);
  final out = <String>[];
  var i = 0;
  while (i < bytes.length) {
    final tag = bytes[i];
    final len = bytes[i + 1];
    out.add('$tag=${utf8.decode(bytes.sublist(i + 2, i + 2 + len))}');
    i += 2 + len;
  }
  return out.join('|');
}

void main() {
  test('خمسة حقول بترتيب ZATCA/ETA', () {
    final p = TaxEngine.qrPayload(
      sellerName: 'بقالة النور',
      vatNumber: '300000000000003',
      issuedAt: DateTime.utc(2026, 12, 25, 9, 20, 0),
      totalMinor: 24500,
      taxMinor: 3009,
    );
    final parts = decode(p).split('|');
    expect(parts.length, 5);
    expect(parts[0], '1=بقالة النور');
    expect(parts[1], '2=300000000000003');
    expect(parts[2], '3=2026-12-25T09:20:00Z');
    expect(parts[3], '4=245.00');
    expect(parts[4], '5=30.09');
  });

  test('طول الحقل بالبايت لا بالحرف', () {
    final p = TaxEngine.qrPayload(
      sellerName: 'نور',
      vatNumber: '123',
      issuedAt: DateTime.utc(2026, 1, 1),
      totalMinor: 100,
      taxMinor: 10,
    );
    expect(base64.decode(p)[1], 6);
  });

  test('التحقق من الأرقام الضريبية والهواتف', () {
    expect(TaxEngine.validVat('542-678-901', CountryProfile.eg), true);
    expect(TaxEngine.validVat('54267890', CountryProfile.eg), false);
    expect(TaxEngine.validVat('300000000000003', CountryProfile.sa), true);
    expect(TaxEngine.validVat('200000000000003', CountryProfile.sa), false);
    expect(TaxEngine.validPhone('0100 555 1122', CountryProfile.eg), true);
    expect(TaxEngine.validPhone('0111', CountryProfile.eg), false);
    expect(TaxEngine.validPhone('+966 55 123 4567', CountryProfile.sa), true);
  });
}
