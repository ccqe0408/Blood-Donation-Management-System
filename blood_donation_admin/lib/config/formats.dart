import 'package:intl/intl.dart';

/// The one way each kind of date and time is written across the app, so a
/// date reads the same on every screen: 3 Nov 2026, 2:30 PM.
class AppFormats {
  AppFormats._();

  static final date = DateFormat('d MMM yyyy');
  static final weekdayDate = DateFormat('EEE, d MMM yyyy');
  static final dateTime = DateFormat('d MMM yyyy, h:mm a');
  static final time = DateFormat('h:mm a');
}
