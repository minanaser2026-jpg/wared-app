import 'package:flutter/material.dart';

import '../../app.dart';
import '../../core/tax.dart';
import '../../sync/sync_controller.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';
import '../widgets/google_mark.dart';
import 'privacy_screen.dart';
import 'terms_screen.dart';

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
    // قبل تسجيل الدخول: شاشة الدخول (تصميم ٢ المعتمد) — مفيش كارت مزامنة
    // لأنه مفيش حاجة تتزامن قبل الحساب.
    if (c.email == null) return _signIn(context, p, c);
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
                                  : 'متصل · ${c.email}',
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
            if (!c.emailVerified)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: WCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          WSym('mark_email_unread', size: 20, color: p.warn),
                          const SizedBox(width: 8),
                          Text('الإيميل لسه مش متأكد', style: ts(14, 600, p.ink)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text('بعتنالك رسالة تأكيد على ${c.email}. اضغط اللينك اللي فيها.',
                          style: ts(12.5, 500, p.ink2, height: 1.6)),
                      const SizedBox(height: 10),
                      WBtn('ابعت رسالة التأكيد تاني',
                          height: 44,
                          primary: false,
                          onPressed: c.busy ? null : () => c.sendVerification()),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 16),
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
        ),
      ),
    );
  }

  // ---------- شاشة الدخول (تصميم ٢) ----------

  Widget _signIn(BuildContext context, Pal p, SyncController c) {
    final topInset = MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: p.bg,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(24, topInset + 34, 24, 34),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [T.brandBlue, T.acc2L],
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
              ),
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(T.rHero),
                bottomRight: Radius.circular(T.rHero),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Wordmark(size: 46, color: Colors.white),
                    const Spacer(),
                    _countryPill(context),
                  ],
                ),
                const SizedBox(height: 8),
                const Text('فاتورتك ومخزنك في جيبك.',
                    style: TextStyle(
                        fontFamily: 'Rubik',
                        fontSize: 16,
                        height: 1.5,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFFD7DEFF))),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 26, 22, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(_create ? 'إنشاء حساب' : 'تسجيل الدخول', style: ts(26, 700, p.ink)),
                const SizedBox(height: 18),
                _field(
                  key: const Key('sync_email'),
                  p: p,
                  icon: 'mail',
                  hint: 'الإيميل',
                  controller: _email,
                  ltr: true,
                ),
                const SizedBox(height: 12),
                _field(
                  key: const Key('sync_password'),
                  p: p,
                  icon: 'lock',
                  hint: 'كلمة السر',
                  controller: _pass,
                  obscure: true,
                ),
                if (!_create)
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton(
                      key: const Key('sync_forgot'),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                        minimumSize: const Size(0, 40),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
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
                      child: Text('نسيت كلمة السر؟', style: ts(13.5, 600, p.acc)),
                    ),
                  )
                else
                  const SizedBox(height: 8),
                const SizedBox(height: 10),
                WBtn(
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
                const SizedBox(height: 18),
                _or(p),
                const SizedBox(height: 18),
                _googleButton(p, c),
                const SizedBox(height: 16),
                _createToggle(p),
                const SizedBox(height: 30),
                _legalLinks(p),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// دولة العمل: نفس مصدر الحقيقة اللي في الإعدادات — app.store.country.
  /// التغيير من هنا بيكتب في نفس السجل المحفوظ، فمفيش نسختين يختلفوا.
  Widget _countryPill(BuildContext context) {
    final app = AppScope.of(context);
    final cp = CountryProfile.of(app.store.country);
    return GestureDetector(
      key: const Key('signin_country'),
      onTap: _pickCountry,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(T.rPill),
          border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(cp.isEgypt ? '🇪🇬' : '🇸🇦', style: const TextStyle(fontSize: 15, height: 1)),
            const SizedBox(width: 7),
            Text('${cp.name} · ${cp.currencySymbol}',
                style: const TextStyle(
                    fontFamily: 'Rubik',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white)),
            const SizedBox(width: 3),
            WSym('expand_more', size: 18, color: Colors.white.withValues(alpha: 0.85)),
          ],
        ),
      ),
    );
  }

  Future<void> _pickCountry() async {
    final app = AppScope.of(context);
    final p = Pal.of(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: p.surf,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(T.rSheet)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('الدولة والعملة', style: ts(19, 600, p.ink)),
            const SizedBox(height: 4),
            Text('الدولة بتحدد اسم الفاتورة، ونسبة الضريبة، والعملة، وصياغة الإيصال في كل التطبيق.',
                textAlign: TextAlign.center,
                style: ts(12.5, 500, p.ink2, height: 1.6)),
            const SizedBox(height: 12),
            for (final cp in [CountryProfile.eg, CountryProfile.sa])
              SRow(
                icon: 'public',
                title: cp.name,
                subtitle: '${cp.currencySymbol} · ${cp.vatLabel}',
                trailing: app.store.country == cp.code ? WSym('check', size: 22, color: p.ok) : null,
                onTap: () async {
                  app.store.country = cp.code;
                  await app.updateStore(app.store);
                  if (ctx.mounted) Navigator.of(ctx).pop();
                  if (mounted) setState(() {});
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _field({
    Key? key,
    required Pal p,
    required String icon,
    required String hint,
    required TextEditingController controller,
    bool obscure = false,
    bool ltr = false,
  }) {
    return TextField(
      key: key,
      controller: controller,
      obscureText: obscure,
      textDirection: ltr ? TextDirection.ltr : null,
      keyboardType: ltr ? TextInputType.emailAddress : TextInputType.text,
      style: ts(15, 500, p.ink),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: ts(15, 500, p.ink3),
        filled: true,
        fillColor: p.surf,
        prefixIcon: Padding(
          padding: const EdgeInsetsDirectional.only(start: 16, end: 12),
          child: WSym(icon, size: 22, color: p.ink3),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(T.rField),
          borderSide: BorderSide(color: T.hair(p.brightness)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(T.rField),
          borderSide: BorderSide(color: p.acc, width: 1.6),
        ),
      ),
    );
  }

  Widget _or(Pal p) => Row(
        children: [
          Expanded(child: Container(height: 1, color: T.hair(p.brightness))),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Text('أو', style: ts(13, 500, p.ink3)),
          ),
          Expanded(child: Container(height: 1, color: T.hair(p.brightness))),
        ],
      );

  Widget _googleButton(Pal p, SyncController c) => Opacity(
        opacity: c.busy ? 0.4 : 1,
        child: GestureDetector(
          key: const Key('sync_google'),
          onTap: c.busy ? null : () => c.signInWithGoogle(),
          child: Container(
            height: 56,
            decoration: BoxDecoration(
              color: p.surf,
              borderRadius: BorderRadius.circular(T.rBtn),
              border: Border.all(color: T.hair(p.brightness)),
              boxShadow: T.sh(p.brightness),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const GoogleMark(size: 21),
                const SizedBox(width: 12),
                Text('الدخول بحساب جوجل', style: ts(16, 600, p.ink)),
              ],
            ),
          ),
        ),
      );

  Widget _createToggle(Pal p) {
    final q = _create ? 'عندك حساب؟ ' : 'معنديش حساب؟ ';
    final a = _create ? 'تسجيل الدخول' : 'إنشاء حساب جديد';
    return InkWell(
      key: const Key('sync_toggle_mode'),
      borderRadius: BorderRadius.circular(12),
      onTap: () => setState(() => _create = !_create),
      child: SizedBox(
        height: 48,
        child: Center(
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: q, style: ts(14, 500, p.ink2)),
              TextSpan(
                text: a,
                style: ts(14, 700, p.acc).copyWith(decoration: TextDecoration.underline),
              ),
            ]),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }

  Widget _legalLinks(Pal p) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _legalLink('سياسة الخصوصية', p, () {
            Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const PrivacyScreen()));
          }),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text('·', style: ts(13, 500, p.ink3)),
          ),
          _legalLink('شروط الاستخدام', p, () {
            Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const TermsScreen()));
          }),
        ],
      );

  Widget _legalLink(String label, Pal p, VoidCallback onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
          child: Text(
            label,
            style: ts(12.5, 600, p.ink2).copyWith(decoration: TextDecoration.underline),
          ),
        ),
      );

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
