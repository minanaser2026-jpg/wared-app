import 'package:flutter/material.dart';

import '../../app.dart';
import '../../sync/sync_controller.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';

/// شاشة المزامنة السحابية: تسجيل الدخول + الحالة الحقيقية (آخر مزامنة، عمليات معلقة).
/// كل الأرقام هنا من محرك المزامنة نفسه — مفيش حالة وهمية.
class SyncScreen extends StatefulWidget {
  const SyncScreen({super.key});
  @override
  State<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends State<SyncScreen> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _create = false;

  @override
  void initState() {
    super.initState();
    final c = AppScope.of(context).sync;
    _email.text = c.email ?? '';
    c.refresh();
  }

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  String _when(DateTime? t) {
    if (t == null) return 'لسه ما زامنش';
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'من ثواني';
    if (d.inMinutes < 60) return 'من ${d.inMinutes} دقيقة';
    if (d.inHours < 24) return 'من ${d.inHours} ساعة';
    return 'من ${d.inDays} يوم';
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final app = AppScope.of(context);
    final c = app.sync;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 30),
          children: [
            const WHeader(title: 'المزامنة', subtitle: 'نسخة على السحابة بين أجهزة المحل'),
            if (!c.configured)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: WNote(
                  icon: 'cloud_off',
                  text: 'المزامنة مش مظبطة على هذا الجهاز. التطبيق شغال محلي بالكامل وكل بياناتك محفوظة عليه.',
                ),
              ),
            // كارت حالة المزامنة بيظهر بعد الدخول بس: قبل ما يكون فيه حساب
            // مفيش حاجة تتزامن، وكارت «مش متصل» فوق شاشة الدخول بيبان كأنه خطأ.
            if (c.email != null) ...[
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: WCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        WSym(c.status == SyncStatus.ready ? 'cloud_done' : 'cloud_off',
                            size: 20, color: c.status == SyncStatus.ready ? p.acc : p.ink3),
                        const SizedBox(width: 8),
                        Text(
                          c.status == SyncStatus.syncing
                              ? 'بيزامن دلوقتي…'
                              : c.status == SyncStatus.error
                                  ? 'فيه مشكلة'
                                  : c.email != null
                                      ? 'متصل · ${c.email}'
                                      : 'مش متصل',
                          style: ts(14, 600, p.ink),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _row(p, 'آخر مزامنة', _when(c.lastSyncAt)),
                    _row(p, 'عمليات مستنية الرفع', '${c.pending}'),
                    if (c.pulled > 0 || c.pushed > 0)
                      _row(p, 'آخر دورة', 'رفع ${c.pushed} · سحب ${c.pulled}'),
                  ],
                ),
              ),
            ),
            ],
            if (c.notice != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: WNote(icon: 'mark_email_read', text: c.notice!),
              ),
            if (c.error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: WNote(icon: 'error', text: c.error!),
              ),
            if (c.email != null && !c.emailVerified)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: WCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          WSym('mark_email_unread', size: 20, color: p.ink2),
                          const SizedBox(width: 8),
                          Expanded(child: Text('الإيميل لسه مش متأكد', style: ts(14, 600, p.ink))),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text('افتح الرسالة اللي بعتناها على ${c.email} واضغط اللينك، وبعدها اضغط «تحققت».',
                          style: ts(12.5, 500, p.ink2)),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: WBtn('أرسل الرسالة تاني',
                                primary: false,
                                height: 44,
                                key: const Key('sync_resend_verify'),
                                onPressed: c.busy ? null : () => c.sendVerification()),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: WBtn('تحققت',
                                height: 44,
                                key: const Key('sync_check_verified'),
                                onPressed: c.busy ? null : () => c.checkVerified()),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 16),
            if (c.email == null) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  children: [
                    TextField(
                      key: const Key('sync_email'),
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      textDirection: TextDirection.ltr,
                      decoration: const InputDecoration(labelText: 'الإيميل'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      key: const Key('sync_password'),
                      controller: _pass,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: 'كلمة السر'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: WBtn(
                  _create ? 'إنشاء حساب' : 'تسجيل الدخول',
                  key: const Key('sync_signin'),
                  onPressed: c.busy
                      ? null
                      : () async {
                          final ok = _create
                              ? await c.signUp(_email.text, _pass.text)
                              : await c.signIn(_email.text, _pass.text);
                          if (!ok && mounted) setState(() {});
                        },
                ),
              ),
              if (!_create)
                Center(
                  child: TextButton(
                    key: const Key('sync_forgot'),
                    onPressed: c.busy
                        ? null
                        : () async {
                            final mail = _email.text.trim();
                            if (mail.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                                  content: Text('اكتب الإيميل الأول فوق، وبعدها اضغط «نسيت كلمة السر»')));
                              return;
                            }
                            await c.resetPassword(mail);
                          },
                    child: Text('نسيت كلمة السر؟', style: ts(12.5, 600, p.acc)),
                  ),
                ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: WBtn('الدخول بحساب جوجل',
                    key: const Key('sync_google'),
                    primary: false, onPressed: c.busy ? null : () => c.signInWithGoogle()),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: WBtn(
                  _create ? 'عندي حساب بالفعل' : 'إنشاء حساب جديد',
                  key: const Key('sync_toggle_mode'),
                  primary: false,
                  height: 46,
                  onPressed: () => setState(() => _create = !_create),
                ),
              ),
            ] else ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: WBtn('زامن الآن',
                    key: const Key('sync_now'),
                    onPressed: c.busy ? null : () => c.syncNow()),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: WBtn('تسجيل الخروج',
                    key: const Key('sync_signout'), primary: false, onPressed: c.signOut),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _row(Pal p, String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(child: Text(k, style: ts(12.5, 500, p.ink3))),
            Text(v, style: ts(12.5, 600, p.ink)),
          ],
        ),
      );
}
