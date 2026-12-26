import 'dart:typed_data';

import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:printing/printing.dart';

/// طابعة مقترنة على الجهاز.
class BtPrinter {
  final String name;
  final String mac;
  const BtPrinter(this.name, this.mac);
}

/// كل التعامل مع الطابعات: الحرارية بالبلوتوث، والطباعة عبر نظام الجهاز
/// (طابعة واي فاي أو شبكة أو أي طابعة معرّفة على التليفون).
class PrinterService {
  PrinterService._();

  static Future<bool> bluetoothOn() async {
    try {
      return await PrintBluetoothThermal.bluetoothEnabled;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> permissionOk() async {
    try {
      return await PrintBluetoothThermal.isPermissionBluetoothGranted;
    } catch (_) {
      return false;
    }
  }

  /// الطابعات المقترنة بالتليفون (المستخدم بيقترن بيها مرة واحدة من إعدادات الجهاز).
  static Future<List<BtPrinter>> paired() async {
    try {
      final list = await PrintBluetoothThermal.pairedBluetooths;
      return [for (final p in list) BtPrinter(p.name, p.macAdress)];
    } catch (_) {
      return const [];
    }
  }

  static Future<bool> connected() async {
    try {
      return await PrintBluetoothThermal.connectionStatus;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> connect(String mac) async {
    try {
      return await PrintBluetoothThermal.connect(macPrinterAddress: mac);
    } catch (_) {
      return false;
    }
  }

  static Future<void> disconnect() async {
    try {
      await PrintBluetoothThermal.disconnect;
    } catch (_) {}
  }

  /// يبعت الأوامر للطابعة. لو مش متوصّل، بيوصّل الأول.
  static Future<bool> send(Uint8List bytes, {required String mac}) async {
    var ok = await connected();
    if (!ok) ok = await connect(mac);
    if (!ok) return false;
    try {
      return await PrintBluetoothThermal.writeBytes(bytes);
    } catch (_) {
      return false;
    }
  }

  /// الطباعة عبر نظام الجهاز: بتفتح شاشة الطباعة الرسمية، ومنها أي طابعة
  /// واي فاي أو شبكة معرّفة على التليفون، أو حفظ كملف.
  static Future<bool> systemPrint(Uint8List pdf, {required String jobName}) async {
    try {
      final r = await Printing.layoutPdf(
        name: jobName,
        onLayout: (_) async => pdf,
      );
      return r;
    } catch (_) {
      return false;
    }
  }
}
