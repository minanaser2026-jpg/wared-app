import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../app.dart';
import '../../core/disposable_email.dart';
import '../../core/format.dart';
import '../../data/backup.dart';
import '../../services/exports.dart';
import '../../sync/sync_controller.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';
import '../widgets/google_mark.dart';
import 'privacy_screen.dart';
import 'terms_screen.dart';
import '../transition/plasma_transition.dart';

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
  bool _exporting = false;
  String? _exportMsg;
  bool _restoring = false;
  String? _restoreMsg;

  SyncController? _listening;

  @override
  void initState() {
    super.initState();
    final c = AppScope.of(context).sync;
    _email.text = c.email ?? '';
    // نتيجة آخر مزامنة بتخص الضغطة اللي قبلها بس: أول ما الشاشة تتفتح تاني
    // بنعرض الحالة العادية مش شاشة «تمت المزامنة» القديمة.
    c.clearOutcome();
    _listen(c);
    c.refresh();
    // تحقق فوري من خانة البريد: قائمة الإيميلات المؤقتة بتتحمّل مرة واحدة،
    // وأي كتابة بتعيد الرسم عشان التحذير يظهر أو يختفي على طول.
    DisposableEmail.ensureLoaded().then((_) {
      if (mounted) setState(() {});
    });
    _email.addListener(() {
      if (mounted) setState(() {});
    });
  }

  /// الشاشة لازم تسمع الكنترولر نفسه: تسجيل الدخول أو إنشاء الحساب بيغيّر
  /// حالته من غير ما AppState يتبعتله إشعار، فكانت الشاشة تفضل على الفورم
  /// بعد ما الحساب يتعمل فعلاً.
  void _listen(SyncController c) {
    if (identical(_listening, c)) return;
    _listening?.removeListener(_onSyncChanged);
    _listening = c..addListener(_onSyncChanged);
  }

  void _onSyncChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _listening?.removeListener(_onSyncChanged);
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
    // حساب تاني غير حساب بيانات الجهاز: مفيش مزامنة، وفي اختيار واضح.
    if (c.shopMismatch) return _otherShop(context, p, c);
    // بعد «زامن الآن»: تأكيد واضح بدل ما المستخدم يحس إن مفيش حاجة حصلت.
    if (c.outcome != null) return _result(context, p, c);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 30),
          children: [
            const WHeader(title: 'المزامنة', subtitle: 'نسخة على السحابة بين أجهزة المحل'),
            if (!c.configured)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: WNote(
                  icon: 'cloud_off',
                  text: 'المزامنة غير مُهيّأة على هذا الجهاز. التطبيق يعمل محليًا بالكامل وكل بياناتك محفوظة عليه.',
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
                        Expanded(
                          child: Text(
                            c.status == SyncStatus.syncing
                                ? 'جارٍ تنفيذ المزامنة الآن…'
                                : c.status == SyncStatus.error
                                    ? 'توجد مشكلة'
                                    : 'متصل · ${c.email}',
                            style: ts(14, 600, p.ink),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    if (c.busy) ...[
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: const LinearProgressIndicator(minHeight: 4),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        c.pending > 0
                            ? 'جارٍ رفع ${iso('${c.pending}')} تعديل من هذا الجهاز، ثم تنزيل أي تعديل جديد من حسابك.'
                            : 'جارٍ التأكد من تعديلاتك على هذا الجهاز وتنزيل أي تعديل جديد من حسابك.',
                        style: ts(12, 500, p.ink2),
                      ),
                    ],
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
                child: c.fakeEmail
                    // إيميل مؤقت: رسالة حمرا واضحة مش ملاحظة عادية.
                    ? Container(
                        key: const Key('sync_fake_email'),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: p.badSoft,
                          borderRadius: BorderRadius.circular(T.rBtnSm),
                          border: Border.all(color: p.bad, width: 1.2),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            WSym('error', size: 18, color: p.bad),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(c.error!,
                                  style: ts(13.5, 700, p.bad, height: 1.7)),
                            ),
                          ],
                        ),
                      )
                    : WNote(icon: 'error', text: c.error!),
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
                          Text('البريد الإلكتروني لم يُؤكَّد بعد', style: ts(14, 600, p.ink)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text('أرسلنا رسالة تأكيد إلى ${c.email}. اضغط الرابط الموجود فيها.',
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
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _autoSyncCard(p, c),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: c.busy
                  ? Container(
                      key: const Key('sync_now'),
                      height: 56,
                      decoration: BoxDecoration(
                        color: p.surf,
                        borderRadius: BorderRadius.circular(T.rBtn),
                        border: Border.all(color: T.hair(p.brightness)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SizedBox(
                              width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                          const SizedBox(width: 10),
                          Text('جارٍ المزامنة…', style: ts(16, 600, p.ink)),
                        ],
                      ),
                    )
                  : WBtn('زامن الآن',
                      key: const Key('sync_now'), onPressed: () => c.syncNow()),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: WNote(
                  icon: 'info',
                  text: 'على هذا الجهاز: ${iso(c.localInvoices)} فاتورة · '
                      '${iso(c.localItems)} صنف · ${iso(c.localCustomers)} عميل — '
                      'وفي انتظار الرفع ${iso(c.pending)} عملية.'),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: WBtn('ارفع بيانات محلي للسحابة',
                  key: const Key('bootstrap_upload'),
                  icon: 'cloud_upload',
                  primary: false,
                  onPressed: c.bootstrapping ? null : () => _bootstrap(c)),
            ),
            if (c.bootstrapping)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: Text(
                    'تم رفع ${iso(c.bootstrapDone)} من ${iso(c.bootstrapTotal)}',
                    key: const Key('bootstrap_progress'),
                    textAlign: TextAlign.center,
                    style: ts(13, 700, p.ink, height: 1.6)),
              )
            else if (c.bootstrapMessage != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: Text(c.bootstrapMessage!,
                    key: const Key('bootstrap_msg'),
                    textAlign: TextAlign.center,
                    style: ts(12.5, 600, p.ink2, height: 1.6)),
              ),
            if (c.lastAutoError != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: WNote(
                    icon: 'cloud_off',
                    text: '${c.lastAutoError!} سنحاول مرة أخرى تلقائيًا عند رجوع الاتصال.'),
              ),
            if (c.diag.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: WCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          WSym('receipt_long', size: 18, color: p.ink2),
                          const SizedBox(width: 8),
                          Text('آخر خطوات المزامنة', style: ts(13.5, 700, p.ink)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      for (final line in c.diag.reversed.take(5))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(line,
                              style: ts(11.5, 500, p.ink2, height: 1.5)),
                        ),
                      const SizedBox(height: 6),
                      WBtn('انسخ السجل',
                          key: const Key('sync_diag_copy'),
                          primary: false,
                          icon: 'content_copy',
                          onPressed: () async {
                            await Clipboard.setData(ClipboardData(text: c.diagText));
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('تم نسخ السجل')),
                            );
                          }),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 22),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _howItWorks(p),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: WBtn('تنزيل نسخة من بياناتي',
                  key: const Key('sync_export'),
                  icon: 'download',
                  primary: false,
                  onPressed: _exporting ? null : _export),
            ),
            if (_exportMsg != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: Text(_exportMsg!,
                    key: const Key('sync_export_msg'),
                    textAlign: TextAlign.center,
                    style: ts(12.5, 600, p.ink2, height: 1.6)),
              ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _restoreBlock(p),
            ),
            const SizedBox(height: 18),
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

  // ---------- المزامنة التلقائية والشرح والتصدير ----------

  Widget _autoSyncCard(Pal p, SyncController c) {
    return WCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('المزامنة التلقائية', style: ts(14.5, 700, p.ink)),
                const SizedBox(height: 5),
                Text('تعمل عند فتح التطبيق، وبعد كل حفظ، وعند رجوع الإنترنت.',
                    style: ts(12.5, 500, p.ink2, height: 1.6)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Switch(
            key: const Key('sync_auto_switch'),
            value: c.autoSync,
            activeThumbColor: p.acc,
            onChanged: (v) => c.setAutoSync(v),
          ),
        ],
      ),
    );
  }

  Widget _howItWorks(Pal p) {
    Widget item(String icon, String title, String body) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              WSym(icon, size: 20, color: p.acc),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: ts(13.5, 700, p.ink)),
                    const SizedBox(height: 4),
                    Text(body, style: ts(12.5, 500, p.ink2, height: 1.7)),
                  ],
                ),
              ),
            ],
          ),
        );
    return WCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('كيف تعمل المزامنة', style: ts(15, 700, p.ink)),
          const SizedBox(height: 14),
          item('cloud_upload', 'ما فائدتها',
              'تحفظ نسخة من شغلك على السحابة: الأصناف، العملاء، الفواتير، الدفعات، المصروفات، والورديات، فتفقدها من أي جهاز آخر.'),
          item('lock', 'أين تُحفظ بياناتك',
              'تُحفظ بياناتك في قاعدة بيانات وارد ون السحابية، مرتبطة بالحساب الذي سجّلت الدخول به. '
                  'لا تُحفظ في أي خدمة تخزين خارجية، ولا يراها أحد غيرك.'),
          item('devices', 'كيف تجدها على جهاز آخر',
              'سجّل الدخول على الجهاز الآخر بنفس البريد الإلكتروني وكلمة المرور، ثم اضغط «زامن الآن»، وستظهر كل بياناتك.'),
          item('download', 'كيف تنزّل نسخة منها',
              'اضغط «تنزيل نسخة من بياناتي»، وسيُجهَّز ملف واحد يحتوي على كل بيانات المحل، يمكنك حفظه أو إرساله لنفسك.'),
        ],
      ),
    );
  }

  Future<void> _export() async {
    final app = AppScope.of(context);
    setState(() {
      _exporting = true;
      _exportMsg = null;
    });
    try {
      final db = app.db;
      if (db == null) throw 'قاعدة البيانات غير جاهزة';
      final svc = LocalBackupService(db);
      final f = await svc.exportFile(storeName: app.store.name);
      await Share.shareXFiles(
        [XFile(f.path, mimeType: 'application/json')],
        subject: 'نسخة من بيانات ${app.store.name}',
        text: 'نسخة من بيانات محلك من تطبيق وارد ون.',
      );
      // نسخة كمان في مجلد عام يشوفه من «الملفات».
      String? where;
      try {
        where = await svc.savePublicCopy(f);
      } catch (_) {}
      if (mounted) {
        setState(() => _exportMsg = where == null
            ? 'تم تجهيز نسخة من بياناتك في ملف واحد (${_sizeOf(f)}).'
            : 'تم تجهيز نسخة من بياناتك (${_sizeOf(f)}) ومحفوظة في: $where');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _exportMsg = 'تعذّر تجهيز النسخة. أعد المحاولة.');
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  /// زرار الاسترجاع ورسالته. موجود في شاشة الدخول كمان، لأن استرجاع
  /// نسخة محفوظة على الجهاز مينفعش يكون مربوط بحساب سحابي.
  Widget _restoreBlock(Pal p, {bool big = true}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (big)
          WBtn('استرجاع نسخة احتياطية',
              key: const Key('sync_restore'),
              icon: 'restore',
              primary: false,
              onPressed: _restoring ? null : _restore)
        else
          TextButton(
            key: const Key('sync_restore'),
            onPressed: _restoring ? null : _restore,
            child: Text('استرجاع نسخة احتياطية', style: ts(13.5, 600, p.acc)),
          ),
        if (_restoreMsg != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(_restoreMsg!,
                key: const Key('sync_restore_msg'),
                textAlign: TextAlign.center,
                style: ts(12.5, 600, p.ink2, height: 1.6)),
          ),
      ],
    );
  }

  /// استرجاع نسخة: المستخدم بيختار الملف، بنتحقق منه، بنوريه هيرجع إيه،
  /// وبعد موافقته بنرجّع البيانات من غير ما نمسح اللي موجود.
  Future<void> _restore() async {
    final app = AppScope.of(context);
    setState(() {
      _restoring = true;
      _restoreMsg = null;
    });
    try {
      final picked = await Exports.pickFile();
      if (picked == null) return; // المستخدم قفل نافذة الملفات
      ParsedBackup backup;
      try {
        backup = parseBackupJson(utf8.decode(picked.bytes, allowMalformed: true));
      } on BackupFormatException catch (e) {
        if (mounted) setState(() => _restoreMsg = e.message);
        return;
      }
      if (!mounted) return;
      final agreed = await _confirmRestore(backup);
      if (agreed != true) return;
      final db = app.db;
      if (db == null) throw 'قاعدة البيانات غير جاهزة';
      final counts = await LocalBackupService(db).restore(backup);
      await app.reloadAfterRestore();
      if (mounted) {
        setState(() => _restoreMsg = 'تم استرجاع بياناتك: '
            '${iso(counts['invoices'] ?? 0)} فاتورة، '
            '${iso(counts['items'] ?? 0)} صنف، '
            '${iso(counts['customers'] ?? 0)} عميل.');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _restoreMsg = 'تعذّر استرجاع النسخة. تأكد إن الملف ملف نسخة من وارد ون.');
      }
    } finally {
      if (mounted) setState(() => _restoring = false);
    }
  }

  /// شاشة «الحساب لمحل تاني»: بيانات الجهاز تخص حساباً آخر، والمستخدم بيختار.
  Widget _otherShop(BuildContext context, Pal p, SyncController c) => Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 30),
            children: [
              const WHeader(title: 'المزامنة', subtitle: 'نسخة على السحابة بين أجهزة المحل'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: WCard(
                  key: const Key('shop_mismatch'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          WSym('swap_horiz', size: 20, color: p.warn),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text('هذا الحساب لمحل تاني', style: ts(15, 700, p.ink)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'البيانات المسجّلة على هذا التلفون تخص محلاً مربوطاً بحساب آخر. '
                        'الحساب الذي سجّلت الدخول به الآن (${c.email ?? ''}) ليس حساب هذا المحل، '
                        'لذلك أوقفنا المزامنة حتى تختار.',
                        style: ts(13, 500, p.ink2, height: 1.8),
                      ),
                      const SizedBox(height: 16),
                      WBtn('سجّل الدخول بالحساب الأصلي',
                          key: const Key('mismatch_original'),
                          onPressed: c.busy ? null : () => c.signOut()),
                      const SizedBox(height: 8),
                      WBtn('البيانات دي بتاعتي أنا',
                          key: const Key('mismatch_claim'),
                          primary: false,
                          onPressed: c.busy ? null : () => _confirmClaim(p, c)),
                      const SizedBox(height: 8),
                      WBtn('ابدأ محلاً جديداً بهذا الحساب',
                          key: const Key('mismatch_fresh'),
                          primary: false,
                          onPressed: c.busy ? null : () => _confirmFresh(p, c)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );

  /// تأكيد «البيانات دي بتاعتي أنا»: المستخدم يشوف اللي على التلفون واللي
  /// على الحساب، ويعرف إن مفيش حاجة هتتمسح، وبعدها بس يتم الربط.
  Future<void> _confirmClaim(Pal p, SyncController c) async {
    await c.loadBootstrapRows();
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('البيانات دي بتاعتي أنا', style: ts(17, 700, p.ink)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('اللي على التلفون:', style: ts(13.5, 500, p.ink2, height: 1.7)),
            const SizedBox(height: 6),
            Text('${iso(c.localInvoices)} فاتورة، ${iso(c.localItems)} صنف، '
                '${iso(c.localCustomers)} عميل', style: ts(14, 700, p.ink)),
            const SizedBox(height: 10),
            Text('هيتربط بالحساب ${c.email ?? ''} ويرتفع عليه. '
                'مفيش حاجة هتتمسح من التلفون، ومفيش حاجة هتتمسح من السحابة.',
                style: ts(13, 500, p.ink2, height: 1.8)),
          ],
        ),
        actions: [
          TextButton(
            key: const Key('mismatch_claim_cancel'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('رجوع', style: ts(14, 600, p.ink2)),
          ),
          TextButton(
            key: const Key('mismatch_claim_ok'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text('اربط المحل بالحساب', style: ts(14, 700, p.acc)),
          ),
        ],
      ),
    );
    if (ok == true) await c.claimShop();
  }

  /// تأكيد صريح قبل بدء محل جديد: المستخدم يشوف بالظبط إيه اللي هيتمسح.
  Future<void> _confirmFresh(Pal p, SyncController c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('بدء محل جديد على هذا الحساب', style: ts(17, 700, p.ink)),
        content: Text(
          'هيتم مسح بيانات المحل الحالية من هذا التلفون (الفواتير، الأصناف، العملاء، '
          'المخزون، المصروفات، الورديات)، ويبدأ محل فاضي على الحساب الجديد. '
          'النسخة السحابية للمحل القديم تبقى كما هي على حسابها الأصلي.',
          style: ts(13.5, 500, p.ink2, height: 1.8),
        ),
        actions: [
          TextButton(
            key: const Key('mismatch_fresh_cancel'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('رجوع', style: ts(14, 600, p.ink2)),
          ),
          TextButton(
            key: const Key('mismatch_fresh_ok'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text('ابدأ محلاً جديداً', style: ts(14, 700, p.bad)),
          ),
        ],
      ),
    );
    if (ok == true) await c.startFresh();
  }

  /// تأكيد قبل الاسترجاع: المستخدم يشوف إيه اللي هيرجع قبل ما يوافق.
  /// تأكيد واحد قبل أول رفع: الأرقام اللي هتطلع للسحابة، وبعدها بس يبدأ.
  Future<void> _bootstrap(SyncController c) async {
    final p = Pal.of(context);
    await c.loadBootstrapRows();
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('رفع بيانات المحل للسحابة', style: ts(17, 700, p.ink)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('اللي هيرتفع من التلفون:', style: ts(13.5, 500, p.ink2, height: 1.7)),
            const SizedBox(height: 8),
            Text('${iso(c.localInvoices)} فاتورة، ${iso(c.localItems)} صنف، '
                '${iso(c.localCustomers)} عميل', style: ts(14, 700, p.ink)),
            const SizedBox(height: 10),
            Text('دي أول مرة بيانات المحل تطلع للسحابة، فبتترفع مرة واحدة بس. '
                'لو الرفع وقف في النص، الباقي بيفضل محفوظ على التلفون ونكمّل من عنده.',
                style: ts(13, 500, p.ink2, height: 1.8)),
          ],
        ),
        actions: [
          TextButton(
            key: const Key('bootstrap_cancel'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('مش دلوقتي', style: ts(14, 600, p.ink2)),
          ),
          TextButton(
            key: const Key('bootstrap_ok'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text('ارفع البيانات', style: ts(14, 700, p.acc)),
          ),
        ],
      ),
    );
    if (ok == true) await c.runBootstrap();
  }

  Future<bool?> _confirmRestore(ParsedBackup backup) {
    final p = Pal.of(context);
    final when = backup.exportedAt == null ? '' : ' بتاريخ ${_dateOf(backup.exportedAt!)}';
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('استرجاع نسخة من بياناتك', style: ts(17, 700, p.ink)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('النسخة$when فيها:', style: ts(13.5, 500, p.ink2, height: 1.7)),
            const SizedBox(height: 8),
            Text('${iso(backup.countOf('invoices'))} فاتورة، '
                '${iso(backup.countOf('items'))} صنف، '
                '${iso(backup.countOf('customers'))} عميل',
                style: ts(14, 700, p.ink)),
            const SizedBox(height: 10),
            Text('هيتم استبدال بيانات المحل الحالية ببيانات النسخة. لو محتاج تحتفظ '
                    'باللي على الجهاز، نزّل نسخة منه الأول.',
                style: ts(12.5, 500, p.ink2, height: 1.7)),
          ],
        ),
        actions: [
          TextButton(
            key: const Key('restore_cancel'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('إلغاء', style: ts(14, 600, p.ink2)),
          ),
          TextButton(
            key: const Key('restore_confirm'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text('استرجاع', style: ts(14, 700, p.acc)),
          ),
        ],
      ),
    );
  }

  String _dateOf(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.day}/${d.month}/${d.year} ${two(d.hour)}:${two(d.minute)}';
  }

  String _sizeOf(File f) {
    try {
      final kb = (f.lengthSync() / 1024).round();
      return kb < 1024 ? '$kb كيلوبايت' : '${(kb / 1024).toStringAsFixed(1)} ميجابايت';
    } catch (_) {
      return 'ملف واحد';
    }
  }

  // ---------- شاشة النتيجة بعد «زامن الآن» ----------

  /// سطر واحد قصير: قد إيه تعديلات اترفعت واتنزلت.
  String _countsLine(SyncController c) {
    final up = c.pushed;
    final down = c.pulled;
    if (up == 0 && down == 0) return 'بياناتك محدّثة بالفعل، ولا يوجد جديد.';
    return 'تم رفع ${iso(up)} وتنزيل ${iso(down)} من التعديلات.';
  }

  Widget _result(BuildContext context, Pal p, SyncController c) {
    final ok = c.outcome == SyncOutcome.success;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
          child: Column(
            children: [
              const Spacer(),
              Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                    color: ok ? p.okSoft : p.badSoft, borderRadius: BorderRadius.circular(32)),
                child: Center(
                  child: WSym(ok ? 'check' : 'error',
                      size: 46, color: ok ? p.ok : p.bad, weight: 500),
                ),
              ),
              const SizedBox(height: 22),
              Text(ok ? 'تمت المزامنة بنجاح' : 'لم تكتمل المزامنة',
                  key: const Key('sync_result_title'),
                  textAlign: TextAlign.center,
                  style: ts(24, 700, p.ink, spacing: -0.5)),
              const SizedBox(height: 10),
              Text(
                ok ? _countsLine(c) : (c.failureMessage ?? ''),
                key: const Key('sync_result_line'),
                textAlign: TextAlign.center,
                style: ts(14, 500, ok ? p.ink2 : p.ink, height: 1.7),
              ),
              if (!ok) ...[
                const SizedBox(height: 8),
                Text(c.failureHint ?? '',
                    key: const Key('sync_result_hint'),
                    textAlign: TextAlign.center,
                    style: ts(13, 500, p.ink2, height: 1.7)),
                const SizedBox(height: 14),
                WNote(
                  icon: 'lock',
                  text: 'شغلك كله محفوظ على التليفون، ولم يضِع منه شيء.',
                ),
              ],
              const Spacer(),
              if (!ok) ...[
                WBtn('حاول مرة أخرى',
                    key: const Key('sync_retry'),
                    icon: 'refresh',
                    onPressed: c.busy ? null : () => c.syncNow()),
                const SizedBox(height: 10),
              ],
              WBtn('رجوع للرئيسية',
                  key: const Key('sync_back_home'),
                  primary: ok,
                  onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst)),
            ],
          ),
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
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wordmark(size: 46, color: Colors.white),
                SizedBox(height: 8),
                Text('فواتيرك ومخزونك معك أينما كنت.',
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
                  hint: 'البريد الإلكتروني',
                  controller: _email,
                  ltr: true,
                ),
                if (DisposableEmail.isDisposable(_email.text)) ...[
                  const SizedBox(height: 6),
                  Text(SyncController.fakeEmailMessage,
                      key: const Key('sync_email_fake_hint'),
                      style: ts(12.5, 700, p.bad, height: 1.6)),
                ],
                const SizedBox(height: 12),
                _field(
                  key: const Key('sync_password'),
                  p: p,
                  icon: 'lock',
                  hint: 'كلمة المرور',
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
                                    content: Text('أدخل البريد الإلكتروني أولًا، ثم اضغط «نسيت كلمة المرور».')));
                                return;
                              }
                              await c.resetPassword(mail);
                            },
                      child: Text('نسيت كلمة المرور؟', style: ts(13.5, 600, p.acc)),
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
                const SizedBox(height: 18),
                _restoreBlock(p, big: false),
                const SizedBox(height: 14),
                _legalLinks(p),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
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
                Text('تسجيل الدخول بحساب جوجل', style: ts(16, 600, p.ink)),
              ],
            ),
          ),
        ),
      );

  Widget _createToggle(Pal p) {
    // الصياغة المعتمدة: «ليس لديك حساب؟» + لينك «إنشاء حساب جديد»،
    // وفي وضع التسجيل: «لديك حساب؟» + لينك «تسجيل الدخول». فصحى، من غير عامية.
    final q = _create ? 'لديك حساب؟ ' : 'ليس لديك حساب؟ ';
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
                PlasmaRoute<void>(builder: (_) => const PrivacyScreen()));
          }),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text('·', style: ts(13, 500, p.ink3)),
          ),
          _legalLink('شروط الاستخدام', p, () {
            Navigator.of(context).push(
                PlasmaRoute<void>(builder: (_) => const TermsScreen()));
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
