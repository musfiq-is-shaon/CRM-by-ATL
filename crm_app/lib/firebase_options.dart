// File generated from Firebase Console configs for crm-notification-17341.
// ignore_for_file: type=lint
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError(
        'DefaultFirebaseOptions have not been configured for web.',
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyByEhvrUrembfBOrWnfzAnep0j442xRmig',
    appId: '1:554928127976:android:9615be495969ef43a36e5d',
    messagingSenderId: '554928127976',
    projectId: 'crm-notification-17341',
    storageBucket: 'crm-notification-17341.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyAi0VisksUb8wAAclMM6JQAVZIrxwJgV-I',
    appId: '1:554928127976:ios:a76550dc45efbcc6a36e5d',
    messagingSenderId: '554928127976',
    projectId: 'crm-notification-17341',
    storageBucket: 'crm-notification-17341.firebasestorage.app',
    iosBundleId: 'com.musfiqul.crmapp',
  );
}
