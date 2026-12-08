import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/config/app_role.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../../data/datasources/auth_remote_data_source.dart';
import '../../data/repositories/auth_repository.dart';
import '../../domain/entities/auth_user.dart';

enum AuthStatus {
  initial,
  loading,
  unauthenticated,
  authenticated,
  refreshing,
  error,
}

class AuthState {
  const AuthState(
    this.status, {
    this.user,
    this.message,
    this.redirecting = false,
    this.deviceSetup,
  });

  final AuthStatus status;
  final AuthUser? user;
  final String? message;
  final bool redirecting;
  final String? deviceSetup;

  AuthState copyWith({
    AuthStatus? status,
    AuthUser? user,
    String? message,
    bool? redirecting,
  }) {
    return AuthState(
      status ?? this.status,
      user: user ?? this.user,
      message: message ?? this.message,
      redirecting: redirecting ?? this.redirecting,
      deviceSetup: deviceSetup,
    );
  }
}

final authRepositoryProvider = Provider(
  (ref) =>
      AuthRepository(AuthRemoteDataSource(ApiClient()), SecureStorageService()),
);

final authProvider = StateNotifierProvider<AuthController, AuthState>((ref) {
  final controller = AuthController(
    ref.read(authRepositoryProvider),
    ref.watch(appRoleProvider),
  );
  void expireSession() => controller.sessionExpired();
  ApiClient.onSessionExpired = expireSession;
  ref.onDispose(() {
    if (ApiClient.onSessionExpired == expireSession) {
      ApiClient.onSessionExpired = null;
    }
  });
  return controller;
});

class AuthController extends StateNotifier<AuthState> {
  AuthController(this._repository, [this._appRole = AppRole.student])
    : super(const AuthState(AuthStatus.initial));
  final AuthRepository _repository;
  final AppRole _appRole;

  void sessionExpired() {
    state = const AuthState(AuthStatus.unauthenticated, message: 'Your session has expired. Please sign in again.');
  }

  Future<void> restore() async {
    if (state.status == AuthStatus.loading ||
        state.status == AuthStatus.refreshing) {
      return;
    }
    state = const AuthState(AuthStatus.refreshing);
    try {
      final user = await _repository.restore();
      if (user.role.toUpperCase() != _appRole.apiRole) {
        await _repository.logout();
        state = const AuthState(AuthStatus.unauthenticated);
        return;
      }
      state = AuthState(AuthStatus.authenticated, user: user);
    } catch (_) {
      state = const AuthState(AuthStatus.unauthenticated);
    }
  }

  Future<bool> login(
    String email,
    String password, [
    String? selectedRole,
  ]) async {
    if (state.status == AuthStatus.loading) return false;
    state = const AuthState(AuthStatus.loading);
    try {
      final user = await _repository.login(email, password);
      final expectedRole = (selectedRole ?? _appRole.apiRole).toUpperCase();
      if (user.role.toUpperCase() != expectedRole) {
        await _repository.logout();
        state = AuthState(
          AuthStatus.unauthenticated,
          message:
              'This account is not a ${_appRole.displayName} account. Please sign in with a ${_appRole.displayName.toLowerCase()} account.',
        );
        return false;
      }
      state = AuthState(
        AuthStatus.authenticated,
        user: user,
        redirecting: true,
      );
      return true;
    } catch (e) {
      state = AuthState(
        AuthStatus.error,
        message: _friendly(e),
        deviceSetup: e is ApiException ? e.deviceSetup : null,
      );
      return false;
    }
  }

  Future<void> logout() async {
    if (state.status == AuthStatus.loading) return;
    state = const AuthState(AuthStatus.loading);
    try {
      await _repository.logout();
    } finally {
      state = const AuthState(AuthStatus.unauthenticated);
    }
  }

  Future<String?> forgotPassword(String email) async {
    try {
      await _repository.forgotPassword(email);
      return null;
    } catch (e) {
      return _friendly(e);
    }
  }

  Future<String?> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final currentUser = state.user;
    if (currentUser == null) {
      return 'Session expired. Please sign in again.';
    }
    state = state.copyWith(status: AuthStatus.loading);
    try {
      final updatedUser = await _repository.changePassword(
        email: currentUser.email,
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      state = AuthState(
        AuthStatus.authenticated,
        user: updatedUser,
        redirecting: true,
      );
      return null;
    } catch (e) {
      state = AuthState(
        AuthStatus.authenticated,
        user: currentUser,
        message: _friendly(e),
      );
      return _friendly(e);
    }
  }

  void clearMessage() {
    if (state.message != null) {
      state = state.copyWith(message: null);
    }
  }

  String _friendly(Object error) {
    final msg = error.toString();
    if (msg.startsWith('ApiException: ')) {
      return msg.substring(13);
    }
    return msg;
  }
}
