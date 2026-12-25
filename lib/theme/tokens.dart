import 'package:flutter/material.dart';

/// ألوان ومسافات وزوايا وظلال من مواصفات وارد 1.0
class T {
  static const bgL = Color(0xFFF5F6F8);
  static const surfL = Color(0xFFFFFFFF);
  static const surf2L = Color(0xFFFBFCFD);
  static const inkL = Color(0xFF0B1220);
  static const ink2L = Color(0xFF5B6577);
  static const ink3L = Color(0xFF8B94A6);
  static const lineL = Color(0xFFECEEF3);
  static const line2L = Color(0xFFF4F6F9);
  static const accL = Color(0xFF2549FF);
  static const accInkL = Color(0xFFFFFFFF);
  static const accSoftL = Color(0xFFEBEEFF);
  static const acc2L = Color(0xFF1B37D6);
  static const chart2L = Color(0xFFDDE3FF);
  static const chart3L = Color(0xFF8B5CF6);
  static const heroL = Color(0xFF0B1220);
  static const okL = Color(0xFF0E8F62);
  static const okSoftL = Color(0xFFE6F4EE);
  static const warnL = Color(0xFFB26A00);
  static const warnSoftL = Color(0xFFFCF1DE);
  static const badL = Color(0xFFD2453A);
  static const badSoftL = Color(0xFFFDECEA);

  static const bgD = Color(0xFF080A0F);
  static const surfD = Color(0xFF12161F);
  static const surf2D = Color(0xFF171C27);
  static const inkD = Color(0xFFF1F4F9);
  static const ink2D = Color(0xFF9BA4B6);
  static const ink3D = Color(0xFF6E7787);
  static const lineD = Color(0xFF1E2431);
  static const line2D = Color(0xFF191E29);
  static const accD = Color(0xFF7B93FF);
  static const accInkD = Color(0xFF0B1220);
  static const accSoftD = Color(0xFF18203A);
  static const acc2D = Color(0xFF93A6FF);
  static const chart2D = Color(0xFF242E4E);
  static const chart3D = Color(0xFFA78BFA);
  static const heroD = Color(0xFF1A2130);
  static const okD = Color(0xFF3FB98A);
  static const okSoftD = Color(0xFF12241E);
  static const warnD = Color(0xFFE0A44A);
  static const warnSoftD = Color(0xFF241C10);
  static const badD = Color(0xFFFF8B7B);
  static const badSoftD = Color(0xFF2E1512);

  static const heroDim = Color(0x9EFFFFFF);
  static const heroLine = Color(0x1FFFFFFF);
  static const brandBlue = Color(0xFF2549FF);
  static const brandPurple = Color(0xFF7C5CFF);

  static const s4 = 4.0, s6 = 6.0, s8 = 8.0, s10 = 10.0, s12 = 12.0, s14 = 14.0,
      s16 = 16.0, s18 = 18.0, s20 = 20.0, s22 = 22.0, s26 = 26.0, s30 = 30.0, s34 = 34.0;

  static const rHero = 30.0, rCard = 28.0, rCard2 = 24.0, rBtn = 20.0, rBtnSm = 16.0,
      rField = 16.0, rIt = 15.0, rPill = 99.0, rSheet = 28.0, rNav = 26.0;

  static List<BoxShadow> sh(Brightness b) => b == Brightness.light
      ? const [
          BoxShadow(color: Color(0x0A0B1220), offset: Offset(0, 1), blurRadius: 2),
          BoxShadow(color: Color(0x420B1220), offset: Offset(0, 18), blurRadius: 40, spreadRadius: -26),
        ]
      : const [
          BoxShadow(color: Color(0x80000000), offset: Offset(0, 1), blurRadius: 2),
          BoxShadow(color: Color(0xE6000000), offset: Offset(0, 18), blurRadius: 40, spreadRadius: -26),
        ];

  static List<BoxShadow> sh2(Brightness b) => b == Brightness.light
      ? const [
          BoxShadow(color: Color(0x0D0B1220), offset: Offset(0, 2), blurRadius: 6),
          BoxShadow(color: Color(0x570B1220), offset: Offset(0, 26), blurRadius: 56, spreadRadius: -30),
        ]
      : const [
          BoxShadow(color: Color(0x80000000), offset: Offset(0, 2), blurRadius: 6),
          BoxShadow(color: Color(0xE6000000), offset: Offset(0, 26), blurRadius: 56, spreadRadius: -30),
        ];

  static Color hair(Brightness b) => b == Brightness.light ? const Color(0x0B0B1220) : const Color(0x0DFFFFFF);

  static const heroGradLight = LinearGradient(
    begin: Alignment(-0.6, -1), end: Alignment(0.6, 1),
    colors: [Color(0xFF0B1220), Color(0xFF111C3D), Color(0xFF1B2B6E)],
    stops: [0.0, 0.52, 1.0],
  );
  static const heroGradDark = LinearGradient(
    begin: Alignment(-0.6, -1), end: Alignment(0.6, 1),
    colors: [Color(0xFF1A2130), Color(0xFF202A47), Color(0xFF2A3566)],
    stops: [0.0, 0.55, 1.0],
  );
  static const brandGrad = LinearGradient(
    begin: Alignment.topLeft, end: Alignment.bottomRight,
    colors: [Color(0xFF16224A), Color(0xFF2549FF)],
  );
  static const launchGrad = LinearGradient(
    begin: Alignment.topLeft, end: Alignment.bottomRight,
    colors: [Color(0xFF1E3BE0), Color(0xFF5C7CFF)],
  );
}

class Pal {
  final bool dark;
  const Pal(this.dark);
  factory Pal.of(BuildContext c) => Pal(Theme.of(c).brightness == Brightness.dark);
  Color get bg => dark ? T.bgD : T.bgL;
  Color get surf => dark ? T.surfD : T.surfL;
  Color get surf2 => dark ? T.surf2D : T.surf2L;
  Color get ink => dark ? T.inkD : T.inkL;
  Color get ink2 => dark ? T.ink2D : T.ink2L;
  Color get ink3 => dark ? T.ink3D : T.ink3L;
  Color get line => dark ? T.lineD : T.lineL;
  Color get line2 => dark ? T.line2D : T.line2L;
  Color get acc => dark ? T.accD : T.accL;
  Color get accInk => dark ? T.accInkD : T.accInkL;
  Color get accSoft => dark ? T.accSoftD : T.accSoftL;
  Color get acc2 => dark ? T.acc2D : T.acc2L;
  Color get chart2 => dark ? T.chart2D : T.chart2L;
  Color get chart3 => dark ? T.chart3D : T.chart3L;
  Color get hero => dark ? T.heroD : T.heroL;
  Color get ok => dark ? T.okD : T.okL;
  Color get okSoft => dark ? T.okSoftD : T.okSoftL;
  Color get warn => dark ? T.warnD : T.warnL;
  Color get warnSoft => dark ? T.warnSoftD : T.warnSoftL;
  Color get bad => dark ? T.badD : T.badL;
  Color get badSoft => dark ? T.badSoftD : T.badSoftL;
  LinearGradient get heroGrad => dark ? T.heroGradDark : T.heroGradLight;
  Brightness get brightness => dark ? Brightness.dark : Brightness.light;
}
