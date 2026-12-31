import 'package:flutter/material.dart';
import 'rd_kit.dart';

/// الدفعة التانية: الأربع تابات.

Widget _statsRow(List<(String, String, Color?)> items) => Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) Container(width: 1, height: 30, color: Rc.hair),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: i == 0 ? 0 : 14, left: 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(items[i].$2, style: serif(19, items[i].$3 ?? Rc.white, h: 1.05, ls: -0.3)),
                const SizedBox(height: 5),
                Text(items[i].$1, style: mono(7.5, Rc.grey, ls: 1.2)),
              ]),
            ),
          ),
        ],
      ],
    );

Widget rdHome() => RdPage(
      topLeft: 'بقالة النور',
      topRight: '09:41',
      bottomLeft: 'مساء الخير',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(top: 18),
              children: [
                const RdLabel('مبيعات اليوم'),
                const SizedBox(height: 10),
                const RdTitle('مساء الخير،\nمحمد', size: 38),
                const SizedBox(height: 4),
                Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    const Positioned(left: -60, child: DotField(size: 230, opacity: 0.45)),
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const RdHeroNumber(value: '4,250', unit: 'ج.م', size: 64),
                        const SizedBox(height: 6),
                        Text('18 فاتورة اليوم', style: mono(8.5, Rc.grey, ls: 1.6)),
                      ]),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                const RdRule(),
                const SizedBox(height: 14),
                _statsRow(const [
                  ('عدد الفواتير', '18', null),
                  ('متوسط الفاتورة', '236', null),
                  ('مستحق', '1,120', Rc.orangeLite),
                ]),
                const SizedBox(height: 18),
                const RdRule(),
                const SizedBox(height: 16),
                Row(children: [
                  const RdLabel('آخر الفواتير'),
                  const Spacer(),
                  Text('الكل', style: mono(8, Rc.grey, ls: 1.4)),
                ]),
                const SizedBox(height: 2),
                const RdLine(title: 'فاتورة 1042', sub: 'عميل نقدي', value: '620.00', tag: 'مدفوعة', tagColor: Rc.orangeLite),
                const RdLine(title: 'فاتورة 1041', sub: 'أحمد سعيد', value: '310.00', tag: 'آجلة'),
                const RdLine(title: 'فاتورة 1040', sub: 'عميل نقدي', value: '85.50', tag: 'مدفوعة', tagColor: Rc.orangeLite, last: true),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.only(right: 12, top: 2, bottom: 2),
                  decoration: const BoxDecoration(border: Border(right: BorderSide(color: Rc.orange, width: 2))),
                  child: Row(children: [
                    Text('3 أصناف قربت تخلص', style: serif(15, Rc.white, h: 1.2)),
                    const Spacer(),
                    Text('راجع المخزون', style: mono(8, Rc.orange, ls: 1.2)),
                  ]),
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
          const RdNav(active: 0),
        ],
      ),
    );

Widget rdInvoices() => RdPage(
      topLeft: 'الفواتير',
      topRight: 'اليوم',
      bottomLeft: '18 فاتورة',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(top: 18),
              children: [
                const RdLabel('إجمالي اليوم'),
                const SizedBox(height: 10),
                const RdHeroNumber(value: '4,250', unit: 'ج.م', size: 56),
                const SizedBox(height: 18),
                Row(children: [
                  for (var i = 0; i < 4; i++)
                    Padding(
                      padding: const EdgeInsets.only(left: 16),
                      child: Column(children: [
                        Text(['الكل', 'مدفوعة', 'آجلة', 'مرتجعة'][i],
                            style: serif(15, i == 0 ? Rc.white : Rc.grey, h: 1.1)),
                        const SizedBox(height: 6),
                        Container(height: 1.5, width: 40, color: i == 0 ? Rc.orangeHot : Colors.transparent),
                      ]),
                    ),
                ]),
                const SizedBox(height: 8),
                const RdRule(),
                const SizedBox(height: 4),
                const RdLine(title: 'فاتورة 1042', sub: 'عميل نقدي · 09:38', value: '620.00', tag: 'مدفوعة', tagColor: Rc.orangeLite),
                const RdLine(title: 'فاتورة 1041', sub: 'أحمد سعيد · 09:12', value: '310.00', tag: 'آجلة'),
                const RdLine(title: 'فاتورة 1040', sub: 'عميل نقدي · 08:55', value: '85.50', tag: 'مدفوعة', tagColor: Rc.orangeLite),
                const RdLine(title: 'فاتورة 1039', sub: 'منى حسن · 08:31', value: '1,240.00', tag: 'مدفوعة', tagColor: Rc.orangeLite),
                const RdLine(title: 'فاتورة 1038', sub: 'عميل نقدي · 08:04', value: '42.00', tag: 'مرتجعة', last: true),
              ],
            ),
          ),
          const RdNav(active: 1),
        ],
      ),
    );

Widget rdItems() => RdPage(
      topLeft: 'الأصناف',
      topRight: '142 صنفًا',
      bottomLeft: 'تنبيه مخزون',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(top: 18),
              children: [
                const RdLabel('نفدت من المخزون'),
                const SizedBox(height: 10),
                const RdHeroNumber(value: '3', unit: 'أصناف', size: 56),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.only(right: 12, top: 2, bottom: 2),
                  decoration: const BoxDecoration(border: Border(right: BorderSide(color: Rc.orange, width: 2))),
                  child: Text('راجعهم قبل الفتح عشان ما توقفش بيع.',
                      style: serif(13, Rc.grey, h: 1.6)),
                ),
                const SizedBox(height: 20),
                Row(children: [
                  for (var i = 0; i < 3; i++)
                    Padding(
                      padding: const EdgeInsets.only(left: 16),
                      child: Column(children: [
                        Text(['الكل', 'قاربت على النفاد', 'نفدت'][i],
                            style: serif(14, i == 0 ? Rc.white : Rc.grey, h: 1.1)),
                        const SizedBox(height: 6),
                        Container(height: 1.5, width: 34, color: i == 0 ? Rc.orangeHot : Colors.transparent),
                      ]),
                    ),
                ]),
                const SizedBox(height: 8),
                const RdRule(),
                const SizedBox(height: 4),
                const RdLine(title: 'أرز مصري 1 كجم', sub: '12 عبوة · 38.00', value: '456.00'),
                const RdLine(title: 'زيت عافية 1 لتر', sub: '4 عبوات · 72.00', value: '288.00', tag: 'قارب', tagColor: Rc.orangeLite),
                const RdLine(title: 'سكر 1 كجم', sub: '0 · 26.00', value: '0.00', tag: 'نفد'),
                const RdLine(title: 'شاي العروسة 250 جم', sub: '26 عبوة · 45.00', value: '1,170.00', last: true),
              ],
            ),
          ),
          const RdNav(active: 3),
        ],
      ),
    );

Widget rdReports() {
  const bars = [0.35, 0.48, 0.30, 0.66, 0.52, 1.0, 0.58];
  return RdPage(
    topLeft: 'التقارير',
    topRight: 'هذا الأسبوع',
    bottomLeft: 'صافي الربح',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(top: 18),
            children: [
              const RdLabel('صافي الربح'),
              const SizedBox(height: 10),
              const RdHeroNumber(value: '6,480', unit: 'ج.م', size: 58),
              const SizedBox(height: 20),
              SizedBox(
                height: 86,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var i = 0; i < bars.length; i++)
                      Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                        Container(
                          width: 2,
                          height: 62 * bars[i],
                          color: i == 5 ? Rc.orangeHot : Rc.orange.withValues(alpha: 0.45),
                        ),
                        const SizedBox(height: 8),
                        Text(['س', 'ح', 'ن', 'ث', 'ر', 'خ', 'ج'][i], style: mono(7, Rc.grey, ls: 0.6)),
                      ]),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const RdRule(),
              const SizedBox(height: 14),
              _statsRow(const [
                ('المبيعات', '12,400', null),
                ('المصاريف', '5,920', null),
                ('الربح', '6,480', Rc.orangeLite),
              ]),
              const SizedBox(height: 18),
              const RdRule(),
              const SizedBox(height: 16),
              const RdLabel('أكثر الأصناف مبيعًا'),
              const SizedBox(height: 2),
              const RdLine(title: 'زيت عافية 1 لتر', sub: '31 عبوة', value: '2,232.00'),
              const RdLine(title: 'أرز مصري 1 كجم', sub: '42 عبوة', value: '1,596.00'),
              const RdLine(title: 'سكر 1 كجم', sub: '28 عبوة', value: '728.00', last: true),
            ],
          ),
        ),
        const RdNav(active: 4),
      ],
    ),
  );
}
