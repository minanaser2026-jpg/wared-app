import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app.dart';
import '../../data/models.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';

/// دخول الموظف من جهاز صاحب المحل: يختار اسمه ويكتب كوده (٤ أرقام)،
/// وبعد كده التطبيق بيشتغل بصلاحياته هو.
class StaffLoginScreen extends StatefulWidget {
  const StaffLoginScreen({super.key});

  @override
  State<StaffLoginScreen> createState() => _StaffLoginScreenState();
}

class _StaffLoginScreenState extends State<StaffLoginScreen> {
  List<Employee> list = [];
  Employee? picked;
  String digits = '';
  String? error;
  bool loading = true;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final app = AppScope.of(context);
    final all = await app.repo.employees();
    if (!mounted) return;
    setState(() {
      list = all.where((e) => e.active && e.hasPin).toList();
      loading = false;
    });
  }

  Future<void> _press(String d) async {
    if (busy || picked == null) return;
    setState(() {
      digits += d;
      error = null;
    });
    if (digits.length < 4) return;
    setState(() => busy = true);
    final app = AppScope.of(context);
    final found = await app.repo.employeeByPin(digits);
    if (!mounted) return;
    if (found == null || found.id != picked!.id) {
      setState(() {
        busy = false;
        digits = '';
        error = 'الكود مش صح. جرّب تاني.';
      });
      return;
    }
    app.signInStaff(found);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  void _back() {
    if (digits.isEmpty) {
      setState(() => picked = null);
    } else {
      setState(() => digits = digits.substring(0, digits.length - 1));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Column(
          children: [
            WHeader(
              title: picked == null ? 'مين اللي بيشتغل؟' : picked!.name,
              subtitle: picked == null
                  ? 'اختار اسمك واكتب الكود بتاعك'
                  : 'اكتب الكود بتاعك (٤ أرقام)',
              actions: [
                if (picked != null)
                  WIconBtn('arrow_back', onPressed: () => setState(() {
                        picked = null;
                        digits = '';
                        error = null;
                      })),
              ],
            ),
            Expanded(
              child: loading
                  ? const Center(child: CircularProgressIndicator())
                  : picked == null
                      ? _people(p)
                      : _pad(p),
            ),
          ],
        ),
      ),
    );
  }

  Widget _people(Pal p) {
    if (list.isEmpty) {
      return WEmpty(
        icon: 'groups',
        title: 'مفيش موظفين لسه',
        body: 'صاحب المحل يضيف الموظفين وأكوادهم من الإعدادات ← الموظفون والصلاحيات',
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 30),
      children: [
        WCard(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          child: Column(
            children: [
              for (var i = 0; i < list.length; i++) ...[
                if (i > 0) const WDivider(),
                SRow(
                  key: Key('staff_pick_${list[i].id}'),
                  leading: WAvatar(list[i].name),
                  title: list[i].name,
                  subtitle: list[i].roleLabel,
                  showChevron: true,
                  onTap: () => setState(() {
                    picked = list[i];
                    digits = '';
                    error = null;
                  }),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _pad(Pal p) {
    const keys = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['', '0', 'back'],
    ];
    return Column(
      children: [
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < 4; i++) ...[
              Container(
                width: 16,
                height: 16,
                margin: const EdgeInsets.symmetric(horizontal: 9),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < digits.length ? p.acc : Colors.transparent,
                  border: Border.all(
                      color: i < digits.length ? p.acc : p.line2, width: 1.6),
                ),
              ),
            ],
          ],
        ),
        if (error != null) ...[
          const SizedBox(height: 12),
          Text(error!, style: ts(13, 600, p.bad)),
        ],
        const SizedBox(height: 16),
        Expanded(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final row in keys)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final k in row)
                        Padding(
                          padding: const EdgeInsets.all(6),
                          child: SizedBox(
                            width: 84,
                            height: 62,
                            child: k.isEmpty
                                ? const SizedBox.shrink()
                                : k == 'back'
                                    ? WSquareBtn('backspace',
                                        size: 62, onPressed: _back)
                                    : GestureDetector(
                                        key: Key('pin_$k'),
                                        onTap: () => _press(k),
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: p.surf,
                                            borderRadius: BorderRadius.circular(18),
                                            border: Border.all(
                                                color: T.hair(p.brightness)),
                                          ),
                                          alignment: Alignment.center,
                                          child: Text(k,
                                              style: ts(22, 700, p.ink),
                                              textDirection: TextDirection.ltr),
                                        ),
                                      ),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: WNote(
            icon: 'shield',
            text: 'الكود بيدخل الموظف بصلاحياته هو. صاحب المحل بيرجع لوضعه بكوده من الإعدادات.',
          ),
        ),
      ],
    );
  }
}
