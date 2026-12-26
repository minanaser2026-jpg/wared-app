import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../app.dart';
import '../../core/format.dart';
import '../../data/billing.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key});
  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  late final BillingService b = BillingService();

  @override
  void initState() {
    super.initState();
    b.init();
    b.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    b.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final app = AppScope.of(context);
    final active = b.hasActive;
    final renew = b.renewalDate;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 20),
                children: [
                  WHeader(
                    title: 'الاشتراك',
                    subtitle: 'خطة المحل · شهري',
                  ),
                  if (b.loading)
                    const Padding(padding: EdgeInsets.all(30), child: CircularProgressIndicator())
                  else ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: WCard(
                        radius: T.rHero,
                        gradient: active ? p.heroGrad : null,
                        color: active ? null : p.acc,
                        shadow: false,
                        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(active ? 'اشتراكك نشط' : 'لا اشتراك نشط',
                                    style: ts(12.5, 600, active ? T.heroDim : p.accInk)),
                                const Spacer(),
                                if (active)
                                  const WPill('متجدد تلقائيًا', kind: PillKind.gh)
                                else
                                  WPill(b.storeAvailable ? 'جاهز' : 'المتجر غير متاح',
                                      kind: PillKind.gh),
                              ],
                            ),
                            const SizedBox(height: 10),
                            if (b.product != null)
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(b.product!.price,
                                      style: ts(34, 700, Colors.white, spacing: -1.2),
                                      textDirection: TextDirection.ltr),
                                  const SizedBox(width: 6),
                                  Text('/ شهريًا', style: ts(14, 600, T.heroDim)),
                                ],
                              )
                            else
                              Text(
                                b.storeAvailable
                                    ? 'الخطة غير منشورة بعد على جوجل بلاي'
                                    : 'المتجر غير متاح على هذا الجهاز',
                                style: ts(15, 600, Colors.white),
                              ),
                            if (active && renew != null) ...[
                              const SizedBox(height: 14),
                              Container(height: 1, color: T.heroLine),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  _kv('التجديد', arDate(renew), active),
                                  const SizedBox(width: 24),
                                  _kv('وسيلة الدفع', 'جوجل بلاي', active),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (b.error != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: WNote(icon: 'error', text: b.error!),
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: WCard(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                        child: Column(
                          children: [
                            SRow(
                              icon: 'check_circle',
                              iconKind: PillKind.ok,
                              title: 'المشمول في الاشتراك',
                              subtitle: b.product == null
                                  ? 'تظهر المزايا من جوجل بلاي عند نشر الخطة'
                                  : b.product!.description,
                            ),
                            const WDivider(),
                            SRow(
                              icon: 'receipt_long',
                              iconKind: PillKind.ne,
                              title: 'سجل المدفوعات',
                              subtitle: 'يُدار من حسابك في جوجل بلاي',
                              showChevron: true,
                              onTap: _manage,
                            ),
                            const WDivider(),
                            SRow(
                              icon: 'restore',
                              iconKind: PillKind.ne,
                              title: 'استعادة عملية شراء',
                              subtitle: 'لمن اشترك سابقًا على حساب آخر',
                              showChevron: true,
                              onTap: b.restore,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
                        decoration: BoxDecoration(
                            color: p.surf2, borderRadius: BorderRadius.circular(T.rField)),
                        child: Text(
                          'يتجدد الاشتراك تلقائيًا كل شهر بالسعر نفسه حتى تلغيه من جوجل بلاي ← الاشتراكات، '
                          'ويسري الإلغاء من الدورة التالية. بياناتك ملكك: عند انتهاء الاشتراك تظل إمكانية الاطلاع والتصدير متاحة، '
                          'ويتوقف إنشاء فواتير جديدة فقط.',
                          style: ts(12, 500, p.ink2, height: 1.65),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (!b.loading)
              BottomBar(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    WBtn(
                      active ? 'إدارة الاشتراك' : 'ابدأ الاشتراك',
                      onPressed: active
                          ? _manage
                          : (b.product == null || b.purchasing ? null : b.buy),
                    ),
                    const SizedBox(height: 8),
                    Text('الدفع والتجديد يتمّان عبر جوجل بلاي',
                        style: ts(11.5, 500, Pal.of(context).ink3)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _kv(String k, String v, bool active) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(k, style: ts(11.5, 500, T.heroDim)),
            const SizedBox(height: 4),
            Text(v, style: ts(14, 600, Colors.white)),
          ],
        ),
      );

  Future<void> _manage() async {
    final uri = Uri.parse(
        'https://play.google.com/store/account/subscriptions?sku=${BillingService.planId}&package=com.wared.app');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
