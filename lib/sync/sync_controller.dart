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

class SyncController extends ChangeNotifier {
  final SyncEngine engine;

  SyncStatus status = SyncStatus.signedOut;
  String? email;
  String? error;
  DateTime? lastSyncAt;
  int pending = 0;
  int pushed = 0;
  int pulled = 0;
  bool busy = false;

  SyncController(this.engine) {
    _refreshPending();
    try {
      final u = FirebaseAuth.instance.currentUser;
      if (u != null) {
        email = u.email;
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
      return true;
    } on FirebaseAuthException catch (e) {
      error = e.code == 'email-already-in-use'
          ? 'الإيميل ده معمول بيه حساب قبل كده — سجّل الدخول'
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
    email = user.email;
    final storeId = user.uid;
    final remote = FirestoreRemote(FirebaseFirestore.instance, storeId, deviceId: engine.deviceId);
    await remote.ensureStore(storeId);
    engine.remote = remote;
    status = SyncStatus.ready;
    await refresh();
  }

  Future<void> signOut() async {
    await FirebaseAuth.instance.signOut();
    engine.remote = NotConfiguredRemote();
    email = null;
    status = SyncStatus.signedOut;
    lastSyncAt = null;
    notifyListeners();
  }

  /// مزامنة الآن — نفس المسار اللي بيتنادى منه التطبيق (دفع، سحب، تطبيق).
  Future<void> syncNow() async {
    if (engine.remote is NotConfiguredRemote) {
      error = 'سجّل الدخول الأول عشان المزامنة تشتغل';
      status = SyncStatus.error;
      notifyListeners();
      return;
    }
    busy = true;
    status = SyncStatus.syncing;
    error = null;
    notifyListeners();
    try {
      final svc = SyncService(engine: engine, db: engine.db, storeId: engine.deviceId);
      final run = await svc.runOnce();
      pushed = run.sync.pushed;
      pulled = run.sync.pulled;
      lastSyncAt = DateTime.now();
      status = SyncStatus.ready;
      await _refreshPending();
    } catch (e) {
      error = 'فشلت المزامنة: $e';
      status = SyncStatus.error;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  String _authMessage(String code) {
    switch (code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'الإيميل أو كلمة السر غلط';
      case 'invalid-email':
        return 'الإيميل مش صحيح';
      case 'user-disabled':
        return 'الحساب موقوف';
      case 'too-many-requests':
        return 'محاولات كثيرة — استنى شوية وجرّب تاني';
      case 'network-request-failed':
        return 'مفيش إنترنت';
      default:
        return 'تعذّر تسجيل الدخول ($code)';
    }
  }
}
