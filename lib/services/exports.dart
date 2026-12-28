import 'dart:typed_data';

import 'package:flutter/services.dart';

/// حفظ الملفات اللي التطبيق بيصدّرها في مكان عام يشوفه المستخدم:
/// Download/WARED ONE — بيبان في «الملفات» وفي واتساب وفي الطباعة.
/// ملف اختاره المستخدم من «الملفات» في الجهاز.
class PickedFile {
  final String name;
  final Uint8List bytes;
  const PickedFile({required this.name, required this.bytes});
}

class Exports {
  Exports._();

  static const MethodChannel _ch = MethodChannel('wared/exports');

  /// بيرجّع المسار الظاهر للمستخدم (مثال: Download/WARED ONE/wared-receipt-12.pdf).
  static Future<String> saveToDownloads({
    required String name,
    required String mime,
    required Uint8List bytes,
  }) async {
    final path = await _ch.invokeMethod<String>('saveToDownloads', {
      'name': name,
      'mime': mime,
      'bytes': bytes,
    });
    return path ?? 'Download/WARED ONE/$name';
  }

  /// بيختار المستخدم ملف النسخة الاحتياطية من «الملفات» في الجهاز.
  /// بيرجّع null لو المستخدم قفل النافذة من غير ما يختار.
  static Future<PickedFile?> pickFile() async {
    final res = await _ch.invokeMapMethod<String, dynamic>('pickFile');
    if (res == null) return null;
    final raw = res['bytes'];
    final bytes = raw is Uint8List
        ? raw
        : (raw is List<int> ? Uint8List.fromList(raw) : Uint8List(0));
    if (bytes.isEmpty) return null;
    return PickedFile(
      name: (res['name'] as String?) ?? 'wared-backup.json',
      bytes: bytes,
    );
  }
}
