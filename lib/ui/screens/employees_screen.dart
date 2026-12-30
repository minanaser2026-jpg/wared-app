import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../app.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';
import '../../services/system_insets.dart';
import '../../sync/join_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class EmployeesScreen extends StatefulWidget {
  const EmployeesScreen({super.key});
  @override
  State<EmployeesScreen> createState() => _EmployeesScreenState();
}

class _EmployeesScreenState extends State<EmployeesScreen> {
  List<Employee> list = [];
  String code = '';
  bool loading = true;
  List<({String uid, String name})> requests = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = AppScope.of(context).repo;
    final l = await r.employees();
    final c = await r.ensureStoreCode();
    // صاحب المحل بيسجّل كود محله في السحابة، عشان الموظف يلاقيه بالكود.
    final join = JoinService(FirebaseFirestore.instance);
    final uid = FirebaseAuth.instance.currentUser?.uid;
    var reqs = <({String uid, String name})>[];
    if (uid != null) {
      await join.registerShopCode(c);
      // مستندات أكواد الموظفين بتتكتب في متجر صاحب المحل (uid بتاعه).
      await AppScope.of(context).wirePinDocs(uid);
      reqs = await join.pendingRequests(uid);
    }
    if (!mounted) return;
    setState(() {
      list = l;
      code = c;
      requests = reqs;
      loading = false;
    });
  }

  Future<void> _decide(({String uid, String name}) r, bool ok) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final join = JoinService(FirebaseFirestore.instance);
    if (ok) {
      await join.approve(uid, r.uid);
      // بنربط جهاز الموظف بصف موظف بالاسم اللي كتبه وقت الطلب.
      await AppScope.of(context).repo.linkEmployeeToMember(r.uid, r.name);
      // الموظف بيظهر في القايمة بعد أول مزامنة.
      await AppScope.of(context).repo.sync?.sync();
    } else {
      await join.reject(uid, r.uid);
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final active = list.where((e) => e.active).length;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 30),
            children: [
              WHeader(
                title: 'الموظفون',
                subtitle: '${iso('${list.length}')} موظفًا · ${iso('$active')} نشط',
                actions: [
                  WIconBtn('person_add',
                      key: const Key('btn_add_employee'), onPressed: _add)
                ],
              ),
              if (loading)
                const Padding(padding: EdgeInsets.all(30), child: LinearProgressIndicator(minHeight: 2))
              else ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: WCard(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                    child: Column(
                      children: [
                        if (list.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            child: Text('لا موظفين بعد · أضف أول موظف',
                                style: ts(13, 500, p.ink3)),
                          )
                        else
                          for (var i = 0; i < list.length; i++) ...[
                            if (i > 0) const WDivider(),
                            SRow(
                              key: Key('employee_row_$i'),
                              leading: WAvatar(list[i].name),
                              title: list[i].name,
                              subtitle: '${list[i].roleLabel} · ${list[i].canInvoice ? 'يصدر فواتير' : 'بلا إصدار'}',
                              trailing: list[i].role == 'owner'
                                  ? const WPill('المالك', kind: PillKind.acc)
                                  : list[i].active
                                      ? const WPill('نشط', kind: PillKind.ok)
                                      : const WPill('موقوف', kind: PillKind.ne),
                              onTap: () => _edit(list[i]),
                            ),
                          ],
                      ],
                    ),
                  ),
                ),
                if (requests.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: WCard(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 10, bottom: 6),
                            child: Text('طلبات انضمام',
                                style: ts(13, 700, p.ink)),
                          ),
                          for (var i = 0; i < requests.length; i++) ...[
                            if (i > 0) const WDivider(),
                            Row(
                              key: Key('join_req_${requests[i].uid}'),
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(requests[i].name,
                                          style: ts(14.5, 600, p.ink)),
                                      const SizedBox(height: 3),
                                      Text('جهاز جديد عايز ينضم للمحل',
                                          style: ts(12.5, 500, p.ink2)),
                                    ],
                                  ),
                                ),
                                TextButton(
                                  key: Key('join_ok_${requests[i].uid}'),
                                  onPressed: () => _decide(requests[i], true),
                                  child: Text('موافق',
                                      style: ts(12.5, 700, p.acc)),
                                ),
                                TextButton(
                                  key: Key('join_no_${requests[i].uid}'),
                                  onPressed: () => _decide(requests[i], false),
                                  child: Text('رفض',
                                      style: ts(12.5, 700, p.ink2)),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: WCard(
                    child: Row(
                      children: [
                        WIt('person_add', kind: PillKind.acc),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('رمز المحل', style: ts(14.5, 600, p.ink)),
                              const SizedBox(height: 3),
                              Text('يُستخدم لربط الموظفين بالمحل', style: ts(12.5, 500, p.ink2)),
                            ],
                          ),
                        ),
                        Text(code, style: ts(16, 700, p.ink, spacing: 1.5)),
                        const SizedBox(width: 10),
                        // نسخ رمز المحل: صاحب المحل بيبعته للموظف على واتساب.
                        GestureDetector(
                          key: const Key('copy_store_code'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _copyCode(code),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: p.accSoft,
                              borderRadius: BorderRadius.circular(T.rBtnSm),
                            ),
                            child: Center(
                              child: WSym('content_copy', size: 20, color: p.acc),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20),
                  child: WNote(
                    icon: 'shield',
                    text: 'الموظفون وأكوادهم بيتزامنوا مع باقي أجهزة المحل، والموظف يقدر يدخل بكوده من أي تليفون. الصلاحيات المخصّصة لكل موظف بتتحفظ مع بياناته وتوصله مع المزامنة.',
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// نسخ رمز المحل للحافظة مع تأكيد قصير واضح.
  Future<void> _copyCode(String value) async {
    if (value.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: value));
    final m = appMessengerKey.currentState;
    if (m == null) return;
    final p = Pal(Theme.of(m.context).brightness == Brightness.dark);
    m.hideCurrentSnackBar();
    m.showSnackBar(SnackBar(
      duration: const Duration(seconds: 2),
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.ink,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      content: Row(
        children: [
          Icon(Icons.check_circle_rounded, size: 20, color: p.ok),
          const SizedBox(width: 10),
          Expanded(child: Text('تم نسخ رمز المحل', style: ts(13.5, 600, p.bg))),
        ],
      ),
    ));
  }

  Future<void> _add() async {
    final name = TextEditingController();
    String role = 'cashier';
    final p = Pal.of(context);
    final app = AppScope.of(context);
    final ok = await showDialog<bool>(
      useSafeArea: true,
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surf,
        title: Text('موظف جديد', style: ts(17, 700, p.ink)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              style: ts(15, 600, p.ink),
              decoration: const InputDecoration(hintText: 'اسم الموظف'),
            ),
            const SizedBox(height: 12),
            StatefulBuilder(
              builder: (ctx2, setLocal) => Row(
                children: [
                  for (final r in ['cashier', 'manager'])
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: GestureDetector(
                        onTap: () => setLocal(() => role = r),
                        child: Container(
                          height: 32,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: role == r ? p.acc : p.surf2,
                            borderRadius: BorderRadius.circular(T.rPill),
                          ),
                          child: Text(r == 'cashier' ? 'كاشير' : 'مدير',
                              style: ts(12, 600, role == r ? p.accInk : p.ink2)),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إضافة')),
        ],
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;
    await app.repo.saveEmployee(Employee(
      storeId: app.store.id,
      name: name.text.trim(),
      role: role,
      canSeeProfit: role == 'manager',
    ));
    _load();
  }

  /// الكود الجديد المعروض في الشيت — بيظهر مرة واحدة بعد الإنشاء.
  String? _shownCode;

  String _codeLabel(Employee e) => e.hasPin ? '٤ أرقام' : 'من غير كود';

  Future<void> _edit(Employee e) async {
    _shownCode = null;
    final p = Pal.of(context);
    final app = AppScope.of(context);
    final d = Employee(
      id: e.id,
      storeId: e.storeId,
      name: e.name,
      role: e.role,
      active: e.active,
      canInvoice: e.canInvoice,
      canReturn: e.canReturn,
      canSeeProfit: e.canSeeProfit,
      canDiscountOver10: e.canDiscountOver10,
      createdAt: e.createdAt,
    );
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setLocal) => Container(
          // مش بنطلع تحت شريط الحالة: الشيت بيقف عند حد الشاشة العلوي بهامش.
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height -
                  MediaQuery.of(context).padding.top - 24),
          padding: EdgeInsets.fromLTRB(20, 16, 20, 16 + SystemInsets.bottomOf(context)),
          decoration: BoxDecoration(
            color: p.surf,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(T.rSheet)),
          ),
          // الشيت أطول من الشاشة على التليفونات الصغيرة — بيتمرّر بدل ما يطلع برّه.
          child: SingleChildScrollView(
            child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('صلاحيات ${e.name}', style: ts(19, 600, p.ink)),
              const SizedBox(height: 8),
              // كود الدخول: بيتعمل من هنا، وبيتعرض مرة واحدة بس.
              SRow(
                icon: 'key',
                key: const Key('employee_pin_row'),
                title: 'كود الدخول',
                subtitle: _shownCode != null ? '٤ أرقام · يتعرض مرة واحدة' : _codeLabel(e),
                showChevron: false,
                trailing: TextButton(
                  key: const Key('employee_new_pin'),
                  onPressed: () async {
                    final pin = await app.repo.setEmployeePin(e.id);
                    setLocal(() => _shownCode = pin);
                    _load();
                  },
                  child: Text(e.hasPin ? 'كود جديد' : 'اعمل كود جديد',
                      style: ts(12.5, 700, p.acc)),
                ),
              ),
              if (_shownCode != null) ...[
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  decoration: BoxDecoration(
                    color: p.accSoft,
                    borderRadius: BorderRadius.circular(T.rBtnSm),
                  ),
                  child: Column(
                    children: [
                      Text('الكود الجديد', style: ts(11.5, 600, p.ink2)),
                      const SizedBox(height: 4),
                      SelectableText(
                        _shownCode!,
                        key: const Key('employee_pin_code'),
                        style: ts(26, 800, p.acc, spacing: 6),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          TextButton.icon(
                            key: const Key('employee_pin_copy'),
                            onPressed: () async {
                              await Clipboard.setData(ClipboardData(text: _shownCode!));
                              if (mounted) setState(() {});
                            },
                            icon: WSym('content_copy', size: 16, color: p.acc),
                            label: Text('نسخ', style: ts(12.5, 700, p.acc)),
                          ),
                        ],
                      ),
                      Text(
                        'الكود ده هيظهر مرة واحدة بس — انسخه وابعته للموظف. الكود القديم بقى ملغي.',
                        textAlign: TextAlign.center,
                        style: ts(11, 500, p.ink3),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 8),
              _toggle('إصدار الفواتير', d.canInvoice, (v) => setLocal(() => d.canInvoice = v)),
              _toggle('إرجاع فاتورة', d.canReturn, (v) => setLocal(() => d.canReturn = v)),
              _toggle('الاطلاع على الأرباح', d.canSeeProfit, (v) => setLocal(() => d.canSeeProfit = v)),
              _toggle('خصم يتجاوز ١٠٪', d.canDiscountOver10,
                  (v) => setLocal(() => d.canDiscountOver10 = v)),
              _toggle('الحساب نشط', d.active, (v) => setLocal(() => d.active = v)),
              const SizedBox(height: 12),
              WBtn('حفظ', onPressed: () async {
                await app.repo.saveEmployee(d);
                if (ctx.mounted) Navigator.of(ctx).pop();
                _load();
              }),
            ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _toggle(String label, bool value, ValueChanged<bool> onChanged) {
    final p = Pal.of(context);
    return SRow(
      title: label,
      trailing: Switch(value: value, activeThumbColor: p.acc, onChanged: onChanged),
    );
  }
}
