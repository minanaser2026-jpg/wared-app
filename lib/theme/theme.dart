import 'dart:ui' show FontVariation;
import 'package:flutter/material.dart';
import 'tokens.dart';
import '../ui/transition/plasma_transition.dart';

TextStyle ts(double size, int weight, Color color,
    {double spacing = 0, double height = 1.35, bool tnum = true}) {
  return TextStyle(
    fontFamily: 'Rubik',
    fontSize: size,
    height: height,
    letterSpacing: spacing,
    color: color,
    fontWeight: FontWeight.values[(weight ~/ 100) - 1],
    fontVariations: [FontVariation('wght', weight.toDouble())],
    fontFeatures: [if (tnum) const FontFeature.tabularFigures()],
  );
}

ThemeData buildTheme(Brightness b) {
  final p = Pal(b == Brightness.dark);
  return ThemeData(
    brightness: b,
    useMaterial3: true,
    scaffoldBackgroundColor: p.bg,
    canvasColor: p.bg,
    fontFamily: 'Rubik',
    splashFactory: InkSparkle.splashFactory,
    colorScheme: ColorScheme.fromSeed(
      seedColor: T.accL,
      brightness: b,
      primary: p.acc,
      surface: p.surf,
      error: p.bad,
    ),
    textTheme: TextTheme(
      bodyMedium: ts(14, 500, p.ink),
      bodyLarge: ts(15, 600, p.ink),
      titleMedium: ts(16, 600, p.ink),
    ),
    dividerTheme: DividerThemeData(color: p.line, thickness: 1, space: 1),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: PlasmaPageTransitionsBuilder(),
        TargetPlatform.iOS: PlasmaPageTransitionsBuilder(),
        TargetPlatform.fuchsia: PlasmaPageTransitionsBuilder(),
        TargetPlatform.linux: PlasmaPageTransitionsBuilder(),
        TargetPlatform.macOS: PlasmaPageTransitionsBuilder(),
        TargetPlatform.windows: PlasmaPageTransitionsBuilder(),
      },
    ),
  );
}
