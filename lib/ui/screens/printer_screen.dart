import 'package:flutter/material.dart';
import '../../app.dart';
import '../../services/printer.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';

/// إعدادات الطابعة: مقاس الورق والطابعة الحرارية المحفوظة.
class PrinterScreen extends StatefulWidget {
  const PrinterScreen({super.key});
  @override
  State<PrinterScreen> createState() => _PrinterScreenState();
}

class _PrinterScreenState extends State<PrinterScreen> {
  List<BtPrinter> devices = [];
  bool loading = false;
  bool busy = false;
  String? error;

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    final on = await PrinterService.bluetoothOn();
    final perm = await PrinterService.permissionOk();
    final list = await PrinterService.paired();
    if (!mounted) return;
    setState(() {
      devices = list;
      loading = false;
      if (!on) {
        error = 'البلوتوث مقفول. افتحه من شريط التليفون وبعدين اضغط تحديث.';
      } else if (!perm) {
        error = 'يحتاج التطبيق إذن البلوتوث للعثور على الطابعة. اقبل الإذن ثم أعد المحاولة.';
      } else if (list.isEmpty) {
        error = 'لا توجد طابعة مقترنة بالهاتف. اقترن بالطابعة من إعدادات البلوتوث أولًا.';
      }
    });
  }

  Future<void> _save(BtPrinter p) async {
    final app = AppScope.of(context);
    setState(() => busy = true);
    final ok = await PrinterService.connect(p.mac);
    final s = app.store;
    s.printerMac = p.mac;
    s.printerName = p.name;
    await app.updateStore(s);
    if (!mounted) return;
    setState(() => busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok
            ? 'الطابعة اتحفظت واتوصلت: ${p.name}'
            : 'تم حفظ الطابعة: ${p.name} — تعذّر الاتصال بها الآن')));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final app = AppScope.of(context);
    final store = app.store;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 30),
          children: [
            const WHeader(title: 'الطابعة', subtitle: 'طباعة الإيصال من التطبيق'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: WCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('مقاس الورق', style: ts(14, 600, p.ink)),
                    const SizedBox(height: 4),
                    Text('اختار مقاس ورق الطابعة عندك.',
                        style: ts(12, 500, p.ink3)),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        for (final mm in [58, 80]) ...[
                          Expanded(
                            child: GestureDetector(
                              key: Key('paper_$mm'),
                              onTap: () async {
                                final s = app.store;
                                s.paperMm = mm;
                                await app.updateStore(s);
                                setState(() {});
                              },
                              child: Container(
                                height: 46,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: store.paperMm == mm ? p.acc : p.bg,
                                  borderRadius: BorderRadius.circular(T.rBtnSm),
                                  border: Border.all(
                                      color: store.paperMm == mm
                                          ? p.acc
                                          : T.hair(p.brightness)),
                                ),
                                child: Text('${mm} مم',
                                    style: ts(14, 600,
                                        store.paperMm == mm ? p.accInk : p.ink)),
                              ),
                            ),
                          ),
                          if (mm == 58) const SizedBox(width: 10),
                        ],
                      ],
                    ),
                  ],
                ),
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
                        const WSym('print', size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            store.printerName.isEmpty
                                ? 'لا توجد طابعة محفوظة'
                                : 'الطابعة: ${store.printerName}',
                            style: ts(14, 600, p.ink),
                          ),
                        ),
                        if (loading)
                          const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2)),
                      ],
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 8),
                      Text(error!, style: ts(12, 500, p.ink2)),
                    ],
                    const SizedBox(height: 12),
                    WBtn('دوّر على طابعة',
                        icon: 'search',
                        primary: false,
                        height: 44,
                        expand: false,
                        onPressed: busy ? null : _load),
                    if (devices.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      for (final d in devices)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          key: Key('printer_${d.mac}'),
                          title: Text(d.name, style: ts(13.5, 600, p.ink)),
                          subtitle: Text(d.mac, style: ts(11, 500, p.ink3)),
                          trailing: store.printerMac == d.mac
                              ? const WSym('check_circle', size: 20)
                              : null,
                          onTap: busy ? null : () => _save(d),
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
                icon: 'info',
                text: 'الطابعة الحرارية بتتوصل بالبلوتوث: اقترن بيها من إعدادات البلوتوث في تليفونك مرة واحدة، وبعدين اختارها هنا. '
                    'ولو عندك طابعة على الواي فاي، استخدم «طباعة عبر النظام» من شاشة الإيصال.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
