// Firebase client settings are supplied from an ignored local JSON file
// or google-services.json on Android.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

class DefaultFirebaseOptions {
  static bool get hasCompileTimeConfig =>
      const String.fromEnvironment('FIREBASE_API_KEY').isNotEmpty;

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    if (defaultTargetPlatform == TargetPlatform.android) return android;
    throw UnsupportedError(
      'Firebase is configured for web and Android only. Configure this '
      'platform before running it.',
    );
  }

  static FirebaseOptions get web => FirebaseOptions(
        apiKey: _required(
          const String.fromEnvironment('FIREBASE_API_KEY'),
          'FIREBASE_API_KEY',
        ),
        appId: _required(
          const String.fromEnvironment('FIREBASE_APP_ID'),
          'FIREBASE_APP_ID',
        ),
        messagingSenderId: _required(
          const String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID'),
          'FIREBASE_MESSAGING_SENDER_ID',
        ),
        projectId: _required(
          const String.fromEnvironment('FIREBASE_PROJECT_ID'),
          'FIREBASE_PROJECT_ID',
        ),
        authDomain: _required(
          const String.fromEnvironment('FIREBASE_AUTH_DOMAIN'),
          'FIREBASE_AUTH_DOMAIN',
        ),
        storageBucket: _required(
          const String.fromEnvironment('FIREBASE_STORAGE_BUCKET'),
          'FIREBASE_STORAGE_BUCKET',
        ),
        measurementId: _required(
          const String.fromEnvironment('FIREBASE_MEASUREMENT_ID'),
          'FIREBASE_MEASUREMENT_ID',
        ),
      );

  static FirebaseOptions get android {
    const androidAppId = String.fromEnvironment('FIREBASE_ANDROID_APP_ID');
    return FirebaseOptions(
      apiKey: _required(
        const String.fromEnvironment('FIREBASE_ANDROID_API_KEY').isNotEmpty
            ? const String.fromEnvironment('FIREBASE_ANDROID_API_KEY')
            : const String.fromEnvironment('FIREBASE_API_KEY'),
        'FIREBASE_API_KEY',
      ),
      appId: androidAppId.isNotEmpty
          ? androidAppId
          : '1:879309015479:android:7de7d1a551697c51d50032',
      messagingSenderId: _required(
        const String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID'),
        'FIREBASE_MESSAGING_SENDER_ID',
      ),
      projectId: _required(
        const String.fromEnvironment('FIREBASE_PROJECT_ID'),
        'FIREBASE_PROJECT_ID',
      ),
      storageBucket: _required(
        const String.fromEnvironment('FIREBASE_STORAGE_BUCKET'),
        'FIREBASE_STORAGE_BUCKET',
      ),
    );
  }

  static String _required(String value, String name) {
    if (value.isEmpty) {
      throw StateError(
        'Firebase is not configured. Copy firebase.local.json.example to '
        'firebase.local.json, fill in your app settings, and run Flutter with '
        '--dart-define-from-file=firebase.local.json.',
      );
    }
    return value;
  }
}
