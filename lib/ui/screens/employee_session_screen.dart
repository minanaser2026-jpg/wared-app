import 'package:flutter/material.dart';

import '../../app.dart';
import '../../data/models.dart';
import '../../data/pin.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';
import '../code_boxes.dart';

/// جلسة الموظف: يختار اسمه ويكتب كوده، والبيع بعد كده بيتسجل باسمه.
/// صاحب المحل نفسه مش محتاج جلسة — بيبيع عادي من غير كود.
class EmployeeSessionScreen extends StatefulWidget {
  const EmployeeSessionScreen({super.key});

  @override
  State<EmployeeSessionScreen> createState() => _EmployeeSessionScreenState();
}

class _EmployeeSessionScreenState extends State<EmployeeSessionScreen> {
  List<Employee> list = [];
  Employee? picked;
  String digits = '';
  String? error;
  final GlobalKey<CodeBoxesState> _codeKey = GlobalKey<CodeBoxesState>();
  bool loading = true;
  bool busy = false;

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
      list = rows.where((e) => e.active).toList();
      loading = false;
    });
  }

  int get _pinLen => picked?.pinLen ?? 4;

  Future<void> _submit(String pin) async {
    final repo = AppScope.of(context).repo;
    setState(() => busy = true);
    final res = await repo.verifyEmployeePin(picked!.id, pin);
    if (!mounted) return;
    if (res == PinCheck.ok) {
      repo.currentEmployeeId = picked!.id;
      repo.currentEmployeeName = picked!.name;
      final dev = repo.currentDeviceId;
      if (dev.isNotEmpty) await repo.touchDevice(dev);
      if (!mounted) return;
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      busy = false;
      digits = '';
      error = res.message;
    });
    _codeKey.currentState?.clear();
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: picked == null ? _pickList(p) : _pinPad(p),
      ),
    );
  }

  Widget _pickList(Pal p) {
    return Column(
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
                    Text('مين بيبيع؟', style: ts(19, 800, p.ink)),
                    const SizedBox(height: 2),
                    Text('اختار اسمك واكتب كودك', style: ts(12, 500, p.ink2)),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: loading
              ? const Center(child: CircularProgressIndicator())
              : list.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 34),
                        child: Text(
                          'مفيش موظفين مضافين. صاحب المحل يضيفهم من الإدارة ← الموظفون.',
                          textAlign: TextAlign.center,
                          style: ts(13, 500, p.ink2),
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                      itemCount: list.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, i) {
                        final e = list[i];
                        return WCard(
                          onTap: () => setState(() {
                            picked = e;
                            digits = '';
                            error = null;
                          }),
                          padding: const EdgeInsets.all(13),
                          child: Row(
                            children: [
                              WIt('person', kind: PillKind.acc),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(e.name, style: ts(14.5, 700, p.ink)),
                                    const SizedBox(height: 2),
                                    Text(e.roleLabel, style: ts(11.5, 500, p.ink2)),
                                  ],
                                ),
                              ),
                              WSym('chevron_left', size: 20, color: p.ink3),
                            ],
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }

  Widget _pinPad(Pal p) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Row(
            children: [
              WIconBtn('arrow_forward',
                  onPressed: () => setState(() {
                        picked = null;
                        digits = '';
                        error = null;
                      })),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(picked!.name, style: ts(19, 800, p.ink)),
                    const SizedBox(height: 2),
                    Text('اكتب كود الدخول', style: ts(12, 500, p.ink2)),
                  ],
                ),
              ),
            ],
          ),
        ),
        // نفس ترتيب الشاشة المرجعية: عنوان، مسافة، خانة الكود، والنص التوضيحي
        // تحتها مباشرة — عشان الخانات تبقى مثبتة بين نص فوقها ونص تحتها.
        const SizedBox(height: 54),
        // خانات الكود: اضغط عليها يفتح كيبورد الموبايل، ولو لصقت كود كامل
        // بيتوزّع على الخانات بالترتيب.
        CodeBoxes(
          key: _codeKey,
          length: _pinLen,
          hasError: error != null,
          onChanged: (v) => setState(() {
            digits = v;
            if (error != null) error = null;
          }),
          onCompleted: _submit,
        ),
        if (error != null) ...[
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 30),
            child: Text(error!, textAlign: TextAlign.center, style: ts(12.5, 600, p.bad)),
          ),
        ],
        const SizedBox(height: 18),
        // النص التوضيحي تحت الخانات مباشرة، زي السطر المساند في الشاشة المرجعية.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(
            children: [
              WSym('info', size: 16, color: p.ink3),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'الكود بيخصّك انت بس. لو نسيتَه، صاحب المحل يعمل لك كود جديد من الإدارة.',
                  style: ts(11.5, 500, p.ink3),
                ),
              ),
            ],
          ),
        ),
        const Spacer(),
      ],
    );
  }
}
