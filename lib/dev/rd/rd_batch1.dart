import 'package:flutter/material.dart';
import '../../ui/widgets.dart';
import 'rd_kit.dart';
import 'rd_pad.dart';

/// الدفعة الأولى: الدخول والإعداد (٦ شاشات).

Widget rdLaunch(Rd p) => RdBg(
      p: p,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            children: [
              const Spacer(flex: 3),
              Container(
                width: 96, height: 96,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(30),
                  gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft,
                      colors: [Color(0xFFF3D992), Color(0xFFD6A43C)]),
                  boxShadow: [BoxShadow(color: p.gold.withValues(alpha: 0.45), blurRadius: 40, spreadRadius: 2)],
                ),
                child: const Icon(Icons.receipt_long_rounded, size: 46, color: Color(0xFF1B1408)),
              ),
              const SizedBox(height: 26),
              Text('وارد ون', style: rdT(38, FontWeight.w700, p.ink, h: 1.1, ls: -0.5)),
              const SizedBox(height: 10),
              Text('فواتير ومخزون للمحلات الصغيرة', style: rdT(14, FontWeight.w400, p.ink2)),
              const Spacer(flex: 4),
              Container(
                height: 3, width: 132,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(2),
                  gradient: LinearGradient(colors: [p.gold.withValues(alpha: 0.15), p.gold, p.gold.withValues(alpha: 0.15)]),
                ),
              ),
              const SizedBox(height: 18),
              Text('بيبدأ', style: rdT(12, FontWeight.w400, p.ink3)),
              const SizedBox(height: 34),
            ],
          ),
        ),
      ),
    );

Widget rdOnboarding(Rd p) => RdBg(
      p: p,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Text('تخطّي', style: rdT(13, FontWeight.w500, p.ink3)),
                const Spacer(),
                Row(children: [
                  for (var i = 0; i < 3; i++)
                    Container(
                      width: i == 0 ? 22 : 7, height: 7,
                      margin: const EdgeInsets.only(left: 6),
                      decoration: BoxDecoration(
                        color: i == 0 ? p.gold : p.line,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ]),
              ]),
              const Spacer(),
              Stack(alignment: Alignment.center, children: [
                Positioned(child: RdGlow(color: p.gold, size: 340, opacity: p.dark ? 0.26 : 0.22)),
                Transform.rotate(
                  angle: -0.06,
                  child: RdHeroCard(
                    p: p,
                    pad: const EdgeInsets.fromLTRB(22, 20, 22, 22),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Container(
                          width: 34, height: 34,
                          decoration: BoxDecoration(color: p.gold.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(11)),
                          child: WSym('receipt_long', size: 18, color: p.gold),
                        ),
                        const Spacer(),
                        Text('1204', style: rdT(13, FontWeight.w600, p.ink3)),
                      ]),
                      const SizedBox(height: 22),
                      Text('480.00', style: rdT(46, FontWeight.w700, p.ink, h: 1)),
                      const SizedBox(height: 6),
                      Text('جنيهًا — مدفوعة الآن', style: rdT(13, FontWeight.w400, p.ink2)),
                      const SizedBox(height: 18),
                      Container(height: 1, color: p.line),
                      const SizedBox(height: 14),
                      Row(children: [
                        WSym('check_circle', size: 16, color: p.ok),
                        const SizedBox(width: 6),
                        Text('تم الحفظ على الجهاز', style: rdT(12, FontWeight.w500, p.ink2)),
                      ]),
                    ]),
                  ),
                ),
              ]),
              const Spacer(),
              Text('أصدر فاتورة في ثوانٍ', style: rdT(30, FontWeight.w700, p.ink, h: 1.2)),
              const SizedBox(height: 12),
              Text('فاتورة، إيصال، ورمز تحقق — كل ذلك من هاتفك دون إنترنت.',
                  style: rdT(14, FontWeight.w400, p.ink2, h: 1.6)),
              const SizedBox(height: 28),
              RdButton(p: p, label: 'ابدأ الآن', icon: 'arrow_back'),
            ],
          ),
        ),
      ),
    );

Widget rdStoreSetup(Rd p) {
  const types = [
    ('بقالة', 'storefront'),
    ('صيدلية', 'medication'),
    ('ملابس', 'checkroom'),
    ('مطعم', 'restaurant'),
    ('قطع غيار', 'settings'),
    ('أخرى', 'more_horiz'),
  ];
  return RdBg(
    p: p,
    child: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          RdTopBar(p: p, title: 'إعداد المحل', back: true),
          const SizedBox(height: 26),
          Text('إيه نوع محلّك؟', style: rdT(27, FontWeight.w700, p.ink, h: 1.2)),
          const SizedBox(height: 8),
          Text('بنظبّط المصطلحات والوحدات على حسب نوعه.', style: rdT(13, FontWeight.w400, p.ink2)),
          const SizedBox(height: 22),
          Expanded(
            child: GridView.count(
              crossAxisCount: 3,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.98,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (var i = 0; i < types.length; i++)
                  Container(
                    decoration: BoxDecoration(
                      color: i == 0 ? p.goldSoft : p.surf,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: i == 0 ? p.gold : p.line, width: i == 0 ? 1.6 : 1),
                    ),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      WSym(types[i].$2, size: 28, color: i == 0 ? p.gold : p.ink2, fill: i == 0 ? 1 : 0),
                      const SizedBox(height: 10),
                      Text(types[i].$1, style: rdT(13, i == 0 ? FontWeight.w700 : FontWeight.w500, i == 0 ? p.ink : p.ink2)),
                    ]),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          RdField(p: p, label: 'اسم المحل', hint: 'مثال: بقالة النور', value: 'بقالة النور', big: true),
          const SizedBox(height: 20),
          RdButton(p: p, label: 'يلا نبدأ', icon: 'arrow_back'),
        ]),
      ),
    ),
  );
}

Widget rdJoinShop(Rd p) => RdBg(
      p: p,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            RdTopBar(p: p, title: 'الانضمام لمحل', back: true),
            const SizedBox(height: 26),
            Text('عندي محل', style: rdT(27, FontWeight.w700, p.ink)),
            const SizedBox(height: 8),
            Text('اكتب اسمك زي ما صاحب المحل يعرفه، وكود المحل اللي بعتهولك.',
                style: rdT(13, FontWeight.w400, p.ink2, h: 1.6)),
            const SizedBox(height: 24),
            RdField(p: p, label: 'اسمك عند صاحب المحل', hint: 'مثال: محمد', value: 'محمد'),
            const SizedBox(height: 22),
            Text('كود المحل', style: rdT(13, FontWeight.w600, p.ink2)),
            const SizedBox(height: 10),
            RdCard(
              p: p,
              pad: const EdgeInsets.symmetric(vertical: 24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < 6; i++)
                    Container(
                      width: 38, height: 46,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: p.surf2,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: i < 3 ? p.gold : p.line),
                      ),
                      child: Text(i < 3 ? ['١', '٢', '٣'][i] : '',
                          style: rdT(20, FontWeight.w700, p.ink)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: p.accSoft, borderRadius: BorderRadius.circular(16)),
              child: Row(children: [
                WSym('info', size: 18, color: p.acc),
                const SizedBox(width: 8),
                Expanded(child: Text('بعتناه لصاحب المحل. أول ما يوافق، الشاشة دي هتكمّل لوحدها.',
                    style: rdT(12, FontWeight.w400, p.dark ? p.acc : p.acc, h: 1.6))),
              ]),
            ),
            const Spacer(),
            RdButton(p: p, label: 'ابعت الطلب', icon: 'send'),
          ]),
        ),
      ),
    );

Widget rdEmployeeSession(Rd p) => RdBg(
      p: p,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Container(
                width: 40, height: 40,
                decoration: BoxDecoration(color: p.surf2, borderRadius: BorderRadius.circular(14), border: Border.all(color: p.line)),
                child: WSym('storefront', size: 20, color: p.ink2),
              ),
              const SizedBox(width: 12),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('بقالة النور', style: rdT(15, FontWeight.w600, p.ink)),
                Text('الوردية الصباحية', style: rdT(11, FontWeight.w400, p.ink3)),
              ]),
            ]),
            const SizedBox(height: 26),
            Text('مين بيبيع؟', style: rdT(27, FontWeight.w700, p.ink)),
            const SizedBox(height: 6),
            Text('اختار اسمك واكتب كودك', style: rdT(13, FontWeight.w400, p.ink2)),
            const SizedBox(height: 16),
            SizedBox(
              height: 42,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (var i = 0; i < 3; i++)
                  Container(
                    margin: const EdgeInsets.only(left: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == 0 ? p.goldSoft : p.surf,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: i == 0 ? p.gold : p.line),
                    ),
                    child: Text(['محمد', 'سارة', 'صاحب المحل'][i],
                        style: rdT(13, i == 0 ? FontWeight.w700 : FontWeight.w500, i == 0 ? p.ink : p.ink2)),
                  ),
              ]),
            ),
            const SizedBox(height: 22),
            RdDots(p: p, filled: 3),
            const Spacer(),
            RdPad(p: p),
            const SizedBox(height: 10),
            RdButton(p: p, label: 'دخول'),
          ]),
        ),
      ),
    );

Widget rdAdminGate(Rd p) => RdBg(
      p: p,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            RdTopBar(p: p, title: 'لوحة الإدارة', back: true),
            const Spacer(),
            Center(
              child: Container(
                width: 76, height: 76,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(colors: [p.gold.withValues(alpha: 0.9), p.gold.withValues(alpha: 0.5)]),
                  boxShadow: [BoxShadow(color: p.gold.withValues(alpha: 0.4), blurRadius: 34)],
                ),
                child: Icon(Icons.lock_outline_rounded, size: 34, color: p.dark ? const Color(0xFF1B1408) : Colors.white),
              ),
            ),
            const SizedBox(height: 22),
            Text('اكتب كود صاحب المحل', textAlign: TextAlign.center, style: rdT(22, FontWeight.w700, p.ink)),
            const SizedBox(height: 8),
            Text('هذا الكود يفتح لوحة الإدارة فقط، ولا يغيّر وضع البيع.',
                textAlign: TextAlign.center, style: rdT(12, FontWeight.w400, p.ink2, h: 1.6)),
            const SizedBox(height: 22),
            RdDots(p: p, filled: 0),
            const Spacer(),
            RdPad(p: p),
            const SizedBox(height: 10),
            RdButton(p: p, label: 'دخول', soft: true),
          ]),
        ),
      ),
    );
