import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class TokenStorage {
  static const _storage = FlutterSecureStorage();
  static const _key = 'auth_token';

  static Future<String?> get() => _storage.read(key: _key);
  static Future<void> set(String t) => _storage.write(key: _key, value: t);
  static Future<void> clear() => _storage.delete(key: _key);
}
