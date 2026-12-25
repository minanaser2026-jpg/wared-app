import 'package:flutter/material.dart';
import '../../app.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/reports_repo.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';

class AuditScreen extends StatefulWidget {
  const AuditScreen({super.key});
  @override
  State<AuditScreen> createState() => _AuditScreenState();
}

class _AuditScreenState extends State<AuditScreen> {
  int filter = 0;
  List<AuditEntry> entries = [];
  bool loading = true;
  static const labels = ['الكل', 'فواتير', 'مصاريف', 'أصناف'];
  static const keys = ['all', 'invoice', 'expense', 'item'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await AppScope.of(context).repo.auditLog(entity: keys[filter]);
    if (!mounted) return;
    setState(() {
      entries = list;
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 30),
            children: [
              const WHeader(
                title: 'سجل التعديلات',
                subtitle: 'كل حركة على الفواتير والبيانات',
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: WFilterChips(
                  items: labels,
                  index: filter,
                  onChanged: (i) {
                    setState(() => filter = i);
                    _load();
                  },
                ),
              ),
              const SizedBox(height: 12),
              if (loading)
                const Padding(padding: EdgeInsets.all(30), child: LinearProgressIndicator(minHeight: 2))
              else if (entries.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: WCard(
                    child: WEmpty(
                      icon: 'history',
                      title: 'لا حركات بعد',
                      body: 'كل إصدار فاتورة أو تعديل صنف أو تسجيل مصروف يُسجّل هنا تلقائيًا',
                    ),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: WCard(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                    child: Column(
                      children: [
                        for (var i = 0; i < entries.length; i++) ...[
                          if (i > 0) const WDivider(),
                          SRow(
                            icon: entries[i].entity == 'invoice'
                                ? 'receipt_long'
                                : entries[i].entity == 'expense'
                                    ? 'payments'
                                    : entries[i].entity == 'item'
                                        ? 'inventory_2'
                                        : 'history',
                            iconKind: entries[i].entity == 'invoice'
                                ? PillKind.acc
                                : entries[i].entity == 'expense'
                                    ? PillKind.warn
                                    : PillKind.ne,
                            title: '${entries[i].actor} ${entries[i].action}',
                            subtitle: '${entries[i].detail.isEmpty ? '' : entries[i].detail} · ${arDateTime(entries[i].at)}',
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: WNote(
                  icon: 'lock',
                  text: 'هذا السجل لا يُعدَّل ولا يُحذف. يُكتب تلقائيًا مع كل عملية على الفواتير والأصناف والمصاريف والدفعات.',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
