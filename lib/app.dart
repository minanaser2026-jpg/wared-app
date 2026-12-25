import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:sqflite/sqflite.dart';
import 'core/tax.dart';
import 'data/db.dart';
import 'data/models.dart';
import 'data/repo.dart';
import 'theme/theme.dart';
import 'ui/screens/launch_screen.dart';

class AppState extends ChangeNotifier {
  Database? db;
  late Store store;
  late Repo repo;
  ThemeMode mode = ThemeMode.system;

  Future<void> init({Database? database}) async {
    db = database ?? await Db.instance();
    store = await Repo.loadStore(db!);
    repo = Repo(db!, store);
    mode = store.themeMode == 'light'
        ? ThemeMode.light
        : store.themeMode == 'dark'
            ? ThemeMode.dark
            : ThemeMode.system;
  }

  CountryProfile get profile => CountryProfile.of(store.country);

  Future<void> updateStore(Store s) async {
    store = s;
    repo = Repo(db!, store);
    await repo.saveStore(s);
    mode = s.themeMode == 'light'
        ? ThemeMode.light
        : s.themeMode == 'dark'
            ? ThemeMode.dark
            : ThemeMode.system;
    notifyListeners();
  }

  Future<void> setTheme(String value) async {
    store.themeMode = value;
    await updateStore(store);
  }

  Future<void> deleteEverything() async {
    await repo.deleteAllData();
    store = await Repo.loadStore(db!);
    repo = Repo(db!, store);
    notifyListeners();
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);
  static AppState of(BuildContext context) {
    final s = context.dependOnInheritedWidgetOfExactType<AppScope>()?.notifier;
    assert(s != null, 'AppScope غير موجود');
    return s!;
  }
}

class WaredApp extends StatelessWidget {
  final AppState state;
  final Widget? home;
  const WaredApp({super.key, required this.state, this.home});

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: AnimatedBuilder(
        animation: state,
        builder: (context, _) => MaterialApp(
          title: 'وارد',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: state.mode,
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.2, child: child!),
          ),
          home: home ?? const LaunchScreen(),
        ),
      ),
    );
  }
}
