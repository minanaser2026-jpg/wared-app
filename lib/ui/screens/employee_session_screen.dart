import 'dart:async';

import 'package:flutter/material.dart';

import '../../app.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/pin.dart';
import '../../data/repo.dart';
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
  bool loading = true;
  bool busy = false;

  /// القفل بعد خمس محاولات غلط: بنعدّ التنازلي على الشاشة بدل ما نسيب
  /// الموظف يدوس ويستنى من غير ما يعرف فاضل قد إيه.
  int _lockLeft = 0;
  Timer? _lockTimer;

  void _startLockCountdown(int seconds) {
    _lockTimer?.cancel();
    if (seconds <= 0) {
      setState(() => _lockLeft = 0);
      return;
    }
    setState(() => _lockLeft = seconds);
    _lockTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _lockLeft = _lockLeft > 0 ? _lockLeft - 1 : 0);
      if (_lockLeft <= 0) t.cancel();
    });
  }

  String get _lockText {
    final m = _lockLeft ~/ 60;
    final s = _lockLeft % 60;
    return '${iso('$m')}:${s < 10 ? '٠' : ''}${iso('$s')}';
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final app = AppScope.of(context);
    final repo = app.repo;
    // لو الجهاز ده جهاز موظف، بصمة كوده بتتقرا من مستنده في السحابة أول مرة.
    try {
      await app.pullOwnPin();
    } catch (_) {}
    final rows = await repo.employees();
    if (!mounted) return;
    setState(() {
      list = rows.where((e) => e.active).toList();
      loading = false;
    });
  }

  /// الموظف بيدخل بـ٤ أرقام دايماً. لو عنده كود قديم أطول، بنقوله يعمل كود
  /// جديد بدل ما نقفله من غير سبب.
  int get _pinLen => employeePinDigits;

  bool get _oldCodeTooLong => picked != null && picked!.hasPin && picked!.pinLen != employeePinDigits;

  /// زرار «لصق» بيحل محل سطر الملاحظة تحت الخانات — مش فوق الكيبورد.
  bool _pasteOffer = false;
  final GlobalKey<CodeBoxesState> _boxesKey = GlobalKey<CodeBoxesState>();

  /// رسالة اللصق: «تم اللصق» أو إن الحافظة مفيهاش كود. بتختفي لوحدها.
  String? _pasteMsg;
  Timer? _pasteTimer;

  void _showPaste(String msg) {
    _pasteTimer?.cancel();
    setState(() => _pasteMsg = msg);
    _pasteTimer = Timer(const Duration(milliseconds: 2200), () {
      if (mounted) setState(() => _pasteMsg = null);
    });
  }

  @override
  void dispose() {
    _pasteTimer?.cancel();
    _lockTimer?.cancel();
    super.dispose();
  }

  Future<void> _press(String d) async {
    if (busy || picked == null || _oldCodeTooLong || _lockLeft > 0) return;
    if (d == 'del') {
      if (digits.isNotEmpty) setState(() => digits = digits.substring(0, digits.length - 1));
      return;
    }
    if (digits.length >= _pinLen) return;
    final next = digits + d;
    setState(() {
      digits = next;
      error = null;
    });
    if (next.length == _pinLen) await _submit(next);
  }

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
    if (res == PinCheck.locked || res == PinCheck.lockedNow) {
      _startLockCountdown(await repo.employeeLockSeconds(picked!.id));
    }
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
    final shopName = AppScope.of(context).store.name.trim();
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
        const SizedBox(height: 22),
        if (shopName.isNotEmpty) ...[
          Text(shopName, style: ts(13, 600, p.ink3)),
          const SizedBox(height: 14),
        ],
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: CodeBoxes(
            key: _boxesKey,
            onPasteRequested: () => setState(() => _pasteOffer = true),
            length: _pinLen,
            value: digits,
            hasError: error != null,
            onFeedback: _showPaste,
            onPasted: (v) {
              setState(() {
                digits = v;
                error = null;
              });
              if (v.length == _pinLen) _submit(v);
            },
          ),
        ),
        if (_pasteMsg != null && error == null) ...[
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 30),
            child: Text(_pasteMsg!, textAlign: TextAlign.center, style: ts(12.5, 600, p.acc)),
          ),
        ],
        if (_oldCodeTooLong) ...[
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 26),
            child: Text(
              'كودك الحالي أطول من ٤ أرقام. اطلب من صاحب المحل يعمل لك كود جديد من ٤ أرقام.',
              textAlign: TextAlign.center,
              style: ts(12.5, 600, p.bad),
            ),
          ),
        ],
        if (error != null) ...[
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 30),
            child: Column(
              children: [
                Text(error!,
                    key: const Key('employee_pin_error'),
                    textAlign: TextAlign.center,
                    style: ts(12.5, 600, p.bad)),
                if (_lockLeft > 0) ...[
                  const SizedBox(height: 6),
                  Text('جرّب تاني بعد $_lockText',
                      key: const Key('employee_pin_countdown'),
                      textAlign: TextAlign.center,
                      style: ts(13.5, 700, p.ink)),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        if (_pasteOffer)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Center(
              child: GestureDetector(
                key: const Key('employee_paste_action'),
                behavior: HitTestBehavior.opaque,
                onTap: () async {
                  setState(() => _pasteOffer = false);
                  await _boxesKey.currentState?.pasteFromClipboard();
                },
                child: Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: p.accSoft,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      WSym('content_paste', size: 16, color: p.acc),
                      const SizedBox(width: 6),
                      Text('لصق', style: ts(13, 700, p.acc)),
                    ],
                  ),
                ),
              ),
            ),
          )
        else
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              WSym('info', size: 16, color: p.ink3),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  'الكود بيخصّك انت بس. لو نسيتَه، صاحب المحل يعمل لك كود جديد من الإدارة.',
                  style: ts(11.5, 500, p.ink3),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(child: _Pad(onTap: _press)),
      ],
    );
  }
}

class _Pad extends StatelessWidget {
  const _Pad({required this.onTap});
  final void Function(String) onTap;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    const rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['', '0', 'del'],
    ];
    // الكيبورد نفسه من الشمال لليمين: ١ ٢ ٣ — زي أي كيبورد أرقام.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  for (final k in r)
                    Expanded(
                      child: k.isEmpty
                          ? const SizedBox(height: 58)
                          : Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 7),
                              child: Material(
                                color: p.surf,
                                borderRadius: BorderRadius.circular(T.rBtn),
                                child: InkWell(
                                  key: Key('pad_$k'),
                                  borderRadius: BorderRadius.circular(T.rBtn),
                                  onTap: () => onTap(k),
                                  child: Container(
                                    height: 58,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(T.rBtn),
                                      border: Border.all(color: T.hair(p.brightness)),
                                    ),
                                    child: Center(
                                      child: k == 'del'
                                          ? WSym('backspace', size: 21, color: p.ink2)
                                          : Text(k, style: ts(21, 700, p.ink)),
                                    ),
                                  ),
                                ),
                              ),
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
