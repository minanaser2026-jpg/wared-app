import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wared/app.dart';
import 'package:wared/data/db.dart';

Future<AppState> freshState({String name = '', String country = 'eg'}) async {
  sqfliteFfiInit();
  final db = await Db.open(path: ':memory:', factory: databaseFactoryFfi);
  final s = AppState();
  await s.init(database: db);
  if (name.isNotEmpty || country != 'eg') {
    s.store.name = name;
    s.store.country = country;
    await s.repo.saveStore(s.store);
  }
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('أول تشغيل على جهاز سعودي: الدولة والضريبة سعودية', () async {
    final s = await freshState();
    await s.detectCountryOnFirstRun(deviceIso: 'sa', allowNetwork: false);
    expect(s.store.country, 'sa');
    expect(s.profile.vatRate, 0.15);
    expect(s.profile.currencySymbol, 'ر.س');
    expect(s.profile.name, 'السعودية');
  });

  test('أول تشغيل على جهاز مصري: مصر و14%', () async {
    final s = await freshState();
    await s.detectCountryOnFirstRun(deviceIso: 'eg', allowNetwork: false);
    expect(s.store.country, 'eg');
    expect(s.profile.vatRate, 0.14);
  });

  test('أول تشغيل على جهاز إماراتي: 5% ودرهم', () async {
    final s = await freshState();
    await s.detectCountryOnFirstRun(deviceIso: 'ae', allowNetwork: false);
    expect(s.store.country, 'ae');
    expect(s.profile.vatRate, 0.05);
  });

  test('مستخدم عنده محل بالفعل: بلده وضريبته ما بيتغيّروش', () async {
    final s = await freshState(name: 'محل نور', country: 'eg');
    await s.detectCountryOnFirstRun(deviceIso: 'sa', allowNetwork: false);
    expect(s.store.country, 'eg', reason: 'إعدادات المستخدم المحفوظة ممنوع تتغيّر');
    expect(s.profile.vatRate, 0.14);
  });

  test('دولة الجهاز غير مدعومة: مفيش تغيير من غير معلومة', () async {
    final s = await freshState();
    await s.detectCountryOnFirstRun(deviceIso: 'us', allowNetwork: false);
    expect(s.store.country, 'eg');
  });
}
