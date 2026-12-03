// Firebase options for project marketak-eg, matching the committed client
// config files (app/android/app/google-services.json,
// app/ios/Runner/GoogleService-Info.plist). Regenerate with the FlutterFire
// CLI if the project changes.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;

/// Default [FirebaseOptions] for the Marketak app (android and ios only).
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are only configured for android and ios.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyChI_vwMEUGJSLArxVBSXMJYPLRVVOBZdU',
    appId: '1:283007295790:android:e74edad733ca1550a55abf',
    messagingSenderId: '283007295790',
    projectId: 'marketak-eg',
    storageBucket: 'marketak-eg.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyBhdR8pUyM5K5MBcIake1Fol8GET6tnm-4',
    appId: '1:283007295790:ios:6861ceffc5b2d0e3a55abf',
    messagingSenderId: '283007295790',
    projectId: 'marketak-eg',
    storageBucket: 'marketak-eg.firebasestorage.app',
    iosBundleId: 'com.jaylak.mobile',
  );
}
