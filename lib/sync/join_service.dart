import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// الانضمام لمحل موجود: الجهاز الجديد بيعرف المتجر من كود المحل، وبعدين بيبعت
/// طلب انضمام. الموافقة (كتابة مستند العضوية) بتفضل في إيد صاحب المحل.
/// كل ده مبني على القواعد المنشورة: shop_codes وjoin_requests بس.
class JoinService {
  JoinService(this._db);
  final FirebaseFirestore _db;

  String? get myUid => FirebaseAuth.instance.currentUser?.uid;

  /// كود المحل → معرّف المتجر. null معناها مفيش محل بالكود ده.
  Future<String?> findShop(String code) async {
    final clean = code.replaceAll(RegExp('[^0-9]'), '');
    if (clean.isEmpty) return null;
    try {
      final doc = await _db.collection('shop_codes').doc(clean).get();
      if (!doc.exists) return null;
      final data = doc.data() ?? const {};
      final storeId = data['storeId'] as String?;
      return (storeId == null || storeId.isEmpty) ? null : storeId;
    } catch (e) {
      debugPrint('JOIN> findShop failed: $e');
      return null;
    }
  }

  /// صاحب المحل بيسجّل كود محله (مرة واحدة، أو لما يغيّره).
  Future<bool> registerShopCode(String code) async {
    final uid = myUid;
    if (uid == null) return false;
    final clean = code.replaceAll(RegExp('[^0-9]'), '');
    if (clean.isEmpty) return false;
    try {
      await _db.collection('shop_codes').doc(clean).set({
        'storeId': uid,
        'ownerUid': uid,
        'at': FieldValue.serverTimestamp(),
      });
      return true;
    } catch (e) {
      debugPrint('JOIN> registerShopCode failed: $e');
      return false;
    }
  }

  /// الجهاز الجديد بيبعت طلبه (بكود المحل). الاسم اللي بيكتبه للمالك بس.
  Future<bool> requestJoin(String storeId, String code, {String name = ''}) async {
    final uid = myUid;
    if (uid == null) return false;
    try {
      await _db
          .collection('stores')
          .doc(storeId)
          .collection('join_requests')
          .doc(uid)
          .set({
        'code': code.replaceAll(RegExp('[^0-9]'), ''),
        'name': name,
        'status': 'pending',
        'at': FieldValue.serverTimestamp(),
      });
      return true;
    } catch (e) {
      debugPrint('JOIN> requestJoin failed: $e');
      return false;
    }
  }

  /// حالة طلبي أنا: pending / approved / rejected، أو null لو مفيش طلب.
  Future<String?> myRequestState(String storeId) async {
    final uid = myUid;
    if (uid == null) return null;
    try {
      final doc = await _db
          .collection('stores')
          .doc(storeId)
          .collection('join_requests')
          .doc(uid)
          .get();
      if (!doc.exists) return null;
      return (doc.data()?['status'] as String?) ?? 'pending';
    } catch (e) {
      debugPrint('JOIN> myRequestState failed: $e');
      return null;
    }
  }

  /// طلبات الانضمام المعلّقة عند صاحب المحل.
  Future<List<({String uid, String name})>> pendingRequests(String storeId) async {
    try {
      final snap = await _db
          .collection('stores')
          .doc(storeId)
          .collection('join_requests')
          .where('status', isEqualTo: 'pending')
          .get();
      return [
        for (final d in snap.docs)
          (uid: d.id, name: (d.data()['name'] as String?) ?? 'جهاز جديد'),
      ];
    } catch (e) {
      debugPrint('JOIN> pendingRequests failed: $e');
      return const [];
    }
  }

  /// الموافقة: المالك بيكتب العضوية (القواعد بتسمح للمالك بس)، وبعدها
  /// بيعلّم الطلب مقبول.
  Future<bool> approve(String storeId, String uid,
      {String role = 'cashier', List<String> permissions = const ['invoice.create']}) async {
    try {
      await _db
          .collection('stores')
          .doc(storeId)
          .collection('members')
          .doc(uid)
          .set({'role': role, 'permissions': permissions}, SetOptions(merge: true));
      await _db
          .collection('stores')
          .doc(storeId)
          .collection('join_requests')
          .doc(uid)
          .set({'status': 'approved'}, SetOptions(merge: true));
      return true;
    } catch (e) {
      debugPrint('JOIN> approve failed: $e');
      return false;
    }
  }

  /// بصمة كود الموظف بتتكتب في مستنده هو في السحابة — القواعد بتسمح
  /// لصاحب المحل أو الموظف نفسه يقرا المستند ده بس.
  Future<bool> writePin(String storeId, String uid,
      {required String hash, required String salt, required int len}) async {
    if (uid.isEmpty) return false;
    try {
      await _db.collection('stores').doc(storeId).collection('employees').doc(uid).set({
        'pin_hash': hash,
        'pin_salt': salt,
        'pin_len': len,
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      return true;
    } catch (e) {
      debugPrint('JOIN> writePin failed: $e');
      return false;
    }
  }

  /// الموظف بيقرا كوده هو (بصمته) من مستنده.
  Future<({String hash, String salt, int len})?> readPin(String storeId, String uid) async {
    if (uid.isEmpty) return null;
    try {
      final doc = await _db
          .collection('stores')
          .doc(storeId)
          .collection('employees')
          .doc(uid)
          .get();
      final d = doc.data();
      if (d == null) return null;
      final hash = (d['pin_hash'] ?? '') as String;
      if (hash.isEmpty) return null;
      return (
        hash: hash,
        salt: (d['pin_salt'] ?? '') as String,
        len: ((d['pin_len'] ?? 4) as num).toInt(),
      );
    } catch (e) {
      debugPrint('JOIN> readPin failed: $e');
      return null;
    }
  }

  Future<bool> reject(String storeId, String uid) async {
    try {
      await _db
          .collection('stores')
          .doc(storeId)
          .collection('join_requests')
          .doc(uid)
          .set({'status': 'rejected'}, SetOptions(merge: true));
      return true;
    } catch (e) {
      debugPrint('JOIN> reject failed: $e');
      return false;
    }
  }
}
