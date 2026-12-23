import 'package:flutter/widgets.dart';
import '../shared/services/notification_service.dart';
import 'app_session.dart';

/// Gives the pages the [AppSession] and the phone's notification permission.
class AppScope extends InheritedWidget {
  final AppSession session;

  /// Null on the web, which shows no reminders.
  final ReminderPermission? reminders;
  const AppScope({super.key, required this.session, this.reminders, required super.child});

  static AppScope? maybeOf(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>();

  @override
  bool updateShouldNotify(AppScope old) => session != old.session || reminders != old.reminders;
}
