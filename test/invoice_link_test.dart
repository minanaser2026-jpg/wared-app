import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:wared/core/invoice_link.dart';

String decode(String url) {
  final hash = url.split('#').last;
  var s = hash.replaceAll('-', '+').replaceAll('_', '/');
  while (s.length % 4 != 0) {
    s += '=';
  }
  return utf8.decode(base64.decode(s));
}

void main() {
  test('لينك الفاتورة: صفحة ثابتة والبيانات جوه الرابط', () {
    final url = InvoiceLink.build(
      storeName: 'بقالة النور',
      invoiceNumber: '12',
      issuedAt: DateTime(2026, 12, 28),
      subtotalMinor: 4211,
      taxMinor: 589,
      totalMinor: 4800,
      paidMinor: 4800,
      status: 'paid',
      phone: '01005551122',
      items: [
        (name: 'زيت عافية 1 لتر', qty: 1, unitPrice: 4800, note: 'بدون فاتورة'),
      ],
    );
    expect(url.startsWith('https://minanaser2026-jpg.github.io/wared-app/r.html#'), true);
    final p = decode(url);
    final f = p.split('~');
    expect(f[0], '2');
    expect(f[1], 'بقالة النور');
    expect(f[2], '12');
    expect(f[3], '2026-12-28');
    expect(f[4], '42.11');
    expect(f[5], '0.00');
    expect(f[6], '5.89');
    expect(f[7], '48.00');
    expect(f[8], '48.00');
    expect(f[9], 'paid');
    expect(f[10], '01005551122');
    expect(f[13], 'زيت عافية 1 لتر:1:48.00:بدون فاتورة');
  });

  test('لينك الفاتورة: من غير رقم محل بيفضل يفتح الصفحة', () {
    final url = InvoiceLink.build(
      storeName: 'محل',
      invoiceNumber: '3',
      issuedAt: DateTime(2026, 1, 5),
      subtotalMinor: 1000,
      taxMinor: 0,
      totalMinor: 1000,
      paidMinor: 0,
      status: 'due',
    );
    expect(url.contains('r.html#'), true);
    final f = decode(url).split('~');
    expect(f[10], '');
    expect(f[13], '');
  });

  test('لينك الفاتورة: الفواصل في الأسماء مابتكسرش التقسيم', () {
    final url = InvoiceLink.build(
      storeName: 'محل ~ تجريبي',
      invoiceNumber: '7',
      issuedAt: DateTime(2026, 2, 2),
      subtotalMinor: 500,
      taxMinor: 0,
      totalMinor: 500,
      paidMinor: 500,
      status: 'paid',
      items: [(name: 'صنف: خاص', qty: 2, unitPrice: 250, note: '')],
    );
    final f = decode(url).split('~');
    expect(f.length, 14);
    expect(f[1].contains('~'), false);
    expect(f[13].split(':').length, 3);
  });
}
