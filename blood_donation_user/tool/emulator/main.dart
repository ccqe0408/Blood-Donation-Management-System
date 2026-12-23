// The donor app on the local Firebase emulators, with made-up data: nothing
// here can reach the real project. To run it, from blood_donation_user:
//   1. copy ../firebase/firestore.rules to tool/emulator, then there:
//      firebase emulators:start --project demo-bd-user   (needs Java)
//   2. node tool/emulator/seed.mjs        (it says how to sign in)
//   3. flutter run -d web-server --web-port 8083 -t tool/emulator/main.dart
import 'package:blood_donation_user/app.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:blood_donation_user/shared/services/notification_service.dart';
import 'package:flutter/widgets.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    // On Android the project comes from google-services.json: for a test build
    // put a copy naming demo-bd-user in android/app/src/debug/, and run
    // adb reverse tcp:8181 tcp:8181 and the same for 9198 and 9152.
    options: kIsWeb
        ? const FirebaseOptions(apiKey: 'demo', appId: '1:1:web:demo', messagingSenderId: '1', projectId: 'demo-bd-user')
        : null,
  );
  if (Firebase.app().options.projectId != 'demo-bd-user') throw StateError('Not the demo project');
  FirebaseFirestore.instance.useFirestoreEmulator('127.0.0.1', 8181);
  await FirebaseAuth.instance.useAuthEmulator('127.0.0.1', 9198);
  // A remembered sign-in would be checked before the emulator is set.
  if (kIsWeb) await FirebaseAuth.instance.setPersistence(Persistence.NONE);
  // Lets browser tests find buttons and fields by name.
  WidgetsBinding.instance.ensureSemantics();
  // Reminders are local, so they work here as on a real phone; push does not.
  if (!kIsWeb) {
    try {
      await NotificationService().initialize();
    } catch (e) {
      debugPrint('Notifications: set-up failed: $e');
    }
  }
  runApp(const BloodDonationApp());
}
