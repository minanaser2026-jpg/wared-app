import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'engine.dart';
import 'firestore_remote.dart';
import 'remote.dart';
import 'sync_service.dart';

/// حالة المزامنة كما تظهر للمستخدم — كل حقل هنا حقيقي من المحرك أو من Firebase.
enum SyncStatus { signedOut, ready, syncing, error }

/// نتيجة آخر ضغطة على «زامن الآن» — الشاشة بتعرضها كتأكيد واضح للمستخدم.
enum SyncOutcome { success, failure }

class SyncController extends ChangeNotifier {
  final SyncEngine engine;

  SyncStatus status = SyncStatus.signedOut;
  String? email;
  String? error;
  DateTime? lastSyncAt;
  bool emailVerified = false;
  String? notice;
  int pending = 0;
  int pushed = 0;
  int pulled = 0;
  bool busy = false;

  /// نتيجة آخر مزامنة (نجحت / فشلت) — null يعني مفيش نتيجة معروضة.
  SyncOutcome? outcome;

  /// سبب الفشل بكلام بسيط للمستخدم، والخطوة اللي يعملها. مفيش أي مصطلح تقني هنا.
  String? failureMessage;
  String? failureHint;

  SyncController(this.engine) {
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
  }

  bool get configured => Firebase.apps.isNotEmpty;

  Future<void> _refreshPending() async {
    try {
      pending = await engine.outbox.pendingCount();
      notifyListeners();
    } catch (_) {}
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

  /// تسجيل الدخول بالإيميل والباسورد، وبعدها بنربط المحرك بـFirestore.
  Future<bool> signIn(String mail, String password) async {
    error = null;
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

  Future<void> _afterSignIn(User user) async {
    configureFirestore();
    email = user.email;
    emailVerified = user.emailVerified;
    final storeId = user.uid;
    final remote = FirestoreRemote(FirebaseFirestore.instance, storeId, deviceId: engine.deviceId);
    await remote.ensureStore(storeId);
    engine.remote = remote;
    status = SyncStatus.ready;
    await refresh();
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
      await u.sendEmailVerification();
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
    await FirebaseAuth.instance.signOut();
    engine.remote = NotConfiguredRemote();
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
      pulled = run.sync.pulled;
      lastSyncAt = DateTime.now();
      status = SyncStatus.ready;
      outcome = SyncOutcome.success;
      await _refreshPending();
    } catch (e) {
      // التفاصيل التقنية للسجل بس — اللي بيتعرض للمستخدم كلام بسيط.
      debugPrint('sync failed: $e');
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

  String _plainFailure(Object e) {
    if (_isNetwork(e)) return 'تعذّر الاتصال بالإنترنت.';
    if (_isPermission(e)) return 'الحساب غير مسموح له بالحفظ على السحابة.';
    return 'تعذّرت المزامنة بسبب مشكلة مؤقتة في الخدمة.';
  }

  String _plainHint(Object e) {
    if (_isNetwork(e)) return 'تأكد من اتصال التليفون بالإنترنت، ثم أعد المحاولة.';
    if (_isPermission(e)) return 'سجّل الخروج ثم سجّل الدخول من جديد، وأعد المحاولة.';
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
