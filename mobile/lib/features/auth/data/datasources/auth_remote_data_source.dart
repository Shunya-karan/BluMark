import '../../../../core/ble/attendance_device_registration.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/secure_storage_service.dart';

class AuthRemoteDataSource {
  AuthRemoteDataSource(this._client);
  final ApiClient _client;
  static const _base = '/api/v1/auth';
  Future<Map<String, dynamic>> login(String email, String password) async =>
      _client.post(
        '$_base/login',
        data: {
          'email': email,
          'password': password,
          'deviceIdentifier': await SecureStorageService().deviceIdentifier(),
        },
      );
  Future<Map<String, dynamic>> refresh(String refreshToken) async =>
      _client.post(
        '$_base/refresh',
        data: {
          'refreshToken': refreshToken,
          'deviceIdentifier': await SecureStorageService().deviceIdentifier(),
        },
      );

  Future<void> requestDeviceReplacement(
    String email,
    String password,
    String reason,
  ) async {
    final identifier = await SecureStorageService().deviceIdentifier();
    await _client.post(
      '$_base/request-device-replacement',
      data: {
        'email': email,
        'password': password,
        'reason': reason,
        'deviceIdentifier': identifier,
        ...await attendanceDeviceRegistration(identifier),
      },
    );
  }

  Future<Map<String, dynamic>> me(String accessToken) =>
      _client.get('$_base/me', accessToken: accessToken);
  Future<void> logout(String accessToken) async {
    await _client.post('$_base/logout', accessToken: accessToken);
  }

  Future<void> forgotPassword(String email) async {
    await _client.post('$_base/forgot-password', data: {'email': email});
  }

  Future<void> changePassword(
    String accessToken,
    String currentPassword,
    String newPassword,
  ) async {
    await _client.post(
      '$_base/change-password',
      accessToken: accessToken,
      data: {'currentPassword': currentPassword, 'newPassword': newPassword},
    );
  }
}
