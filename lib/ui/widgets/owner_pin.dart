import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';

/// بيطلب كود صاحب المحل. بيرجّع true لو الكود صح.
/// بيستخدم في: الرجوع لوضع صاحب المحل، والخصم فوق الحد، والإرجاع.
Future<bool> askOwnerPin(BuildContext context, {required String reason}) async {
  final app = AppScope.of(context);
  final p = Pal.of(context);
  final ctrl = TextEditingController();
  String? error;
  var busy = false;

  final ok = await showDialog<bool>(
    useSafeArea: true,
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        backgroundColor: p.surf,
        title: Text('كود صاحب المحل', style: ts(17, 700, p.ink)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(reason, style: ts(13, 500, p.ink2, height: 1.5)),
            const SizedBox(height: 14),
            TextField(
              key: const Key('owner_pin'),
              controller: ctrl,
              autofocus: true,
              keyboardType: TextInputType.number,
              textDirection: TextDirection.ltr,
              maxLength: 4,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: ts(20, 700, p.ink, spacing: 6),
              decoration: InputDecoration(
                hintText: '٤ أرقام',
                counterText: '',
                errorText: error,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: busy ? null : () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          TextButton(
            onPressed: busy
                ? null
                : () async {
                    setLocal(() => busy = true);
                    final good = await app.ownerPinOk(ctrl.text);
                    if (!ctx.mounted) return;
                    if (!good) {
                      setLocal(() {
                        busy = false;
                        error = 'الكود مش صح';
                      });
                      return;
                    }
                    Navigator.pop(ctx, true);
                  },
            child: const Text('تأكيد'),
          ),
        ],
      ),
    ),
  );
  return ok == true;
}
