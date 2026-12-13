import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'models.dart';

class Credentials {
  final FlutterSecureStorage storage;
  const Credentials({
    this.storage = const FlutterSecureStorage(
      iOptions: IOSOptions(
        accessibility: KeychainAccessibility.first_unlock_this_device,
      ),
    ),
  });
  Future<Session?> read() async {
    final raw = await storage.read(key: 'lab3-session');
    if (raw == null) {
      return null;
    }
    return Session.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> write(Session s) =>
      storage.write(key: 'lab3-session', value: jsonEncode(s.toJson()));
  Future<void> clear() => storage.delete(key: 'lab3-session');
}
