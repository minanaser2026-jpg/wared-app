import 'package:flutter/material.dart';

import '../../../app.dart';
import '../../../core/format.dart';
import '../../../data/models.dart';
import '../../../data/permissions.dart';
import '../../../theme/theme.dart';
import '../../../theme/tokens.dart';
import '../../widgets.dart';

/// صلاحيات الموظف: كل صلاحية بمفتاحها، والممنوع بيبان مقفول بلون هادي.
class AdminPermissionsScreen extends StatefulWidget {
  const AdminPermissionsScreen({super.key, required this.employee});

  final Employee employee;

  @override
  State<AdminPermissionsScreen> createState() => _AdminPermissionsScreenState();
}

class _AdminPermissionsScreenState extends State<AdminPermissionsScreen> {
  Set<String> granted = {};
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = AppScope.of(context).repo;
    final set = await repo.permissionsOf(widget.employee.id);
    if (!mounted) return;
    setState(() {
      granted = set;
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final e = widget.employee;
    final count = granted.length;
    final total = Perm.all.length;
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: Row(
                children: [
                  WIconBtn('arrow_forward', onPressed: () => Navigator.of(context).maybePop()),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('صلاحيات ${e.name}', style: ts(18, 800, p.ink)),
                        const SizedBox(height: 2),
                        Text(
                          loading ? '…' : '${iso('$count')} من ${iso('$total')} صلاحية',
                          style: ts(12, 500, p.ink2),
                        ),
                      ],
                    ),
                  ),
                  WPill(e.roleLabel, kind: PillKind.acc),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                      itemCount: Perm.all.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, i) {
                        final perm = Perm.all[i];
                        final on = granted.contains(perm.$1);
                        final sensitive = Perm.sensitive.contains(perm.$1);
                        return WCard(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: on ? p.accSoft : p.surf2,
                                  borderRadius: BorderRadius.circular(T.rIt),
                                ),
                                child: Center(
                                  child: WSym(
                                    on ? 'check' : 'lock',
                                    size: 20,
                                    color: on ? p.acc : p.ink3,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(perm.$2,
                                              style: ts(13.5, 700, p.ink),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis),
                                        ),
                                        if (sensitive) ...[
                                          const SizedBox(width: 6),
                                          WPill('حساسة', kind: PillKind.warn),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(perm.$3,
                                        style: ts(11.5, 500, p.ink2),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
              child: Row(
                children: [
                  WSym('info', size: 17, color: p.ink3),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'الصلاحيات بتتحدد من الدور. غيّر الدور من شاشة الموظفين عشان تفتح أو تقفل صلاحية.',
                      style: ts(11.5, 500, p.ink3),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
