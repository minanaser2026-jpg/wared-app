import 'package:flutter/material.dart';
import '../../services/updater.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';

/// إشعار التحديث: شيت بيطلع من تحت أول ما التطبيق يفتح لما يكون فيه إصدار أحدث.
/// الشكل هو التصميم اللي مينا اختاره (رقم ١).
Future<void> showUpdateNotice(
  BuildContext context,
  UpdateInfo info, {
  required VoidCallback onNow,
  required VoidCallback onLater,
}) {
  final p = Pal.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final size = info.hasPatch ? info.patchSize ?? 0 : info.apkSize;
      return Container(
        padding: const EdgeInsets.fromLTRB(22, 10, 22, 26),
        decoration: BoxDecoration(
          color: p.surf,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: p.line2,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  // شكل أيقونة الإشعار — بيتغيّر وقت البناء للمقارنة بس:
                  //   (الافتراضي) شعار التطبيق نفسه (زي جوجل بلاي) — اختيار مينا
                  //   NOTICE_ICON=refresh  علامة تحديث دائرية هادية
                  //   NOTICE_ICON=arrow    أيقونة التنزيل القديمة
                  _noticeIcon(p),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('تحديث جديد متوفر', style: ts(18, 700, p.ink)),
                        const SizedBox(height: 3),
                        Text('الإصدار ${info.version}', style: ts(13, 500, p.ink3)),
                      ],
                    ),
                  ),
                ],
              ),
              if (info.notes.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text('الجديد في هذا الإصدار', style: ts(13.5, 600, p.ink2)),
                const SizedBox(height: 10),
                for (final n in info.notes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          margin: const EdgeInsets.only(top: 7, left: 10),
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(color: p.acc, shape: BoxShape.circle),
                        ),
                        Expanded(child: Text(n, style: ts(14, 500, p.ink))),
                      ],
                    ),
                  ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  WSym('download', size: 18, color: p.ink3),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      size > 0 ? 'حجم التحديث ${formatSize(size)}' : 'تحديث صغير',
                      style: ts(13, 500, p.ink3),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              WBtn('تحديث الآن', key: const Key('btn_update_now_sheet'), onPressed: onNow),
              const SizedBox(height: 10),
              WBtn('لاحقًا',
                  key: const Key('btn_update_later'),
                  primary: false,
                  height: 50,
                  onPressed: onLater),
            ],
          ),
        ),
      );
    },
  );
}

/// حجم بالعربي: ميجابايت أو كيلوبايت.
String formatSize(int bytes) {
  if (bytes <= 0) return '';
  final mb = bytes / (1024 * 1024);
  if (mb >= 1) return '${mb.toStringAsFixed(1)} ميجابايت';
  return '${(bytes / 1024).round()} كيلوبايت';
}

/// أيقونة الإشعار حسب المتغيّر اللي وقت البناء.
Widget _noticeIcon(Pal p) {
  const variant = String.fromEnvironment('NOTICE_ICON', defaultValue: 'app');
  if (variant == 'app') {
    return const BrandMark(size: 52);
  }
  if (variant == 'refresh') {
    return Container(
      width: 52,
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: p.accSoft,
        shape: BoxShape.circle,
      ),
      child: WSym('autorenew', size: 27, color: p.acc),
    );
  }
  return Container(
    width: 52,
    height: 52,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: p.accSoft,
      borderRadius: BorderRadius.circular(16),
    ),
    child: WSym('system_update_alt', size: 26, color: p.acc),
  );
}
