import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../models/reminder_plan.dart';

/// Holds the phone's reminders; [NotificationService] on a phone.
abstract interface class ReminderScheduler {
  Future<void> scheduleReminders(List<ReminderNotice> notices);
  Future<void> cancelReminders();
}

/// Whether the phone lets the app show reminders; [NotificationService] on a
/// phone.
abstract interface class ReminderPermission {
  Future<bool> allowed();

  /// Asks the donor. False when they refuse, or the phone no longer asks.
  Future<bool> request();
}

class NotificationService implements ReminderScheduler, ReminderPermission {
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();

  static final _taps = StreamController<String>.broadcast();
  static String? _launchRoute;

  /// Where each tapped reminder should open the app.
  Stream<String> get tappedRoutes => _taps.stream;

  /// The route of the reminder that launched the app, given out once.
  String? takeLaunchRoute() {
    final route = _launchRoute;
    _launchRoute = null;
    return route;
  }

  static const _reminderDetails = NotificationDetails(
    android: AndroidNotificationDetails('reminders', 'Donation Reminders',
        channelDescription: 'Booked events and when you can donate again',
        importance: Importance.high, priority: Priority.high),
    iOS: DarwinNotificationDetails(),
  );

  Future<void> initialize() async {
    // The donors and blood banks are all in Malaysia, which keeps one time zone
    // all year.
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Kuala_Lumpur'));

    // Permission is asked for later, once the donor has something to be
    // reminded of (see offerReminders), so nothing holds up the first screen.
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false,
    );
    const settings = InitializationSettings(android: androidSettings, iOS: iosSettings);
    await _localNotifications.initialize(settings, onDidReceiveNotificationResponse: (response) {
      final route = ReminderNotice.routeOf(response.payload);
      if (route != null) _taps.add(route);
    });
    final launch = await _localNotifications.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) _launchRoute = ReminderNotice.routeOf(launch!.notificationResponse?.payload);

    const emergencyChannel = AndroidNotificationChannel('emergency', 'Emergency Blood Requests', description: 'Urgent blood request notifications', importance: Importance.max);
    await _localNotifications.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.createNotificationChannel(emergencyChannel);

    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
  }

  static bool _granted(NotificationSettings s) =>
      s.authorizationStatus == AuthorizationStatus.authorized || s.authorizationStatus == AuthorizationStatus.provisional;

  @override
  Future<bool> allowed() async => _granted(await _messaging.getNotificationSettings());

  @override
  Future<bool> request() async => _granted(await _messaging.requestPermission(alert: true, badge: true, sound: true));

  Future<String?> getToken() => _messaging.getToken();
  Stream<String> get onTokenRefresh => _messaging.onTokenRefresh;

  /// Makes the phone hold [notices], changing only what differs: a reminder
  /// just due but not yet shown stays (see [ReminderChanges]). On time when
  /// the phone allows exact alarms; otherwise Android may show it up to an
  /// hour late.
  @override
  Future<void> scheduleReminders(List<ReminderNotice> notices) async {
    final held = (await _localNotifications.pendingNotificationRequests())
        .map((p) => HeldReminder(p.id, p.title, p.body, p.payload))
        .toList();
    final changes = ReminderChanges.between(held, notices, DateTime.now());
    for (final id in changes.cancel) {
      await _localNotifications.cancel(id);
    }
    final android = _localNotifications.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final exact = await android?.canScheduleExactNotifications() ?? false;
    for (final n in changes.schedule) {
      await _localNotifications.zonedSchedule(
        n.reminder.id, n.title, n.body,
        tz.TZDateTime.from(n.reminder.at, tz.local),
        _reminderDetails,
        payload: n.payload,
        androidScheduleMode: exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      );
    }
  }

  @override
  Future<void> cancelReminders() async {
    for (var id = ReminderPlan.firstId; id < ReminderPlan.firstId + ReminderPlan.maxReminders; id++) {
      await _localNotifications.cancel(id);
    }
  }

  void _handleForegroundMessage(RemoteMessage message) {
    final notification = message.notification;
    if (notification == null) return;
    final isEmergency = message.data['type'] == 'emergency';
    _localNotifications.show(
      notification.hashCode, notification.title, notification.body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          isEmergency ? 'emergency' : 'default',
          isEmergency ? 'Emergency Blood Requests' : 'General',
          importance: isEmergency ? Importance.max : Importance.defaultImportance,
          priority: isEmergency ? Priority.high : Priority.defaultPriority,
        ),
        iOS: const DarwinNotificationDetails(),
      ),
    );
  }
}
