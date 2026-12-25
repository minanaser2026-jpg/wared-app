import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

/// اشتراك Google Play — كل الحالة تُقرأ من البيلينج نفسه، ولا سعر ولا مزايا مكتوبة في الكود.
class BillingService extends ChangeNotifier {
  static const planId = 'wared_monthly';

  final InAppPurchase _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _sub;

  bool loading = true;
  bool storeAvailable = false;
  String? error;
  ProductDetails? product;
  final List<PurchaseDetails> purchases = [];
  bool purchasing = false;

  bool get hasActive => purchases.any((p) =>
      p.status == PurchaseStatus.purchased || p.status == PurchaseStatus.restored);

  DateTime? get renewalDate {
    for (final p in purchases) {
      final t = p.transactionDate;
      if (t == null) continue;
      final ms = int.tryParse(t);
      if (ms == null) continue;
      return DateTime.fromMillisecondsSinceEpoch(ms).add(const Duration(days: 30));
    }
    return null;
  }

  Future<void> init() async {
    try {
      storeAvailable = await _iap.isAvailable();
    } catch (_) {
      error = 'متجر Google Play غير متاح على هذا الجهاز';
      loading = false;
      notifyListeners();
      return;
    }
    if (!storeAvailable) {
      loading = false;
      notifyListeners();
      return;
    }
    _sub = _iap.purchaseStream.listen(_onPurchases, onError: (Object e) {
      error = e.toString();
      notifyListeners();
    });
    try {
      final resp = await _iap.queryProductDetails({planId});
      if (resp.productDetails.isNotEmpty) product = resp.productDetails.first;
      if (resp.error != null) error = resp.error!.message;
      final past = await _iap.restorePurchases();
      past;
    } catch (e) {
      error = e.toString();
    }
    loading = false;
    notifyListeners();
  }

  void _onPurchases(List<PurchaseDetails> list) {
    for (final p in list) {
      final i = purchases.indexWhere((e) => e.purchaseID == p.purchaseID);
      if (i >= 0) {
        purchases[i] = p;
      } else {
        purchases.add(p);
      }
      if (p.status == PurchaseStatus.pending) purchasing = true;
      if (p.status == PurchaseStatus.purchased || p.status == PurchaseStatus.restored) {
        purchasing = false;
        if (p.pendingCompletePurchase) _iap.completePurchase(p);
      }
      if (p.status == PurchaseStatus.error) {
        purchasing = false;
        error = p.error?.message;
      }
      if (p.status == PurchaseStatus.canceled) purchasing = false;
    }
    notifyListeners();
  }

  Future<void> buy() async {
    final p = product;
    if (p == null) return;
    purchasing = true;
    notifyListeners();
    final param = PurchaseParam(productDetails: p);
    await _iap.buyNonConsumable(purchaseParam: param);
  }

  Future<void> restore() async {
    await _iap.restorePurchases();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
