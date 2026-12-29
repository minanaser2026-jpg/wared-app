import 'package:flutter/material.dart';

import '../../../app.dart';
import '../../../theme/theme.dart';
import '../../../theme/tokens.dart';
import '../../widgets.dart';

/// الأجهزة المعتمدة: كل جهاز دخل على المحل، ومين مسموح له، وإمكانية السحب.
class AdminDevicesScreen extends StatefulWidget {
  const AdminDevicesScreen({super.key});

  @override
  State<AdminDevicesScreen> createState() => _AdminDevicesScreenState();
}

class _AdminDevicesScreenState extends State<AdminDevicesScreen> {
  List<Map<String, Object?>> rows = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = AppScope.of(context).repo;
    final list = await repo.devices();
    if (!mounted) return;
    setState(() {
      rows = list;
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Row(
                children: [
                  WIconBtn('arrow_forward', onPressed: () => Navigator.of(context).maybePop()),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('الأجهزة المعتمدة', style: ts(18, 800, p.ink)),
                        const SizedBox(height: 2),
                        Text('كل جهاز بيدخل على المحل لازم يكون معتمد',
                            style: ts(12, 500, p.ink2)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: loading
                  ? const Center(child: CircularProgressIndicator())
                  : rows.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 36),
                            child: Text(
                              'مفيش أجهزة مسجّلة لسه. أول جهاز يدخل المحل هيظهر هنا.',
                              textAlign: TextAlign.center,
                              style: ts(13, 500, p.ink2),
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                          itemCount: rows.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (context, i) {
                            final r = rows[i];
                            final uid = (r['uid'] ?? '') as String;
                            final name = ((r['name'] ?? '') as String).trim();
                            final approved = ((r['approved'] ?? 0) as int) == 1;
                            final lastSeen = (r['last_seen_at'] ?? '') as String;
                            return WCard(
                              padding: const EdgeInsets.all(13),
                              child: Row(
                                children: [
                                  WIt(approved ? 'smartphone' : 'phonelink_erase',
                                      kind: approved ? PillKind.ok : PillKind.ne),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          name.isEmpty ? 'جهاز' : name,
                                          style: ts(13.5, 700, p.ink),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          lastSeen.isEmpty
                                              ? (approved ? 'معتمد' : 'بانتظار الاعتماد')
                                              : 'آخر ظهور ${_short(lastSeen)}',
                                          style: ts(11.5, 500, p.ink2),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (approved)
                                    TextButton(
                                      onPressed: () => _revoke(uid),
                                      child: Text('سحب',
                                          style: ts(12.5, 700, p.bad)),
                                    )
                                  else
                                    TextButton(
                                      onPressed: () => _approve(uid),
                                      child: Text('اعتماد',
                                          style: ts(12.5, 700, p.acc)),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  static String _short(String iso) {
    final d = DateTime.tryParse(iso);
    if (d == null) return iso;
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final m = d.minute.toString().padLeft(2, '0');
    return '$h:$m ${d.hour < 12 ? 'ص' : 'م'}';
  }

  Future<void> _approve(String uid) async {
    await AppScope.of(context).repo.approveDevice(uid);
    await _load();
  }

  Future<void> _revoke(String uid) async {
    await AppScope.of(context).repo.revokeDevice(uid);
    await _load();
  }
}
