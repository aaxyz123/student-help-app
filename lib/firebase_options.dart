import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Local stub options to avoid compile-time dependency on firebase_core
/// until Firebase is explicitly configured.
class DefaultFirebaseOptions {
  static Map<String, String> get currentPlatform {
    if (kIsWeb) return web;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        return windows;
      case TargetPlatform.linux:
        return linux;
      default:
        return const {};
    }
  }

  static const Map<String, String> web = {
    'apiKey': '',
    'appId': '',
    'messagingSenderId': '',
    'projectId': '',
  };

  static const Map<String, String> android = {
    'apiKey': '',
    'appId': '',
    'messagingSenderId': '',
    'projectId': '',
  };

  static const Map<String, String> ios = {
    'apiKey': '',
    'appId': '',
    'messagingSenderId': '',
    'projectId': '',
  };

  static const Map<String, String> macos = {
    'apiKey': '',
    'appId': '',
    'messagingSenderId': '',
    'projectId': '',
  };

  static const Map<String, String> windows = {
    'apiKey': '',
    'appId': '',
    'messagingSenderId': '',
    'projectId': '',
  };

  static const Map<String, String> linux = {
    'apiKey': '',
    'appId': '',
    'messagingSenderId': '',
    'projectId': '',
  };
}
