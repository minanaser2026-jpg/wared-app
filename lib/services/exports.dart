import 'dart:typed_data';

import 'package:flutter/services.dart';

/// حفظ الملفات اللي التطبيق بيصدّرها في مكان عام يشوفه المستخدم:
/// Download/WARED ONE — بيبان في «الملفات» وفي واتساب وفي الطباعة.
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
}
