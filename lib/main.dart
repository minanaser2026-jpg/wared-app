import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'app.dart';
import 'dev/walk_seed.dart';

/// بناء مسار adb (--dart-define=WALK=true): بيفعّل الـsemantics عشان uiautomator
/// يشوف عناصر الشاشة، وبيزرع بيانات حقيقية في قاعدة البيانات. مقفول في أي بناء عادي.
const bool kWalkMode = bool.fromEnvironment('WALK');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kWalkMode) SemanticsBinding.instance.ensureSemantics();
  final state = AppState();
  await state.init();
  if (kWalkMode) await WalkSeed.seedIfEmpty(state);
  runApp(WaredApp(state: state));
}
