/// بناء الـpayload لكل عملية — نسخة واحدة بس.
///
/// الحفظ العادي (repo.dart) والرفع الأول (bootstrap.dart) بيندهوا على نفس
/// الدالة، عشان شكل الفاتورة على السلك يبقى واحد مهما كان المسار اللي أنشأها.
/// أي مفتاح جديد لازم يتضاف هنا مرة واحدة.

/// `store.save` — صف المحل من غير أي حاجة خاصة بالجهاز (الربط والـPIN).
Map<String, dynamic> storeSavePayload(Map<String, dynamic> row, String uid) {
  final p = Map<String, dynamic>.from(row)
    ..remove('cloud_uid')
    ..remove('owner_pin_hash')
    ..remove('owner_pin_salt')
    ..remove('owner_pin_attempts')
    ..remove('owner_pin_locked_until');
  return {...p, 'handler': 'store.save', 'uid': uid};
}

/// `invoice.issue` — الفاتورة ببنودها.
Map<String, dynamic> invoiceIssuePayload({
  required String uid,
  String? series,
  required int seq,
  String? customerUid,
  int? customerId,
  num? discount,
  String? discountType,
  num? discountValue,
  String? customerName,
  String? issuedAt,
  int? subtotal,
  int? tax,
  int? total,
  num? taxRate,
  int? taxInclusive,
  int? paid,
  String? status,
  String? paymentMethod,
  required List<Map<String, dynamic>> lines,
}) =>
    {
      'handler': 'invoice.issue',
      'uid': uid,
      'series': series,
      'seq': seq,
      'customer_uid': customerUid,
      'customer_id': customerId,
      'discount': discount ?? 0,
      'discount_type': discountType ?? 'amount',
      'discount_value': discountValue ?? 0,
      'customer_name': customerName ?? 'عميل نقدي',
      'issued_at': issuedAt,
      'subtotal': subtotal ?? 0,
      'tax': tax ?? 0,
      'total': total ?? 0,
      'tax_rate': taxRate ?? 0.14,
      'tax_inclusive': taxInclusive ?? 1,
      'paid': paid ?? 0,
      'status': status ?? 'paid',
      'payment_method': paymentMethod ?? 'cash',
      'lines': lines,
    };

/// بند فاتورة داخل `invoice.issue`.
Map<String, dynamic> invoiceLinePayload({
  required String? itemUid,
  required int? itemId,
  required String name,
  required num qty,
  required int unitPrice,
  required int lineTotal,
}) =>
    {
      'item_uid': itemUid,
      'item_id': itemId,
      'name': name,
      'qty': qty,
      'unit_price': unitPrice,
      'line_total': lineTotal,
    };

/// `payment.record`
Map<String, dynamic> paymentRecordPayload({
  required String uid,
  required String customerUid,
  String? invoiceUid,
  int? customerId,
  int? invoiceId,
  int? amount,
  String? method,
  String? paidAt,
}) =>
    {
      'handler': 'payment.record',
      'uid': uid,
      'customer_uid': customerUid,
      'invoice_uid': invoiceUid,
      'customer_id': customerId ?? 0,
      'invoice_id': invoiceId,
      'amount': amount ?? 0,
      'method': method ?? 'cash',
      'paid_at': paidAt,
    };

/// `stock.move`
Map<String, dynamic> stockMovePayload({
  required String itemUid,
  int? itemId,
  num? delta,
  String? reason,
  String? note,
}) =>
    {
      'handler': 'stock.move',
      'item_uid': itemUid,
      'item_id': itemId ?? 0,
      'delta': delta ?? 0,
      'reason': reason ?? '',
      'note': note ?? '',
    };

/// `expense.save`
Map<String, dynamic> expenseSavePayload({
  required String uid,
  String? category,
  int? amount,
  String? paidAt,
  String? method,
  String? note,
}) =>
    {
      'handler': 'expense.save',
      'uid': uid,
      'category': category ?? '',
      'amount': amount ?? 0,
      'paid_at': paidAt,
      'method': method ?? 'cash',
      'note': note ?? '',
    };

/// `shift.start`
Map<String, dynamic> shiftStartPayload({
  required String uid,
  String? openedAt,
  int? openingCash,
  String? cashier,
  String? note,
}) =>
    {
      'handler': 'shift.start',
      'uid': uid,
      'opened_at': openedAt,
      'opening_cash': openingCash ?? 0,
      'cashier': cashier ?? '',
      'note': note ?? '',
    };

/// `shift.close`
Map<String, dynamic> shiftClosePayload({
  required String uid,
  String? closedAt,
  int? countedCash,
  int? expectedCash,
}) =>
    {
      'handler': 'shift.close',
      'uid': uid,
      'closed_at': closedAt,
      'counted_cash': countedCash ?? 0,
      'expected_cash': expectedCash ?? 0,
    };

/// `purchase.save`
Map<String, dynamic> purchaseSavePayload({
  required String uid,
  String? supplier,
  String? at,
  int? total,
  int? paid,
  String? method,
  String? note,
  required List<Map<String, dynamic>> lines,
}) =>
    {
      'handler': 'purchase.save',
      'uid': uid,
      'supplier': supplier ?? '',
      'at': at,
      'total': total ?? 0,
      'paid': paid ?? 0,
      'method': method ?? 'cash',
      'note': note ?? '',
      'lines': lines,
    };

/// بند فاتورة شراء داخل `purchase.save`.
Map<String, dynamic> purchaseLinePayload({
  required String? itemUid,
  required String name,
  required num qty,
  required int unitCost,
}) =>
    {
      'item_uid': itemUid,
      'name': name,
      'qty': qty,
      'unit_cost': unitCost,
    };
