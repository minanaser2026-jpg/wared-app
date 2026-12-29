import 'package:flutter/material.dart';

import '../../../theme/theme.dart';
import '../../../theme/tokens.dart';
import '../../widgets.dart';
import '../audit_screen.dart';
import '../reports_screen.dart';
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
        _ => const ReportsScreen(),
      };

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(bottom: false, child: _body()),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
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

/// الموافقات: لسه مفيش طلبات حقيقية بترد عليها في النسخة دي.
/// الشاشة بتقول الحقيقة بدل ما تعرض أرقام وهمية.
class AdminApprovalsScreen extends StatelessWidget {
  const AdminApprovalsScreen({super.key});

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
            ],
          ),
        ),
        Expanded(
          child: Center(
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
          ),
        ),
      ],
    );
  }
}
