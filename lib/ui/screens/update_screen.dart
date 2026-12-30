import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../services/updater.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';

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
  String? _abi;
  String? _installedSha;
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
    final sha = await Updater.installedApkSha();
    Updater.logLine('بصمة نسختك المثبتة: ${sha ?? '—'}');
    if (!mounted) return;
    setState(() {
      _info = info;
      _abi = abi;
      _installedSha = sha;
      _phase = info.isNewer ? _Phase.available : _Phase.upToDate;
    });
    if (widget.autoStart && info.isNewer) {
      await _start();
    }
  }

  Future<void> _start() async {
    final info = _info;
    if (info == null) return;
    final usePatch = Updater.usePatch(info, _installedSha);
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
      _total = usePatch ? (info.patchSize ?? 0) : info.apkSize;
      _error = '';
    });
    try {
      final path = usePatch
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
    final info = _info;
    final busy = _phase == _Phase.downloading ||
        _phase == _Phase.building ||
        _phase == _Phase.installing;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: EdgeInsets.only(
                  top: MediaQuery.of(context).padding.top + 6,
                  bottom: 18,
                ),
                children: [
                  const WHeader(title: 'تحديث التطبيق', subtitle: 'آخر إصدار ونشوف إيه الجديد'),
                  // ١) حالة التحديث: أيقونة كبيرة + الحالة + النسختين
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: WCard(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 54,
                                height: 54,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: p.accSoft,
                                  borderRadius: BorderRadius.circular(17),
                                ),
                                child: WSym(
                                  _phase == _Phase.upToDate ? 'verified' : 'system_update_alt',
                                  size: 27,
                                  color: p.acc,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Text(_statusText(),
                                    style: ts(15.5, 700, p.ink, height: 1.35)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          Row(
                            children: [
                              Expanded(
                                child: _kv(p, 'الإصدار المثبّت',
                                    _installed.isEmpty ? '—' : _installed),
                              ),
                              Container(width: 1, height: 34, color: T.hair(p.brightness)),
                              Expanded(
                                child: _kv(
                                    p,
                                    'الإصدار الجديد',
                                    info == null || !info.isNewer
                                        ? (_phase == _Phase.upToDate ? '—' : '…')
                                        : info.version),
                              ),
                              if (info != null && info.isNewer) ...[
                                Container(width: 1, height: 34, color: T.hair(p.brightness)),
                                Expanded(
                                  child: _kv(
                                    p,
                                    'حجم التنزيل',
                                    _size(Updater.usePatch(info, _installedSha)
                                            ? (info.patchSize ?? 0)
                                            : info.apkSize),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          if (info != null && info.isNewer) ...[
                            const SizedBox(height: 12),
                            Text(
                              'المثبّت عندك: $_installed${_abi == null ? '' : ' · $_abi'}'
                              ' — الجديد: ${info.version}${_abi == null ? '' : ' · $_abi'}',
                              style: ts(12.5, 500, p.ink3),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              Updater.usePatch(info, _installedSha)
                                  ? 'هننزّل الفرق الصغير ونبنيه من نسختك المثبتة.'
                                  : 'نسختك المثبتة مش من نفس ملف الفرق المنشور، فهننزّل النسخة الكاملة مرة واحدة — من التحديث اللي بعده هينزل الفرق الصغير.',
                              style: ts(12.5, 500, p.ink3),
                            ),
                          ],
                          if (busy) ...[
                            const SizedBox(height: 16),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: _total > 0 ? (_got / _total).clamp(0.0, 1.0) : null,
                                minHeight: 8,
                                backgroundColor: T.hair(p.brightness),
                              ),
                            ),
                            if (_total > 0) ...[
                              const SizedBox(height: 8),
                              Text('${_size(_got)} من ${_size(_total)}',
                                  style: ts(12.5, 500, p.ink3)),
                            ],
                          ],
                          if (_phase == _Phase.failed && _error.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Text(_error, style: ts(13, 500, p.ink3)),
                          ],
                          if (_installedSha != null) ...[
                            const SizedBox(height: 10),
                            SelectableText(
                              'بصمة نسختك: ${_installedSha!.substring(0, 16)}…',
                              style: ts(11.5, 500, p.ink3),
                            ),
                            if (info != null && info.patchSha256 != null)
                              SelectableText(
                                'بصمة الفرق: ${info.patchSha256!.substring(0, 16)}…',
                                style: ts(11.5, 500, p.ink3),
                              ),
                          ],
                          if (_needsPermission) ...[
                            const SizedBox(height: 12),
                            Text(
                              'اسمح للتطبيق بتثبيت التحديث من الإعدادات، ثم ارجع واضغط «تنزيل وتثبيت».',
                              style: ts(13, 500, p.ink3),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  // ١ب) سجل التحديث: يتقرأ ويتصوّر من هنا
                  if (Updater.log.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                      child: WCard(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('سجل التحديث', style: ts(13, 700, p.ink)),
                            const SizedBox(height: 8),
                            SelectableText(
                              Updater.log.join('\n'),
                              style: ts(11, 400, p.ink3, height: 1.5),
                            ),
                          ],
                        ),
                      ),
                    ),
                  // ٢) اللي اتغيّر في الإصدار الجديد
                  if (info != null && info.notes.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: WCard(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('الجديد في ${info.version}',
                                style: ts(15, 700, p.ink)),
                            const SizedBox(height: 6),
                            for (final n in info.notes)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 7),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(top: 3),
                                      child: WSym('check_circle', size: 16, color: p.ok),
                                    ),
                                    const SizedBox(width: 9),
                                    Expanded(
                                      child: Text(n,
                                          style: ts(13.5, 500, p.ink2, height: 1.45)),
                                    ),
                                  ],
                                ),
                              ),
                            const SizedBox(height: 4),
                          ],
                        ),
                      ),
                    ),
                  if (_phase == _Phase.available || _phase == _Phase.failed) ...[
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: WBtn(
                        key: const Key('btn_update_now'),
                        _phase == _Phase.available ? 'تنزيل وتثبيت' : 'إعادة المحاولة',
                        height: 54,
                        onPressed: _phase == _Phase.available ? _start : _check,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// خانة صغيرة: عنوان فوق وقيمة تحت.
  Widget _kv(Pal p, String label, String value) {
    return Column(
      children: [
        Text(value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ts(14.5, 700, p.ink)),
        const SizedBox(height: 4),
        Text(label, style: ts(11.5, 500, p.ink3)),
      ],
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
