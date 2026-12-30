import 'package:flutter/material.dart';

import '../../../app.dart';
import '../../../core/format.dart';
import '../../../data/models.dart';
import '../../../data/repo.dart';
import '../../../theme/theme.dart';
import '../../../theme/tokens.dart';
import '../../widgets.dart';
import '../employees_screen.dart';
import 'admin_permissions_screen.dart';

/// الموظفون في منطقة الإدارة: قائمة بكل الفريق مع الحالة، وفتح ملف الموظف.
class AdminEmployeesScreen extends StatefulWidget {
  const AdminEmployeesScreen({super.key});

  @override
  State<AdminEmployeesScreen> createState() => _AdminEmployeesScreenState();
}

class _AdminEmployeesScreenState extends State<AdminEmployeesScreen> {
  List<Employee> list = [];
  int filter = 0; // 0 الكل · 1 نشط · 2 موقوف
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = AppScope.of(context).repo;
    final rows = await repo.employees();
    if (!mounted) return;
    setState(() {
      list = rows;
      loading = false;
    });
  }

  List<Employee> get _shown => switch (filter) {
        1 => list.where((e) => e.active).toList(),
        2 => list.where((e) => !e.active).toList(),
        _ => list,
      };

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final shown = _shown;
    final activeCount = list.where((e) => e.active).length;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('الموظفون', style: ts(22, 800, p.ink)),
                    const SizedBox(height: 3),
                    Text('${iso('${list.length}')} موظفين · ${iso('$activeCount')} نشطين',
                        style: ts(12.5, 500, p.ink2)),
                  ],
                ),
              ),
              WIconBtn('person_add', onPressed: _addEmployee),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: p.surf2,
              borderRadius: BorderRadius.circular(T.rPill),
              border: Border.all(color: T.hair(p.brightness)),
            ),
            child: Row(
              children: [
                for (var i = 0; i < 3; i++)
                  Expanded(
                    child: GestureDetector(
                      key: Key('emp_filter_$i'),
                      onTap: () => setState(() => filter = i),
                      child: Container(
                        height: 36,
                        decoration: BoxDecoration(
                          color: filter == i ? p.surf : Colors.transparent,
                          borderRadius: BorderRadius.circular(T.rPill),
                          boxShadow: filter == i ? T.sh2(p.brightness) : null,
                        ),
                        child: Center(
                          child: Text(
                            ['الكل', 'نشط', 'موقوف'][i],
                            style: ts(12.5, filter == i ? 700 : 500,
                                filter == i ? p.ink : p.ink2),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: loading
              ? const Center(child: CircularProgressIndicator())
              : shown.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 36),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            WIt('group_add', kind: PillKind.ne, size: 56),
                            const SizedBox(height: 14),
                            Text(
                              list.isEmpty
                                  ? 'مفيش موظفين لسه'
                                  : 'مفيش موظفين في القسم ده',
                              style: ts(15, 700, p.ink),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'ضيف أول موظف وحدّد له كود دخول وصلاحياته.',
                              style: ts(12.5, 500, p.ink2),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 16),
                            WBtn('إضافة موظف', icon: 'person_add', onPressed: _addEmployee),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                      itemCount: shown.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, i) {
                        final e = shown[i];
                        return WCard(
                          onTap: () => _open(e),
                          padding: const EdgeInsets.all(13),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: p.accSoft,
                                  borderRadius: BorderRadius.circular(T.rIt),
                                ),
                                child: Center(
                                  child: Text(
                                    e.name.isEmpty ? '؟' : e.name.substring(0, 1),
                                    style: ts(18, 700, p.acc),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(e.name,
                                        style: ts(14.5, 700, p.ink),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis),
                                    const SizedBox(height: 3),
                                    Text(
                                      e.hasPin && e.pinLen != employeePinDigits
                                          ? '${e.roleLabel} · كوده القديم ${e.pinLen} أرقام — محتاج كود جديد ٤ أرقام'
                                          : '${e.roleLabel} · ${e.hasPin ? 'له كود دخول' : 'من غير كود'}',
                                      style: ts(11.5, 500, p.ink2),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              WPill(
                                e.active ? 'نشط' : 'موقوف',
                                kind: e.active ? PillKind.ok : PillKind.ne,
                              ),
                            ],
                          ),
                        );
                      },
                    ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
          child: Row(
            children: [
              WSym('info', size: 17, color: p.ink3),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'الموظف الموقوف ما يقدرش يدخل بكوده، ولو كان داخل جلسته تتقفل.',
                  style: ts(11.5, 500, p.ink3),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // فتح ملف الموظف بيوري صلاحياته بالتصميم المعتمد.
  Future<void> _open(Employee e) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => AdminPermissionsScreen(employee: e),
    ));
    await _load();
  }

  Future<void> _addEmployee() => _edit();

  Future<void> _edit() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => const EmployeesScreen(),
    ));
    await _load();
  }
}
