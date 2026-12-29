import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';
import '../transition/plasma_transition.dart';

/// شاشة مسح الباركود بالكاميرا.
/// بترجّع الكود اللي اتقرأ، أو null لو المستخدم قفل الشاشة.
class ScanScreen extends StatefulWidget {
  /// عنوان بيقول للمستخدم هو بيمسح إيه (صنف جديد / صنف في الفاتورة).
  final String title;
  const ScanScreen({super.key, this.title = 'امسح الباركود'});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final MobileScannerController _ctrl = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.code128,
      BarcodeFormat.code39,
      BarcodeFormat.code93,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
      BarcodeFormat.itf2of5,
      BarcodeFormat.qrCode,
    ],
  );
  bool _done = false;
  String? _problem;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture cap) {
    if (_done) return;
    for (final b in cap.barcodes) {
      final v = (b.rawValue ?? '').trim();
      if (v.isEmpty) continue;
      _done = true;
      Navigator.of(context).pop(v);
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Row(
                children: [
                  WIconBtn('close', onPressed: () => Navigator.of(context).pop()),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(widget.title,
                        style: ts(17, 700, Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                  ValueListenableBuilder<MobileScannerState>(
                    valueListenable: _ctrl,
                    builder: (context, state, _) => WIconBtn(
                      state.torchState == TorchState.on ? 'flash_on' : 'flash_off',
                      onPressed: () => _ctrl.toggleTorch(),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  MobileScanner(
                    controller: _ctrl,
                    onDetect: _onDetect,
                    errorBuilder: (context, error) {
                      // مفيش كاميرا أو الإذن مرفوض: رسالة واضحة بدل شاشة سودة.
                      final denied = error.errorCode == MobileScannerErrorCode.permissionDenied;
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(26),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              WSym(denied ? 'no_photography' : 'videocam_off',
                                  size: 42, color: Colors.white70),
                              const SizedBox(height: 14),
                              Text(
                                denied
                                    ? 'محتاجين إذن الكاميرا عشان نمسح الباركود. افتح إعدادات الجهاز واسمح بالكاميرا للتطبيق.'
                                    : 'الكاميرا مش متاحة على الجهاز ده. اكتب الباركود بإيدك.',
                                textAlign: TextAlign.center,
                                style: ts(14, 600, Colors.white70, height: 1.5),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  // إطار المسح
                  IgnorePointer(
                    child: Center(
                      child: Container(
                        width: 240,
                        height: 160,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: p.acc, width: 3),
                        ),
                      ),
                    ),
                  ),
                  if (_problem != null)
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 18,
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: p.badSoft,
                          borderRadius: BorderRadius.circular(T.rField),
                        ),
                        child: Text(_problem!, style: ts(13, 600, p.ink)),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                'وجّه الكاميرا على الباركود — بيتقرا لوحده',
                style: ts(13, 500, Colors.white70),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// فتح شاشة المسح وترجيع الكود أو null.
Future<String?> scanBarcode(BuildContext context, {String title = 'امسح الباركود'}) {
  return Navigator.of(context)
      .push<String>(PlasmaRoute(builder: (_) => ScanScreen(title: title)));
}
