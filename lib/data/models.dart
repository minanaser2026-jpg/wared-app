class Store {
  int id;
  String name;
  String phone;
  String address;
  String vatNumber;
  String country; // eg | sa
  String businessType;
  String? logoPath;
  int invoiceSeq;
  bool taxInclusive;
  String themeMode; // system | light | dark
  String storeCode;
  String printerMac;   // عنوان الطابعة الحرارية المحفوظة
  String printerName;  // اسمها زي ما ظاهر في التليفون
  int paperMm;         // عرض ورق الإيصال: ٥٨ أو ٨٠ مم
  bool autoSync;       // المزامنة التلقائية (مفعّلة افتراضيًا)
  /// الحساب السحابي اللي بيانات هذا الجهاز بتاعته. فاضي = ما اتربطش بحساب بعد.
  /// بيُكتب أول تسجيل دخول، وبيتحمي بيه الجهاز من رفع بيانات محل على حساب تاني.
  String cloudUid;
  DateTime createdAt;

  Store({
    this.id = 1,
    this.name = '',
    this.phone = '',
    this.address = '',
    this.vatNumber = '',
    this.country = 'eg',
    this.businessType = '',
    this.logoPath,
    this.invoiceSeq = 0,
    this.taxInclusive = true,
    this.themeMode = 'system',
    this.storeCode = '',
    this.printerMac = '',
    this.printerName = '',
    this.paperMm = 80,
    this.autoSync = true,
    this.cloudUid = '',
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime(2026);

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'phone': phone,
        'address': address,
        'vat_number': vatNumber,
        'country': country,
        'business_type': businessType,
        'logo_path': logoPath,
        'invoice_seq': invoiceSeq,
        'tax_inclusive': taxInclusive ? 1 : 0,
        'theme_mode': themeMode,
        'store_code': storeCode,
        'printer_mac': printerMac,
        'printer_name': printerName,
        'paper_mm': paperMm,
        'auto_sync': autoSync ? 1 : 0,
        'cloud_uid': cloudUid,
        'created_at': createdAt.toIso8601String(),
      };

  static Store fromMap(Map<String, Object?> m) => Store(
        id: m['id'] as int,
        name: (m['name'] ?? '') as String,
        phone: (m['phone'] ?? '') as String,
        address: (m['address'] ?? '') as String,
        vatNumber: (m['vat_number'] ?? '') as String,
        country: (m['country'] ?? 'eg') as String,
        businessType: (m['business_type'] ?? '') as String,
        logoPath: m['logo_path'] as String?,
        invoiceSeq: (m['invoice_seq'] ?? 0) as int,
        taxInclusive: (m['tax_inclusive'] ?? 1) == 1,
        themeMode: (m['theme_mode'] ?? 'system') as String,
        storeCode: (m['store_code'] ?? '') as String,
        printerMac: (m['printer_mac'] ?? '') as String,
        printerName: (m['printer_name'] ?? '') as String,
        paperMm: (m['paper_mm'] ?? 80) as int,
        autoSync: (m['auto_sync'] ?? 1) == 1,
        cloudUid: (m['cloud_uid'] ?? '') as String,
        createdAt: DateTime.parse((m['created_at'] ?? '2026-01-01') as String),
      );
}

class Customer {
  int id;
  int storeId;
  String name;
  String phone;
  String note;
  DateTime createdAt;

  Customer({this.id = 0, this.storeId = 1, required this.name, this.phone = '', this.note = '', DateTime? createdAt})
      : createdAt = createdAt ?? DateTime.now();

  Map<String, Object?> toMap() => {
        'id': id == 0 ? null : id,
        'store_id': storeId,
        'name': name,
        'phone': phone,
        'note': note,
        'created_at': createdAt.toIso8601String(),
      };

  static Customer fromMap(Map<String, Object?> m) => Customer(
        id: m['id'] as int,
        storeId: m['store_id'] as int,
        name: m['name'] as String,
        phone: (m['phone'] ?? '') as String,
        note: (m['note'] ?? '') as String,
        createdAt: DateTime.parse(m['created_at'] as String),
      );
}

class Item {
  int id;
  int storeId;
  String name;
  String unit;
  int sellPrice;
  int buyPrice;
  double stock;
  double lowStock;
  String barcode;
  String? imagePath;
  DateTime createdAt;

  Item({
    this.id = 0,
    this.storeId = 1,
    required this.name,
    this.unit = 'قطعة',
    this.sellPrice = 0,
    this.buyPrice = 0,
    this.stock = 0,
    this.lowStock = 0,
    this.barcode = '',
    this.imagePath,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, Object?> toMap() => {
        'id': id == 0 ? null : id,
        'store_id': storeId,
        'name': name,
        'unit': unit,
        'sell_price': sellPrice,
        'buy_price': buyPrice,
        'stock': stock,
        'low_stock': lowStock,
        'barcode': barcode,
        'image_path': imagePath,
        'created_at': createdAt.toIso8601String(),
      };

  static Item fromMap(Map<String, Object?> m) => Item(
        id: m['id'] as int,
        storeId: m['store_id'] as int,
        name: m['name'] as String,
        unit: (m['unit'] ?? 'قطعة') as String,
        sellPrice: (m['sell_price'] ?? 0) as int,
        buyPrice: (m['buy_price'] ?? 0) as int,
        stock: ((m['stock'] ?? 0) as num).toDouble(),
        lowStock: ((m['low_stock'] ?? 0) as num).toDouble(),
        barcode: (m['barcode'] ?? '') as String,
        imagePath: m['image_path'] as String?,
        createdAt: DateTime.parse(m['created_at'] as String),
      );

  String get stockState {
    if (stock <= 0) return 'out';
    if (stock <= lowStock) return 'low';
    return 'ok';
  }
}

class InvoiceLine {
  int? id;
  int? invoiceId;
  int itemId;
  String name;
  double qty;
  int unitPrice;

  /// ملاحظة على السطر نفسه (مثال: «بدون فلفل» أو «وزن ٢ كيلو») — بتطبع في الإيصال.
  String note;
  InvoiceLine({this.id, this.invoiceId, required this.itemId, required this.name, required this.qty,
      required this.unitPrice, this.note = ''});

  int get lineTotal => (unitPrice * qty).round();

  Map<String, Object?> toMap() => {
        'id': id,
        'invoice_id': invoiceId,
        'item_id': itemId,
        'name': name,
        'qty': qty,
        'unit_price': unitPrice,
        'line_total': lineTotal,
        'note': note,
      };

  static InvoiceLine fromMap(Map<String, Object?> m) => InvoiceLine(
        id: m['id'] as int?,
        invoiceId: m['invoice_id'] as int?,
        itemId: m['item_id'] as int,
        name: m['name'] as String,
        qty: (m['qty'] as num).toDouble(),
        unitPrice: (m['unit_price'] as num).toInt(),
        note: (m['note'] ?? '') as String,
      );
}

class Invoice {
  int id;
  int storeId;
  int seq;
  int? customerId;
  String customerName;
  DateTime issuedAt;
  int subtotal;
  int tax;
  int total;
  /// الخصم بالقرش + نوعه وقيمته زي ما المستخدم كتبها (للعرض على الفاتورة والإيصال).
  int discount;
  String discountType;
  double discountValue;
  double taxRate;
  bool taxInclusive;
  int paid;
  String status;
  String paymentMethod;
  String note;
  String qr;
  DateTime? returnedAt;

  Invoice({
    this.id = 0,
    this.storeId = 1,
    required this.seq,
    this.customerId,
    this.customerName = 'عميل نقدي',
    required this.issuedAt,
    this.subtotal = 0,
    this.tax = 0,
    this.total = 0,
    this.discount = 0,
    this.discountType = 'amount',
    this.discountValue = 0,
    this.taxRate = 0.14,
    this.taxInclusive = true,
    this.paid = 0,
    this.status = 'paid',
    this.paymentMethod = 'cash',
    this.note = '',
    this.qr = '',
    this.returnedAt,
  });

  int get due => (total - paid).clamp(0, total);

  Map<String, Object?> toMap() => {
        'id': id == 0 ? null : id,
        'store_id': storeId,
        'seq': seq,
        'customer_id': customerId,
        'customer_name': customerName,
        'issued_at': issuedAt.toIso8601String(),
        'subtotal': subtotal,
        'tax': tax,
        'total': total,
        'discount': discount,
        'discount_type': discountType,
        'discount_value': discountValue,
        'tax_rate': taxRate,
        'tax_inclusive': taxInclusive ? 1 : 0,
        'paid': paid,
        'status': status,
        'payment_method': paymentMethod,
        'note': note,
        'qr': qr,
        'returned_at': returnedAt?.toIso8601String(),
      };

  static Invoice fromMap(Map<String, Object?> m) => Invoice(
        id: m['id'] as int,
        storeId: m['store_id'] as int,
        seq: m['seq'] as int,
        customerId: m['customer_id'] as int?,
        customerName: (m['customer_name'] ?? 'عميل نقدي') as String,
        issuedAt: DateTime.parse(m['issued_at'] as String),
        subtotal: (m['subtotal'] ?? 0) as int,
        tax: (m['tax'] ?? 0) as int,
        total: (m['total'] ?? 0) as int,
        discount: (m['discount'] ?? 0) as int,
        discountType: (m['discount_type'] ?? 'amount') as String,
        discountValue: ((m['discount_value'] ?? 0) as num).toDouble(),
        taxRate: ((m['tax_rate'] ?? 0.14) as num).toDouble(),
        taxInclusive: (m['tax_inclusive'] ?? 1) == 1,
        paid: (m['paid'] ?? 0) as int,
        status: (m['status'] ?? 'paid') as String,
        paymentMethod: (m['payment_method'] ?? 'cash') as String,
        note: (m['note'] ?? '') as String,
        qr: (m['qr'] ?? '') as String,
        returnedAt: m['returned_at'] == null ? null : DateTime.parse(m['returned_at'] as String),
      );

  String get number => seq.toString();
}

class Payment {
  int id;
  int storeId;
  int customerId;
  int? invoiceId;
  int amount;
  String method;
  DateTime paidAt;
  String note;

  Payment({this.id = 0, this.storeId = 1, required this.customerId, this.invoiceId, required this.amount,
      this.method = 'cash', DateTime? paidAt, this.note = ''}) : paidAt = paidAt ?? DateTime.now();

  Map<String, Object?> toMap() => {
        'id': id == 0 ? null : id,
        'store_id': storeId,
        'customer_id': customerId,
        'invoice_id': invoiceId,
        'amount': amount,
        'method': method,
        'paid_at': paidAt.toIso8601String(),
        'note': note,
      };

  static Payment fromMap(Map<String, Object?> m) => Payment(
        id: m['id'] as int,
        storeId: m['store_id'] as int,
        customerId: m['customer_id'] as int,
        invoiceId: m['invoice_id'] as int?,
        amount: m['amount'] as int,
        method: (m['method'] ?? 'cash') as String,
        paidAt: DateTime.parse(m['paid_at'] as String),
        note: (m['note'] ?? '') as String,
      );
}

class StockMove {
  int id;
  int itemId;
  double delta;
  String reason;
  int? refId;
  DateTime at;
  String note;

  StockMove({this.id = 0, required this.itemId, required this.delta, required this.reason, this.refId,
      DateTime? at, this.note = ''}) : at = at ?? DateTime.now();

  static StockMove fromMap(Map<String, Object?> m) => StockMove(
        id: m['id'] as int,
        itemId: m['item_id'] as int,
        delta: (m['delta'] as num).toDouble(),
        reason: m['reason'] as String,
        refId: m['ref_id'] as int?,
        at: DateTime.parse(m['at'] as String),
        note: (m['note'] ?? '') as String,
      );
}

class Expense {
  int id;
  int storeId;
  String category;
  int amount;
  DateTime paidAt;
  String method;
  String note;

  Expense({this.id = 0, this.storeId = 1, required this.category, required this.amount,
      DateTime? paidAt, this.method = 'cash', this.note = ''}) : paidAt = paidAt ?? DateTime.now();

  Map<String, Object?> toMap() => {
        'id': id == 0 ? null : id,
        'store_id': storeId,
        'category': category,
        'amount': amount,
        'paid_at': paidAt.toIso8601String(),
        'method': method,
        'note': note,
      };

  static Expense fromMap(Map<String, Object?> m) => Expense(
        id: m['id'] as int,
        storeId: m['store_id'] as int,
        category: m['category'] as String,
        amount: m['amount'] as int,
        paidAt: DateTime.parse(m['paid_at'] as String),
        method: (m['method'] ?? 'cash') as String,
        note: (m['note'] ?? '') as String,
      );
}

class Shift {
  int id;
  int storeId;
  DateTime openedAt;
  DateTime? closedAt;
  int openingCash;
  int? countedCash;
  int expectedCash;
  String cashier;
  String note;

  Shift({this.id = 0, this.storeId = 1, required this.openedAt, this.closedAt, this.openingCash = 0,
      this.countedCash, this.expectedCash = 0, this.cashier = '', this.note = ''});

  Map<String, Object?> toMap() => {
        'id': id == 0 ? null : id,
        'store_id': storeId,
        'opened_at': openedAt.toIso8601String(),
        'closed_at': closedAt?.toIso8601String(),
        'opening_cash': openingCash,
        'counted_cash': countedCash,
        'expected_cash': expectedCash,
        'cashier': cashier,
        'note': note,
      };

  static Shift fromMap(Map<String, Object?> m) => Shift(
        id: m['id'] as int,
        storeId: m['store_id'] as int,
        openedAt: DateTime.parse(m['opened_at'] as String),
        closedAt: m['closed_at'] == null ? null : DateTime.parse(m['closed_at'] as String),
        openingCash: (m['opening_cash'] ?? 0) as int,
        countedCash: m['counted_cash'] as int?,
        expectedCash: (m['expected_cash'] ?? 0) as int,
        cashier: (m['cashier'] ?? '') as String,
        note: (m['note'] ?? '') as String,
      );
}

class AuditEntry {
  int id;
  String actor;
  String action;
  String entity;
  int? entityId;
  String detail;
  DateTime at;

  AuditEntry({this.id = 0, this.actor = 'المالك', required this.action, required this.entity,
      this.entityId, this.detail = '', DateTime? at}) : at = at ?? DateTime.now();

  Map<String, Object?> toMap() => {
        'id': id == 0 ? null : id,
        'actor': actor,
        'action': action,
        'entity': entity,
        'entity_id': entityId,
        'detail': detail,
        'at': at.toIso8601String(),
      };

  static AuditEntry fromMap(Map<String, Object?> m) => AuditEntry(
        id: m['id'] as int,
        actor: (m['actor'] ?? '') as String,
        action: m['action'] as String,
        entity: m['entity'] as String,
        entityId: m['entity_id'] as int?,
        detail: (m['detail'] ?? '') as String,
        at: DateTime.parse(m['at'] as String),
      );
}

class Employee {
  int id;
  int storeId;
  String name;
  String role; // owner | manager | cashier
  bool active;
  bool canInvoice;
  bool canReturn;
  bool canSeeProfit;
  bool canDiscountOver10;

  /// الدور المرتبط بجدول الأدوار (owner / manager / cashier أو دور مخصص بعدين).
  int? roleId;

  /// الكود مبصوم: مفيش كود بيُخزن زي ما هو.
  String pinHash;
  String pinSalt;
  int pinLen;
  int failedAttempts;
  DateTime? lockedUntil;
  DateTime createdAt;

  /// معرّف جهاز الموظف (uid بتاع حسابه) بعد ما صاحب المحل يوافق على طلبه.
  /// البصمة والملح بيتكتبوا في مستنده هو في السحابة، مش في العملية المتزامنة.
  String memberUid;

  Employee({
    this.id = 0,
    this.storeId = 1,
    required this.name,
    this.role = 'cashier',
    this.active = true,
    this.canInvoice = true,
    this.canReturn = true,
    this.canSeeProfit = false,
    this.canDiscountOver10 = false,
    this.roleId,
    this.pinHash = '',
    this.pinSalt = '',
    this.pinLen = 4,
    this.failedAttempts = 0,
    this.lockedUntil,
    this.memberUid = '',
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  bool get hasPin => pinHash.isNotEmpty;

  bool get isLocked => isLockedAt(DateTime.now());

  /// القفل بيتقاس بالساعة اللي بيحددها المستدعي، عشان الاختبارات
  /// والتطبيق يستخدموا نفس المنطق.
  bool isLockedAt(DateTime now) =>
      lockedUntil != null && lockedUntil!.isAfter(now);

  Map<String, Object?> toMap() => {
        'id': id == 0 ? null : id,
        'store_id': storeId,
        'name': name,
        'role': role,
        'active': active ? 1 : 0,
        'can_invoice': canInvoice ? 1 : 0,
        'can_return': canReturn ? 1 : 0,
        'can_see_profit': canSeeProfit ? 1 : 0,
        'can_discount_over_10': canDiscountOver10 ? 1 : 0,
        'role_id': roleId,
        'pin_hash': pinHash,
        'pin_salt': pinSalt,
        'pin_len': pinLen,
        'failed_attempts': failedAttempts,
        'locked_until': lockedUntil?.toIso8601String(),
        'member_uid': memberUid,
        'created_at': createdAt.toIso8601String(),
      };

  static Employee fromMap(Map<String, Object?> m) => Employee(
        id: m['id'] as int,
        storeId: m['store_id'] as int,
        name: m['name'] as String,
        role: (m['role'] ?? 'cashier') as String,
        active: (m['active'] ?? 1) == 1,
        canInvoice: (m['can_invoice'] ?? 1) == 1,
        canReturn: (m['can_return'] ?? 1) == 1,
        canSeeProfit: (m['can_see_profit'] ?? 0) == 1,
        canDiscountOver10: (m['can_discount_over_10'] ?? 0) == 1,
        roleId: m['role_id'] as int?,
        pinHash: (m['pin_hash'] ?? '') as String,
        pinSalt: (m['pin_salt'] ?? '') as String,
        pinLen: (m['pin_len'] ?? 4) as int,
        failedAttempts: (m['failed_attempts'] ?? 0) as int,
        lockedUntil: m['locked_until'] == null
            ? null
            : DateTime.tryParse(m['locked_until'] as String),
        memberUid: (m['member_uid'] ?? '') as String,
        createdAt: DateTime.parse(m['created_at'] as String),
      );

  String get roleLabel => role == 'owner' ? 'المالك' : role == 'manager' ? 'مدير' : 'كاشير';
}

/// مورد: اسم ورقم وملاحظة ورصيد افتتاحي. حسابه = الافتتاحي + (مشتريات − مدفوع).
class Supplier {
  int id;
  int storeId;
  String name;
  String phone;
  String note;
  int openingBalance;
  DateTime createdAt;

  Supplier({
    this.id = 0,
    this.storeId = 1,
    required this.name,
    this.phone = '',
    this.note = '',
    this.openingBalance = 0,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, Object?> toMap() => {
        'id': id == 0 ? null : id,
        'store_id': storeId,
        'name': name,
        'phone': phone,
        'note': note,
        'opening_balance': openingBalance,
        'created_at': createdAt.toIso8601String(),
      };

  static Supplier fromMap(Map<String, Object?> m) => Supplier(
        id: m['id'] as int,
        storeId: (m['store_id'] ?? 1) as int,
        name: m['name'] as String,
        phone: (m['phone'] ?? '') as String,
        note: (m['note'] ?? '') as String,
        openingBalance: (m['opening_balance'] ?? 0) as int,
        createdAt: DateTime.parse(m['created_at'] as String),
      );
}

class Purchase {
  int id;
  int storeId;
  String supplier;
  DateTime at;
  int total;
  int paid;
  String method;
  String note;

  Purchase({this.id = 0, this.storeId = 1, this.supplier = '', DateTime? at,
      this.total = 0, this.paid = 0, this.method = 'cash', this.note = ''})
      : at = at ?? DateTime.now();

  Map<String, Object?> toMap() => {
        'id': id == 0 ? null : id,
        'store_id': storeId,
        'supplier': supplier,
        'at': at.toIso8601String(),
        'total': total,
        'paid': paid,
        'method': method,
        'note': note,
        'created_at': DateTime.now().toIso8601String(),
      };

  static Purchase fromMap(Map<String, Object?> m) => Purchase(
        id: m['id'] as int,
        storeId: (m['store_id'] as int?) ?? 1,
        supplier: (m['supplier'] ?? '') as String,
        at: DateTime.parse(m['at'] as String),
        total: (m['total'] as int?) ?? 0,
        paid: (m['paid'] as int?) ?? 0,
        method: (m['method'] ?? 'cash') as String,
        note: (m['note'] ?? '') as String,
      );
}

class PurchaseLine {
  int id;
  int purchaseId;
  int? itemId;
  String name;
  double qty;
  int unitCost;

  PurchaseLine({this.id = 0, this.purchaseId = 0, this.itemId, required this.name,
      required this.qty, required this.unitCost});

  int get total => (unitCost * qty).round();

  Map<String, Object?> toMap() => {
        'id': id == 0 ? null : id,
        'purchase_id': purchaseId,
        'item_id': itemId,
        'name': name,
        'qty': qty,
        'unit_cost': unitCost,
      };

  static PurchaseLine fromMap(Map<String, Object?> m) => PurchaseLine(
        id: m['id'] as int,
        purchaseId: (m['purchase_id'] as int?) ?? 0,
        itemId: m['item_id'] as int?,
        name: m['name'] as String,
        qty: (m['qty'] as num).toDouble(),
        unitCost: (m['unit_cost'] as int?) ?? 0,
      );
}

/// طلب موافقة على عملية حساسة: خصم فوق الحد أو إرجاع فاتورة.
class ApprovalRequest {
  int id;
  int storeId;
  String kind; // discount | return
  int? employeeId;
  String employeeName;
  int amount;
  String ref;
  String note;
  String status; // pending | approved | rejected
  String decidedBy;
  DateTime? decidedAt;
  DateTime createdAt;

  ApprovalRequest({
    this.id = 0,
    this.storeId = 1,
    required this.kind,
    this.employeeId,
    this.employeeName = '',
    this.amount = 0,
    this.ref = '',
    this.note = '',
    this.status = 'pending',
    this.decidedBy = '',
    this.decidedAt,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  bool get pending => status == 'pending';

  String get kindLabel => kind == 'return' ? 'إرجاع فاتورة' : 'خصم فوق الحد';

  Map<String, Object?> toMap() => {
        'id': id == 0 ? null : id,
        'store_id': storeId,
        'kind': kind,
        'employee_id': employeeId,
        'employee_name': employeeName,
        'amount': amount,
        'ref': ref,
        'note': note,
        'status': status,
        'decided_by': decidedBy,
        'decided_at': decidedAt?.toIso8601String(),
        'created_at': createdAt.toIso8601String(),
      };

  static ApprovalRequest fromMap(Map<String, Object?> m) => ApprovalRequest(
        id: m['id'] as int,
        storeId: (m['store_id'] ?? 1) as int,
        kind: (m['kind'] ?? 'discount') as String,
        employeeId: m['employee_id'] as int?,
        employeeName: (m['employee_name'] ?? '') as String,
        amount: (m['amount'] ?? 0) as int,
        ref: (m['ref'] ?? '') as String,
        note: (m['note'] ?? '') as String,
        status: (m['status'] ?? 'pending') as String,
        decidedBy: (m['decided_by'] ?? '') as String,
        decidedAt: m['decided_at'] == null ? null : DateTime.tryParse(m['decided_at'] as String),
        createdAt: DateTime.tryParse((m['created_at'] ?? '') as String) ?? DateTime.now(),
      );
}
