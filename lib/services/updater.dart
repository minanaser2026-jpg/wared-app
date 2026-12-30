import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// التحديث داخل التطبيق: يقرأ ملف إصدار صغير، وينزّل الفرق بين النسخة المثبتة
/// والنسخة الجديدة (مش الـAPK كله)، ويبني الـAPK الجديد من الملف المثبت نفسه،
/// ويتأكد من التوقيع، وبعدها يسلّمه لمسار التثبيت في أندرويد.
class Updater {
  Updater._();

  /// ملف الإصدارات — رابط ثابت.
  /// ملف الإصدارات. يمكن تغييره وقت البناء للاختبار فقط:
  ///   flutter build apk --dart-define=UPDATE_MANIFEST=<url>
  /// البناء العادي بيقرا ملف الإصدارات الحقيقي.
  static const String manifestUrl = String.fromEnvironment(
    'UPDATE_MANIFEST',
    defaultValue:
        'https://raw.githubusercontent.com/minanaser2026-jpg/wared-app/main/docs/update.json',
  );

  static const MethodChannel _ch = MethodChannel('wared/installer');

  /// الشيت اتعرض في الجلسة دي — عشان ما يتعرضش مرتين من مكانين.
  static bool noticeShown = false;

  /// هل التطبيق متثبّت من جوجل بلاي؟ لو آه، التحديث الذاتي بيتوقف خالص.
  static Future<bool> installedFromPlay() async {
    try {
      final who = await _ch.invokeMethod<String>('installer');
      return who == 'com.android.vending';
    } catch (_) {
      return false;
    }
  }

  /// آخر إصدار قال عنه المستخدم «لاحقًا» — بيتخزن مع وقت الضغط.
  /// «لاحقًا» معناها تأجيل مش رفض دائم: بعد [skipWindow] الإشعار يرجع تاني،
  /// عشان التحديث ما يضيعش لو المستخدم نسي.
  static const Duration skipWindow = Duration(hours: 12);

  static Future<String?> skippedVersion() async {
    try {
      final dir = await getApplicationSupportDirectory();
      final f = File(p.join(dir.path, 'update_skip.txt'));
      if (!await f.exists()) return null;
      final raw = (await f.readAsString()).trim();
      if (raw.isEmpty) return null;
      final parts = raw.split('|');
      final v = parts.first.trim();
      if (v.isEmpty) return null;
      if (parts.length < 2) return null; // صيغة قديمة من غير وقت = خلصت مدتها
      final at = int.tryParse(parts[1].trim());
      if (at == null) return null;
      final when = DateTime.fromMillisecondsSinceEpoch(at);
      if (DateTime.now().difference(when) >= skipWindow) return null;
      return v;
    } catch (_) {
      return null;
    }
  }

  static Future<void> skipVersion(String version) async {
    try {
      final dir = await getApplicationSupportDirectory();
      await File(p.join(dir.path, 'update_skip.txt'))
          .writeAsString('$version|${DateTime.now().millisecondsSinceEpoch}', flush: true);
    } catch (_) {}
  }

  /// نوع المعمارية بصيغة الملف: arm64 / armv7 / x86_64.
  static Future<String?> abiKey() async {
    try {
      final raw = await _ch.invokeMethod<String>('abi');
      return mapAbi(raw);
    } catch (_) {
      return null;
    }
  }

  /// مقارنة أرقام الإصدارات: 1.0.10 أحدث من 1.0.9.
  static int compareVersions(String a, String b) {
    List<int> parts(String v) =>
        v.split('.').map((e) => int.tryParse(e.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0).toList();
    final pa = parts(a);
    final pb = parts(b);
    for (var i = 0; i < 3; i++) {
      final x = i < pa.length ? pa[i] : 0;
      final y = i < pb.length ? pb[i] : 0;
      if (x != y) return x.compareTo(y);
    }
    return 0;
  }

  /// تحويل اسم المعمارية من أندرويد للاسم المستخدم في ملف الإصدارات.
  static String? mapAbi(String? raw) {
    switch (raw) {
      case 'arm64-v8a':
        return 'arm64';
      case 'armeabi-v7a':
      case 'armeabi':
        return 'armv7';
      case 'x86_64':
        return 'x86_64';
      case 'x86':
        return 'x86_64';
      default:
        return null;
    }
  }

  /// رابط قراءة الملف من غير كاش: واجهة جيت هاب بترجّع المحتوى الحالي.
  /// (raw.githubusercontent بيتخدّم من CDN وباراميتر عشوائي مش بينفع معاه —
  /// شوفنا x-cache: HIT على نفس النسخة القديمة بنفس الـetag.)
  static Uri? freshUrl(String raw) {
    final u = Uri.tryParse(raw);
    if (u == null || u.host != 'raw.githubusercontent.com') return null;
    final parts = u.pathSegments; // [owner, repo, branch, ...path]
    if (parts.length < 4) return null;
    return Uri.parse('https://api.github.com/repos/${parts[0]}/${parts[1]}'
        '/contents/${parts.sublist(3).join('/')}?ref=${parts[2]}');
  }

  /// أحدث إصدار منشور، أو null لو تعذّر قراءة الملف.
  /// الترتيب: واجهة جيت هاب (مفيش كاش خالص) → الملف العادي بكسر كاش كاحتياطي.
  static Future<UpdateInfo?> check() async {
    final api = freshUrl(manifestUrl);
    if (api != null) {
      final viaApi = await _read(api, acceptRaw: true, source: 'api');
      if (viaApi != null) return viaApi;
    }
    final bust = DateTime.now().millisecondsSinceEpoch;
    final url = Uri.parse(manifestUrl).replace(queryParameters: {
      ...Uri.parse(manifestUrl).queryParameters,
      'v': '$bust',
    });
    return _read(url, acceptRaw: false, source: 'raw');
  }

  static Future<UpdateInfo?> _read(Uri url,
      {required bool acceptRaw, required String source}) async {
    try {
      final r = await http.get(url, headers: {
        'cache-control': 'no-cache, no-store, max-age=0',
        'pragma': 'no-cache',
        if (acceptRaw) 'accept': 'application/vnd.github.raw',
      }).timeout(const Duration(seconds: 20));
      debugPrint('UPDATE> GET[$source] $url');
      debugPrint('UPDATE> HTTP[$source] ${r.statusCode} age=${r.headers['age']} '
          'cache=${r.headers['cache-control']} etag=${r.headers['etag']} bytes=${r.bodyBytes.length}');
      if (r.statusCode != 200) return null;
      final map = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      final info = await PackageInfo.fromPlatform();
      final abi = await abiKey();
      final parsed = UpdateInfo.fromJson(map, installedVersion: info.version, abi: abi);
      logLine('ملف الإصدارات: ${parsed.version} (${parsed.build}) · المثبت ${info.version} '
          '· النوع ${abi ?? '—'} · فرق=${parsed.hasPatch} كامل=${parsed.hasApk}');
      return parsed;
    } catch (e) {
      debugPrint('UPDATE> فشل[$source]: $e');
      return null;
    }
  }

  /// سجل التحديث: بيتعرض في شاشة التحديث نفسه، فلو حصلت مشكلة تبان البصمات
  /// على طول من غير تخمين. آخر ٤٠ سطر.
  static final List<String> log = <String>[];

  static void logLine(String line) {
    final stamp = DateTime.now().toIso8601String().substring(11, 19);
    log.add('$stamp  $line');
    if (log.length > 40) log.removeAt(0);
    debugPrint('UPDATE> $line');
  }

  /// بصمة الملف المثبت نفسه (مش بصمة الجهاز). الفرق بيتبني من ملف معيّن،
  /// ولو المثبت مش هو الملف ده الفرق بيدّي ملف تالف — فبنقارن قبل التطبيق.
  static Future<String?> installedApkSha() async {
    try {
      final apkPath = await _ch.invokeMethod<String>('apkPath');
      if (apkPath == null || apkPath.isEmpty) return null;
      final bytes = await File(apkPath).readAsBytes();
      return sha256.convert(bytes).toString();
    } catch (_) {
      return null;
    }
  }

  /// مسار التحديث: فرق بس لما بصمة المثبت تساوي بصمة المصدر المنشورة،
  /// وغير كده النسخة الكاملة — نفس الشاشة ونفس الشريط، مش خطأ.
  static bool usePatch(UpdateInfo info, String? installedSha) =>
      info.hasPatch &&
      info.patchFromSha256 != null &&
      installedSha != null &&
      installedSha == info.patchFromSha256;

  /// ينزّل الفرق ويبني الـAPK الجديد ويرجّع مساره، أو يرمي رسالة عربية واضحة.
  static Future<String> downloadAndBuild(
    UpdateInfo info, {
    void Function(int received, int total)? onProgress,
  }) async {
    final patchUrl = info.patchUrl;
    final patchSha = info.patchSha256;
    final apkSha = info.apkSha256;
    if (patchUrl == null || patchSha == null) {
      throw 'لا يوجد تحديث جزئي لهذه النسخة';
    }
    final dir = await getTemporaryDirectory();
    final patchFile = File(p.join(dir.path, 'update-${info.build}.wrdp'));
    final apkFile = File(p.join(dir.path, 'update-${info.build}.apk'));

    // ١) تنزيل الفرق
    await _download(patchUrl, patchFile, onProgress);

    // ٢) التحقق من الفرق نفسه
    final patchBytes = await patchFile.readAsBytes();
    final patchHash = sha256.convert(patchBytes).toString();
    if (patchHash != patchSha) {
      throw 'ملف التحديث تالف (البصمة غير مطابقة)';
    }

    logLine('بصمة الفرق المنزّل: $patchHash');
    logLine('بصمة المصدر المنشورة: ${info.patchFromSha256 ?? '—'}');
    // ٣) بناء الـAPK الجديد من الملف المثبت — بعد التأكد إنه هو نفس الملف
    // اللي الفرق اتبني منه. لو مش هو، بنكمّل بالنسخة الكاملة على طول.
    final apkPath = await _ch.invokeMethod<String>('apkPath');
    if (apkPath == null || apkPath.isEmpty) throw 'تعذّر قراءة ملف التطبيق المثبت';
    final oldBytes = await File(apkPath).readAsBytes();
    final oldSha = sha256.convert(oldBytes).toString();
    logLine('بصمة الملف المثبت: $oldSha');
    if (info.patchFromSha256 == null || oldSha != info.patchFromSha256) {
      debugPrint('UPDATE> الفرق مش من نفس الملف المثبت ($oldSha) — نسخة كاملة');
      return downloadFull(info, onProgress: onProgress);
    }
    final newBytes = applyPatch(oldBytes, patchBytes);

    // ٤) التحقق من الناتج: البصمة، والتوقيع زي التطبيق المثبت
    final newHash = sha256.convert(newBytes).toString();
    logLine('بصمة الناتج: $newHash · المنشورة: ${apkSha ?? '—'}');
    if (apkSha != null && newHash != apkSha) {
      throw 'النسخة الجديدة غير مطابقة للبصمة المنشورة';
    }
    await apkFile.writeAsBytes(newBytes, flush: true);
    await verifySigner(apkFile.path);
    return apkFile.path;
  }

  /// تنزيل النسخة الكاملة (لما مفيش فرق متاح للنسخة المثبتة).
  static Future<String> downloadFull(
    UpdateInfo info, {
    void Function(int received, int total)? onProgress,
  }) async {
    final url = info.apkUrl;
    final sha = info.apkSha256;
    if (url == null || sha == null) throw 'لا يوجد ملف للنسخة الجديدة';
    final dir = await getTemporaryDirectory();
    final apkFile = File(p.join(dir.path, 'full-${info.build}.apk'));
    await _download(url, apkFile, onProgress);
    final hash = sha256.convert(await apkFile.readAsBytes()).toString();
    logLine('نسخة كاملة: بصمة المنزّل $hash · المنشورة $sha');
    if (hash != sha) throw 'النسخة المنزّلة تالفة (البصمة غير مطابقة)';
    await verifySigner(apkFile.path);
    return apkFile.path;
  }

  static Future<void> _download(
    String url,
    File to,
    void Function(int received, int total)? onProgress,
  ) async {
    final client = http.Client();
    try {
      final req = http.Request('GET', Uri.parse(url));
      final resp = await client.send(req).timeout(const Duration(minutes: 5));
      if (resp.statusCode != 200) throw 'تعذّر تنزيل التحديث';
      final total = resp.contentLength ?? 0;
      final sink = to.openWrite();
      var got = 0;
      await for (final chunk in resp.stream) {
        sink.add(chunk);
        got += chunk.length;
        onProgress?.call(got, total);
      }
      await sink.flush();
      await sink.close();
    } finally {
      client.close();
    }
  }

  /// يتأكد إن الملف الجديد موقّع بنفس مفتاح التطبيق المثبت.
  static Future<void> verifySigner(String path) async {
    final same = await _ch.invokeMethod<bool>('sameSigner', {'path': path});
    if (same != true) throw 'توقيع النسخة الجديدة مختلف — تم رفض التحديث';
  }

  /// يسأل أندرويد يثبّت الملف (يظهر مربع التثبيت للمستخدم).
  static Future<void> install(String apkPath) async {
    await _ch.invokeMethod('install', {'path': apkPath});
  }

  /// هل التطبيق مسموح له يطلب تثبيت تطبيقات.
  static Future<bool> canInstall() async {
    try {
      final ok = await _ch.invokeMethod<bool>('canInstall');
      return ok ?? true;
    } catch (_) {
      return true;
    }
  }

  /// يفتح شاشة السماح بالتثبيت من الإعدادات.
  static Future<void> askInstallPermission() async {
    try {
      await _ch.invokeMethod('askInstallPermission');
    } catch (_) {}
  }

  /// يطبّق الفرق على الملف القديم. الصيغة: ترويسة ثم عمليات:
  ///   COPY: إزاحة (٤ بايت) وطول (٤ بايت) — من الملف القديم
  ///   LIT:  طول (٤ بايت) ثم البايتات
  static Uint8List applyPatch(Uint8List oldFile, Uint8List patch) {
    final magic = ascii.encode('WRDP1');
    if (patch.length < magic.length) throw 'ملف تحديث غير معروف';
    for (var i = 0; i < magic.length; i++) {
      if (patch[i] != magic[i]) throw 'ملف تحديث غير معروف';
    }
    final bd = ByteData.sublistView(patch);
    var at = magic.length;
    final out = BytesBuilder(copy: false);
    while (at < patch.length) {
      final op = patch[at];
      at += 1;
      if (op == 0) {
        if (at + 8 > patch.length) throw 'ملف تحديث تالف';
        final off = bd.getUint32(at);
        final len = bd.getUint32(at + 4);
        at += 8;
        if (off + len > oldFile.length) throw 'ملف تحديث لا يناسب هذه النسخة';
        out.add(Uint8List.sublistView(oldFile, off, off + len));
      } else if (op == 1) {
        if (at + 4 > patch.length) throw 'ملف تحديث تالف';
        final len = bd.getUint32(at);
        at += 4;
        if (at + len > patch.length) throw 'ملف تحديث تالف';
        out.add(Uint8List.sublistView(patch, at, at + len));
        at += len;
      } else {
        throw 'ملف تحديث تالف';
      }
    }
    return out.toBytes();
  }
}

class UpdateInfo {
  final int build;
  final String version;
  final String installedVersion;
  final String? abi;
  final String? apkUrl;
  final String? apkSha256;
  final int apkSize;
  final String? patchUrl;
  final String? patchSha256;
  final int? patchSize;

  /// بصمة الـAPK اللي الفرق ده اتبني منه. التطبيق بيقارنها بالملف المثبت،
  /// ولو مش مطابقة بيروح للنسخة الكاملة بدل ما يبني ملف تالف.
  final String? patchFromSha256;
  final List<String> notes;

  UpdateInfo({
    required this.build,
    required this.version,
    required this.installedVersion,
    required this.abi,
    this.apkUrl,
    this.apkSha256,
    this.apkSize = 0,
    this.patchUrl,
    this.patchSha256,
    this.patchSize,
    this.patchFromSha256,
    this.notes = const [],
  });

  bool get isNewer => Updater.compareVersions(version, installedVersion) > 0;
  bool get hasPatch => patchUrl != null && patchSha256 != null;
  bool get hasApk => apkUrl != null && apkSha256 != null;

  static UpdateInfo fromJson(
    Map<String, dynamic> m, {
    required String installedVersion,
    String? abi,
  }) {
    final apks = (m['apks'] as Map?)?.cast<String, dynamic>() ?? {};
    final apk = (abi == null ? null : apks[abi] as Map?)?.cast<String, dynamic>();
    final patches = (m['patches'] as Map?)?.cast<String, dynamic>() ?? {};
    final fromMine = (patches[installedVersion] as Map?)?.cast<String, dynamic>();
    final patch = (abi == null ? null : fromMine?[abi] as Map?)?.cast<String, dynamic>();
    return UpdateInfo(
      build: (m['build'] as num?)?.toInt() ?? 0,
      version: (m['version'] ?? '') as String,
      installedVersion: installedVersion,
      abi: abi,
      apkUrl: apk?['url'] as String?,
      apkSha256: apk?['sha256'] as String?,
      apkSize: (apk?['size'] as num?)?.toInt() ?? 0,
      patchUrl: patch?['url'] as String?,
      patchSha256: patch?['sha256'] as String?,
      patchSize: (patch?['size'] as num?)?.toInt(),
      patchFromSha256: patch?['from_sha256'] as String?,
      notes: ((m['notes'] as List?) ?? const []).map((e) => '$e').toList(),
    );
  }
}
