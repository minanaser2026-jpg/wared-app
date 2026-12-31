import 'package:flutter/material.dart';
import 'rd_kit.dart';
import 'rd_pad.dart';

/// الدفعة الأولى: الدخول والإعداد (٦ شاشات) — لغة المرجع.

Widget rdLaunch() => RdPage(
      topLeft: 'وارد ون',
      topRight: 'نسخة 1.0.36',
      bottomLeft: 'فواتير ومخزون',
      bottomRight: 'يعمل دون إنترنت',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Spacer(flex: 5),
          const RdLabel('وارد ون'),
          const SizedBox(height: 14),
          const RdTitle('فاتورة\nفي ثوانٍ', size: 58),
          const SizedBox(height: 18),
          Text('فواتير ومخزون للمحلات الصغيرة، من غير إنترنت.',
              style: serif(15, Rc.grey, h: 1.5)),
          const Spacer(flex: 4),
          Row(children: [
            Container(width: 64, height: 2, color: Rc.orangeHot),
            const SizedBox(width: 10),
            Text('جارٍ التحضير', style: mono(8, Rc.grey, ls: 2)),
          ]),
          const SizedBox(height: 26),
        ],
      ),
    );

Widget rdOnboarding() => RdPage(
      topLeft: 'أول تشغيل',
      topRight: '01 / 03',
      bottomLeft: 'تخطّي',
      step: 0, total: 3,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 26),
          const RdLabel('وارد ون'),
          const SizedBox(height: 12),
          const RdTitle('أصدر فاتورة\nفي ثوانٍ', size: 46),
          const SizedBox(height: 26),
          Stack(
            alignment: Alignment.center,
            children: [
              const Positioned(child: DotField(size: 250, opacity: 0.55)),
              Column(children: [
                const RdHeroNumber(value: '480.00', unit: 'ج.م', size: 72, alignEnd: true),
                const SizedBox(height: 10),
                Text('آخر فاتورة اليوم', style: mono(8.5, Rc.grey, ls: 1.8)),
              ]),
            ],
          ),
          const Spacer(),
          Text('فاتورة، إيصال، ورمز تحقق — كل ذلك من هاتفك دون إنترنت.',
              style: serif(15, Rc.grey, h: 1.6)),
          const SizedBox(height: 22),
          const RdAction('ابدأ الآن'),
          const SizedBox(height: 18),
        ],
      ),
    );

Widget rdStoreSetup() {
  const types = ['بقالة', 'صيدلية', 'ملابس', 'مطعم', 'قطع غيار', 'أخرى'];
  return RdPage(
    topLeft: 'إعداد المحل',
    topRight: '01 / 03',
    bottomLeft: 'خطوة 1 من 3',
    step: 0, total: 3,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        const RdLabel('إعداد المحل'),
        const SizedBox(height: 12),
        const RdTitle('إيه نوع\nمحلّك؟', size: 44),
        const SizedBox(height: 22),
        Expanded(
          child: Column(
            children: [
              for (var i = 0; i < types.length; i++)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: const BorderSide(color: Rc.hair),
                      right: i == 0 ? const BorderSide(color: Rc.orangeHot, width: 2) : BorderSide.none,
                    ),
                  ),
                  child: Row(children: [
                    Text(types[i], style: serif(21, i == 0 ? Rc.white : Rc.grey, h: 1.1)),
                    const Spacer(),
                    if (i == 0) Text('مختار', style: mono(8, Rc.orangeHot, ls: 1.6)),
                  ]),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const RdInput(label: 'اسم المحل', hint: 'مثال: بقالة النور', value: 'بقالة النور', big: true),
        const SizedBox(height: 22),
        const RdAction('يلا نبدأ'),
        const SizedBox(height: 18),
      ],
    ),
  );
}

Widget rdJoinShop() => RdPage(
      topLeft: 'الانضمام لمحل',
      topRight: 'طلب',
      bottomLeft: 'بانتظار موافقة صاحب المحل',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 24),
          const RdLabel('الانضمام لمحل'),
          const SizedBox(height: 12),
          const RdTitle('عندي محل', size: 44),
          const SizedBox(height: 14),
          Text('اكتب اسمك زي ما صاحب المحل يعرفه، وكود المحل اللي بعتهولك.',
              style: serif(14, Rc.grey, h: 1.6)),
          const SizedBox(height: 26),
          const RdInput(label: 'اسمك عند صاحب المحل', hint: 'مثال: محمد', value: 'محمد'),
          const SizedBox(height: 26),
          Text('كود المحل', style: mono(8.5, Rc.grey, ls: 1.6)),
          const SizedBox(height: 14),
          const RdSlots(filled: 3),
          const SizedBox(height: 26),
          Container(
            padding: const EdgeInsets.only(right: 12),
            decoration: const BoxDecoration(border: Border(right: BorderSide(color: Rc.orange, width: 2))),
            child: Text('بعتناه لصاحب المحل. أول ما يوافق، الشاشة دي هتكمّل لوحدها.',
                style: serif(13, Rc.grey, h: 1.6)),
          ),
          const Spacer(),
          const RdAction('ابعت الطلب'),
          const SizedBox(height: 18),
        ],
      ),
    );

Widget rdEmployeeSession() => RdPage(
      topLeft: 'بقالة النور',
      topRight: 'وردية صباحية',
      bottomLeft: 'اختر اسمك',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 22),
          const RdLabel('بداية الوردية'),
          const SizedBox(height: 12),
          const RdTitle('مين بيبيع؟', size: 42),
          const SizedBox(height: 16),
          Row(children: [
            for (var i = 0; i < 3; i++)
              Padding(
                padding: const EdgeInsets.only(left: 18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(['محمد', 'سارة', 'صاحب المحل'][i],
                      style: serif(16, i == 0 ? Rc.white : Rc.grey, h: 1.1)),
                  const SizedBox(height: 6),
                  Container(height: 1.5, width: 46, color: i == 0 ? Rc.orangeHot : Rc.hairStrong),
                ]),
              ),
          ]),
          const SizedBox(height: 26),
          const RdSlots(filled: 3),
          const Spacer(),
          const RdPad(),
          const SizedBox(height: 14),
          const RdAction('دخول'),
          const SizedBox(height: 16),
        ],
      ),
    );

Widget rdAdminGate() => RdPage(
      topLeft: 'لوحة الإدارة',
      topRight: 'كود صاحب المحل',
      bottomLeft: 'هذا الكود لا يغيّر وضع البيع',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 26),
          const RdLabel('لوحة الإدارة'),
          const SizedBox(height: 12),
          const RdTitle('اكتب كود\nصاحب المحل', size: 40),
          const SizedBox(height: 12),
          Text('الموظفون يدخلون بكوداتهم من شاشة البيع.',
              style: serif(13, Rc.grey, h: 1.6)),
          const SizedBox(height: 30),
          const RdSlots(filled: 0),
          const Spacer(),
          const RdPad(),
          const SizedBox(height: 14),
          const RdAction('دخول', outline: true),
          const SizedBox(height: 16),
        ],
      ),
    );
