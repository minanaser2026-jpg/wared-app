import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'rd/rd_kit.dart';
import 'rd/rd_batch1.dart';
import 'rd/rd_batch2.dart';

/// معاينات التصميم الجديد — مدخل تجريبي فقط، مش بيتشحن في التطبيق.
/// --dart-define=RD_START=0 رقم أول شاشة
const int _start = int.fromEnvironment('RD_START', defaultValue: 0);

class RdScreenDef {
  final String id;
  final String name;
  final Widget Function() build;
  const RdScreenDef(this.id, this.name, this.build);
}

final List<RdScreenDef> rdScreens = <RdScreenDef>[
  RdScreenDef('launch', 'شاشة الإقلاع', rdLaunch),
  RdScreenDef('onboarding', 'التعريف بأول تشغيل', rdOnboarding),
  RdScreenDef('store_setup', 'إعداد المحل', rdStoreSetup),
  RdScreenDef('join_shop', 'الانضمام لمحل', rdJoinShop),
  RdScreenDef('employee_session', 'مين بيبيع؟', rdEmployeeSession),
  RdScreenDef('admin_gate', 'لوحة الإدارة — البوابة', rdAdminGate),
  RdScreenDef('home', 'الرئيسية', rdHome),
  RdScreenDef('invoices', 'الفواتير', rdInvoices),
  RdScreenDef('items', 'الأصناف', rdItems),
  RdScreenDef('reports', 'التقارير', rdReports),
];

void main() {
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Rc.bg,
  ));
  runApp(const RdPreviewApp());
}

class RdPreviewApp extends StatefulWidget {
  const RdPreviewApp({super.key});
  @override
  State<RdPreviewApp> createState() => _RdPreviewAppState();
}

class _RdPreviewAppState extends State<RdPreviewApp> {
  int _i = _start.clamp(0, rdScreens.length - 1);

  void _go(int d) {
    setState(() => _i = (_i + d).clamp(0, rdScreens.length - 1));
    debugPrint('RD> ${_i + 1}/${rdScreens.length} ${rdScreens[_i].id} ${rdScreens[_i].name}');
  }

  @override
  Widget build(BuildContext context) {
    final s = rdScreens[_i];
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Amiri',
        fontFamilyFallback: const ['NotoArabic'],
        scaffoldBackgroundColor: Rc.bg,
        colorScheme: const ColorScheme.dark(primary: Rc.orangeHot, surface: Rc.bg),
      ),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: Rc.bg,
          body: Stack(children: [
            Positioned.fill(child: s.build()),
            Positioned(
              top: 54, left: 0, width: 42, height: 42,
              child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => _go(1)),
            ),
            Positioned(
              top: 54, right: 0, width: 42, height: 42,
              child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => _go(-1)),
            ),
          ]),
        ),
      ),
    );
  }
}
