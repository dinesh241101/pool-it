import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;

/// Firebase configuration supplied at build time:
///
/// flutter run \
///   --dart-define=FIREBASE_API_KEY=... \
///   --dart-define=FIREBASE_PROJECT_ID=... \
///   --dart-define=FIREBASE_MESSAGING_SENDER_ID=... \
///   --dart-define=FIREBASE_ANDROID_APP_ID=... \
///   --dart-define=GOOGLE_WEB_CLIENT_ID=...
///
/// Alternatively run `flutterfire configure` and replace this file with the
/// generated one.
class DefaultFirebaseOptions {
  // Public Firebase config, kept in sync with android/app/google-services.json
  // (Firebase API keys are not secrets). Any value can be overridden with
  // --dart-define at build time.
  static const String _apiKey = String.fromEnvironment(
    'FIREBASE_API_KEY',
    defaultValue: 'AIzaSyDW4IjMcOt3i-Aoj0bM_PQ9P0DvJzjDCGk',
  );
  static const String _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID', defaultValue: 'pool-it-ee50d');
  static const String _messagingSenderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
    defaultValue: '483907558042',
  );
  static const String _authDomain = String.fromEnvironment(
    'FIREBASE_AUTH_DOMAIN',
    defaultValue: 'pool-it-ee50d.firebaseapp.com',
  );
  static const String _storageBucket = String.fromEnvironment(
    'FIREBASE_STORAGE_BUCKET',
    defaultValue: 'pool-it-ee50d.firebasestorage.app',
  );

  static const String _fallbackAppId = String.fromEnvironment('FIREBASE_APP_ID');
  static const String _androidAppId = String.fromEnvironment(
    'FIREBASE_ANDROID_APP_ID',
    defaultValue: '1:483907558042:android:0eb8c31e28c82a1ad05d23',
  );
  static const String _iosAppId = String.fromEnvironment('FIREBASE_IOS_APP_ID', defaultValue: _fallbackAppId);
  static const String _webAppId = String.fromEnvironment('FIREBASE_WEB_APP_ID', defaultValue: _fallbackAppId);

  static const String androidClientId = String.fromEnvironment('GOOGLE_ANDROID_CLIENT_ID');
  static const String iosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');
  // Web OAuth client ID (used as serverClientId for Google Sign-In on Android).
  static const String webClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue: '483907558042-1s6oiqd66557vu830br3d47n37obl8qk.apps.googleusercontent.com',
  );

  static bool get _commonConfigured => _apiKey.isNotEmpty && _projectId.isNotEmpty && _messagingSenderId.isNotEmpty;

  static bool get isConfigured => _commonConfigured && _appIdForCurrentPlatform.isNotEmpty;

  static String get _appIdForCurrentPlatform {
    if (kIsWeb) return _webAppId;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return _androidAppId;
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        return _iosAppId;
      default:
        return _webAppId;
    }
  }

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return FirebaseOptions(
        apiKey: _apiKey,
        appId: _webAppId,
        messagingSenderId: _messagingSenderId,
        projectId: _projectId,
        authDomain: _authDomain.isEmpty ? null : _authDomain,
        storageBucket: _storageBucket.isEmpty ? null : _storageBucket,
      );
    }

    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return FirebaseOptions(
          apiKey: _apiKey,
          appId: _androidAppId,
          messagingSenderId: _messagingSenderId,
          projectId: _projectId,
          storageBucket: _storageBucket.isEmpty ? null : _storageBucket,
        );
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        return FirebaseOptions(
          apiKey: _apiKey,
          appId: _iosAppId,
          messagingSenderId: _messagingSenderId,
          projectId: _projectId,
          authDomain: _authDomain.isEmpty ? null : _authDomain,
          storageBucket: _storageBucket.isEmpty ? null : _storageBucket,
          iosClientId: iosClientId.isEmpty ? null : iosClientId,
          iosBundleId: const String.fromEnvironment('FIREBASE_IOS_BUNDLE_ID'),
        );
      default:
        return FirebaseOptions(
          apiKey: _apiKey,
          appId: _webAppId,
          messagingSenderId: _messagingSenderId,
          projectId: _projectId,
          authDomain: _authDomain.isEmpty ? null : _authDomain,
          storageBucket: _storageBucket.isEmpty ? null : _storageBucket,
        );
    }
  }
}
