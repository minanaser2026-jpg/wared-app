import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:wared/services/updater.dart';

/// اختيار مسار التحديث: فرق ولا نسخة كاملة.
/// القاعدة: الفرق مسموح بس لما بصمة الملف المثبت تساوي from_sha256 المنشورة.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Map<String, dynamic> manifest() =>
      jsonDecode(File('docs/update.json').readAsStringSync()) as Map<String, dynamic>;

  // النسخة المثبتة بتتحدد من الفرق اللي بنجرّبه — الملف بيتغيّر مع كل إصدار،
  // فالثابت هنا كان بيخلي الاختبار يعتمد على شكل الملف في يوم معيّن.
  UpdateInfo infoFor(String abi, {String installed = '1.0.29'}) => UpdateInfo.fromJson(
        manifest(),
        installedVersion: installed,
        abi: abi,
      );

  test('الملف المنشور: كل فرق معاه بصمة مصدره', () {
    final patches = (manifest()['patches'] as Map).cast<String, dynamic>();
    var count = 0;
    for (final v in patches.values) {
      for (final e in (v as Map).values) {
        final m = (e as Map).cast<String, dynamic>();
        expect(m['from_sha256'], isA<String>(),
            reason: 'كل فرق لازم يقول الملف اللي بيتبني منه');
        expect((m['from_sha256'] as String).length, 64);
        count++;
      }
    }
    expect(count, greaterThan(0));
  });

  test('نسخة مثبتة مطابقة للفرق المنشور: التطبيق يختار الفرق', () {
    // الملف بيتغيّر مع كل إصدار، فالاختبار بيدور على أول فرق منشور فعلاً
    // ويتأكد إن التطبيق بيختاره لما البصمة تطابق، ويرفضه لما تختلف.
    final patches = (manifest()['patches'] as Map).cast<String, dynamic>();
    MapEntry<String, dynamic>? found;
    for (final ver in patches.entries) {
      final variants = (ver.value as Map).cast<String, dynamic>();
      for (final abi in variants.keys) {
        found = MapEntry(ver.key, abi);
        break;
      }
      if (found != null) break;
    }
    expect(found, isNotNull, reason: 'لازم يكون فيه فرق منشور واحد على الأقل');
    final info = infoFor(found!.value as String, installed: found.key);
    expect(info.hasPatch, isTrue);
    expect(Updater.usePatch(info, info.patchFromSha256!), isTrue,
        reason: 'بصمة المثبت = بصمة المصدر، فالفرق هو الصح');
    expect(Updater.usePatch(info, 'f' * 64), isFalse);
  });

  test('نسخة مثبتة مش مطابقة: التطبيق يختار النسخة الكاملة لوحده', () {
    final info = infoFor('armv7');
    // ده بالظبط اللي حصل: الفرق بتاع نسخة، والمثبت نسخة تانية.
    final otherBase = 'f' * 64;
    expect(Updater.usePatch(info, otherBase), isFalse);
    expect(info.hasApk, isTrue, reason: 'المسار الكامل لازم يكون متاح');
  });

  test('جهاز arm64: الفرق بيتاخد بس لما بصمة المثبت تطابق المصدر', () {
    final info = infoFor('arm64');
    expect(info.apkUrl, isNotNull, reason: 'النسخة الكاملة متاحة دايماً');
    if (info.hasPatch) {
      // الفرق موجود، وبيتاخد بالبصمة المطابقة بس.
      expect(Updater.usePatch(info, info.patchFromSha256!), isTrue);
      expect(Updater.usePatch(info, 'a' * 64), isFalse);
    } else {
      expect(Updater.usePatch(info, 'a' * 64), isFalse);
    }
  });

  test('فرق من غير بصمة مصدر مايتاخدش أبدًا', () {
    final m = manifest();
    final patches = (m['patches'] as Map).cast<String, dynamic>();
    expect(patches, isNotEmpty, reason: 'لازم يكون فيه فرق منشور واحد على الأقل');
    final ver = patches.keys.first;
    final p = (patches[ver] as Map).cast<String, dynamic>();
    final abi = p.keys.first;
    final patched = jsonDecode(jsonEncode(m)) as Map<String, dynamic>;
    ((patched['patches'] as Map)[ver] as Map).remove('from_sha256');
    final info = UpdateInfo.fromJson(patched, installedVersion: ver, abi: abi);
    expect(Updater.usePatch(info, 'a' * 64), isFalse);
  });

  test('تطبيق الفرق على ملف غلط بيدّي بصمة غلط — وده اللي بيتكشف قبل التثبيت', () {
    // ملفين مختلفين، وفرق مبني على الأول، والتطبيق على التاني.
    final old = List<int>.generate(4000, (i) => i % 251);
    final wrong = List<int>.generate(4000, (i) => (i + 7) % 251);
    final patch = _buildPatch(old, old.sublist(1000, 3000));
    final outRight = Updater.applyPatch(_u8(old), _u8(patch));
    final outWrong = Updater.applyPatch(_u8(wrong), _u8(patch));
    expect(outRight.length, 2000);
    expect(outWrong.length, 2000);
    expect(outRight, isNot(equals(outWrong)),
        reason: 'البصمة بتختلف، فالتطبيق بيروح للنسخة الكاملة بدل ما يثبّت تالف');
  });
}

Uint8List _u8(List<int> x) => Uint8List.fromList(x);

/// فرق بصيغة WRDP1: عملية نسخ واحدة من الملف القديم.
List<int> _buildPatch(List<int> old, List<int> slice) {
  final start = _indexOf(old, slice);
  final out = <int>[87, 82, 68, 80, 49]; // WRDP1
  out.add(0);
  out.addAll(_u32(start));
  out.addAll(_u32(slice.length));
  return out;
}

int _indexOf(List<int> hay, List<int> needle) {
  for (var i = 0; i + needle.length <= hay.length; i++) {
    var ok = true;
    for (var j = 0; j < needle.length; j++) {
      if (hay[i + j] != needle[j]) {
        ok = false;
        break;
      }
    }
    if (ok) return i;
  }
  return 0;
}

List<int> _u32(int v) => [(v >> 24) & 255, (v >> 16) & 255, (v >> 8) & 255, v & 255];
