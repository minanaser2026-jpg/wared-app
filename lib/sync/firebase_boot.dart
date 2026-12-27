import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firestore_remote.dart';
import 'remote.dart';

/// تهيئة فايربيز + المزامنة. لو الإعدادات ناقصة أو مفيش نت، بترجع remote
/// مش متظبط والتطبيق بيكمل شغال محلي (offline-first).
class FirebaseBoot {
  static Future<SyncRemote> remoteFor(String storeId, {String? deviceId}) async {
    try {
      // main() بيهيّئ فايربيز من الأول؛ لو لسه، بنهيّئه هنا
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      configureFirestore();
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return NotConfiguredRemote();
      final remote = FirestoreRemote(FirebaseFirestore.instance, storeId, deviceId: deviceId);
      await remote.ensureStore(user.uid);
      return remote;
    } catch (_) {
      return NotConfiguredRemote();
    }
  }
}
