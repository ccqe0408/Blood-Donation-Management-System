import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError('DefaultFirebaseOptions not supported for this platform.');
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyC46Fd2t1xtiickuXKmIxAtVELC_r6Zvis',
    appId: '1:271241775787:web:7e6fdd89882f47c55505ee',
    messagingSenderId: '271241775787',
    projectId: 'blood-donation2-2ecb7',
    authDomain: 'blood-donation2-2ecb7.firebaseapp.com',
    storageBucket: 'blood-donation2-2ecb7.firebasestorage.app',
    measurementId: 'G-C8XEVBPZEX',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCM4gKWhVwDEThtrd5QAc40MlYWsJxCI4Y',
    appId: '1:271241775787:android:29bc1f3b3f122eba5505ee',
    messagingSenderId: '271241775787',
    projectId: 'blood-donation2-2ecb7',
    storageBucket: 'blood-donation2-2ecb7.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyCl1aLuZgeZSnHlV6PhbauLN2WyD6vXwMQ',
    appId: '1:271241775787:ios:8449edecb4855cc35505ee',
    messagingSenderId: '271241775787',
    projectId: 'blood-donation2-2ecb7',
    storageBucket: 'blood-donation2-2ecb7.firebasestorage.app',
    iosBundleId: 'com.blooddonation.admin.bloodDonationAdmin',
  );
}
