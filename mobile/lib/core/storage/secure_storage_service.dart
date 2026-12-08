import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:math';

class SecureStorageService {
  Future<void> removeLegacyPasswords() async {
    for (final role in ['STUDENT', 'TEACHER', 'INSTITUTION_ADMIN']) {
      await _storage.delete(key: 'remember.$role.password');
    }
  }

  Future<void> rememberEmail(String role, String email) =>
      _storage.write(key: 'remember.$role.email', value: email);

  Future<String?> rememberedEmail(String role) =>
      _storage.read(key: 'remember.$role.email');

  Future<void> forgetEmail(String role) =>
      _storage.delete(key: 'remember.$role.email');

  static const _accessToken = 'auth.access_token';
  static const _refreshToken = 'auth.refresh_token';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  Future<void> saveAccessToken(String token) =>
      _storage.write(key: _accessToken, value: token);
  Future<String?> getAccessToken() => _storage.read(key: _accessToken);
  Future<void> saveRefreshToken(String token) =>
      _storage.write(key: _refreshToken, value: token);
  Future<String?> getRefreshToken() => _storage.read(key: _refreshToken);
  static int _sessionGeneration = 0;
  static int get sessionGeneration => _sessionGeneration;
  static Future<void> _tokenWrites = Future.value();

  Future<void> clearTokens() {
    _sessionGeneration++;
    return _queueTokenWrite(() async {
      await _storage.delete(key: _accessToken);
      await _storage.delete(key: _refreshToken);
    });
  }

  Future<void> saveSession(String access, String refresh, int generation) =>
      _queueTokenWrite(() async {
        if (generation != _sessionGeneration) {
          throw StateError('Session changed');
        }
        await saveRefreshToken(refresh);
        await saveAccessToken(access);
      });

  static Future<void> _queueTokenWrite(Future<void> Function() write) {
    final result = _tokenWrites.then((_) => write());
    _tokenWrites = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace __) {},
    );
    return result;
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
