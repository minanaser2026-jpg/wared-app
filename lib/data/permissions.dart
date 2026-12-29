/// صلاحيات الموظفين: المفاتيح اللي بتتحفظ في قاعدة البيانات، والأسماء
/// العربي اللي بتظهر في الشاشة، والأدوار الافتراضية التلاتة.
///
/// القاعدة: كل شيك صلاحية بيحصل في طبقة البيانات بكود واحد، ومفيش شاشة
/// بتقرر لوحدها. أي صلاحية جديدة لازم تتضاف هنا الأول.
class Perm {
  Perm._();

  static const invoiceCreate = 'invoice.create';
  static const invoiceReturn = 'invoice.return';
  static const discountOver10 = 'discount.over10';
  static const priceEdit = 'price.edit';
  static const stockEdit = 'stock.edit';
  static const customers = 'customers.manage';
  static const expenses = 'expenses.manage';
  static const shifts = 'shifts.manage';
  static const drawerOpen = 'drawer.open';
  static const reports = 'reports.view';
  static const profit = 'profit.view';
  static const exportData = 'data.export';
  static const backup = 'data.backup';
  static const settings = 'settings.manage';
  static const staff = 'staff.manage';
  static const auditLog = 'audit.view';
  static const approve = 'approve.sensitive';

  /// كل الصلاحيات بترتيب العرض، ومعاها الاسم العربي وشرح قصير.
  static const List<(String, String, String)> all = [
    (invoiceCreate, 'إصدار فواتير', 'إنشاء فاتورة جديدة وتسليمها'),
    (invoiceReturn, 'إرجاع فواتير', 'إرجاع فاتورة كاملة وإرجاع المخزون'),
    (discountOver10, 'خصم أكثر من ١٠٪', 'يخصم نسبة كبيرة دون موافقة'),
    (priceEdit, 'تعديل الأسعار', 'تغيير سعر الصنف في الفاتورة'),
    (stockEdit, 'تعديل المخزون', 'تعديل كمية الصنف مباشرة'),
    (customers, 'إدارة العملاء', 'إضافة وتعديل العملاء وأرصدتهم'),
    (expenses, 'المصروفات', 'تسجيل مصروف على المحل'),
    (shifts, 'الورديات', 'فتح وإغلاق الوردية'),
    (drawerOpen, 'فتح الدرج', 'فتح درج النقدية دون عملية بيع'),
    (reports, 'التقارير', 'فتح شاشة التقارير'),
    (profit, 'الأرباح', 'الاطلاع على الربح والهامش'),
    (exportData, 'تصدير البيانات', 'إخراج ملفات إكسل و PDF'),
    (backup, 'النسخ الاحتياطي', 'حفظ نسخة من البيانات واسترجاعها'),
    (settings, 'الإعدادات', 'فتح إعدادات المحل'),
    (staff, 'إدارة الموظفين', 'إضافة موظف وتعديل صلاحياته'),
    (auditLog, 'سجل التعديلات', 'معرفة من نفّذ كل عملية ومتى'),
    (approve, 'الموافقة على العمليات الحساسة', 'الموافقة على عملية موظف آخر'),
  ];

  /// أسماء عربي جاهزة للمفاتيح.
  static String label(String key) {
    for (final p in all) {
      if (p.$1 == key) return p.$2;
    }
    return key;
  }

  /// صلاحيات صاحب المحل: كل الصلاحيات.
  static Set<String> get owner => {for (final p in all) p.$1};

  /// المدير: كل الصلاحيات ما عدا إدارة الموظفين والإعدادات والنسخ الاحتياطي.
  static const Set<String> manager = {
    invoiceCreate,
    invoiceReturn,
    discountOver10,
    priceEdit,
    stockEdit,
    customers,
    expenses,
    shifts,
    drawerOpen,
    reports,
    profit,
    exportData,
    auditLog,
    approve,
  };

  /// الكاشير: البيع والمرتجع العادي فقط.
  static const Set<String> cashier = {
    invoiceCreate,
    invoiceReturn,
    customers,
    shifts,
    reports,
  };

  /// الأدوار الافتراضية: المفتاح، الاسم، والصلاحيات.
  static List<(String, String, Set<String>)> get systemRoles => [
        ('owner', 'صاحب المحل', owner),
        ('manager', 'مدير', manager),
        ('cashier', 'كاشير', cashier),
      ];

  /// الصلاحيات اللي بتحتاج موافقة صاحب المحل لو الموظف مش عنده الصلاحية.
  static const Set<String> sensitive = {
    invoiceReturn,
    discountOver10,
    drawerOpen,
    priceEdit,
  };
}
