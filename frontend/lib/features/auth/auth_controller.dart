import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import 'auth_models.dart';
import 'auth_repository.dart';
import 'auth_storage.dart';

/// What the app knows about the signed-in user at any moment.
///
/// `loading` is true until we've consulted stored tokens on startup, so the
/// router can wait before deciding where to send the user. It must stay false
/// afterwards: the app swaps the whole router for a splash while it is true,
/// which would wipe half-filled login and signup forms.
/// If a stored session turns out to be invalid, we clear it silently rather
/// than flash an error.
class AuthState {
  const AuthState({
    this.session,
    this.loading = false,
    this.error,
  });

  final AuthSession? session;
  final bool loading;
  final String? error;

  bool get isAuthenticated => session != null;

  AuthState copyWith({AuthSession? session, bool? loading, String? error, bool clearSession = false, bool clearError = false}) {
    return AuthState(
      session: clearSession ? null : (session ?? this.session),
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class AuthController extends StateNotifier<AuthState> {
  AuthController(this._ref) : super(const AuthState(loading: true)) {
    _ref.read(apiClientProvider).setAccessTokenProvider(() => state.session?.tokens.accessToken);
    _ref.read(apiClientProvider).setTokenRefresher(_refreshSession);
    _bootstrap();
  }

  final Ref _ref;

  AuthRepository get _repo => _ref.read(authRepositoryProvider);

  Future<AuthStorage> get _storage async => _ref.read(authStorageProvider.future);

  /// Restore a session from disk on startup, if there is one. If the server
  /// rejects the stored refresh token (expired, revoked), we silently fall back
  /// to the signed-out state.
  Future<void> _bootstrap() async {
    try {
      final storage = await _storage;
      final stored = storage.read();
      if (stored == null) {
        state = const AuthState(loading: false);
        return;
      }
      // Try to upgrade the stored (possibly expired) access token with a refresh.
      try {
        final session = await _repo.refresh(refreshToken: stored.tokens.refreshToken);
        await storage.write(session, remember: storage.rememberFlag);
        state = AuthState(session: session, loading: false);
      } on ApiException catch (e) {
        // Being offline is no reason to forget the session.
        if (e.statusCode != null && e.statusCode! < 500) await storage.clear();
        state = const AuthState(loading: false);
      }
    } catch (e, st) {
      if (kDebugMode) debugPrint('auth bootstrap failed: $e\n$st');
      state = const AuthState(loading: false);
    }
  }

  Future<String?> _refreshSession() async {
    final current = state.session;
    if (current == null) return null;
    try {
      final session = await _repo.refresh(refreshToken: current.tokens.refreshToken);
      final storage = await _storage;
      await storage.write(session, remember: storage.rememberFlag);
      state = AuthState(session: session);
      return session.tokens.accessToken;
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        await (await _storage).clear();
        state = AuthState(error: e.message);
      }
      return null;
    }
  }

  Future<bool> signup({
    required String fullName,
    required String email,
    required String password,
    required String educationLevel,
    required String fieldOfStudy,
    required bool acceptTerms,
    bool rememberMe = true,
  }) async {
    state = state.copyWith(clearError: true);
    try {
      final session = await _repo.signup(
        fullName: fullName,
        email: email,
        password: password,
        educationLevel: educationLevel,
        fieldOfStudy: fieldOfStudy,
        acceptTerms: acceptTerms,
      );
      final storage = await _storage;
      await storage.write(session, remember: rememberMe);
      state = AuthState(session: session, loading: false);
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(error: e.message);
      return false;
    }
  }

  Future<bool> login({
    required String email,
    required String password,
    required bool rememberMe,
  }) async {
    state = state.copyWith(clearError: true);
    try {
      final session = await _repo.login(
        email: email,
        password: password,
        rememberMe: rememberMe,
      );
      final storage = await _storage;
      await storage.write(session, remember: rememberMe);
      state = AuthState(session: session, loading: false);
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(error: e.message);
      return false;
    }
  }

  Future<void> logout() async {
    final refresh = state.session?.tokens.refreshToken;
    try {
      await _repo.logout(refreshToken: refresh);
    } catch (_) {
      // Local sign-out always wins; the token is also deleted server-side on expiry.
    }
    final storage = await _storage;
    await storage.clear();
    state = const AuthState(loading: false);
  }

  Future<String?> forgotPassword({required String email}) async {
    try {
      return await _repo.forgotPassword(email: email);
    } on ApiException catch (e) {
      state = state.copyWith(error: e.message);
      return null;
    }
  }

  Future<String?> resetPassword({required String token, required String newPassword}) async {
    try {
      return await _repo.resetPassword(token: token, newPassword: newPassword);
    } on ApiException catch (e) {
      state = state.copyWith(error: e.message);
      return null;
    }
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }
}

final authControllerProvider = StateNotifierProvider<AuthController, AuthState>(
  (ref) => AuthController(ref),
);
