import 'dart:io';
import 'package:integration_test/integration_test_driver_extended.dart';

Future<void> main() async {
  Future<void> network(bool on) async {
    final adb = Platform.environment['ADB'] ?? 'adb';
    for (final service in ['wifi', 'data']) {
      final result = await Process.run(adb, [
        'shell',
        'svc',
        service,
        on ? 'enable' : 'disable',
      ]);
      if (result.exitCode != 0) {
        throw StateError('adb network: ${result.stderr}');
      }
    }
  }

  final adb = Platform.environment['ADB'] ?? 'adb';
  await Process.run(adb, ['reverse', 'tcp:3002', 'tcp:3002']);
  final control = await HttpServer.bind(InternetAddress.loopbackIPv4, 3002);
  control.listen((request) async {
    await network(request.uri.path != '/offline');
    request.response.write('ok');
    await request.response.close();
  });
  await network(true);
  try {
    await integrationDriver(
      onScreenshot: (name, bytes, [args]) async {
        await Directory('screenshots').create(recursive: true);
        await File('screenshots/$name.png').writeAsBytes(bytes);
        // Android screenshots are delivered after the test, so network control
        // uses a separate HTTP channel forwarded over USB/adb.
        await network(true);
        return true;
      },
    );
  } finally {
    await network(true);
  }
}
