import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'app.dart';
import 'firebase_options.dart';
import 'shared/services/notification_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  if (!kIsWeb) {
    try {
      await NotificationService().initialize();
    } on FirebaseException catch (e) {
      debugPrint('Notifications: set-up failed (${e.code}): ${e.message}');
    } catch (e, st) {
      debugPrint('Notifications: set-up failed: $e\n$st');
    }
  }
  runApp(const BloodDonationApp());
}
