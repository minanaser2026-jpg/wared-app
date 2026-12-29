import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../app.dart';
import '../services/system_insets.dart';
import 'nav_metrics.dart';
import '../theme/theme.dart';
import '../theme/tokens.dart';
import 'screens/home_screen.dart';
import 'screens/invoices_screen.dart';
import 'screens/items_screen.dart';
import 'screens/reports_screen.dart';
import 'screens/staff_login_screen.dart';
import 'screens/new_invoice_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/store_setup_screen.dart';
import 'screens/update_screen.dart';
import '../services/updater.dart';
import 'widgets/update_notice.dart';
import 'widgets.dart';

class Shell extends StatefulWidget {
  final int initial;
  const Shell({super.key, this.initial = 0});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  late int _i = widget.initial;
  final GlobalKey<InvoicesScreenState> _invoicesKey = GlobalKey<InvoicesScreenState>();

  /// ارتفاع شريط التنقل المقيس — بيتمرر للتابات عشان تحسب مساحة آخر عنصر صح.
  final GlobalKey _navKey = GlobalKey();
  double _navH = 0;

  void _measureNav() {
    final box = _navKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final h = box.size.height;
    NavHeightScope.measured.value = h;
    if (h > 0 && (h - _navH).abs() > 0.5 && mounted) setState(() => _navH = h);
  }

  /// قفل تلقائي: لو موظف سايب الجهاز من غير لمس، الجلسة بتتقفل
  /// وترجع لشاشة الكود. صاحب المحل مش بيتقفل عليه حاجة.
  Timer? _idleTimer;
  static const _idleLimit = Duration(minutes: 3);

  void _bumpIdle() {
    final app = AppScope.of(context);
    if (!app.isStaff) return;
    _idleTimer?.cancel();
    _idleTimer = Timer(_idleLimit, _lockStaff);
  }

  void _lockStaff() {
    final app = AppScope.of(context);
    if (!app.isStaff || !mounted) return;
    app.signOutStaff();
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => const StaffLoginScreen(), fullscreenDialog: true));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      debugPrint('UPDATE> trigger=initState mounted=$mounted');
      if (!mounted) return;
      if (AppScope.of(context).store.name.isEmpty) {
        debugPrint('UPDATE> trigger=initState محلش فاضي — أونبوردنج');
        Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => const OnboardingScreen()));
        return;
      }
      _maybeAutoSync();
      _maybeShowUpdate();
      _updateTimer?.cancel();
      _updateTimer = Timer.periodic(const Duration(minutes: 10), (_) => _maybeShowUpdate(attempts: 1));
    });
  }

  /// أول ما المحل يبقى جاهز (بعد الأونبوردنج أو بعد الإعداد) بنعمل فحص التحديث
  /// حتى لو التطبيق اتفتح على الأونبوردنج — عشان الإشعار ما يضيعش في أول تشغيل.
  bool _updateCheckedAfterSetup = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_updateCheckedAfterSetup) return;
    if (AppScope.of(context).store.name.isEmpty) return;
    _updateCheckedAfterSetup = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      debugPrint('UPDATE> trigger=afterSetup mounted=$mounted');
      if (mounted) _maybeShowUpdate();
    });
  }

  /// فحص دوري والتطبيق شغال: الملف بيتغيّر في أي وقت، والإشعار لازم يظهر
  /// من غير ما المستخدم يقفل التطبيق ويفتحه.
  Timer? _updateTimer;

  @override
  void dispose() {
    _idleTimer?.cancel();
    _updateTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    // تغيير شريط التنقل أو تدوير الشاشة: نعيد قراءة مقاسات النظام ونبني من جديد.
    SystemInsets.refresh().then((_) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureNav());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // رجوع التطبيق للمقدمة = «فتح التطبيق» برضه: مزامنة تلقائية لو مفعّلة،
    // وفحص تحديث تاني — الملف بيتغيّر والنسخة الجديدة لازم تبان لوحدها.
    if (state == AppLifecycleState.resumed) {
      debugPrint('UPDATE> trigger=resume');
      _maybeAutoSync();
      _maybeShowUpdate();
    }
  }

  /// مزامنة تلقائية عند فتح التطبيق — بتشتغل بس لو المستخدم مسجّل دخول
  /// ومفعّل المزامنة التلقائية (الكنترولر بيتحقق من الاتنين).
  void _maybeAutoSync() {
    try {
      AppScope.of(context).sync.autoSyncNow();
    } catch (_) {
      // أي فشل هنا ميمنعش فتح التطبيق
    }
  }

  /// إشعار التحديث عند فتح التطبيق. بيتوقف خالص لو التطبيق متثبّت من جوجل بلاي،
  /// وبيحترم «لاحقًا» لنفس الإصدار.
  bool _checkingUpdate = false;

  /// محاولات الفحص عند الفتح: الملف بيتخدّم من كاش، فممكن أول قراءة ترجع
  /// نسخة قديمة — بنعيد المحاولة كام مرة بدل ما الإشعار يضيع.
  Future<void> _maybeShowUpdate({int attempts = 1}) async {
    debugPrint('UPDATE> check بدأ (attempts=$attempts, جاري=$_checkingUpdate)');
    if (_checkingUpdate) return;
    _checkingUpdate = true;
    try {
      final fromPlay = await Updater.installedFromPlay();
      debugPrint('UPDATE> fromPlay=$fromPlay mounted=$mounted');
      if (fromPlay) return;
      UpdateInfo? info;
      for (var i = 0; i < attempts; i++) {
        info = await Updater.check();
        if (info != null && info.isNewer) break;
        if (i < attempts - 1) await Future<void>.delayed(Duration(seconds: i == 0 ? 6 : 20));
      }
      final found = info;
      debugPrint('UPDATE> فحص: ${found == null ? 'مفيش رد' : '${found.version} مقابل ${found.installedVersion} newer=${found.isNewer} patch=${found.hasPatch} apk=${found.hasApk}'}');
      if (info == null || !info.isNewer) return;
      if (!info.hasPatch && !info.hasApk) return;
      final upd = found!;
      final skipped = await Updater.skippedVersion();
      debugPrint('UPDATE> متخطّى=$skipped');
      debugPrint('UPDATE> قرار=عرض الشيت (${upd.version})');
      if (skipped == upd.version) {
        debugPrint('UPDATE> قرار=متخطّى ($skipped)');
        return;
      }
      if (!mounted || Updater.noticeShown) {
        debugPrint('UPDATE> قرار=متخطّى (الشيت اتعرض من الجذر)');
        return;
      }
      Updater.noticeShown = true;
      await showUpdateNotice(
        context,
        upd,
        onNow: () {
          Navigator.of(context).pop();
          Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const UpdateScreen(autoStart: true)));
        },
        onLater: () {
          Updater.skipVersion(upd.version);
          Navigator.of(context).pop();
        },
      );
    } catch (_) {
      // أي فشل في الفحص ميوقفش فتح التطبيق
    } finally {
      _checkingUpdate = false;
    }
  }

  /// زر + في النص: فاتورة جديدة على طول (مش تاب).
  Future<void> _newInvoice() async {
    await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const NewInvoiceScreen()));
    _invoicesKey.currentState?.reload();
  }

  void go(int i) {
    final app = AppScope.of(context);
    // التقارير والأرباح لصاحب المحل أو موظف مسموح له صراحة.
    if (i == 4 && !app.canSeeProfit) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('التقارير مش متاحة في الجلسة دي. صاحب المحل يقدر يفتحها.')));
      return;
    }
    setState(() => _i = i);
    // التابات بتفضل حيّة (IndexedStack)، فقائمة الفواتير لازم تقرا تاني لما تتفتح،
    // وإلا فاتورة اتسجلت من تاب تاني مش هتظهر.
    if (i == 1) _invoicesKey.currentState?.reload();
  }

  /// زر الرجوع في أندرويد: جوه التطبيق بيرجع خطوة، وعلى الرئيسية بيسأل الأول.
  Future<bool> _confirmExit() async {
    final r = await showDialog<bool>(
      useSafeArea: true,
      context: context,
      builder: (ctx) {
        final p = Pal.of(ctx);
        return AlertDialog(
          backgroundColor: p.surf,
          title: Text('تحب تقفل وارد ون؟', style: ts(16, 700, p.ink)),
          content: Text('شغلك كله محفوظ على التليفون.',
              style: ts(13, 500, p.ink2)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text('كمّل شغل', style: ts(13.5, 600, p.acc)),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text('اقفل', style: ts(13.5, 600, p.ink2)),
            ),
          ],
        );
      },
    );
    return r ?? false;
  }

  Future<void> _onBack() async {
    // لو إحنا في تاب تاني، الرجوع يرجّع للرئيسية الأول
    if (_i != 0) {
      setState(() => _i = 0);
      return;
    }
    if (await _confirmExit()) {
      await SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    // متابعة حالة التطبيق هنا كمان: أي تغيير في بيانات المحل لازم يعيد بناء
    // الشل وكل تاباته (الرئيسية أولهم) على طول.
    final app = AppScope.watch(context);
    final pages = [
      HomeScreen(onNavigate: go),
      InvoicesScreen(key: _invoicesKey, onNavigate: go),
      const SizedBox.shrink(),
      ItemsScreen(onNavigate: go),
      const ReportsScreen(),
    ];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _onBack();
      },
      child: Scaffold(
        // الجسم بيقف فوق شريط التنقل: مفيش أي محتوى بيتغطى بالشريط في أي وضع تمرير.
        extendBody: false,
        body: Listener(
          onPointerDown: (_) => _bumpIdle(),
          child: NavHeightScope(
          height: _navH,
          child: Builder(builder: (ctx) {
            WidgetsBinding.instance.addPostFrameCallback((_) => _measureNav());
            // مفتاح بإصدار البيانات: استرجاع نسخة بيعيد بناء التابات فتقرا
            // البيانات الجديدة بدل ما تفضل زي ما كانت.
            return KeyedSubtree(
              key: ValueKey<int>(app.dataVersion),
              child: IndexedStack(index: _i, children: pages),
            );
          }),
          ),
        ),
        bottomNavigationBar: KeyedSubtree(
          key: _navKey,
          child: NavBar(
              index: _i,
              onTap: go,
              onAdd: _newInvoice,
              showReports: app.canSeeProfit),
        ),
      ),
    );
  }
}

class NavBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  final VoidCallback? onAdd;

  /// تاب التقارير بيظهر لصاحب المحل أو لموظف مسموح له بالأرباح بس.
  final bool showReports;
  const NavBar({super.key, required this.index, required this.onTap, this.onAdd,
      this.showReports = true});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final items = [
      ('home', 'الرئيسية'),
      ('receipt_long', 'الفواتير'),
      ('', ''),
      ('inventory', 'الأصناف'),
      ('monitoring', 'التقارير'),
    ];
    return Padding(
      padding: EdgeInsets.only(left: 14, right: 14, bottom: SystemInsets.bottomOf(context) + 10),
      child: Container(
        height: 72,
        decoration: BoxDecoration(
          color: p.surf,
          borderRadius: BorderRadius.circular(T.rNav),
          border: Border.all(color: T.hair(p.brightness)),
          boxShadow: const [
            BoxShadow(color: Color(0x0F0B1220), offset: Offset(0, 2), blurRadius: 6),
            BoxShadow(color: Color(0x660B1220), offset: Offset(0, 22), blurRadius: 44, spreadRadius: -28),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            for (var i = 0; i < items.length; i++)
              if (i == 4 && !showReports)
                const SizedBox.shrink()
              else if (i == 2)
                // التحريك بره الـGestureDetector: لو جواه، منطقة اللمس والـsemantics
                // بتفضل في مكانها الأصلي والرسم بس هو اللي بيتحرك (٢١ بكسل على 1080).
                Transform.translate(
                  offset: const Offset(0, -8),
                  child: GestureDetector(
                    key: const Key('nav_tab_2'),
                    onTap: onAdd ?? () => onTap(2),
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: p.acc,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: p.surf, width: 3),
                        boxShadow: const [
                          BoxShadow(color: Color(0x552549FF), offset: Offset(0, 6), blurRadius: 16, spreadRadius: -6)
                        ],
                      ),
                      child: Center(child: WSym('add', size: 22, color: p.accInk)),
                    ),
                  ),
                )
              else
                Expanded(
                  child: GestureDetector(
                    key: Key('nav_tab_$i'),
                    onTap: () => onTap(i),
                    behavior: HitTestBehavior.opaque,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        WSym(items[i].$1,
                            size: 24, color: i == index ? p.acc : p.ink3, fill: i == index ? 1 : 0),
                        const SizedBox(height: 3),
                        Text(items[i].$2,
                            style: TextStyle(
                                fontSize: 10.5,
                                fontFamily: 'Rubik',
                                fontWeight: FontWeight.w600,
                                color: i == index ? p.acc : p.ink3)),
                      ],
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
