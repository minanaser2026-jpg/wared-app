/// جدول الدول: عملة، ضريبة، اسم الضريبة، الجهة الضريبية، وبداية الأسبوع.
///
/// نسب الضريبة القياسية مأخوذة من جدول PwC «Standard VAT rates» (آخر مراجعة لكل
/// دولة موضّحة في التعليق جانبها، واطُّلع عليه 27 ديسمبر 2026):
///   https://taxsummaries.pwc.com/quick-charts/value-added-tax-vat-rates/
/// الدول اللي ماعندهاش ضريبة قيمة مضافة مسجّلة عند PwC (قطر، الكويت، ليبيا)
/// نسبتُها صفر، والتطبيق بيعرض «لا توجد ضريبة قيمة مضافة» بدل نسبة.
///
/// مفيش أي رقم هنا مخترع: اللي مش موثّق سيبناه صفر/افتراضي بدل ما نخترع.
library;

class CountrySpec {
  /// كود الدولة ISO بحروف صغيرة: 'eg'، 'sa'…
  final String code;
  final String name;

  final String currencySymbol;
  final String currencyIso;

  /// نسبة ضريبة القيمة المضافة القياسية (0.14 = 14%).
  final double vatRate;
  final String taxName;
  final String taxAuthority;

  final String dialCode;
  /// طول الرقم الضريبي المتوقع (0 = بدون تحقق صارم).
  final int vatNumberLength;
  final int weekStart; // DateTime.saturday / sunday / monday
  final String timezone;

  /// اسم مستند البيع للمستهلك والمنشأة.
  final String invoiceTitle;
  final String receiptTitle;

  /// هل السعر المعروض شامل الضريبة افتراضيًا في أول تشغيل.
  final bool defaultTaxInclusive;

  const CountrySpec({
    required this.code,
    required this.name,
    required this.currencySymbol,
    required this.currencyIso,
    required this.vatRate,
    required this.taxName,
    required this.taxAuthority,
    required this.dialCode,
    this.vatNumberLength = 0,
    this.weekStart = DateTime.saturday,
    required this.timezone,
    this.invoiceTitle = 'فاتورة ضريبية',
    this.receiptTitle = 'إيصال',
    this.defaultTaxInclusive = true,
  });

  bool get hasVat => vatRate > 0;

  /// نص الضريبة كما يظهر للمستخدم: الاسم ثم النسبة بأرقام عربية وعلامة «٪»،
  /// عشان النسبة تفضل ملزوقة بالرقم في العرض من اليمين لليسار.
  String get vatLabel {
    if (!hasVat) return 'لا توجد ضريبة قيمة مضافة';
    final n = (vatRate * 100).round();
    final arabic = '$n'.replaceAllMapped(RegExp(r'[0-9]'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);
    // عزل اتجاهي (LRI…PDI) حوالين النسبة: بيمنع علامة «٪» إنها تقفز
    // جنب العملة في السطر العربي، فتفضل ملزوقة بالرقم زي أي تطبيق عربي.
    return '$taxName \u2066$arabic٪\u2069';
  }
}

const CountrySpec kEgypt = CountrySpec(
  code: 'eg',
  name: 'مصر',
  currencySymbol: 'ج.م',
  currencyIso: 'EGP',
  vatRate: 0.14, // PwC — مراجعة 17 أغسطس 2026
  taxName: 'ضريبة القيمة المضافة',
  taxAuthority: 'مصلحة الضرائب المصرية',
  dialCode: '+20',
  vatNumberLength: 9,
  weekStart: DateTime.saturday,
  timezone: 'Africa/Cairo',
  invoiceTitle: 'فاتورة إلكترونية',
  receiptTitle: 'إيصال إلكتروني',
);

const CountrySpec kSaudi = CountrySpec(
  code: 'sa',
  name: 'السعودية',
  currencySymbol: 'ر.س',
  currencyIso: 'SAR',
  vatRate: 0.15, // PwC — مراجعة 29 يوليو 2026
  taxName: 'ضريبة القيمة المضافة',
  taxAuthority: 'هيئة الزكاة والضريبة والجمارك',
  dialCode: '+966',
  vatNumberLength: 15,
  weekStart: DateTime.sunday,
  timezone: 'Asia/Riyadh',
  invoiceTitle: 'فاتورة ضريبية',
  receiptTitle: 'فاتورة ضريبية مبسطة',
);

const CountrySpec kUae = CountrySpec(
  code: 'ae',
  name: 'الإمارات',
  currencySymbol: 'د.إ',
  currencyIso: 'AED',
  vatRate: 0.05, // PwC — مراجعة 25 نوفمبر 2026
  taxName: 'ضريبة القيمة المضافة',
  taxAuthority: 'الهيئة الاتحادية للضرائب',
  dialCode: '+971',
  vatNumberLength: 15,
  weekStart: DateTime.sunday,
  timezone: 'Asia/Dubai',
);

const CountrySpec kBahrain = CountrySpec(
  code: 'bh',
  name: 'البحرين',
  currencySymbol: 'د.ب',
  currencyIso: 'BHD',
  vatRate: 0.10, // PwC — مراجعة 26 يوليو 2026
  taxName: 'ضريبة القيمة المضافة',
  taxAuthority: 'الجهاز الوطني للإيرادات',
  dialCode: '+973',
  vatNumberLength: 15,
  weekStart: DateTime.sunday,
  timezone: 'Asia/Bahrain',
);

const CountrySpec kOman = CountrySpec(
  code: 'om',
  name: 'عُمان',
  currencySymbol: 'ر.ع',
  currencyIso: 'OMR',
  vatRate: 0.05, // PwC — مراجعة 7 يوليو 2026
  taxName: 'ضريبة القيمة المضافة',
  taxAuthority: 'جهاز الضرائب',
  dialCode: '+968',
  vatNumberLength: 15,
  weekStart: DateTime.sunday,
  timezone: 'Asia/Muscat',
);

const CountrySpec kQatar = CountrySpec(
  code: 'qa',
  name: 'قطر',
  currencySymbol: 'ر.ق',
  currencyIso: 'QAR',
  vatRate: 0, // PwC: لا توجد ضريبة قيمة مضافة
  taxName: 'ضريبة القيمة المضافة',
  taxAuthority: 'الهيئة العامة للضرائب',
  dialCode: '+974',
  weekStart: DateTime.sunday,
  timezone: 'Asia/Qatar',
);

const CountrySpec kKuwait = CountrySpec(
  code: 'kw',
  name: 'الكويت',
  currencySymbol: 'د.ك',
  currencyIso: 'KWD',
  vatRate: 0, // PwC: لا توجد ضريبة قيمة مضافة
  taxName: 'ضريبة القيمة المضافة',
  taxAuthority: 'وزارة المالية',
  dialCode: '+965',
  weekStart: DateTime.sunday,
  timezone: 'Asia/Kuwait',
);

const CountrySpec kJordan = CountrySpec(
  code: 'jo',
  name: 'الأردن',
  currencySymbol: 'د.أ',
  currencyIso: 'JOD',
  vatRate: 0.16, // PwC: ضريبة مبيعات 16%
  taxName: 'ضريبة المبيعات',
  taxAuthority: 'دائرة ضريبة الدخل والمبيعات',
  dialCode: '+962',
  weekStart: DateTime.saturday,
  timezone: 'Asia/Amman',
);

const CountrySpec kLebanon = CountrySpec(
  code: 'lb',
  name: 'لبنان',
  currencySymbol: 'ل.ل',
  currencyIso: 'LBP',
  vatRate: 0.11, // PwC — مراجعة 1 يوليو 2026
  taxName: 'ضريبة القيمة المضافة',
  taxAuthority: 'مديرية الضريبة على القيمة المضافة',
  dialCode: '+961',
  weekStart: DateTime.saturday,
  timezone: 'Asia/Beirut',
);

const CountrySpec kMorocco = CountrySpec(
  code: 'ma',
  name: 'المغرب',
  currencySymbol: 'د.م',
  currencyIso: 'MAD',
  vatRate: 0.20, // PwC — مراجعة 30 أبريل 2026
  taxName: 'الضريبة على القيمة المضافة',
  taxAuthority: 'المديرية العامة للضرائب',
  dialCode: '+212',
  weekStart: DateTime.monday,
  timezone: 'Africa/Casablanca',
);

const CountrySpec kTunisia = CountrySpec(
  code: 'tn',
  name: 'تونس',
  currencySymbol: 'د.ت',
  currencyIso: 'TND',
  vatRate: 0.19, // PwC — مراجعة 28 نوفمبر 2026
  taxName: 'الضريبة على القيمة المضافة',
  taxAuthority: 'المديرية العامة للضرائب',
  dialCode: '+216',
  weekStart: DateTime.monday,
  timezone: 'Africa/Tunis',
);

const CountrySpec kLibya = CountrySpec(
  code: 'ly',
  name: 'ليبيا',
  currencySymbol: 'د.ل',
  currencyIso: 'LYD',
  vatRate: 0, // PwC: لا توجد ضريبة قيمة مضافة
  taxName: 'ضريبة القيمة المضافة',
  taxAuthority: 'وزارة المالية',
  dialCode: '+218',
  weekStart: DateTime.monday,
  timezone: 'Africa/Tripoli',
);

/// الدول المدعومة، بالترتيب اللي بيظهر في شاشة الاختيار.
const List<CountrySpec> kCountries = [
  kEgypt,
  kSaudi,
  kUae,
  kKuwait,
  kQatar,
  kBahrain,
  kOman,
  kJordan,
  kLebanon,
  kLibya,
  kTunisia,
  kMorocco,
];

/// الدولة الافتراضية لما مفيش أي معلومة (مصر — أول سوق للتطبيق).
const CountrySpec kDefaultCountry = kEgypt;

/// كود ISO (بأي حالة أحرف) → الدولة، أو null لو مش مدعومة.
CountrySpec? countryFor(String? isoCode) {
  if (isoCode == null) return null;
  final c = isoCode.trim().toLowerCase();
  if (c.length != 2) return null;
  for (final s in kCountries) {
    if (s.code == c) return s;
  }
  return null;
}

/// كود الدولة من اسم لغة الجهاز: 'ar_SA' → 'sa'، 'en-US' → 'us'.
/// دالة نقية عشان تتختبر من غير جهاز.
String? isoFromLocaleName(String? localeName) {
  if (localeName == null || localeName.isEmpty) return null;
  final parts = localeName.split(RegExp(r'[-_]'));
  if (parts.length < 2) return null;
  final c = parts.last.trim().toLowerCase();
  return c.length == 2 ? c : null;
}
