import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:sqflite/sqflite.dart';
import 'core/countries.dart';
import 'core/format.dart';
import 'core/tax.dart';
import 'data/db.dart';
import 'services/system_insets.dart';
import 'services/updater.dart';
import 'ui/screens/update_screen.dart';
import 'ui/widgets/update_notice.dart';

import 'data/models.dart';
import 'data/repo.dart';
import 'services/country_detect.dart';
import 'sync/engine.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'sync/join_service.dart';
import 'sync/firebase_boot.dart';
import 'sync/handlers.dart';
import 'sync/models.dart';
import 'sync/sync_controller.dart';
import 'sync/outbox.dart';
import 'sync/remote.dart';
import 'theme/theme.dart';
import 'theme/tokens.dart';
import 'ui/screens/launch_screen.dart';
import './ui/transition/plasma_transition.dart';

class AppState extends ChangeNotifier {
  Database? db;
  late Store store;
  late Repo repo;
  ThemeMode mode = ThemeMode.system;

  /// حالة المزامنة الظاهرة في الواجهة (تسجيل الدخول، آخر مزامنة، العمليات المعلقة).
  late SyncController sync;

  /// بيزيد لما بيانات المحل تتغيّر من برّه الشاشات (استرجاع نسخة)، عشان
  /// التابات المفتوحة تقرا تاني بدل ما تفضل على بيانات قديمة.
  int dataVersion = 0;

  Future<void> init({Database? database}) async {
    db = database ?? await Db.instance();
    store = await Repo.loadStore(db!);
    repo = Repo(db!, store);
    repo.sync = await _buildSync(db!);
    sync = SyncController(
      repo.sync!,
      autoSync: store.autoSync,
      onAutoSyncChanged: (v) async {
        store.autoSync = v;
        await repo.saveStore(store);
        notifyListeners();
      },
    );
    // «ابدأ محلاً جديداً بهذا الحساب»: بيانات المحل القديم تتمسح من الجهاز
    // (النسخة السحابية القديمة تفضل على حسابها)، والجهاز يتربط بالحساب الجديد.
    sync.onStartFresh = () async {
      await db!.transaction((txn) async {
        for (final t in const [
          'invoice_lines', 'invoices', 'payments', 'stock_moves', 'expenses', 'shifts',
          'audit_log', 'customers', 'items', 'purchases', 'purchase_lines', 'suppliers',
          'approval_requests', 'employees', 'outbox', 'sync_ops', 'sync_state',
        ]) {
          try {
            await txn.delete(t);
          } catch (_) {
            // الجدول مش موجود في نسخة قديمة
          }
        }
      });
      store
        ..name = ''
        ..phone = ''
        ..address = ''
        ..vatNumber = ''
        ..businessType = ''
        ..logoPath = null
        ..invoiceSeq = 0
        ..storeCode = ''
        ..printerMac = ''
        ..printerName = '';
      await db!.update('stores', store.toMap(), where: 'id = ?', whereArgs: [store.id]);
      dataVersion++;
      notifyListeners();
    };
    // أي حفظ محلي بيبلّغ المزامنة التلقائية (بعد مهلة قصيرة تجمع الحفظات).
    repo.sync!.onLocalChange = sync.scheduleAfterSave;
    // إشعار صغير بعد كل مزامنة تلقائية — من غير ما يوقف المستخدم في شغله.
    sync.onAutoSynced = showSyncToast;
    mode = store.themeMode == 'light'
        ? ThemeMode.light
        : store.themeMode == 'dark'
            ? ThemeMode.dark
            : ThemeMode.system;
    // مقاسات النظام الحقيقية (شريط التنقل) — Flutter بيرجّعها صفر على بعض الأجهزة.
    await SystemInsets.refresh();
    // أول تشغيل بس: نضبط الدولة والضريبة من جهاز المستخدم.
    await detectCountryOnFirstRun();
    // الجلسة المحفوظة: من غير كده التطبيق يفتح «مسجّل دخول» والمزامنة مش موصولة.
    await sync.restoreSession();
  }

  /// كشف الدولة أول تشغيل:
  ///   - منطقة الجهاز الأول (بدون إنترنت، وعلى طول).
  ///   - مكان الشبكة بديل في الخلفية لو منطقة الجهاز مش معروفة/مش مدعومة.
  ///   - مابيلمسش إعدادات مستخدم عنده محل بالفعل: بلده وضريبته زي ما هو.
  Future<void> detectCountryOnFirstRun({String? deviceIso, bool allowNetwork = true}) async {
    if (store.name.isNotEmpty) return; // مستخدم قديم — إعداداته محفوظة ومابتتغيّرش
    final spec = countryFor(deviceIso ?? CountryDetect.fromDevice());
    if (spec != null) {
      await _applyDetectedCountry(spec);
      return;
    }
    if (!allowNetwork) return;
    // مفيش منطقة جهاز معروفة: نجرب الشبكة من غير ما نعطّل أول شاشة
    unawaited(() async {
      final iso = await CountryDetect.fromNetwork();
      final spec = countryFor(iso);
      if (spec != null) await _applyDetectedCountry(spec);
    }());
  }

  Future<void> _applyDetectedCountry(CountrySpec spec) async {
    // لو المستخدم بدأ يكتب بيانات محله خلاص، ممنوع نغيّر حاجة من تحت إيده
    if (store.name.isNotEmpty) return;
    if (store.country == spec.code) return;
    store.country = spec.code;
    store.taxInclusive = spec.defaultTaxInclusive;
    await repo.saveStore(store);
    notifyListeners();
  }

  /// تجهيز محرك المزامنة: هوية الجهاز + الساعة المنطقية + الـoutbox.
  Future<SyncEngine> _buildSync(Database db) async {
    var rows = await db.query('sync_state', where: 'id = 1', limit: 1);
    if (rows.isEmpty) {
      final id = 'd${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
      await db.insert('sync_state', {'id': 1, 'device_id': id, 'device_series': 'A', 'last_hlc': 0});
      rows = await db.query('sync_state', where: 'id = 1', limit: 1);
    }
    final state = rows.first;
    final engine = SyncEngine(
      db: db,
      remote: NotConfiguredRemote(),
      outbox: Outbox(db),
      hlc: Hlc((state['last_hlc'] as num?)?.toInt() ?? 0),
      handlers: defaultHandlers(),
    );
    engine.deviceId = state['device_id'] as String;
    engine.series = (state['device_series'] as String?) ?? 'A';
    return engine;
  }

  /// رقم المتجر في السحابة (uid بتاع صاحب المحل). بيتحدد لما الجهاز ينضم.
  String? remoteStoreId;

  /// بيركّب كاتب مستند الكود + بينزّل بصمة كود الموظف على جهازه هو.
  Future<void> wirePinDocs(String storeId, {bool pullOwn = false}) async {
    remoteStoreId = storeId;
    final join = JoinService(FirebaseFirestore.instance);
    repo.pinDocWriter = (memberUid, hash, salt, len) async {
      await join.writePin(storeId, memberUid, hash: hash, salt: salt, len: len);
    };
    if (pullOwn) {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null) {
        final me = await repo.employeeForMember(uid);
        if (me != null && !me.hasPin) {
          final doc = await join.readPin(storeId, uid);
          if (doc != null) {
            await repo.cacheOwnPin(uid, doc.hash, doc.salt, doc.len);
          }
        }
      }
    }
  }

  /// الموظف على جهازه: بينزّل بصمة كوده من مستنده في السحابة لو لسه مش عنده.
  Future<void> pullOwnPin() async {
    final storeId = remoteStoreId;
    if (storeId == null) return;
    await wirePinDocs(storeId, pullOwn: true);
    notifyListeners();
  }

  /// الانضمام لمحل موجود: بعد ما صاحب المحل يوافق، الجهاز بيبقى عضو في المتجر
  /// ده — بنوصّل المزامنة بالمتجر بتاعه ونسحب البيانات.
  Future<void> switchStore(String storeId) async {
    try {
      final remote = await FirebaseBoot.remoteFor(storeId, deviceId: repo.sync?.deviceId);
      repo.sync!.remote = remote;
      repo.sync!.onLocalChange = sync.scheduleAfterSave;
      await repo.sync!.sync();
      await wirePinDocs(storeId, pullOwn: true);
      dataVersion++;
      notifyListeners();
    } catch (_) {
      // لو الشبكة قطعت، المزامنة هتحاول تاني لوحدها
    }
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

  /// بعد استرجاع نسخة احتياطية: نقرا بيانات المحل من القاعدة تاني ونبلّغ الشاشات.
  Future<void> reloadAfterRestore() async {
    store = await Repo.loadStore(db!);
    repo = Repo(db!, store);
    dataVersion++;
    notifyListeners();
  }
}

/// ماسنجر عام: إشعار صغير غير معطّل لأي شاشة، بيظهر لما المزامنة التلقائية تخلص.
final GlobalKey<ScaffoldMessengerState> appMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// إشعار صغير (مش بيوقف الشغل) بيقول إن المزامنة التلقائية خلصت وإيه اللي اتحرك.
void showSyncToast(int pushed, int pulled) {
  final m = appMessengerKey.currentState;
  if (m == null) return;
  final p = Pal(Theme.of(m.context).brightness == Brightness.dark);
  final detail = (pushed == 0 && pulled == 0)
      ? 'لا يوجد جديد'
      : 'رُفع ${iso(pushed)} ونُزّل ${iso(pulled)} من التعديلات';
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
    duration: const Duration(seconds: 3),
    behavior: SnackBarBehavior.floating,
    backgroundColor: p.ink,
    margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    content: Row(
      children: [
        Icon(Icons.check_circle_rounded, size: 20, color: p.ok),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('تمت المزامنة',
                  style: TextStyle(
                      fontFamily: 'Rubik',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: p.surf)),
              const SizedBox(height: 2),
              Text(detail,
                  style: TextStyle(fontFamily: 'Rubik', fontSize: 12, height: 1.4, color: p.surf)),
            ],
          ),
        ),
      ],
    ),
  ));
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);
  static AppState of(BuildContext context) {
    final s = context.getInheritedWidgetOfExactType<AppScope>()?.notifier;
    assert(s != null, 'AppScope غير موجود');
    return s!;
  }

  /// زي of لكن بيسجّل اعتماد الشاشة على حالة التطبيق، فأي تغيير في بيانات
  /// المحل (زي الاسم والعنوان بعد الإعداد) بيتحدّث على الشاشة على طول.
  /// تُستخدم جوه build فقط.
  static AppState watch(BuildContext context) {
    final s = context.dependOnInheritedWidgetOfExactType<AppScope>()?.notifier;
    assert(s != null, 'AppScope غير موجود');
    return s!;
  }
}

class WaredApp extends StatefulWidget {
  final AppState state;
  final Widget? home;
  const WaredApp({super.key, required this.state, this.home});
  @override
  State<WaredApp> createState() => _WaredAppState();
}

/// مفتاح التنقل العام: بنستخدمه لعرض شيت التحديث من جذر التطبيق،
/// عشان يشتغل مهما كانت الشاشة اللي مفتوحة وقت الفحص.
final GlobalKey<NavigatorState> appNavKey = GlobalKey<NavigatorState>();

class _WaredAppState extends State<WaredApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    // الجلسة بتتجدد كل مرة يرجع التطبيق للواجهة، قبل أي مزامنة.
    WidgetsBinding.instance.addObserver(this);
    // فحص التحديث من الجذر بعد أول فريم — مستقل عن أي شاشة.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 900));
      debugPrint('UPDATE> trigger=root mounted=$mounted');
      final ctx = appNavKey.currentContext;
      debugPrint('UPDATE> root context=${ctx == null ? 'null' : 'ok'}');
      if (ctx == null || !mounted) return;
      try {
        final info = await Updater.check();
        if (info == null || !info.isNewer || (!info.hasPatch && !info.hasApk)) {
          debugPrint('UPDATE> root: مفيش أحدث');
          return;
        }
        final skipped = await Updater.skippedVersion();
        debugPrint('UPDATE> root: أحدث=${info.version} متخطّى=$skipped');
        if (skipped == info.version) return;
        if (!mounted || Updater.noticeShown) return;
        Updater.noticeShown = true;
        await showUpdateNotice(
          ctx,
          info,
          onNow: () {
            Navigator.of(ctx).pop();
            Navigator.of(ctx).push(PlasmaRoute(
                builder: (_) => const UpdateScreen(autoStart: true)));
          },
          onLater: () {
            Updater.skipVersion(info.version);
            Navigator.of(ctx).pop();
          },
        );
        debugPrint('UPDATE> root: الشيت اتعرض');
      } catch (e) {
        debugPrint('UPDATE> root فشل: $e');
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      // تجديد هادي في الخلفية — من غير أي رسالة للمستخدم.
      widget.state.sync.refreshSession();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return AppScope(
      state: state,
      child: AnimatedBuilder(
        animation: state,
        builder: (context, _) => MaterialApp(
          navigatorKey: appNavKey,
          scaffoldMessengerKey: appMessengerKey,
          title: 'وارد ون',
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
          home: widget.home ?? const LaunchScreen(),
        ),
      ),
    );
  }
}
