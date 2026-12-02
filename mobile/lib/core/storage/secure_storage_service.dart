import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:math';

class SecureStorageService {
  static const _accessToken = 'auth.access_token';
  static const _refreshToken = 'auth.refresh_token';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  Future<void> saveAccessToken(String token) =>
      _storage.write(key: _accessToken, value: token);
  Future<String?> getAccessToken() => _storage.read(key: _accessToken);
  Future<void> saveRefreshToken(String token) =>
      _storage.write(key: _refreshToken, value: token);
  Future<String?> getRefreshToken() => _storage.read(key: _refreshToken);
  Future<void> clearTokens() async {
    await _storage.delete(key: _accessToken);
    await _storage.delete(key: _refreshToken);
  }

  static Future<String>? _loadingDeviceIdentifier;

  Future<String> deviceIdentifier() {
    return _loadingDeviceIdentifier ??= _readOrCreateIdentifier().whenComplete(
      () => _loadingDeviceIdentifier = null,
    );
  }

  Future<String> _readOrCreateIdentifier() async {
    const key = 'device.installation_id';
    final existing = await _storage.read(key: key);
    if (existing != null && existing.isNotEmpty) return existing;
    final random = Random.secure();
    final id = List.generate(
      32,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    await _storage.write(key: key, value: id);
    return id;
  }
}
