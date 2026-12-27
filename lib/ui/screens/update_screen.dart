import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../services/updater.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';
import '../../services/system_insets.dart';

/// شاشة تحديث التطبيق: تتحقق من ملف الإصدارات، وتنزّل الفرق فقط، وتبني النسخة
/// الجديدة من الملف المثبت، وتسلّمها لأندرويد يثبّتها.
class UpdateScreen extends StatefulWidget {
  final bool autoStart;
  const UpdateScreen({super.key, this.autoStart = false});
  @override
  State<UpdateScreen> createState() => _UpdateScreenState();
}

enum _Phase { checking, upToDate, available, downloading, building, installing, failed, noAbi }

class _UpdateScreenState extends State<UpdateScreen> {
  _Phase _phase = _Phase.checking;
  String _installed = '';
  UpdateInfo? _info;
  String _error = '';
  int _got = 0;
  int _total = 0;
  bool _needsPermission = false;

  @override
  void initState() {
    super.initState();
    _loadVersion();
    _check();
  }

  Future<void> _loadVersion() async {
    final pi = await PackageInfo.fromPlatform();
    if (!mounted) return;
    setState(() => _installed = pi.version);
  }

  Future<void> _check() async {
    setState(() {
      _phase = _Phase.checking;
      _error = '';
    });
    final abi = await Updater.abiKey();
    final info = await Updater.check();
    if (!mounted) return;
    if (abi == null) {
      setState(() {
        _phase = _Phase.noAbi;
        _error = 'تعذّر تحديد نوع الجهاز';
      });
      return;
    }
    if (info == null) {
      setState(() {
        _phase = _Phase.failed;
        _error = 'تعذّر الوصول إلى خادم التحديث. تحقق من الاتصال بالإنترنت.';
      });
      return;
    }
    setState(() {
      _info = info;
      _phase = info.isNewer ? _Phase.available : _Phase.upToDate;
    });
    if (widget.autoStart && info.isNewer) {
      await _start();
    }
  }

  Future<void> _start() async {
    final info = _info;
    if (info == null) return;
    final allowed = await Updater.canInstall();
    if (!allowed) {
      setState(() => _needsPermission = true);
      await Updater.askInstallPermission();
      return;
    }
    setState(() {
      _needsPermission = false;
      _phase = _Phase.downloading;
      _got = 0;
      _total = info.hasPatch ? (info.patchSize ?? 0) : info.apkSize;
      _error = '';
    });
    try {
      final path = info.hasPatch
          ? await Updater.downloadAndBuild(info, onProgress: (g, t) {
              if (!mounted) return;
              setState(() {
                _got = g;
                _total = t > 0 ? t : _total;
              });
            })
          : await Updater.downloadFull(info, onProgress: (g, t) {
              if (!mounted) return;
              setState(() {
                _got = g;
                _total = t > 0 ? t : _total;
              });
            });
      if (!mounted) return;
      setState(() => _phase = _Phase.building);
      await Updater.install(path);
      if (!mounted) return;
      setState(() => _phase = _Phase.installing);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _Phase.failed;
        _error = '$e';
      });
    }
  }

  String _size(int bytes) {
    if (bytes <= 0) return '';
    final mb = bytes / (1024 * 1024);
    if (mb >= 1) return '${mb.toStringAsFixed(1)} ميجابايت';
    return '${(bytes / 1024).round()} كيلوبايت';
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 20),
                children: [
                  const WHeader(title: 'تحديث التطبيق', subtitle: 'التحقق من وجود تحديثات جديدة'),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: WCard(
                      padding: EdgeInsets.fromLTRB(20, 18, 20, 18 + SystemInsets.scrollBottom(context, extra: 0)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text('الإصدار المثبّت', style: ts(12.5, 600, p.ink3)),
                              const Spacer(),
                              Text(_installed.isEmpty ? '—' : _installed,
                                  style: ts(14, 700, p.ink)),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Text(_statusText(), style: ts(14.5, 600, p.ink)),
                          if (_phase == _Phase.downloading) ...[
                            const SizedBox(height: 12),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: _total > 0 ? (_got / _total).clamp(0.0, 1.0) : null,
                                minHeight: 8,
                                backgroundColor: T.hair(p.brightness),
                              ),
                            ),
                          ],
                          if (_phase == _Phase.available && _info != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              'الإصدار الجديد: ${_info!.version}',
                              style: ts(13, 500, p.ink3),
                            ),
                          ],
                          if (_phase == _Phase.failed && _error.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(_error, style: ts(13, 500, p.ink3)),
                          ],
                          if (_phase == _Phase.available || _phase == _Phase.failed) ...[
                            const SizedBox(height: 18),
                            WBtn(
                              key: const Key('btn_update_now'),
                              _phase == _Phase.available ? 'تنزيل وتثبيت' : 'إعادة المحاولة',
                              onPressed: _phase == _Phase.available ? _start : _check,
                            ),
                          ],
                          if (_needsPermission) ...[
                            const SizedBox(height: 10),
                            Text(
                              'اسمح للتطبيق بتثبيت التحديث من الإعدادات، ثم ارجع واضغط «تنزيل وتثبيت».',
                              style: ts(13, 500, p.ink3),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _statusText() {
    switch (_phase) {
      case _Phase.checking:
        return 'جارٍ التحقق من التحديث…';
      case _Phase.upToDate:
        return 'لديك أحدث إصدار.';
      case _Phase.available:
        final info = _info;
        if (info == null) return 'يتوفر تحديث.';
        final size = info.hasPatch ? _size(info.patchSize ?? 0) : _size(info.apkSize);
        return size.isEmpty
            ? 'يتوفر إصدار جديد ${info.version}.'
            : 'يتوفر إصدار جديد ${info.version} — حجم التنزيل ${size}.';
      case _Phase.downloading:
        final pct = _total > 0 ? ((_got / _total) * 100).clamp(0, 100).toStringAsFixed(0) : '';
        return pct.isEmpty ? 'جارٍ تنزيل التحديث…' : 'جارٍ تنزيل التحديث… $pct%';
      case _Phase.building:
        return 'جارٍ تجهيز النسخة الجديدة…';
      case _Phase.installing:
        return 'جارٍ التثبيت… أكمل الخطوات على الشاشة.';
      case _Phase.failed:
        return 'تعذّر إكمال التحديث.';
      case _Phase.noAbi:
        return 'تعذّر تحديد نوع الجهاز.';
    }
  }
}
