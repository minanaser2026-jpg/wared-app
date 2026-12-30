import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../app.dart';
import '../../core/format.dart';
import '../../core/countries.dart';
import '../../core/tax.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../../data/permissions.dart';
import '../widgets.dart';
import 'sync_screen.dart';
import 'audit_screen.dart';
import 'customers_screen.dart';
import 'suppliers_screen.dart';
import 'employees_screen.dart';
import 'join_shop_screen.dart';
import 'admin/admin_gate_screen.dart';
import 'export_screen.dart';
import 'expenses_screen.dart';
import 'notifications_screen.dart';
import 'privacy_screen.dart';
import 'terms_screen.dart';
import 'support_screen.dart';
import 'printer_screen.dart';
import 'purchases_screen.dart';
import 'shift_screen.dart';
import 'store_setup_screen.dart';
import 'subscription_screen.dart';
import 'tax_report_screen.dart';
import 'about_screen.dart';
import 'update_screen.dart';
import '../../services/system_insets.dart';
import '../widgets/country_sheet.dart';
import '../transition/plasma_transition.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  /// رقم الإصدار الحقيقي من التطبيق نفسه — مش نص ثابت بيكبر لوحده.
  String? _version;

  /// صلاحيات اللي فاتح التطبيق دلوقتي. صاحب المحل = null (كل حاجة).
  Set<String>? _perms;

  @override
  void initState() {
    super.initState();
    _loadVersion();
    _loadPerms();
  }

  Future<void> _loadPerms() async {
    final repo = AppScope.of(context).repo;
    final perms = await repo.permissionsOf(repo.currentEmployeeId);
    if (mounted) setState(() => _perms = perms);
  }

  /// نفس شرط القاعدة على السيرفر: من غير الصلاحية، الصف مايظهرش أصلاً.
  bool _can(String perm) => _perms == null ? false : _perms!.contains(perm);

  Future<void> _loadVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (mounted) setState(() => _version = info.version);
    } catch (_) {
      // لو الرقم مش متاح، العنوان بيفضل من غير سطر الإصدار
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = Pal.of(context);
    final s = app.store;
    final prof = app.profile;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 30),
          children: [
            WHeader(title: 'الإعدادات', subtitle: _version == null ? '' : 'الإصدار $_version'),
            // قسم المحل بالكامل: إعدادات المحل محتاجة settings.manage،
            // وده نفس شرط القاعدة على السيرفر.
            if (_can(Perm.settings)) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text('المحل', style: ts(19, 600, p.ink)),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: WCard(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                child: Column(
                  children: [
                    SRow(
                      icon: 'store',
                      title: s.name.isEmpty ? 'بيانات المحل' : s.name,
                      subtitle: s.address.isEmpty ? 'اضغط لإضافة العنوان' : s.address,
                      showChevron: true,
                      onTap: () async {
                        await Navigator.of(context).push(
                            PlasmaRoute(builder: (_) => const StoreSetupScreen()));
                        if (mounted) setState(() {});
                      },
                    ),
                    const WDivider(),
                    SRow(
                      icon: 'public',
                      key: const Key('settings_country'),
                      title: 'الدولة والعملة',
                      subtitle: '${prof.name} · ${prof.currencySymbol}',
                      showChevron: true,
                      onTap: _pickCountry,
                    ),
                    const WDivider(),
                    SRow(
                      icon: 'percent',
                      title: 'الضريبة',
                      subtitle:
                          '${prof.vatLabel} · ${s.taxInclusive ? 'السعر شامل الضريبة' : 'الضريبة تُضاف'}',
                      showChevron: true,
                      onTap: _pickTax,
                    ),
                    const WDivider(),
                    SRow(
                      icon: 'verified_user',
                      title: 'الرقم الضريبي',
                      subtitle: s.vatNumber.isEmpty
                          ? 'غير مسجّل · الفاتورة بدون رمز تحقق'
                          : vatFmt(s.vatNumber, s.country),
                      showChevron: true,
                      onTap: _editStore,
                    ),
                    const WDivider(),
                    SRow(
                      icon: 'shield_person',
                      key: const Key('settings_admin'),
                      iconKind: PillKind.acc,
                      title: 'الإدارة',
                      subtitle: 'لوحة صاحب المحل — بكود خاص',
                      showChevron: true,
                      onTap: () => Navigator.of(context)
                          .push(MaterialPageRoute(builder: (_) => const AdminGateScreen())),
                    ),
                  ],
                ),
              ),
            ),
            ],
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text('البيانات والأمان', style: ts(19, 600, p.ink)),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: WCard(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                child: Column(
                  children: [
                    SRow(
                      icon: 'shopping_cart',
                      key: const Key('settings_purchases'),
                      title: 'المشتريات',
                      subtitle: 'فواتير الشراء من الموردين والمخزون',
                      showChevron: true,
                      onTap: () => Navigator.of(context)
                          .push(PlasmaRoute(builder: (_) => const PurchasesScreen())),
                    ),
                    if (_can(Perm.settings)) ...[
                    const WDivider(),
                    SRow(
                      icon: 'print',
                      key: const Key('settings_printer'),
                      title: 'الطابعة',
                      subtitle: 'طباعة الإيصال ومقاس الورق',
                      showChevron: true,
                      onTap: () => Navigator.of(context)
                          .push(PlasmaRoute(builder: (_) => const PrinterScreen())),
                    ),
                    const WDivider(),
                    SRow(
                      icon: 'notifications',
                      key: const Key('settings_notifications'),
                      title: 'الإشعارات',
                      subtitle: 'التذكيرات اليومية والإشعارات',
                      showChevron: true,
                      onTap: () => Navigator.of(context)
                          .push(PlasmaRoute(builder: (_) => const NotificationsScreen())),
                    ),
                    const WDivider(),
                    SRow(
                      icon: 'cloud_sync',
                      key: const Key('settings_sync'),
                      title: 'المزامنة السحابية',
                      subtitle: 'حساب واحد ونسخة سحابية بين الأجهزة',
                      showChevron: true,
                      onTap: () => Navigator.of(context)
                          .push(PlasmaRoute(builder: (_) => const SyncScreen())),
                    ),
                    ],
                    const WDivider(),
                    SRow(
                      icon: 'group',
                      key: const Key('settings_customers'),
                      title: 'العملاء',
                      subtitle: 'دفتر العملاء والأرصدة',
                      showChevron: true,
                      onTap: () => Navigator.of(context)
                          .push(PlasmaRoute(builder: (_) => const CustomersScreen())),
                    ),
                    const WDivider(),
                    SRow(
                      icon: 'local_shipping',
                      key: const Key('settings_suppliers'),
                      title: 'الموردين',
                      subtitle: 'الموردين وأرصدتهم ومشترياتك منهم',
                      showChevron: true,
                      onTap: () => Navigator.of(context)
                          .push(PlasmaRoute(builder: (_) => const SuppliersScreen())),
                    ),
                    if (_can(Perm.auditLog)) ...[
                      const WDivider(),
                      SRow(
                      icon: 'history',
                      title: 'سجل التعديلات',
                      subtitle: 'سجل التعديلات على الفواتير والبيانات',
                      showChevron: true,
                      onTap: () => Navigator.of(context)
                          .push(PlasmaRoute(builder: (_) => const AuditScreen())),
                      ),
                    ],
                    const WDivider(),
                    SRow(
                      icon: 'lock_clock',
                      title: 'قفل الوردية',
                      subtitle: 'مطابقة النقدية وإغلاق الوردية',
                      showChevron: true,
                      onTap: () => Navigator.of(context)
                          .push(PlasmaRoute(builder: (_) => const ShiftScreen())),
                    ),
                    const WDivider(),
                    SRow(
                      icon: 'payments',
                      title: 'المصاريف',
                      subtitle: 'مصاريف الشهر والتوزيع',
                      showChevron: true,
                      onTap: () => Navigator.of(context)
                          .push(PlasmaRoute(builder: (_) => const ExpensesScreen())),
                    ),
                    const WDivider(),
                    SRow(
                      icon: 'percent',
                      title: 'تقرير الضريبة',
                      subtitle: 'ضريبة المبيعات والمشتريات والصافي',
                      showChevron: true,
                      onTap: () => Navigator.of(context)
                          .push(PlasmaRoute(builder: (_) => const TaxReportScreen())),
                    ),
                    const WDivider(),
                    SRow(
                      icon: 'download',
                      key: const Key('settings_export'),
                      title: 'تصدير البيانات',
                      subtitle: 'ملفات Excel و PDF للفواتير والعملاء والمخزون',
                      showChevron: true,
                      onTap: () => Navigator.of(context)
                          .push(PlasmaRoute(builder: (_) => const ExportScreen())),
                    ),
                    const WDivider(),
                    SRow(
                      icon: 'groups',
                      key: const Key('settings_employees'),
                      title: 'الموظفون والصلاحيات',
                      subtitle: 'إدارة الفريق والصلاحيات',
                      showChevron: true,
                      onTap: () => Navigator.of(context)
                          .push(PlasmaRoute(builder: (_) => const EmployeesScreen())),
                    ),
                    const WDivider(),
                    SRow(
                      icon: 'key',
                      key: const Key('settings_join_shop'),
                      title: 'الانضمام لمحل',
                      subtitle: 'لو صاحب المحل باعتلك كود الدخول',
                      showChevron: true,
                      onTap: () => Navigator.of(context)
                          .push(PlasmaRoute(builder: (_) => const JoinShopScreen())),
                    ),
                    const WDivider(),
                    SRow(
                      icon: 'shield',
                      key: const Key('settings_privacy'),
                      title: 'سياسة الخصوصية',
                      subtitle: 'ما يُحفظ على الجهاز وما يُرسل إلى السحابة',
                      showChevron: true,
                      onTap: () => Navigator.of(context)
                          .push(PlasmaRoute(builder: (_) => const PrivacyScreen())),
                    ),
                    const WDivider(),
                    SRow(
                      icon: 'description',
                      key: const Key('settings_terms'),
                      title: 'شروط الاستخدام',
                      subtitle: 'شروط الخدمة والاشتراك والمسؤوليات',
                      showChevron: true,
                      onTap: () => Navigator.of(context)
                          .push(PlasmaRoute(builder: (_) => const TermsScreen())),
                    ),
                    const WDivider(),
                    SRow(
                      icon: 'help',
                      key: const Key('settings_support'),
                      title: 'الدعم والمساعدة',
                      subtitle: 'تواصل معنا وأسئلة شائعة',
                      showChevron: true,
                      onTap: () => Navigator.of(context)
                          .push(PlasmaRoute(builder: (_) => const SupportScreen())),
                    ),
                    const WDivider(),
                    SRow(
                      icon: 'delete',
                      iconKind: PillKind.bad,
                      key: const Key('settings_delete'),
                      title: 'حذف الحساب وكل البيانات',
                      subtitle: 'حذف الحساب والبيانات نهائيًا',
                      showChevron: true,
                      onTap: _deleteAccount,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text('التطبيق', style: ts(19, 600, p.ink)),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: WCard(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                child: Column(
                  children: [
                    SRow(
                      icon: 'dark_mode',
                      title: 'الوضع الليلي',
                      subtitle: s.themeMode == 'system'
                          ? 'مطابق لإعداد النظام'
                          : s.themeMode == 'dark'
                              ? 'داكن دائمًا'
                              : 'فاتح دائمًا',
                      showChevron: true,
                      onTap: _pickTheme,
                    ),
                    const WDivider(),
                    SRow(
                      icon: 'workspace_premium',
                      key: const Key('settings_subscription'),
                      title: 'الاشتراك',
                      subtitle: 'خطة المحل · عبر جوجل بلاي',
                      showChevron: true,
                      onTap: () => Navigator.of(context)
                          .push(PlasmaRoute(builder: (_) => const SubscriptionScreen())),
                    ),
                    const WDivider(),
                    SRow(
                      icon: 'system_update_alt',
                      key: const Key('settings_update'),
                      title: 'تحديث التطبيق',
                      subtitle: 'التحقق من وجود تحديثات جديدة',
                      showChevron: true,
                      onTap: () => Navigator.of(context)
                          .push(PlasmaRoute(builder: (_) => const UpdateScreen())),
                    ),
                    const WDivider(),
                    SRow(
                      icon: 'info',
                      iconKind: PillKind.ne,
                      key: const Key('settings_about'),
                      title: 'عن التطبيق',
                      subtitle: 'الإصدار وما الجديد والسياسات والتراخيص',
                      showChevron: true,
                      onTap: () => Navigator.of(context)
                          .push(PlasmaRoute(builder: (_) => const AboutScreen())),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// اختيار طريقة الضريبة: السعر شامل أو تُضاف عليه. مفيش تغيير غير لما يختار.
  Future<void> _pickTax() async {
    final app = AppScope.of(context);
    final p = Pal.of(context);
    final s = app.store;
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + SystemInsets.bottomOf(context)),
        decoration: BoxDecoration(
          color: p.surf,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(T.rSheet)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('الضريبة', style: ts(19, 600, p.ink)),
            const SizedBox(height: 8),
            for (final e in {true: 'السعر شامل الضريبة', false: 'الضريبة تُضاف على السعر'}.entries)
              SRow(
                key: Key('tax_option_${e.key}'),
                icon: 'percent',
                title: e.value,
                trailing: s.taxInclusive == e.key ? WSym('check', size: 22, color: p.ok) : null,
                onTap: () async {
                  s.taxInclusive = e.key;
                  await app.updateStore(s);
                  if (mounted) Navigator.of(context).pop();
                },
              ),
          ],
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _pickTheme() async {
    final app = AppScope.of(context);
    final p = Pal.of(context);
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + SystemInsets.bottomOf(context)),
        decoration: BoxDecoration(
          color: p.surf,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(T.rSheet)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('الوضع الليلي', style: ts(19, 600, p.ink)),
            const SizedBox(height: 8),
            for (final e in {'system': 'مطابق للنظام', 'light': 'فاتح', 'dark': 'داكن'}.entries)
              SRow(
                title: e.value,
                trailing: app.store.themeMode == e.key ? WSym('check', size: 22, color: p.ok) : null,
                onTap: () async {
                  await app.setTheme(e.key);
                  if (mounted) Navigator.of(context).pop();
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickCountry() async {
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => const CountrySheet(),
    );
    if (mounted) setState(() {});
  }

  Future<void> _editStore() async {
    final app = AppScope.of(context);
    final s = app.store;
    final name = TextEditingController(text: s.name);
    final phone = TextEditingController(text: s.phone);
    final address = TextEditingController(text: s.address);
    final vat = TextEditingController(text: s.vatNumber);
    final p = Pal.of(context);
    final ok = await showDialog<bool>(
      useSafeArea: true,
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surf,
        title: Text('بيانات المحل', style: ts(17, 700, p.ink)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                  controller: name,
                  style: ts(15, 600, p.ink),
                  decoration: const InputDecoration(labelText: 'اسم المحل')),
              TextField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  textDirection: TextDirection.ltr,
                  style: ts(15, 600, p.ink),
                  decoration: const InputDecoration(labelText: 'الهاتف')),
              TextField(
                  controller: address,
                  style: ts(15, 600, p.ink),
                  decoration: const InputDecoration(labelText: 'العنوان')),
              TextField(
                  controller: vat,
                  textDirection: TextDirection.ltr,
                  style: ts(15, 600, p.ink),
                  decoration: const InputDecoration(labelText: 'الرقم الضريبي (اختياري)')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          TextButton(key: const Key('btn_save_dialog'), onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    s.name = name.text.trim();
    s.phone = phone.text.trim();
    s.address = address.text.trim();
    s.vatNumber = vat.text.trim();
    await app.updateStore(s);
    if (mounted) setState(() {});
  }

  Future<void> _deleteAccount() async {
    final app = AppScope.of(context);
    final p = Pal.of(context);
    final sync = app.sync;
    final signedIn = sync.email != null;
    final first = await showDialog<bool>(
      useSafeArea: true,
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surf,
        title: Text('حذف الحساب وكل البيانات', style: ts(17, 700, p.ink)),
        content: Text(
          signedIn
              ? 'سيُحذف نهائيًا: حسابك (${sync.email})، والنسخة السحابية من بيانات محلك، وكل بيانات المحل على الجهاز — الفواتير، العملاء، الأصناف، المخزون، المصروفات، والورديات. لا يمكن استرجاعها بعد الحذف.'
              : 'سيُحذف من هذا الجهاز: بيانات المحل، الفواتير، العملاء، الأصناف، المصروفات، والورديات. لا يمكن استرجاعها بعد الحذف.',
          style: ts(13.5, 500, p.ink2, height: 1.6),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('متابعة')),
        ],
      ),
    );
    if (first != true || !mounted) return;
    final second = await showDialog<bool>(
      useSafeArea: true,
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surf,
        title: Text('تأكيد أخير', style: ts(17, 700, p.bad)),
        content: Text(
          signedIn
              ? 'اضغط «حذف نهائي» لحذف الحساب والبيانات السحابية وكل بيانات الجهاز الآن.'
              : 'اضغط «حذف نهائي» لحذف كل البيانات الآن.',
          style: ts(13.5, 500, p.ink2),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('رجوع')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف نهائي')),
        ],
      ),
    );
    if (second != true || !mounted) return;

    // لو فيه حساب: السحابة والحساب الأول، وبعدها البيانات المحلية.
    String? failure;
    if (signedIn) {
      setState(() {});
      failure = await sync.deleteAccountAndCloud();
    }
    await app.deleteEverything();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      duration: const Duration(seconds: 6),
      content: Text(failure ??
          (signedIn ? 'تم حذف الحساب وكل البيانات' : 'تم حذف كل البيانات')),
    ));
  }
}
