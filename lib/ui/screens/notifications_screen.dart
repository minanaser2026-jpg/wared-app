import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/notifications.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _reminder = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final n = Notifications.instance;
    await n.ensurePermission();
    final on = await n.reminderEnabled();
    if (!mounted) return;
    setState(() {
      _reminder = on;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final n = Notifications.instance;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 30),
          children: [
            const WHeader(title: 'الإشعارات', subtitle: 'تذكيرات الجهاز وإشعارات السحابة'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: WCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        WSym(n.permissionGranted ? 'notifications_active' : 'notifications_off',
                            size: 20, color: n.permissionGranted ? p.ok : p.ink3),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            n.permissionGranted ? 'إشعارات الجهاز مسموحة' : 'إشعارات الجهاز مرفوضة',
                            style: ts(14, 600, p.ink),
                          ),
                        ),
                      ],
                    ),
                    if (!n.permissionGranted) ...[
                      const SizedBox(height: 6),
                      Text('لو رفضت الإذن، افتح إعدادات الجهاز ← التطبيقات ← وارد ← الإشعارات واسمح بيها.',
                          style: ts(12, 500, p.ink2)),
                    ],
                    if (n.lastError != null) ...[
                      const SizedBox(height: 6),
                      Text('خطأ: ${n.lastError}', style: ts(11.5, 500, p.bad)),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: WCard(
                child: Column(
                  children: [
                    SRow(
                      icon: 'alarm',
                      title: 'تذكير يومي',
                      subtitle: 'إشعار كل ٢٤ ساعة بتسجيل فواتير اليوم',
                      trailing: Switch(
                        key: const Key('switch_daily_reminder'),
                        value: _reminder,
                        onChanged: _loading
                            ? null
                            : (v) async {
                                setState(() => _reminder = v);
                                if (v) {
                                  await Notifications.instance.enableDailyReminder();
                                } else {
                                  await Notifications.instance.disableDailyReminder();
                                }
                              },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: WBtn('جرّب إشعار دلوقتي',
                  icon: 'notifications',
                  key: const Key('btn_test_notification'),
                  onPressed: () => Notifications.instance.show(
                      'وارد', 'ده إشعار تجريبي من التطبيق — لو شايفه يبقى الإشعارات شغالة.')),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: WCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('رمز الجهاز للإشعارات (FCM)', style: ts(13, 600, p.ink)),
                    const SizedBox(height: 6),
                    SelectableText(
                      n.token ?? 'مش متاح — محتاج نت وتفعيل Cloud Messaging',
                      style: ts(11, 500, p.ink2).copyWith(fontFamily: 'monospace'),
                    ),
                    const SizedBox(height: 6),
                    Text('الرمز ده بيتغير مع كل تثبيت. بيستخدم لإرسال إشعار تجريبي من كونسول Firebase.',
                        style: ts(11, 500, p.ink3)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: WBtn('امسح كل الإشعارات',
                  primary: false,
                  icon: 'delete_sweep',
                  onPressed: () => Notifications.instance.cancelAll()),
            ),
          ],
        ),
      ),
    );
  }
}
