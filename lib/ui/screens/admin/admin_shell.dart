import 'package:flutter/material.dart';

import '../../../app.dart';
import '../../../data/models.dart';
import '../../../services/system_insets.dart';
import '../../../theme/theme.dart';
import '../../../theme/tokens.dart';
import '../../widgets.dart';
import '../audit_screen.dart';
import 'admin_reports_screen.dart';
import 'admin_employees_screen.dart';
import 'admin_overview_screen.dart';

/// منطقة الإدارة: أربع تابات زي التصميم المعتمد.
class AdminShellScreen extends StatefulWidget {
  const AdminShellScreen({super.key});

  @override
  State<AdminShellScreen> createState() => _AdminShellScreenState();
}

class _AdminShellScreenState extends State<AdminShellScreen> {
  int tab = 0;

  static const _items = [
    ('dashboard', 'نظرة عامة'),
    ('groups', 'الموظفون'),
    ('fact_check', 'الموافقات'),
    ('monitoring', 'التقارير'),
  ];

  Widget _body() => switch (tab) {
        0 => const AdminOverviewScreen(),
        1 => const AdminEmployeesScreen(),
        2 => const AdminApprovalsScreen(),
        _ => const AdminReportsScreen(),
      };

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(bottom: false, child: _body()),
      bottomNavigationBar: Padding(
        // نفس حساب شريط التنقل الرئيسي: هامش النظام الحقيقي + 10، وإلا الشريط
        // بيتداخل مع أزرار التنقل في أندرويد.
        padding: EdgeInsets.fromLTRB(
            14, 0, 14, SystemInsets.bottomOf(context) + 10),
        child: Container(
          height: 72,
          decoration: BoxDecoration(
            color: p.surf,
            borderRadius: BorderRadius.circular(T.rNav),
            border: Border.all(color: T.hair(p.brightness)),
            boxShadow: T.sh(p.brightness),
          ),
          child: Row(
            children: [
              for (var i = 0; i < _items.length; i++)
                Expanded(
                  child: GestureDetector(
                    key: Key('admin_tab_$i'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => tab = i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        WSym(
                          _items[i].$1,
                          size: 24,
                          color: tab == i ? p.acc : p.ink3,
                          fill: tab == i ? 1 : 0,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _items[i].$2,
                          style: ts(10.5, tab == i ? 700 : 500, tab == i ? p.acc : p.ink3),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// الموافقات: طلبات حقيقية من شاشة البيع (خصم فوق الحد أو إرجاع فاتورة).
class AdminApprovalsScreen extends StatefulWidget {
  const AdminApprovalsScreen({super.key});

  @override
  State<AdminApprovalsScreen> createState() => _AdminApprovalsScreenState();
}

class _AdminApprovalsScreenState extends State<AdminApprovalsScreen> {
  List<ApprovalRequest> list = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rows = await AppScope.of(context).repo.pendingApprovals();
    if (!mounted) return;
    setState(() {
      list = rows;
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
          child: Row(
            children: [
              Text('الموافقات', style: ts(22, 800, p.ink)),
              const Spacer(),
              if (list.isNotEmpty)
                WPill('${list.length} معلّقة', kind: PillKind.warn),
            ],
          ),
        ),
        Expanded(
          child: loading
              ? const Center(child: CircularProgressIndicator())
              : list.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 40),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            WIt('fact_check', kind: PillKind.ne, size: 56),
                            const SizedBox(height: 14),
                            Text('لا توجد طلبات موافقة الآن',
                                style: ts(15, 700, p.ink), textAlign: TextAlign.center),
                            const SizedBox(height: 6),
                            Text(
                              'لما موظف يطلب خصمًا فوق الحد أو إرجاع فاتورة، الطلب هيظهر هنا '
                              'ويتقفل لحد ما توافق أو ترفض.',
                              style: ts(12.5, 500, p.ink2),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
                      itemCount: list.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, i) {
                        final r = list[i];
                        return WCard(
                          padding: const EdgeInsets.all(13),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  WIt(r.kind == 'return' ? 'assignment_return' : 'percent',
                                      kind: PillKind.warn),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(r.kindLabel, style: ts(13.5, 700, p.ink)),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${r.employeeName.isEmpty ? 'موظف' : r.employeeName}'
                                          '${r.ref.isEmpty ? '' : ' · ${r.ref}'}',
                                          style: ts(11.5, 500, p.ink2),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Money(r.amount, size: 15, weight: 800, color: p.ink),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: WBtn('موافقة',
                                        height: 40,
                                        onPressed: () => _decide(r.id, true)),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: WBtn('رفض',
                                        height: 40,
                                        primary: false,
                                        onPressed: () => _decide(r.id, false)),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }

  Future<void> _decide(int id, bool approve) async {
    await AppScope.of(context).repo.decideApproval(id, approve);
    await _load();
  }
}
