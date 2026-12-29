import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import 'auth_models.dart';

/// Thin wrapper over the backend's /api/auth endpoints. All methods throw
/// [ApiException] on failure, with human-readable messages the UI can display.
class AuthRepository {
  AuthRepository(this._api);
  final ApiClient _api;

  Future<AuthSession> signup({
    required String fullName,
    required String email,
    required String password,
    required String educationLevel,
    required String fieldOfStudy,
    required bool acceptTerms,
  }) async {
    final body = {
      'full_name': fullName,
      'email': email,
      'password': password,
      'education_level': educationLevel,
      'field_of_study': fieldOfStudy,
      'accept_terms': acceptTerms,
    };
    final res = await _api.postJson('/auth/signup', body: body);
    return _toSession(res);
  }

  Future<AuthSession> login({
    required String email,
    required String password,
    required bool rememberMe,
  }) async {
    final res = await _api.postJson('/auth/login', body: {
      'email': email,
      'password': password,
      'remember_me': rememberMe,
    });
    return _toSession(res);
  }

  Future<void> logout({String? refreshToken}) async {
    try {
      await _api.postJson('/auth/logout', body: {
        if (refreshToken != null) 'refresh_token': refreshToken,
      });
    } on ApiException {
      // Server failure must not block the client-side sign-out.
    }
  }

  Future<AuthSession> refresh({required String refreshToken}) async {
    final res = await _api.postJson('/auth/refresh', body: {
      'refresh_token': refreshToken,
    });
    return _toSession(res);
  }

  Future<String> forgotPassword({required String email}) async {
    final res = await _api.postJson('/auth/forgot-password', body: {'email': email});
    return (res['message'] ?? 'Check your email for a reset link.').toString();
  }

  Future<String> resetPassword({required String token, required String newPassword}) async {
    final res = await _api.postJson('/auth/reset-password', body: {
      'token': token,
      'new_password': newPassword,
    });
    return (res['message'] ?? 'Password updated.').toString();
  }

  Future<AuthUser> fetchMe() async {
    final res = await _api.getJson('/auth/me');
    return AuthUser.fromJson(res);
  }

  AuthSession _toSession(Map<String, dynamic> json) {
    final user = AuthUser.fromJson((json['user'] as Map).cast<String, dynamic>());
    final tokens = AuthTokens.fromJson((json['tokens'] as Map).cast<String, dynamic>());
    return AuthSession(user: user, tokens: tokens);
  }
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(apiClientProvider)),
);
