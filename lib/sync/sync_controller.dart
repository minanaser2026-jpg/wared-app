import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../core/disposable_email.dart';
import '../services/auth_mailer.dart';
import 'bootstrap.dart';
import 'engine.dart';
import 'firestore_remote.dart';
import 'remote.dart';
import 'sync_service.dart';
import 'toast_gate.dart';

/// حالة المزامنة كما تظهر للمستخدم — كل حقل هنا حقيقي من المحرك أو من Firebase.
enum SyncStatus { signedOut, ready, syncing, error }

/// نتيجة آخر ضغطة على «زامن الآن» — الشاشة بتعرضها كتأكيد واضح للمستخدم.
enum SyncOutcome { success, failure }

class SyncController extends ChangeNotifier {
  final SyncEngine engine;

  SyncStatus status = SyncStatus.signedOut;
  String? email;

  /// حساب سحابي غير الحساب اللي بيانات الجهاز بتاعته. لو مش null يبقى الجهاز
  /// مربوط بمحل تاني، والمزامنة واقفة لحد ما المستخدم يختار بوعي.
  String? foreignUid;
  bool get shopMismatch => foreignUid != null;

  /// بيتنادى لما المستخدم يختار «ابدأ محلاً جديداً بهذا الحساب»: بيمسح بيانات
  /// المحل القديم من الجهاز (النسخة السحابية القديمة تفضل على حسابها الأصلي).
  Future<void> Function()? onStartFresh;
  String? error;
  DateTime? lastSyncAt;
  bool emailVerified = false;
  String? notice;
  int pending = 0;

  /// سجل قصير لآخر خطوات المزامنة — بيتعرض للمستخدم عشان نعرف بالظبط فين وقفت.
  final List<String> diag = <String>[];

  void _diag(String line) {
    final n = DateTime.now();
    final t = '${n.hour.toString().padLeft(2, '0')}:'
        '${n.minute.toString().padLeft(2, '0')}:'
        '${n.second.toString().padLeft(2, '0')}';
    diag.add('$t $line');
    if (diag.length > 40) diag.removeAt(0);
  }

  /// السجل كنص واحد — للنسخ والمشاركة.
  String get diagText => diag.join('\n');

  /// عدد الصفوف المحلية — بيتعرض للمستخدم قبل ما يقرر يرفع بياناته.
  int localInvoices = 0;
  int localItems = 0;
  int localCustomers = 0;
  int pushed = 0;
  int pulled = 0;
  bool busy = false;

  /// نتيجة آخر مزامنة (نجحت / فشلت) — null يعني مفيش نتيجة معروضة.
  SyncOutcome? outcome;

  /// سبب الفشل بكلام بسيط للمستخدم، والخطوة اللي يعملها. مفيش أي مصطلح تقني هنا.
  String? failureMessage;
  String? failureHint;

  /// المزامنة التلقائية: مفعّلة افتراضيًا، والمستخدم يقدر يقفلها من الشاشة.
  bool autoSync;

  /// بيتنادى لما المستخدم يغيّر المفتاح — عشان التفضيل يتحفظ مع بيانات المحل.
  final Future<void> Function(bool)? onAutoSyncChanged;

  /// سبب آخر فشل في المزامنة التلقائية (هادئ — مش بيقتحم الشاشة).
  String? lastAutoError;

  /// بيتنادى بعد كل مزامنة تلقائية ناجحة (رفع/تنزيل) عشان يظهر إشعار صغير.
  void Function(int pushed, int pulled)? onAutoSynced;

  /// بوابة الإشعار الصغير: إشعار واحد بس لما يكون فيه حركة فعلية.
  final SyncToastGate _toastGate = SyncToastGate();

  bool _autoRunning = false;
  Timer? _afterSave;
  Timer? _retry;
  StreamSubscription<List<ConnectivityResult>>? _netSub;

  SyncController(this.engine, {this.autoSync = true, this.onAutoSyncChanged}) {
    _refreshPending();
    try {
      final u = FirebaseAuth.instance.currentUser;
      if (u != null) {
        email = u.email;
        emailVerified = u.emailVerified;
        status = SyncStatus.ready;
      }
    } catch (_) {
      // فايربيز مش متهيأ — التطبيق بيكمل محلي
    }
    _watchNetwork();
  }

  /// استرجاع الجلسة المحفوظة عند فتح التطبيق: لو المستخدم سجّل دخول قبل كده،
  /// بنوصّل المحرك بالسحابة من غير ما يسجّل دخول تاني — وإلا المزامنة التلقائية
  /// عند الفتح ما كانتش هتشتغل خالص.
  Future<void> restoreSession() async {
    try {
      final u = FirebaseAuth.instance.currentUser;
      if (u == null) return;
      engine.actorUid = u.uid;
      // الجلسة بتتجدد قبل أي مزامنة، عشان ما تقدمش وتفشل بعدين.
      await refreshSession();
      if (foreignUid != null) {
        email = u.email;
        emailVerified = u.emailVerified;
        notifyListeners();
        return;
      }
      configureFirestore();
      final remote = FirestoreRemote(FirebaseFirestore.instance, u.uid, deviceId: engine.deviceId);
      await remote.ensureStore(u.uid);
      engine.remote = remote;
      email = u.email;
      emailVerified = u.emailVerified;
      status = SyncStatus.ready;
      notifyListeners();
      unawaited(autoSyncNow());
    } catch (e) {
      debugPrint('restoreSession failed: $e');
      _diag('استرجاع الجلسة فشل: $e');
    }
  }

  /// بنرجع لحالة «مش مسجّل» بهدوء من غير أي رسالة خطأ.
  Future<void> _goSignedOut() async {
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}
    engine.remote = NotConfiguredRemote();
    engine.actorUid = '';
    email = null;
    emailVerified = false;
    status = SyncStatus.signedOut;
    outcome = null;
    failureMessage = null;
    failureHint = null;
    error = null;
    notifyListeners();
  }

  /// تجديد الجلسة بهدوء: بيتنادى عند فتح التطبيق وعند الرجوع له، وقبل المزامنة.
  /// - نجح: الجلسة طازة والمزامنة تكمّل.
  /// - فشل لسبب شبكة: بنعيد المحاولة في الخلفية من غير ما نقول للمستخدم حاجة.
  /// - مفيش refresh token صالح: بنرجع لحالة البداية (شاشة الدخول) بهدوء.
  Future<void> refreshSession({int retries = 3}) async {
    final u = FirebaseAuth.instance.currentUser;
    if (u != null) engine.actorUid = u.uid;
    if (u == null) {
      await _goSignedOut();
      return;
    }
    if (!await _accountGuard(u.uid)) {
      email = u.email;
      emailVerified = u.emailVerified;
      notifyListeners();
      return;
    }
    try {
      await u.getIdToken(true);
      configureFirestore();
      if (engine.remote is NotConfiguredRemote) {
        final remote =
            FirestoreRemote(FirebaseFirestore.instance, u.uid, deviceId: engine.deviceId);
        await remote.ensureStore(u.uid);
        engine.remote = remote;
      }
      email = u.email;
      emailVerified = u.emailVerified;
      status = SyncStatus.ready;
      notifyListeners();
    } catch (e) {
      debugPrint('refreshSession failed: $e');
      if (_isNetwork(e) && retries > 0) {
        // مش هنقول للمستخدم حاجة — بنحاول تاني في الخلفية.
        Timer(const Duration(seconds: 20),
            () => refreshSession(retries: retries - 1));
        return;
      }
      if (_isNetwork(e)) return; // الشبكة لسه وحشة: نسيبها لحد ما ترجع
      // التوكن نفسه مرفوض → البداية من شاشة الدخول بهدوء.
      await _goSignedOut();
    }
  }

  /// رجوع الإنترنت = مزامنة تلقائية على طول (لو مفعّلة ومسجّل دخول).
  void _watchNetwork() {
    try {
      _netSub = Connectivity().onConnectivityChanged.listen((results) {
        final online = results.any((r) => r != ConnectivityResult.none);
        if (online) autoSyncNow();
      });
    } catch (_) {
      // لو المراقبة مش متاحة، فيه محاولة دورية بديلة تحت
    }
  }

  /// بعد أي حفظ محلي: مزامنة بعد مهلة قصيرة عشان تجمع الحفظات المتتابعة.
  void scheduleAfterSave() {
    if (!autoSync) return;
    if (engine.remote is NotConfiguredRemote) return;
    _afterSave?.cancel();
    _afterSave = Timer(const Duration(seconds: 4), () => autoSyncNow());
  }

  /// تشغيل/إيقاف المزامنة التلقائية من الشاشة.
  Future<void> setAutoSync(bool value) async {
    autoSync = value;
    notifyListeners();
    await onAutoSyncChanged?.call(value);
    if (value) autoSyncNow();
  }

  /// مزامنة تلقائية صامتة: بترفع وتنزّل وتحدّث الأرقام، وما بتفتحش شاشة نتيجة.
  /// بتشتغل عند فتح التطبيق، وبعد كل حفظ، وعند رجوع الإنترنت، وعند تسجيل الدخول.
  Future<void> autoSyncNow() async {
    if (!autoSync) return;
    if (engine.remote is NotConfiguredRemote) return; // مفيش حساب = مفيش مزامنة
    if (_autoRunning || busy) return;
    _autoRunning = true;
    try {
      final svc = SyncService(engine: engine, db: engine.db, storeId: engine.deviceId);
      final run = await svc.runOnce();
      pushed = run.sync.pushed;
      // «نُزّل» = التعديلات اللي اتطبّقت فعلًا، مش كل اللي اتقرأ من السحابة.
      pulled = run.sync.applied;
      lastSyncAt = DateTime.now();
      lastAutoError = null;
      final left = await engine.outbox.pendingCount();
      debugPrint('AUTO-SYNC ok pushed=${run.sync.pushed} applied=${run.sync.applied} '
          'pulledRaw=${run.sync.pulled} pending=$left');
      _diag('مزامنة: رفع ${run.sync.pushed} · نزّل ${run.sync.applied} · معلّق $left');
      await _refreshPending();
      notifyListeners();
      // إشعار صغير بس لو المزامنة حرّكت حاجة فعلًا — مفيش حاجة = صامت خالص.
      if (_toastGate.shouldNotify(run.sync.pushed, run.sync.applied)) {
        onAutoSynced?.call(run.sync.pushed, run.sync.applied);
      }
    } catch (e) {
      debugPrint('AUTO-SYNC failed: $e');
      lastAutoError = _plainFailure(e);
      _diag('فشل: ${_plainFailure(e)} | التفاصيل: $e');
      await _refreshPending();
      // نحاول تاني بعد شوية لحد ما النت يرجع (المراقبة كمان بتلقط الرجوع)
      _retry?.cancel();
      if (autoSync) _retry = Timer(const Duration(seconds: 45), () => autoSyncNow());
    } finally {
      _autoRunning = false;
    }
  }

  bool get configured => Firebase.apps.isNotEmpty;

  Future<void> _refreshPending() async {
    try {
      pending = await engine.outbox.pendingCount();
      localInvoices = await _countRows('invoices');
      localItems = await _countRows('items');
      localCustomers = await _countRows('customers');
      notifyListeners();
    } catch (_) {}
  }

  /// عدّ صفوف محلية — بيتعرض للمستخدم قبل أي رفع عشان يعرف حجم بياناته.
  Future<int> _countRows(String table) async {
    try {
      final r = await engine.db.rawQuery('SELECT COUNT(*) AS n FROM $table');
      return (r.isEmpty ? 0 : (r.first['n'] as num?)?.toInt()) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  Future<void> refresh() async {
    await _refreshPending();
    final st = await engine.db.query('sync_state', where: 'id = 1', limit: 1);
    if (st.isNotEmpty) {
      final t = st.first['last_sync_at'] as String?;
      if (t != null && t.isNotEmpty) lastSyncAt = DateTime.tryParse(t);
    }
    notifyListeners();
  }

  // ---------- الرفع الأول (bootstrap) ----------

  /// عدد الصفوف المحلية اللي هتترفع — بيتعرض قبل ما المستخدم يوافق.
  int bootstrapRows = 0;
  int bootstrapDone = 0;
  int bootstrapTotal = 0;
  bool bootstrapping = false;
  String? bootstrapMessage;

  /// بيعدّ صفوف المحل المحلية (فواتير، أصناف، عملاء…) للعرض قبل الرفع.
  Future<int> loadBootstrapRows() async {
    try {
      bootstrapRows = await BootstrapUpload(engine.db, engine, series: engine.series).countRows();
      notifyListeners();
    } catch (_) {
      bootstrapRows = 0;
    }
    return bootstrapRows;
  }

  /// بيرفع بيانات المحل للسحابة لأول مرة. مابيبدأش غير بضغطة من المستخدم.
  Future<void> runBootstrap() async {
    if (bootstrapping) return;
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) {
      bootstrapMessage = 'سجّل الدخول الأول، وبعدها نرفع بياناتك.';
      notifyListeners();
      return;
    }
    if (foreignUid != null) {
      bootstrapMessage = 'البيانات دي مربوطة بمحل تاني — مفيش رفع دلوقتي.';
      notifyListeners();
      return;
    }
    bootstrapping = true;
    bootstrapDone = 0;
    bootstrapTotal = 0;
    bootstrapMessage = null;
    notifyListeners();
    try {
      // ما نرفعش فوق بيانات موجودة: لو السحابة فيها عمليات، المزامنة العادية تكفي.
      final existing = await FirebaseFirestore.instance
          .collection('stores')
          .doc(u.uid)
          .collection('sync_ops')
          .limit(1)
          .get();
      if (existing.docs.isNotEmpty) {
        bootstrapMessage = 'السحابة فيها بيانات بالفعل — استخدم «زامن الآن».';
        return;
      }
      final b = BootstrapUpload(engine.db, engine, series: engine.series);
      await b.enqueueAll();
      bootstrapTotal = await engine.outbox.pendingCount();
      notifyListeners();
      final done = await b.push(onProgress: (d, t) {
        bootstrapDone = d;
        bootstrapTotal = t;
        notifyListeners();
      });
      _diag('رفع أول: $done عملية');
      bootstrapMessage = done == 0
          ? 'مفيش حاجة جديدة تترفع — كل بياناتك مرفوعة.'
          : 'تم رفع $done عملية. بياناتك بقت على السحابة.';
      await refresh();
      unawaited(autoSyncNow());
    } catch (e) {
      // أوقفنا الرفع، والباقي لسه في الطابور — مفيش عملية اتعلّمت وهي ما وصلتش.
      bootstrapMessage =
          'وقف الرفع عند $bootstrapDone من $bootstrapTotal. الباقي محفوظ وهنكمّل من عنده.';
      _diag('رفع أول وقف عند $bootstrapDone من $bootstrapTotal: $e');
      debugPrint('bootstrap failed: $e');
    } finally {
      bootstrapping = false;
      notifyListeners();
    }
  }

  /// رسالة الإيميل المؤقت — واحدة في كل مكان.
  static const String fakeEmailMessage =
      'هذا بريد مؤقت وغير مدعوم. استخدم بريدك الإلكتروني الشخصي.';

  /// بيرفض الإيميلات المؤقتة قبل ما نبعت أي طلب للسيرفر.
  Future<bool> _blockFake(String mail) async {
    await DisposableEmail.ensureLoaded();
    if (!DisposableEmail.isDisposable(mail)) return false;
    error = fakeEmailMessage;
    fakeEmail = true;
    status = SyncStatus.error;
    busy = false;
    notifyListeners();
    return true;
  }

  /// تسجيل الدخول بالإيميل والباسورد، وبعدها بنربط المحرك بـFirestore.
  Future<bool> signIn(String mail, String password) async {
    error = null;
    fakeEmail = false;
    if (await _blockFake(mail)) return false;
    busy = true;
    notifyListeners();
    try {
      final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: mail.trim(), password: password);
      await _afterSignIn(cred.user!);
      return true;
    } on FirebaseAuthException catch (e) {
      error = _authMessage(e.code);
      status = SyncStatus.error;
      return false;
    } catch (e) {
      error = '$e';
      status = SyncStatus.error;
      return false;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// إنشاء حساب جديد بنفس الإيميل والباسورد.
  Future<bool> signUp(String mail, String password) async {
    error = null;
    fakeEmail = false;
    if (await _blockFake(mail)) return false;
    busy = true;
    notifyListeners();
    try {
      final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: mail.trim(), password: password);
      await _afterSignIn(cred.user!);
      await _sendVerification(quiet: true);
      return true;
    } on FirebaseAuthException catch (e) {
      error = e.code == 'email-already-in-use'
          ? 'هذا البريد الإلكتروني مستخدم في حساب موجود — سجّل الدخول'
          : _authMessage(e.code);
      status = SyncStatus.error;
      return false;
    } catch (e) {
      error = '$e';
      status = SyncStatus.error;
      return false;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<bool> signInWithGoogle() async {
    error = null;
    busy = true;
    notifyListeners();
    try {
      final g = GoogleSignIn(scopes: const ['email']);
      // لازم اختيار الحساب يظهر كل مرة: بنمسح الجلسة المخزّنة الأول عشان
      // جوجل ما تدخلش بالحساب القديم من غير ما تسأل.
      try {
        await g.signOut();
      } catch (_) {
        // مفيش جلسة مخزّنة أصلًا
      }
      final account = await g.signIn();
      if (account == null) {
        error = 'تم إلغاء تسجيل الدخول بجوجل';
        return false;
      }
      final auth = await account.authentication;
      final cred = await FirebaseAuth.instance.signInWithCredential(
        GoogleAuthProvider.credential(accessToken: auth.accessToken, idToken: auth.idToken),
      );
      await _afterSignIn(cred.user!);
      return true;
    } on FirebaseAuthException catch (e) {
      error = _authMessage(e.code);
      status = SyncStatus.error;
      return false;
    } catch (e) {
      error = 'تعذّر تسجيل الدخول بجوجل: $e';
      status = SyncStatus.error;
      return false;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// الحساب المرتبط ببيانات الجهاز (فاضي = ما اتربطش بعد).
  Future<String> _boundUid() async {
    try {
      final rows = await engine.db.query('stores', columns: ['cloud_uid'], limit: 1);
      if (rows.isEmpty) return '';
      return (rows.first['cloud_uid'] as String?) ?? '';
    } catch (_) {
      return '';
    }
  }

  Future<void> _bindUid(String uid) async {
    try {
      await engine.db.update('stores', {'cloud_uid': uid});
    } catch (e) {
      debugPrint('bind uid failed: $e');
    }
  }

  /// حارس المحل: بيانات الجهاز بتاعة حساب واحد. أول دخول بيربط الجهاز بالحساب،
  /// وأي حساب مختلف بعد كده بيتوقف — ممنوع نرفع بيانات محل على حساب محل تاني.
  Future<bool> _accountGuard(String uid) async {
    final bound = await _boundUid();
    if (bound.isEmpty) {
      await _bindUid(uid);
      foreignUid = null;
      return true;
    }
    if (bound == uid) {
      foreignUid = null;
      return true;
    }
    foreignUid = uid;
    engine.remote = NotConfiguredRemote();
    notifyListeners();
    return false;
  }

  /// «البيانات دي بتاعتي أنا»: المحل اللي على الجهاز يبقى مربوط بالحساب
  /// المسجّل دخوله دلوقتي — من غير أي مسح. البيانات المحلية تفضل زي ما هي،
  /// وبعد الربط بتترفع على الحساب ده زي أي محل جديد.
  Future<void> claimShop() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return;
    busy = true;
    error = null;
    notifyListeners();
    try {
      await _bindUid(u.uid);
      foreignUid = null;
      configureFirestore();
      final remote =
          FirestoreRemote(FirebaseFirestore.instance, u.uid, deviceId: engine.deviceId);
      await remote.ensureStore(u.uid);
      engine.remote = remote;
      status = SyncStatus.ready;
      _diag('ربط المحل بالحساب: ${u.email}');
      notifyListeners();
      unawaited(autoSyncNow());
    } catch (e) {
      debugPrint('claimShop failed: $e');
      error = 'تعذّر ربط المحل بالحساب. جرّب مرة أخرى.';
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// المستخدم قرر: الحساب الجديد يبقى حساب المحل على الجهاز ده.
  Future<void> startFresh() async {
    final uid = foreignUid ?? FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    busy = true;
    notifyListeners();
    try {
      if (onStartFresh != null) await onStartFresh!();
      await _bindUid(uid);
      foreignUid = null;
      configureFirestore();
      final remote = FirestoreRemote(FirebaseFirestore.instance, uid, deviceId: engine.deviceId);
      await remote.ensureStore(uid);
      engine.remote = remote;
      status = SyncStatus.ready;
      notifyListeners();
      unawaited(autoSyncNow());
    } catch (e) {
      debugPrint('startFresh failed: $e');
      error = 'تعذّر بدء محل جديد على هذا الحساب. جرّب مرة أخرى.';
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> _afterSignIn(User user) async {
    configureFirestore();
    engine.actorUid = user.uid;
    _diag('دخول: ${user.email}');
    if (!await _accountGuard(user.uid)) {
      email = user.email;
      emailVerified = user.emailVerified;
      notifyListeners();
      return;
    }
    email = user.email;
    emailVerified = user.emailVerified;
    final storeId = user.uid;
    final remote = FirestoreRemote(FirebaseFirestore.instance, storeId, deviceId: engine.deviceId);
    await remote.ensureStore(storeId);
    engine.remote = remote;
    status = SyncStatus.ready;
    _diag('المحل جاهز على الحساب');
    await refresh();
    // أول مزامنة بعد الدخول على طول — الحساب ده بقى فيه سحابة.
    unawaited(autoSyncNow());
  }

  /// استعادة كلمة السر: Firebase بيبعت رسالة فيها لينك إعادة التعيين على الإيميل.
  Future<bool> resetPassword(String mail) async {
    error = null;
    notice = null;
    busy = true;
    notifyListeners();
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: mail.trim());
      notice = 'أرسلنا رسالة تحتوي رابط إعادة تعيين كلمة المرور إلى ${mail.trim()}';
      return true;
    } on FirebaseAuthException catch (e) {
      error = _authMessage(e.code);
      return false;
    } catch (e) {
      error = 'تعذّر إرسال رسالة الاستعادة: $e';
      return false;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// إرسال رسالة تأكيد الإيميل.
  Future<bool> _sendVerification({bool quiet = false}) async {
    try {
      final u = FirebaseAuth.instance.currentUser;
      if (u == null) return false;
      if (u.emailVerified) {
        emailVerified = true;
        return true;
      }
      // رسالتنا العربي الأول، ولو مش متظبطة أو وقعت: رسالة فايربيز نفسها.
      final how = await AuthMailer.sendWithFallback(u, mode: 'verify');
      if (how == 'none') {
        if (!quiet) {
          error = 'تعذّر إرسال رسالة التأكيد. جرّب مرة أخرى.';
          notifyListeners();
        }
        return false;
      }
      _diag('تأكيد الإيميل: ${how == 'ours' ? 'رسالتنا' : 'رسالة فايربيز'}');
      emailVerified = u.emailVerified;
      if (!quiet) notice = 'بعتنالك رسالة تأكيد على ${u.email} — افتحها واضغط اللينك';
      notifyListeners();
      return true;
    } on FirebaseAuthException catch (e) {
      if (!quiet) {
        error = e.code == 'too-many-requests'
            ? 'أُرسلت رسائل كثيرة — انتظر قليلًا ثم حاول مرة أخرى'
            : 'تعذّر إرسال رسالة التأكيد (${e.code})';
        notifyListeners();
      }
      return false;
    } catch (e) {
      if (!quiet) {
        error = 'تعذّر إرسال رسالة التأكيد: $e';
        notifyListeners();
      }
      return false;
    }
  }

  Future<bool> sendVerification() => _sendVerification();

  /// بعد ما المستخدم يفتح اللينك: بنعيد تحميل حالة الحساب وبنشوف التأكيد.
  Future<void> checkVerified() async {
    try {
      final u = FirebaseAuth.instance.currentUser;
      if (u == null) return;
      await u.reload();
      final fresh = FirebaseAuth.instance.currentUser;
      emailVerified = fresh?.emailVerified ?? false;
      notice = emailVerified ? 'الإيميل اتأكد ✓' : 'لم يتم التأكيد بعد — افتح الرسالة واضغط الرابط';
      notifyListeners();
    } catch (e) {
      error = 'تعذّر تحديث الحالة: $e';
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    // الخروج من التطبيق لازم يخرج من جلسة جوجل كمان، وإلا الدخول اللي بعده
    // بيرجع لنفس الحساب من غير ما يسأل.
    try {
      final g = GoogleSignIn(scopes: const ['email']);
      await g.signOut();
      await g.disconnect();
    } catch (_) {
      // مفيش جلسة جوجل مفتوحة
    }
    await FirebaseAuth.instance.signOut();
    engine.remote = NotConfiguredRemote();
    foreignUid = null;
    email = null;
    emailVerified = false;
    notice = null;
    status = SyncStatus.signedOut;
    lastSyncAt = null;
    notifyListeners();
  }

  /// يمسح نتيجة آخر مزامنة (لما المستخدم يرجع للشاشة أو يبدأ محاولة جديدة).
  void clearOutcome() {
    outcome = null;
    failureMessage = null;
    failureHint = null;
    error = null;
  }

  /// مزامنة الآن — نفس المسار اللي بيتنادى منه التطبيق (دفع، سحب، تطبيق).
  Future<void> syncNow() async {
    await _syncNow(refreshed: false);
  }

  /// بيجرّب يجدّد التوكن مرة واحدة ويعيد المزامنة قبل ما يقول للمستخدم إن
  /// الجلسة انتهت. لو التجديد فشل، بنعمل خروج محلي عشان تظهر شاشة الدخول.
  Future<void> _syncNow({required bool refreshed}) async {
    clearOutcome();
    if (engine.remote is NotConfiguredRemote) {
      status = SyncStatus.error;
      outcome = SyncOutcome.failure;
      failureMessage = 'لم يتم تسجيل الدخول على هذا الجهاز.';
      failureHint = 'سجّل الدخول من هذه الشاشة ثم أعد المحاولة.';
      error = failureMessage;
      notifyListeners();
      return;
    }
    busy = true;
    status = SyncStatus.syncing;
    notifyListeners();
    try {
      final svc = SyncService(engine: engine, db: engine.db, storeId: engine.deviceId);
      final run = await svc.runOnce();
      pushed = run.sync.pushed;
      // التعديلات اللي نزلت فعلًا على الجهاز (مش كل اللي اتقرأ).
      pulled = run.sync.applied;
      lastSyncAt = DateTime.now();
      status = SyncStatus.ready;
      outcome = SyncOutcome.success;
      await _refreshPending();
    } catch (e) {
      // التفاصيل التقنية للسجل بس — اللي بيتعرض للمستخدم كلام بسيط.
      debugPrint('sync failed: $e');
      lastFailureRaw = '$e';
      if (!refreshed && _isAuth(e)) {
        final u = FirebaseAuth.instance.currentUser;
        if (u != null) {
          try {
            await u.getIdToken(true); // تجديد قسري
            debugPrint('sync: token refreshed, retrying once');
            await _syncNow(refreshed: true);
            return;
          } catch (r) {
            debugPrint('sync: token refresh failed: $r');
          }
        }
        // مفيش جلسة صالحة: مش خطأ نعرضه — بنرجع لحالة البداية (شاشة الدخول)
        // بهدوء، والمزامنة هتكمّل لوحدها بعد ما يسجّل دخول.
        await _goSignedOut();
        busy = false;
        return;
      }
      error = _plainFailure(e);
      failureMessage = error;
      failureHint = _plainHint(e);
      status = SyncStatus.error;
      outcome = SyncOutcome.failure;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// الخطأ الحالي سببه إيميل مؤقت — الشاشة بتعرضه بالأحمر.
  bool fakeEmail = false;

  /// كود الخطأ اللي رجع من السحابة آخر مرة — للسجل والتشخيص، مش للعرض.
  String lastFailureRaw = '';


  bool _isNetwork(Object e) {
    final s = '$e'.toLowerCase();
    return s.contains('network') ||
        s.contains('socket') ||
        s.contains('timeout') ||
        s.contains('unavailable') ||
        s.contains('host lookup') ||
        s.contains('connection') ||
        s.contains('internet');
  }

  bool _isPermission(Object e) {
    final s = '$e'.toLowerCase();
    return s.contains('permission-denied') || s.contains('permission_denied') || s.contains('unauthorized');
  }

  /// الجلسة نفسها بقت مرفوضة من السيرفر (توكن قديم/منتهي) — مش مشكلة شبكة
  /// ولا صلاحيات.
  bool _isAuth(Object e) {
    final s = '$e'.toLowerCase();
    return s.contains('unauthenticated') ||
        s.contains('unauthentic') ||
        s.contains('user-token-expired') ||
        s.contains('invalid-credential') ||
        s.contains('requires-recent-login') ||
        s.contains('id-token');
  }

  bool _has(Object e, List<String> keys) {
    final s = '$e'.toLowerCase();
    for (final k in keys) {
      if (s.contains(k)) return true;
    }
    return false;
  }

  /// سبب الفشل بكلام بسيط. كل نوع ليه رسالة مختلفة عشان نعرف بالظبط إيه اللي
  /// حصل من غير ما نحتاج نسأل المستخدم عن كود تقني.
  String _plainFailure(Object e) {
    if (_isNetwork(e)) return 'تعذّر الاتصال بالإنترنت.';
    if (_isPermission(e)) return 'الحساب غير مسموح له بالحفظ على السحابة.';
    if (_has(e, ['deadline', 'timeout', 'took too long'])) {
      return 'السحابة اتأخرت في الرد.';
    }
    if (_has(e, ['resource-exhausted', 'quota'])) {
      return 'الخدمة السحابية وصلت حدها المسموح مؤقتًا.';
    }
    if (_has(e, ['aborted', 'conflict'])) {
      return 'حصل تعارض بين تعديلين في نفس اللحظة.';
    }
    if (_has(e, ['failed-precondition', 'invalid-argument'])) {
      return 'السحابة رفضت الطلب ده.';
    }
    if (_has(e, ['unauthenticated', 'unauthentic'])) {
      return 'الجلسة انتهت ومحتاجة تسجيل دخول تاني.';
    }
    return 'تعذّرت المزامنة بسبب مشكلة مؤقتة في الخدمة.';
  }

  String _plainHint(Object e) {
    if (_isNetwork(e)) return 'تأكد من اتصال التليفون بالإنترنت، ثم أعد المحاولة.';
    if (_isPermission(e)) return 'سجّل الخروج ثم سجّل الدخول من جديد، وأعد المحاولة.';
    if (_has(e, ['deadline', 'timeout', 'took too long'])) {
      return 'أعد المحاولة بعد لحظات.';
    }
    if (_has(e, ['resource-exhausted', 'quota'])) {
      return 'جرّب بعد شوية. الحد بيتجدد تلقائيًا.';
    }
    if (_has(e, ['aborted', 'conflict'])) {
      return 'أعد المحاولة، وهتعدّي.';
    }
    if (_has(e, ['failed-precondition', 'invalid-argument'])) {
      return 'حدّث التطبيق من الإعدادات، وبعدها أعد المحاولة.';
    }
    if (_has(e, ['unauthenticated', 'unauthentic'])) {
      return 'سجّل الدخول من جديد من شاشة المزامنة.';
    }
    return 'أعد المحاولة بعد قليل. إذا تكرر الأمر، تواصل معنا من الإعدادات ← الدعم والمساعدة.';
  }

  /// حذف الحساب نفسه وكل بياناته السحابية. بيرجع null لو نجح، أو نص عربي
  /// للسبب لو وقف. الترتيب: السحابة الأول، وبعدين الحساب، وأخيرًا البيانات المحلية
  /// بيتولاها اللي بينادي (عشان الشاشة تعرف تعرض رسالة صح).
  Future<String?> deleteAccountAndCloud() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return 'لا يوجد حساب مسجّل الدخول على هذا الجهاز';
    busy = true;
    error = null;
    notifyListeners();
    try {
      final remote = FirestoreRemote(FirebaseFirestore.instance, user.uid,
          deviceId: engine.deviceId);
      await remote.deleteStoreTree();
    } on FirebaseException catch (e) {
      busy = false;
      notifyListeners();
      return e.code == 'permission-denied'
          ? 'تعذّر حذف البيانات السحابية لهذا الحساب. أعد المحاولة، وإذا استمرت المشكلة فأرسل طلب حذف من الإعدادات ← الدعم والمساعدة.'
          : 'تعذّر حذف البيانات السحابية: ${e.code}';
    } catch (e) {
      busy = false;
      notifyListeners();
      return 'تعذّر حذف البيانات السحابية: $e';
    }
    try {
      await user.delete();
    } on FirebaseAuthException catch (e) {
      busy = false;
      notifyListeners();
      return e.code == 'requires-recent-login'
          ? 'بياناتك السحابية اتمسحت، لكن الحساب نفسه محتاج تسجيل دخول جديد قبل الحذف. سجّل الخروج وادخل تاني وبعدها اضغط حذف الحساب.'
          : 'بياناتك السحابية اتمسحت، لكن الحساب مااتمسحش: ${e.code}';
    } catch (e) {
      busy = false;
      notifyListeners();
      return 'بياناتك السحابية اتمسحت، لكن الحساب مااتمسحش: $e';
    }
    engine.remote = NotConfiguredRemote();
    email = null;
    emailVerified = false;
    notice = null;
    lastSyncAt = null;
    status = SyncStatus.signedOut;
    busy = false;
    notifyListeners();
    return null;
  }

  String _authMessage(String code) {
    switch (code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'البريد الإلكتروني أو كلمة المرور غير صحيح';
      case 'invalid-email':
        return 'البريد الإلكتروني غير صحيح';
      case 'user-disabled':
        return 'الحساب موقوف';
      case 'too-many-requests':
        return 'محاولات كثيرة — انتظر قليلًا ثم حاول مرة أخرى';
      case 'network-request-failed':
        return 'لا يوجد اتصال بالإنترنت';
      default:
        return 'تعذّر تسجيل الدخول ($code)';
    }
  }
}
