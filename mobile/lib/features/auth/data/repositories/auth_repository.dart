import '../../../../core/storage/secure_storage_service.dart';
import '../../domain/entities/auth_user.dart';
import '../datasources/auth_remote_data_source.dart';

class AuthRepository {
  AuthRepository(this._remote, this._storage);
  final AuthRemoteDataSource _remote;
  final SecureStorageService _storage;

  Future<AuthUser> login(String email, String password) async {
    await _storage.clearTokens();
    final generation = SecureStorageService.sessionGeneration;
    final data = await _remote.login(email, password);
    await _storage.saveSession(
      data['accessToken'] as String,
      data['refreshToken'] as String,
      generation,
    );
    return AuthUser.fromJson(Map<String, dynamic>.from(data['profile'] as Map));
  }

  Future<AuthUser> restore() async {
    await _storage.removeLegacyPasswords();
    final access = await _storage.getAccessToken();
    if (access == null) throw StateError('No saved session');
    return AuthUser.fromJson(await _remote.me(access));
  }

  Future<void> logout() async {
    final access = await _storage.getAccessToken();
    await _storage.clearTokens();
    if (access == null) return;
    try {
      await _remote.logout(access);
    } catch (_) {
      // Local logout must work even when the device is offline.
    }
  }

  Future<void> requestDeviceReplacement(
    String email,
    String password,
    String reason,
  ) => _remote.requestDeviceReplacement(email, password, reason);

  Future<void> forgotPassword(String email) => _remote.forgotPassword(email);

  Future<AuthUser> changePassword({
    required String email,
    required String currentPassword,
    required String newPassword,
  }) async {
    final access = await _storage.getAccessToken();
    if (access == null) throw StateError('Session has expired');
    await _remote.changePassword(access, currentPassword, newPassword);
    await _storage.clearTokens();

    // Re-authenticate with new password after backend confirmed password change
    return login(email, newPassword);
  }
}
