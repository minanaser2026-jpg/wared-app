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
  final GlobalKey<CodeBoxesState> _codeKey = GlobalKey<CodeBoxesState>();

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
    _codeKey.currentState?.clear();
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
            const SizedBox(height: 8),
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: p.accSoft,
                borderRadius: BorderRadius.circular(T.rBtn),
              ),
              child: Center(child: WSym('shield_person', size: 30, color: p.acc)),
            ),
            const SizedBox(height: 16),
            Text('لوحة الإدارة', style: ts(24, 800, p.ink)),
            const SizedBox(height: 6),
            Text('اكتب كود صاحب المحل للدخول', style: ts(13.5, 500, p.ink2)),
            const SizedBox(height: 22),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: CodeBoxes(
                key: _codeKey,
                length: _len,
                hasError: _error != null,
                onChanged: (v) => setState(() {
                  _digits = v;
                  if (_error != null) _error = null;
                }),
                onCompleted: _submit,
              ),
            ),
            const SizedBox(height: 14),
            Text('٦ أرقام', style: ts(12, 500, p.ink3)),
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
            const Spacer(),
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
