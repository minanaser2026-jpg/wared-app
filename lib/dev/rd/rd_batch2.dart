import 'package:flutter/material.dart';
import '../../ui/widgets.dart';
import 'rd_kit.dart';

/// الدفعة التانية: الأربع تابات. الرئيسية بمدرستين، والباقي على المدرسة (أ).

Widget _homeBody(Rd p, {required bool schoolB}) {
  final ink = schoolB ? p.ink : p.ink;
  return RdBg(
    p: p,
    child: SafeArea(
      bottom: false,
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              children: [
                // رأس الصفحة
                Row(children: [
                  Container(
                    width: 44, height: 44,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(15),
                      gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft,
                          colors: [Color(0xFFF3D992), Color(0xFFD6A43C)]),
                    ),
                    child: const Icon(Icons.receipt_long_rounded, size: 21, color: Color(0xFF1B1408)),
                  ),
                  const SizedBox(width: 12),
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('مساء الخير', style: rdT(12, FontWeight.w400, p.ink3)),
                    Text('محمد', style: rdT(17, FontWeight.w700, p.ink)),
                  ]),
                  const Spacer(),
                  Container(
                    width: 44, height: 44,
                    decoration: BoxDecoration(color: p.surf, borderRadius: BorderRadius.circular(15), border: Border.all(color: p.line)),
                    child: Stack(alignment: Alignment.center, children: [
                      WSym('notifications', size: 21, color: p.ink2),
                      Positioned(top: 12, right: 13, child: Container(width: 7, height: 7,
                        decoration: BoxDecoration(color: p.bad, shape: BoxShape.circle))),
                    ]),
                  ),
                ]),
                const SizedBox(height: 22),

                // العنصر البطل: مبيعات اليوم
                Stack(children: [
                  if (!schoolB) Positioned(top: -60, left: -40, child: RdGlow(color: p.gold, size: 300, opacity: 0.28)),
                  RdHeroCard(
                    p: p,
                    pad: const EdgeInsets.fromLTRB(24, 22, 24, 20),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Text('مبيعات اليوم', style: rdT(13, FontWeight.w500, p.ink2)),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: schoolB ? p.accSoft : p.gold.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Row(children: [
                            WSym('trending_up', size: 13, color: schoolB ? p.acc : p.gold),
                            const SizedBox(width: 4),
                            Text('12%', style: rdT(11, FontWeight.w700, schoolB ? p.acc : p.gold)),
                          ]),
                        ),
                      ]),
                      const SizedBox(height: 14),
                      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text('4,250', style: rdT(52, FontWeight.w700, ink, h: 1, ls: -1.5)),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 9, right: 8),
                          child: Text('ج.م', style: rdT(15, FontWeight.w500, p.ink2)),
                        ),
                      ]),
                      const SizedBox(height: 16),
                      Container(height: 1, color: p.line),
                      const SizedBox(height: 14),
                      Row(children: [
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('18 فاتورة', style: rdT(15, FontWeight.w700, ink)),
                          const SizedBox(height: 3),
                          Text('عدد الفواتير', style: rdT(11, FontWeight.w400, p.ink3)),
                        ])),
                        Container(width: 1, height: 34, color: p.line),
                        const SizedBox(width: 16),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('236.00', style: rdT(15, FontWeight.w700, ink)),
                          const SizedBox(height: 3),
                          Text('متوسط الفاتورة', style: rdT(11, FontWeight.w400, p.ink3)),
                        ])),
                        Container(width: 1, height: 34, color: p.line),
                        const SizedBox(width: 16),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('1,120', style: rdT(15, FontWeight.w700, p.ok)),
                          const SizedBox(height: 3),
                          Text('مستحق', style: rdT(11, FontWeight.w400, p.ink3)),
                        ])),
                      ]),
                    ]),
                  ),
                ]),
                const SizedBox(height: 14),

                // تنبيه المخزون
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: p.warn.withValues(alpha: p.dark ? 0.12 : 0.10),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: p.warn.withValues(alpha: 0.35)),
                  ),
                  child: Row(children: [
                    Container(
                      width: 40, height: 40,
                      decoration: BoxDecoration(color: p.warn.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(13)),
                      child: WSym('inventory_2', size: 19, color: p.warn),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('٣ أصناف قربت تخلص', style: rdT(14, FontWeight.w700, ink)),
                      const SizedBox(height: 3),
                      Text('راجع المخزون قبل ما ينفد', style: rdT(11, FontWeight.w400, p.ink3)),
                    ])),
                    WSym('chevron_left', size: 18, color: p.ink3),
                  ]),
                ),
                const SizedBox(height: 22),
                RdSection(p: p, text: 'آخر الفواتير', trailing: 'الكل'),
                for (final r in [
                  ('1042', 'عميل نقدي', '620.00', 'مدفوعة', true),
                  ('1041', 'أحمد سعيد', '310.00', 'آجلة', false),
                  ('1040', 'عميل نقدي', '85.50', 'مدفوعة', true),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: RdRow(
                      p: p,
                      icon: 'receipt_long',
                      title: 'فاتورة ${r.$1}',
                      sub: r.$2,
                      value: '${r.$3} ج.م',
                      chevron: true,
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
            child: RdNavBar(p: p, index: 0),
          ),
        ],
      ),
    ),
  );
}

Widget rdHomeA(Rd p) => _homeBody(p, schoolB: false);
Widget rdHomeB(Rd p) => _homeBody(Rd.b, schoolB: true);

Widget rdInvoices(Rd p) => RdBg(
      p: p,
      child: SafeArea(
        bottom: false,
        child: Column(children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
              children: [
                Row(children: [
                  Text('الفواتير', style: rdT(28, FontWeight.w700, p.ink)),
                  const Spacer(),
                  Container(
                    width: 42, height: 42,
                    decoration: BoxDecoration(color: p.surf, borderRadius: BorderRadius.circular(14), border: Border.all(color: p.line)),
                    child: WSym('search', size: 20, color: p.ink2),
                  ),
                ]),
                const SizedBox(height: 18),
                // العنصر البطل: إجمالي اليوم
                RdHeroCard(
                  p: p,
                  pad: const EdgeInsets.fromLTRB(22, 18, 22, 18),
                  child: Row(children: [
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('مبيعات اليوم', style: rdT(12, FontWeight.w500, p.ink2)),
                      const SizedBox(height: 8),
                      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text('4,250', style: rdT(40, FontWeight.w700, p.ink, h: 1, ls: -1)),
                        Padding(padding: const EdgeInsets.only(bottom: 6, right: 6),
                          child: Text('ج.م', style: rdT(13, FontWeight.w500, p.ink2))),
                      ]),
                    ]),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(color: p.gold.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(16)),
                      child: Column(children: [
                        Text('18', style: rdT(20, FontWeight.w700, p.gold)),
                        Text('فاتورة', style: rdT(10, FontWeight.w500, p.ink2)),
                      ]),
                    ),
                  ]),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  height: 38,
                  child: ListView(scrollDirection: Axis.horizontal, children: [
                    for (var i = 0; i < 4; i++)
                      Container(
                        margin: const EdgeInsets.only(left: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: i == 0 ? p.ink : p.surf,
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: i == 0 ? p.ink : p.line),
                        ),
                        child: Text(['الكل', 'مدفوعة', 'آجلة', 'مرتجعة'][i],
                            style: rdT(12, FontWeight.w600, i == 0 ? (p.dark ? p.bg : Colors.white) : p.ink2)),
                      ),
                  ]),
                ),
                const SizedBox(height: 18),
                for (final r in [
                  ('1042', 'عميل نقدي', '620.00', 'مدفوعة', true),
                  ('1041', 'أحمد سعيد', '310.00', 'آجلة', false),
                  ('1040', 'عميل نقدي', '85.50', 'مدفوعة', true),
                  ('1039', 'منى حسن', '1,240.00', 'مدفوعة', true),
                  ('1038', 'عميل نقدي', '42.00', 'مرتجعة', false),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: p.surf,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: p.line),
                      ),
                      child: Row(children: [
                        Container(
                          width: 46, height: 46,
                          decoration: BoxDecoration(
                            color: r.$5 ? p.ok.withValues(alpha: 0.14) : p.warn.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: WSym(r.$5 ? 'check' : 'schedule', size: 20, color: r.$5 ? p.ok : p.warn),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('فاتورة ${r.$1}', style: rdT(15, FontWeight.w600, p.ink)),
                          const SizedBox(height: 4),
                          Text(r.$2, style: rdT(11, FontWeight.w400, p.ink3)),
                        ])),
                        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text('${r.$3} ج.م', style: rdT(15, FontWeight.w700, p.ink)),
                          const SizedBox(height: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: r.$5 ? p.ok.withValues(alpha: 0.12) : p.warn.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Text(r.$4, style: rdT(10, FontWeight.w600, r.$5 ? p.ok : p.warn)),
                          ),
                        ]),
                      ]),
                    ),
                  ),
              ],
            ),
          ),
          Padding(padding: const EdgeInsets.fromLTRB(14, 6, 14, 12), child: RdNavBar(p: p, index: 1)),
        ]),
      ),
    );

Widget rdItems(Rd p) => RdBg(
      p: p,
      child: SafeArea(
        bottom: false,
        child: Column(children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
              children: [
                Row(children: [
                  Text('الأصناف', style: rdT(28, FontWeight.w700, p.ink)),
                  const Spacer(),
                  Container(
                    width: 42, height: 42,
                    decoration: BoxDecoration(
                      color: p.surf, borderRadius: BorderRadius.circular(14), border: Border.all(color: p.line)),
                    child: WSym('add', size: 22, color: p.ink2),
                  ),
                ]),
                const SizedBox(height: 6),
                Text('142 صنفًا في المخزون', style: rdT(13, FontWeight.w400, p.ink3)),
                const SizedBox(height: 18),
                // العنصر البطل: تنبيه النفاد
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: p.hero),
                    border: Border.all(color: p.warn.withValues(alpha: 0.30)),
                    boxShadow: [BoxShadow(color: p.warn.withValues(alpha: 0.14), blurRadius: 40, spreadRadius: -8)],
                  ),
                  child: Row(children: [
                    Container(
                      width: 54, height: 54,
                      decoration: BoxDecoration(color: p.warn.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(18)),
                      child: WSym('inventory_2', size: 26, color: p.warn),
                    ),
                    const SizedBox(width: 14),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('3', style: rdT(30, FontWeight.w700, p.ink, h: 1)),
                      const SizedBox(height: 4),
                      Text('أصناف نفدت من المخزون', style: rdT(12, FontWeight.w400, p.ink2)),
                    ])),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                      decoration: BoxDecoration(color: p.warn.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(12)),
                      child: Text('راجعهم', style: rdT(12, FontWeight.w700, p.warn)),
                    ),
                  ]),
                ),
                const SizedBox(height: 18),
                Container(
                  height: 50,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(color: p.surf, borderRadius: BorderRadius.circular(18), border: Border.all(color: p.line)),
                  child: Row(children: [
                    WSym('search', size: 19, color: p.ink3),
                    const SizedBox(width: 10),
                    Text('ابحث بالاسم أو الباركود', style: rdT(13, FontWeight.w400, p.ink3)),
                  ]),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 36,
                  child: ListView(scrollDirection: Axis.horizontal, children: [
                    for (var i = 0; i < 3; i++)
                      Container(
                        margin: const EdgeInsets.only(left: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: i == 0 ? p.ink : p.surf,
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: i == 0 ? p.ink : p.line),
                        ),
                        child: Text(['الكل', 'قاربت على النفاد', 'نفدت'][i],
                            style: rdT(12, FontWeight.w600, i == 0 ? (p.dark ? p.bg : Colors.white) : p.ink2)),
                      ),
                  ]),
                ),
                const SizedBox(height: 16),
                for (final r in [
                  ('أرز مصري ١ كجم', '12 عبوة', '38.00', true, ''),
                  ('زيت عافية ١ لتر', '4 عبوات', '72.00', false, 'قارب'),
                  ('سكر ١ كجم', '0', '26.00', false, 'نفد'),
                  ('شاي العروسة ٢٥٠ جم', '26 عبوة', '45.00', true, ''),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: p.surf, borderRadius: BorderRadius.circular(22), border: Border.all(color: p.line)),
                      child: Row(children: [
                        Container(
                          width: 44, height: 44,
                          decoration: BoxDecoration(color: p.surf2, borderRadius: BorderRadius.circular(14)),
                          child: WSym('inventory_2', size: 20, color: p.ink2),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(r.$1, style: rdT(14, FontWeight.w600, p.ink), maxLines: 1, overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 4),
                          Row(children: [
                            Text(r.$2, style: rdT(11, FontWeight.w400, r.$4 ? p.ink3 : p.warn)),
                            if (r.$5.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: (r.$5 == 'نفد' ? p.bad : p.warn).withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(r.$5, style: rdT(9, FontWeight.w600, r.$5 == 'نفد' ? p.bad : p.warn)),
                              ),
                            ],
                          ]),
                        ])),
                        Text('${r.$3} ج.م', style: rdT(14, FontWeight.w700, p.ink)),
                      ]),
                    ),
                  ),
              ],
            ),
          ),
          Padding(padding: const EdgeInsets.fromLTRB(14, 6, 14, 12), child: RdNavBar(p: p, index: 3)),
        ]),
      ),
    );

Widget rdReports(Rd p) {
  const bars = [0.42, 0.55, 0.38, 0.72, 0.61, 0.86, 0.68];
  return RdBg(
    p: p,
    child: SafeArea(
      bottom: false,
      child: Column(children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
            children: [
              Row(children: [
                Text('التقارير', style: rdT(28, FontWeight.w700, p.ink)),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: p.surf, borderRadius: BorderRadius.circular(12), border: Border.all(color: p.line)),
                  child: Row(children: [
                    WSym('calendar_month', size: 15, color: p.ink2),
                    const SizedBox(width: 6),
                    Text('هذا الأسبوع', style: rdT(11, FontWeight.w600, p.ink2)),
                  ]),
                ),
              ]),
              const SizedBox(height: 18),
              // العنصر البطل: الربح
              RdHeroCard(
                p: p,
                pad: const EdgeInsets.fromLTRB(22, 20, 22, 18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('صافي الربح', style: rdT(12, FontWeight.w500, p.ink2)),
                  const SizedBox(height: 10),
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text('6,480', style: rdT(44, FontWeight.w700, p.ink, h: 1, ls: -1.2)),
                    Padding(padding: const EdgeInsets.only(bottom: 7, right: 7),
                      child: Text('ج.م', style: rdT(13, FontWeight.w500, p.ink2))),
                  ]),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 74,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (var i = 0; i < bars.length; i++)
                          Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                            Container(
                              width: 26,
                              height: 62 * bars[i],
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(9),
                                gradient: LinearGradient(
                                  begin: Alignment.bottomCenter, end: Alignment.topCenter,
                                  colors: i == 5
                                      ? [p.gold.withValues(alpha: 0.5), p.gold]
                                      : [p.gold.withValues(alpha: 0.10), p.gold.withValues(alpha: 0.35)],
                                ),
                              ),
                            ),
                            const SizedBox(height: 7),
                            Text(['س', 'ح', 'ن', 'ث', 'ر', 'خ', 'ج'][i], style: rdT(9, FontWeight.w500, p.ink3)),
                          ]),
                      ],
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(child: RdCard(p: p, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('المبيعات', style: rdT(11, FontWeight.w400, p.ink3)),
                  const SizedBox(height: 8),
                  Text('12,400', style: rdT(19, FontWeight.w700, p.ink)),
                ]))),
                const SizedBox(width: 12),
                Expanded(child: RdCard(p: p, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('المصاريف', style: rdT(11, FontWeight.w400, p.ink3)),
                  const SizedBox(height: 8),
                  Text('5,920', style: rdT(19, FontWeight.w700, p.bad)),
                ]))),
              ]),
              const SizedBox(height: 22),
              RdSection(p: p, text: 'أكثر الأصناف مبيعًا', trailing: 'هذا الأسبوع'),
              for (final r in [
                ('أرز مصري ١ كجم', '42 عبوة', '1,596.00'),
                ('زيت عافية ١ لتر', '31 عبوة', '2,232.00'),
                ('سكر ١ كجم', '28 عبوة', '728.00'),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: RdRow(p: p, icon: 'trending_up', title: r.$1, sub: r.$2, value: '${r.$3} ج.م'),
                ),
            ],
          ),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(14, 6, 14, 12), child: RdNavBar(p: p, index: 4)),
      ]),
    ),
  );
}
