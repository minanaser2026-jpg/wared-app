import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../app.dart';
import '../../sync/join_service.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';

/// «عندي محل»: بيدخل كود المحل، بيبعت طلب انضمام، وبعدين يستنى موافقة
/// صاحب المحل. بعد الموافقة بيكمل لشاشة كود الموظف.
class JoinShopScreen extends StatefulWidget {
  const JoinShopScreen({super.key});
  @override
  State<JoinShopScreen> createState() => _JoinShopScreenState();
}

enum _Step { code, waiting, rejected, noShop, offline }

class _JoinShopScreenState extends State<JoinShopScreen> {
  final _code = TextEditingController();
  final _name = TextEditingController();
  _Step _step = _Step.code;
  String? _storeId;
  Timer? _poll;
  bool _busy = false;

  @override
  void dispose() {
    _poll?.cancel();
    _code.dispose();
    _name.dispose();
    super.dispose();
  }

  JoinService? _service() {
    try {
      return JoinService(FirebaseFirestore.instance);
    } catch (_) {
      return null;
    }
  }

  Future<void> _submit() async {
    final svc = _service();
    if (svc == null) {
      setState(() => _step = _Step.offline);
      return;
    }
    final code = _code.text.replaceAll(RegExp('[^0-9]'), '');
    if (code.length != 6) {
      setState(() => _step = _Step.noShop);
      return;
    }
    setState(() => _busy = true);
    final storeId = await svc.findShop(code);
    if (!mounted) return;
    if (storeId == null) {
      setState(() {
        _busy = false;
        _step = _Step.noShop;
      });
      return;
    }
    final ok = await svc.requestJoin(storeId, code, name: _name.text.trim());
    if (!mounted) return;
    setState(() {
      _busy = false;
      _storeId = storeId;
      _step = ok ? _Step.waiting : _Step.offline;
    });
    if (ok) _startPolling();
  }

  void _startPolling() {
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 5), (t) async {
      final svc = _service();
      if (svc == null || _storeId == null) return;
      final state = await svc.myRequestState(_storeId!);
      if (!mounted) return;
      if (state == 'approved') {
        t.cancel();
        // بقى عضو: بنعيد تحميل التطبيق على المتجر ده
        await AppScope.of(context).switchStore(_storeId!);
        if (!mounted) return;
        Navigator.of(context).pop(true);
      } else if (state == 'rejected') {
        t.cancel();
        setState(() => _step = _Step.rejected);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        elevation: 0,
        title: Text('عندي محل', style: ts(17, 700, p.ink)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Text('اكتب اسمك زي ما صاحب المحل يعرفه، وكود المحل اللي بعتهولك',
              style: ts(14, 500, p.ink2)),
          const SizedBox(height: 14),
          WCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              children: [
                TextField(
                  key: const Key('join_name_field'),
                  controller: _name,
                  style: ts(15, 600, p.ink),
                  decoration: const InputDecoration(hintText: 'اسمك عند صاحب المحل'),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('join_code_field'),
                  controller: _code,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  style: ts(22, 700, p.ink, spacing: 4),
                  textAlign: TextAlign.center,
                  decoration: const InputDecoration(
                    counterText: '',
                    hintText: '١٢٣٤٥٦',
                    border: InputBorder.none,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_step == _Step.waiting) ...[
            WNote(
              icon: 'hourglass_top',
              text: 'بعتناه لصاحب المحل. أول ما يوافق، الشاشة دي هتكمّل لوحدها.',
            ),
            const SizedBox(height: 12),
            Center(
              child: SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(strokeWidth: 3, color: p.acc),
              ),
            ),
          ] else if (_step == _Step.rejected) ...[
            WNote(
              icon: 'block',
              text: 'صاحب المحل رفض الطلب. كلّمه، وبعدها جرّب تاني.',
            ),
          ] else if (_step == _Step.noShop) ...[
            WNote(
              icon: 'search_off',
              text: 'مفيش محل بالكود ده. راجع الكود مع صاحب المحل.',
            ),
          ] else if (_step == _Step.offline) ...[
            WNote(
              icon: 'wifi_off',
              text: 'مش قادر أوصل للسحابة دلوقتي. اتأكد من النت وجرّب تاني.',
            ),
          ],
          const SizedBox(height: 16),
          if (_step != _Step.waiting)
            WBtn(
              'ابعت طلب الانضمام',
              key: const Key('join_submit'),
              onPressed: _busy ? null : _submit,
            ),
        ],
      ),
    );
  }
}
