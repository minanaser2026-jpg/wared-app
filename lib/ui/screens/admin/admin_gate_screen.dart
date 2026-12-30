import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app.dart';
import '../../../data/models.dart';
import '../../../data/pin.dart';
import '../../../theme/theme.dart';
import '../../../theme/tokens.dart';
import '../../widgets.dart';
import '../../code_boxes.dart';
import 'admin_shell.dart';

/// بوابة لوحة الإدارة: كود صاحب المحل بس هو اللي بيفتحها.
/// الكود ده ما بيغيّرش وضع البيع — الموظفون بيدخلوا بكوداتهم من شاشة البيع.
class AdminGateScreen extends StatefulWidget {
  const AdminGateScreen({super.key});

  @override
  State<AdminGateScreen> createState() => _AdminGateScreenState();
}

class _AdminGateScreenState extends State<AdminGateScreen> {
  static const int _len = 6;
  String _digits = '';
  String? _error;
  bool _busy = false;

  /// زرار «لصق» بيظهر في سطر «٦ أرقام» نفسه — مش فوق الكيبورد.
  bool _pasteOffer = false;
  final GlobalKey<CodeBoxesState> _boxesKey = GlobalKey<CodeBoxesState>();

  /// رسالة اللصق تحت الخانات، بتختفي لوحدها.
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
    super.dispose();
  }

  Future<void> _press(String d) async {
    if (_busy) return;
    if (d == 'del') {
      if (_digits.isNotEmpty) setState(() => _digits = _digits.substring(0, _digits.length - 1));
      return;
    }
    if (_digits.length >= _len) return;
    final next = _digits + d;
    setState(() {
      _digits = next;
      _error = null;
    });
    if (next.length == _len) await _submit(next);
  }

  Future<void> _submit(String pin) async {
    setState(() => _busy = true);
    final state = AppScope.of(context);
    final repo = state.repo;
    PinCheck res;
    if (!await repo.hasOwnerPin) {
      // أول مرة: بنسجّل الكود اللي كتبه صاحب المحل.
      await repo.setOwnerPinValue(pin);
      res = PinCheck.ok;
    } else {
      res = await repo.verifyOwnerPin(pin);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (res == PinCheck.ok) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const AdminShellScreen()),
      );
      return;
    }
    setState(() {
      _digits = '';
      _error = res.message;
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
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: WIconBtn('arrow_forward', onPressed: () => Navigator.of(context).maybePop()),
              ),
            ),
            const SizedBox(height: 4),
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: p.accSoft,
                borderRadius: BorderRadius.circular(T.rBtn),
              ),
              child: Center(child: WSym('shield_person', size: 30, color: p.acc)),
            ),
            const SizedBox(height: 10),
            Text('لوحة الإدارة', style: ts(24, 800, p.ink)),
            const SizedBox(height: 6),
            Text('اكتب كود صاحب المحل للدخول', style: ts(13.5, 500, p.ink2)),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: CodeBoxes(
                key: _boxesKey,
                onPasteRequested: () => setState(() => _pasteOffer = true),
                length: _len,
                value: _digits,
                hasError: _error != null,
                onFeedback: _showPaste,
                onPasted: (v) {
                  setState(() {
                    _digits = v;
                    _error = null;
                  });
                  if (v.length == _len) _submit(v);
                },
              ),
            ),
            const SizedBox(height: 8),
            if (_pasteOffer)
              _PasteChip(onTap: () async {
                setState(() => _pasteOffer = false);
                await _boxesKey.currentState?.pasteFromClipboard();
              })
            else
              Text(_pasteMsg ?? '٦ أرقام',
                  style: ts(12, 500, _pasteMsg != null ? p.acc : p.ink3)),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: ts(12.5, 600, p.bad),
                ),
              ),
            ],
            const SizedBox(height: 6),
            Expanded(child: _Keypad(onTap: _press)),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: Row(
                children: [
                  WSym('info', size: 18, color: p.ink3),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'هذا الكود يفتح لوحة الإدارة فقط، ولا يغيّر وضع البيع. '
                      'الموظفون يدخلون بكوداتهم من شاشة البيع.',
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

class _Keypad extends StatelessWidget {
  const _Keypad({required this.onTap});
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
    return LayoutBuilder(builder: (context, box) {
      final keyH = ((box.maxHeight - 4 * 12) / 4).clamp(34.0, 56.0);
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
                            ? SizedBox(height: keyH)
                            : Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 7),
                                child: Material(
                                  color: p.surf,
                                  borderRadius: BorderRadius.circular(T.rBtn),
                                  child: InkWell(
                                    key: Key('gate_$k'),
                                    borderRadius: BorderRadius.circular(T.rBtn),
                                    onTap: () => onTap(k),
                                    child: Container(
                                      height: keyH,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(T.rBtn),
                                        border: Border.all(color: T.hair(p.brightness)),
                                      ),
                                      child: Center(
                                        child: k == 'del'
                                            ? WSym('backspace', size: 22, color: p.ink2)
                                            : Text(k, style: ts(22, 700, p.ink)),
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
    });
  }
}

/// زرار «لصق» المضغوط: سطر واحد في نفس مكان الكلام اللي تحته، فمابيغطيش
/// أي زرار ولا جملة.
class _PasteChip extends StatelessWidget {
  const _PasteChip({required this.onTap});
  final Future<void> Function() onTap;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return GestureDetector(
      key: const Key('gate_paste_action'),
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: p.accSoft,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            WSym('content_paste', size: 15, color: p.acc),
            const SizedBox(width: 6),
            Text('لصق', style: ts(12.5, 700, p.acc)),
          ],
        ),
      ),
    );
  }
}
