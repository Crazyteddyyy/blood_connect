// Firebase settings for the `blood-connect-5433d` project.
//
// Written by hand from the Firebase console (Project settings -> Your apps),
// instead of by the FlutterFire tool. These values are not secrets: they name
// the project. Who may read or write data is decided by the Firestore
// security rules, not by hiding these.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  /// The settings for the platform that is running.
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError(
          'Firebase is set up for Android and the web only. '
          'Run the app on an Android phone or emulator, or in Chrome.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyBNpKWSYGETClQdfG6zpaV5__O2u96v_Ug',
    appId: '1:264700188036:web:bb0441b3c5fe6dfc9979d1',
    messagingSenderId: '264700188036',
    projectId: 'blood-connect-5433d',
    authDomain: 'blood-connect-5433d.firebaseapp.com',
    storageBucket: 'blood-connect-5433d.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAp9yEgSfbqTLXTLfnSJlp__v9Mee2lQoA',
    appId: '1:264700188036:android:8e4c579a6dfd62f49979d1',
    messagingSenderId: '264700188036',
    projectId: 'blood-connect-5433d',
    storageBucket: 'blood-connect-5433d.firebasestorage.app',
  );
}
