import 'package:intl/intl.dart';

const _arMonths = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
const _arDays = ['السبت', 'الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة'];

/// عزل اتجاه الأرقام داخل نص عربي (LRI … PDI)
String iso(Object v) => '\u2066$v\u2069';

/// 245.00 / 3,480.00 — منزلتان دائمًا وفاصل آلاف
String money(num v) {
  final s = v.abs().toStringAsFixed(2);
  final parts = s.split('.');
  final buf = StringBuffer();
  final digits = parts[0];
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
    buf.write(digits[i]);
  }
  final sign = v < 0 ? '−' : '';
  return '$sign$buf.${parts[1]}';
}

String moneyMinor(int minor) => money(minor / 100.0);

String qty(double q) {
  if (q == q.roundToDouble()) return q.toStringAsFixed(0);
  return q.toStringAsFixed(q.abs() * 10 == (q.abs() * 10).roundToDouble() ? 1 : 2);
}

String percent(num v) {
  final s = v.toStringAsFixed(v == v.roundToDouble() ? 0 : 1);
  return '$s%';
}

String arDate(DateTime d) => '${d.day} ${_arMonths[d.month - 1]} ${d.year}';
String arDateShort(DateTime d) => '${d.day} ${_arMonths[d.month - 1]}';
String arDateNum(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
String arTime(DateTime d) {
  final h24 = d.hour;
  final h = h24 % 12 == 0 ? 12 : h24 % 12;
  final m = d.minute.toString().padLeft(2, '0');
  return '$h:$m ${h24 < 12 ? 'ص' : 'م'}';
}
String arDateTime(DateTime d) => '${arDate(d)} · ${arTime(d)}';
String isoDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
String monthLabel(DateTime d) => '${_arMonths[d.month - 1]} ${d.year}';
String weekDayName(DateTime d) => _arDays[d.weekday % 7];

String phoneFmt(String raw, String country) {
  final d = raw.replaceAll(RegExp(r'\D'), '');
  if (country == 'sa') {
    var n = d;
    if (n.startsWith('966')) n = n.substring(3);
    if (n.startsWith('0')) n = n.substring(1);
    if (n.length == 9) return '+966 ${n[0]}${n[1]} ${n.substring(2, 5)} ${n.substring(5)}';
    return raw;
  }
  var n = d;
  if (n.startsWith('20')) n = '0${n.substring(2)}';
  if (n.length == 11) return '${n.substring(0, 4)} ${n.substring(4, 7)} ${n.substring(7)}';
  return raw;
}

String vatFmt(String raw, String country) {
  final d = raw.replaceAll(RegExp(r'\D'), '');
  if (country == 'eg' && d.length == 9) {
    return '${d.substring(0, 3)}-${d.substring(3, 6)}-${d.substring(6)}';
  }
  return d;
}
