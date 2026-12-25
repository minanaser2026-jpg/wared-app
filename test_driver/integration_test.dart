import 'dart:io';
import 'package:integration_test/integration_test_driver_extended.dart';

/// بيكتب كل screenshot كملف PNG في مجلد screenshots/
Future<void> main() async {
  await integrationDriver(
    onScreenshot: (String name, List<int> bytes, [Map<String, Object?>? args]) async {
      final dir = Directory('screenshots');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      final f = File('screenshots/$name.png');
      await f.writeAsBytes(bytes);
      return true;
    },
  );
}
