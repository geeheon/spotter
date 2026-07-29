import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Stores the user's LLM API key encrypted on-device (Android Keystore via
/// flutter_secure_storage). The key never leaves the device except in the
/// Authorization header of the user's own direct calls to DeepSeek.
class ApiKeyStore {
  static const _key = 'deepseek_api_key';
  final FlutterSecureStorage _storage;

  const ApiKeyStore([this._storage = const FlutterSecureStorage()]);

  Future<String?> read() async {
    final v = await _storage.read(key: _key);
    return (v == null || v.isEmpty) ? null : v;
  }

  Future<void> write(String value) =>
      _storage.write(key: _key, value: value.trim());

  Future<void> clear() => _storage.delete(key: _key);
}
