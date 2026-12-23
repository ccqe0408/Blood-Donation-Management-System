// The admin app on the local Firebase emulators, with made-up data: nothing
// here can reach the real project. To run it:
//   1. cd tool/emulator, copy ../../../firebase/firestore.rules here, then
//      firebase emulators:start --project demo-bd-admin   (needs Java)
//   2. node tool/emulator/seed.mjs        (prints how to sign in)
//   3. flutter run -d chrome -t tool/emulator/main.dart
// On an Android emulator, first: adb reverse tcp:8180 tcp:8180, and the same
// for 9199.
import 'package:blood_donation_admin/app.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    // On Android the project comes from google-services.json: for a test build
    // put a copy naming demo-bd-admin in android/app/src/debug/.
    options: kIsWeb
        ? const FirebaseOptions(apiKey: 'demo', appId: '1:1:web:demo', messagingSenderId: '1', projectId: 'demo-bd-admin')
        : null,
  );
  if (Firebase.app().options.projectId != 'demo-bd-admin') throw StateError('Not the demo project');
  FirebaseFirestore.instance.useFirestoreEmulator('127.0.0.1', 8180);
  await FirebaseAuth.instance.useAuthEmulator('127.0.0.1', 9199);
  // A remembered sign-in would be checked before the emulator is set.
  if (kIsWeb) await FirebaseAuth.instance.setPersistence(Persistence.NONE);
  // Lets browser tests find buttons and fields by name.
  WidgetsBinding.instance.ensureSemantics();
  runApp(const BloodDonationAdminApp());
}
