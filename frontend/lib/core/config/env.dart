import 'package:flutter/foundation.dart';

/// Backend address. Override at build/run time with:
///   --dart-define=API_BASE_URL=http://192.168.1.10:5000
/// No secrets belong here: this value is visible to anyone who runs the app.
class Env {
  static const String _override = String.fromEnvironment('API_BASE_URL');

  static String get apiBaseUrl {
    if (_override.isNotEmpty) return _override;
    if (kIsWeb) return 'http://localhost:5000';
    // The Android emulator reaches the host machine at 10.0.2.2, not localhost.
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:5000';
    }
    return 'http://localhost:5000';
  }
}
