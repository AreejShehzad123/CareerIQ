import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_models.dart';
import 'session_store_stub.dart' if (dart.library.html) 'session_store_web.dart';

/// Keeps the user's session.
///
/// With "Remember me" it survives restarts (SharedPreferences). Without it, the session
/// ends when the browser tab or the app is closed, and nothing stays on the device.
///
/// NOTE: SharedPreferences is NOT encrypted at rest. For a production build on
/// Android we would switch to flutter_secure_storage; on web, tokens live in
/// localStorage either way.
class AuthStorage {
  AuthStorage(this._prefs);
  final SharedPreferences _prefs;

  static const _kUser = 'auth.user';
  static const _kAccess = 'auth.access';
  static const _kRefresh = 'auth.refresh';
  static const _kRemember = 'auth.remember';
  static const _keys = [_kUser, _kAccess, _kRefresh];

  AuthSession? read() {
    // A tab that is signed in without "Remember me" keeps its own session.
    final get = readSessionValue(_kRefresh) != null ? readSessionValue : _prefs.getString;
    final userRaw = get(_kUser);
    final access = get(_kAccess);
    final refresh = get(_kRefresh);
    if (userRaw == null || access == null || refresh == null) return null;
    try {
      final userJson = jsonDecode(userRaw) as Map<String, dynamic>;
      return AuthSession(
        user: AuthUser.fromJson(userJson),
        tokens: AuthTokens(accessToken: access, refreshToken: refresh, expiresIn: 0),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> write(AuthSession session, {required bool remember}) async {
    await clear();
    await _prefs.setBool(_kRemember, remember);
    final values = [jsonEncode(session.user.toJson()), session.tokens.accessToken, session.tokens.refreshToken];
    for (var i = 0; i < _keys.length; i++) {
      if (remember) {
        await _prefs.setString(_keys[i], values[i]);
      } else {
        writeSessionValue(_keys[i], values[i]);
      }
    }
  }

  Future<void> clear() async {
    for (final key in _keys) {
      await _prefs.remove(key);
      writeSessionValue(key, null);
    }
    // Keep the remember flag so the login screen can prefill the checkbox.
  }

  /// How the current session is kept: it stays that way when it is renewed.
  bool get rememberFlag => readSessionValue(_kRefresh) == null && (_prefs.getBool(_kRemember) ?? true);
}

final sharedPrefsProvider = FutureProvider<SharedPreferences>(
  (ref) => SharedPreferences.getInstance(),
);

final authStorageProvider = FutureProvider<AuthStorage>((ref) async {
  final prefs = await ref.watch(sharedPrefsProvider.future);
  return AuthStorage(prefs);
});
