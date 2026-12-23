// Renders the donor app's screens with sample data and saves them as PNGs
// under test_screens/goldens, to look at the design without Firebase.
// Not part of `flutter test` (which runs test/ only). Run:
//   flutter test test_screens --update-goldens
import 'dart:io';

import 'package:blood_donation_user/models/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

import '../test/support/fakes.dart';

Future<void> _loadIcons() async {
  // flutter_tester lives under <flutter>/bin/cache/artifacts/engine/...
  final exe = Platform.resolvedExecutable.replaceAll(r'\', '/');
  final artifacts = exe.substring(0, exe.indexOf('/artifacts/') + '/artifacts'.length);
  final icons = File('$artifacts/material_fonts/materialicons-regular.otf');
  if (!icons.existsSync()) return;
  final bytes = icons.readAsBytesSync();
  await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
}

DateTime _day(int from) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day + from);
}

/// A donor still recovering from a donation 72 days ago, with a booking, a
/// pledge and a full inbox.
DonorApp _busyDonor() {
  final app = DonorApp(user: donor(bloodType: 'O-'));
  final records = [donation(72), for (var i = 1; i <= 3; i++) donation(72 + 120 * i, id: 'd${i + 1}')];
  when(() => app.donations.userDonationsStream(any())).thenAnswer((_) => Stream.value(records));
  final events = [
    eventIn(3, name: 'Bangsar South Donation Day'),
    eventIn(20, id: 'e2', name: 'PJ Community Donation Day'),
    eventIn(27, id: 'e3', name: 'Mid Valley Blood Donation'),
  ];
  when(() => app.events.recommendedEventsStream(any())).thenAnswer((_) => Stream.value(events));
  when(() => app.events.upcomingEventsStream()).thenAnswer((_) => Stream.value(events));
  when(() => app.events.eventStream(any())).thenAnswer((i) => Stream.value(events.where((e) => e.id == i.positionalArguments[0]).firstOrNull));
  when(() => app.events.getEvents(any())).thenAnswer((_) async => {
        for (final e in events) e.id: e,
        'past': eventIn(-72, id: 'past', name: 'PJ Community Event'),
        'off': eventIn(-30, id: 'off', name: 'Subang Donation Day', status: 'cancelled'),
      });
  BookingModel booking(String eventId, {DateTime? attendedAt}) =>
      BookingModel(id: 'u1_$eventId', userId: 'u1', eventId: eventId, status: 'booked', bookedAt: _day(-80), attendedAt: attendedAt);
  app.booked.value = [booking('e2'), booking('past', attendedAt: _day(-72)), booking('off')];
  final appeal = appealFor('O-', openDays: 30);
  when(() => app.appeals.openAppealsStream()).thenAnswer((_) => Stream.value([
        appeal,
        AppealModel(id: 'a2', bloodType: 'O+', compatibleBloodTypes: const ['O+', 'O-'], hospital: 'Hospital Selayang', hospitalAddress: 'Batu Caves',
            hospitalLocation: kl, unitsNeeded: 12, unitsCollected: 2, appealType: 'low_inventory', expiredAt: _day(30), createdAt: _day(-1)),
      ]));
  when(() => app.appeals.appealStream(any())).thenAnswer((_) => Stream.value(appeal));
  when(() => app.appeals.myPledgesStream(any())).thenAnswer((_) => Stream.value([PledgedAppeal(appeal, _day(24))]));
  when(() => app.reports.historyStream('d1')).thenAnswer((_) => Stream.value([
        RecordChange(action: 'edited', at: _day(-70), reason: 'Volume typed wrongly', changes: const {'volumeMl': (from: 350, to: 450)}),
        RecordChange(action: 'created', at: _day(-72)),
      ]));
  when(() => app.reports.reportStream('d1')).thenAnswer((_) => Stream.value(DonationReport(status: 'more_time', dueAt: _day(4), log: [
        ReportStep(kind: 'submitted', text: 'I donated at Mid Valley, not PJ.', at: _day(-2)),
        ReportStep(kind: 'more_time', text: 'We are asking the team who were there.', at: _day(-1), dueAt: _day(4)),
      ])));
  AppNotificationModel notice(String id, String title, String body, String type,
          {String? relatedId = 'x', int hours = 1, bool read = true, bool withdrawn = false, String? reason, String? correctionId, String? correctionOf}) =>
      AppNotificationModel(id: id, title: title, body: body, titleMs: title, bodyMs: body, type: type, relatedId: relatedId, read: read,
          priority: type == 'emergency' ? 'high' : 'normal', createdAt: DateTime.now().subtract(Duration(hours: hours)),
          withdrawn: withdrawn, withdrawReason: reason, correctionId: correctionId, correctionOf: correctionOf);
  when(() => app.notifications.unreadCountStream(any())).thenAnswer((_) => Stream.value(2));
  when(() => app.notifications.userNotificationsStream(any())).thenAnswer((_) => Stream.value([
        notice('c', 'Correction: O- needed', 'The hospital is Hospital Kuala Lumpur, not Hospital Selayang.', 'correction', correctionOf: 'w', read: false),
        notice('w', 'O- needed at Hospital Selayang', 'Your blood type can help. Tap to pledge a day.', 'emergency', hours: 3,
            withdrawn: true, reason: 'Wrong hospital', correctionId: 'c'),
        notice('r', 'Your donation record was corrected',
            'Volume changed from 350 ml to 450 ml. Reason: the form was copied wrongly on the day and the bag label shows 450 ml.', 'donation_updated', hours: 30, read: false),
        notice('d', 'You cannot donate for now', 'Low haemoglobin. You can donate again from 12 Jan 2027.', 'donor_deferred', relatedId: null, hours: 72),
      ]));
  return app;
}

void main() {
  setUpAll(() async {
    await DonorApp.registerFallbacks();
    await _loadIcons();
  });

  /// Draws [app]'s [pages] (name to route), [height] points tall.
  Future<void> draw(WidgetTester tester, DonorApp app, Map<String, String?> pages, {double height = 844}) async {
    // The map caches tiles under the app cache folder; give it a temp one.
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => Directory.systemTemp.path,
    );
    // Map tiles cannot load in a test (HTTP returns 400); ignore those errors.
    final onError = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.toString().contains('overflowed')) debugPrint('OVERFLOW ${d.exceptionAsString()}');
    };
    // flutter_test draws shadows as solid shapes unless told otherwise.
    debugDisableShadows = false;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(RepaintBoundary(child: app.widget()));
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = Size(390 * 2, height * 2);
    await DonorApp.settle(tester);
    for (final MapEntry(:key, :value) in pages.entries) {
      if (value != null) GoRouter.of(tester.element(find.byType(Scaffold).first)).go(value);
      await DonorApp.settle(tester);
      await expectLater(find.byType(RepaintBoundary).first, matchesGoldenFile('goldens/$key.png'));
    }
    FlutterError.onError = onError;
    debugDisableShadows = true;
  }

  testWidgets('donor screens', (tester) => draw(tester, _busyDonor(), {
        'donor_home': null,
        'donor_events': '/events',
        'donor_emergency': '/emergency',
        'donor_profile': '/profile',
        'donor_donation_history': '/profile/donations',
        'donor_notifications': '/notifications',
      }));

  testWidgets('donor long pages', (tester) => draw(tester, _busyDonor(), {
        'donor_home_long': null,
        'donor_appeal_detail': '/emergency/a1',
        'donor_event_detail': '/events/e2',
        'donor_event_too_soon': '/events/e1',
        'donor_donation_detail': '/profile/donations/d1',
        'donor_profile_long': '/profile',
        'donor_edit_profile': '/profile/edit',
        'donor_bookings': '/profile/bookings',
        'donor_account': '/profile/account',
        'donor_help': '/profile/help',
        'donor_guide': '/profile/guide',
        'donor_tips': '/profile/tips',
        'donor_qr': '/profile/qr',
      }, height: 1700));

  testWidgets('in Malay', (tester) async {
    final app = _busyDonor();
    app.profile.value = app.profile.value!.copyWith(language: 'ms');
    await draw(tester, app, {
      'donor_ms_home': null,
      'donor_ms_appeal_detail': '/emergency/a1',
      'donor_ms_bookings': '/profile/bookings',
      'donor_ms_donation_detail': '/profile/donations/d1',
      'donor_ms_profile': '/profile',
    }, height: 1700);
  });

  testWidgets('deactivated donor', (tester) => draw(
      tester, DonorApp(user: donor(status: 'deactivated', reason: 'Duplicate account')), {'donor_deactivated': null}));

  testWidgets('a donor who can answer an appeal', (tester) {
    final app = DonorApp(user: donor(bloodType: 'O-'));
    final appeal = appealFor('O-');
    when(() => app.appeals.openAppealsStream()).thenAnswer((_) => Stream.value([appeal]));
    when(() => app.appeals.appealStream(any())).thenAnswer((_) => Stream.value(appeal));
    return draw(tester, app, {'donor_home_eligible': null, 'donor_appeal_open': '/emergency/a1'}, height: 1300);
  });

  testWidgets('just donated, with a deferral before', (tester) async {
    final app = DonorApp(user: donor(bloodType: 'O-'));
    when(() => app.donations.userDonationsStream(any())).thenAnswer((_) => Stream.value([
          donation(1, weightKg: 58, haemoglobin: 13.8, bpSystolic: 128, bpDiastolic: 82, appealId: 'a1'), donation(300, id: 'd2'),
        ]));
    when(() => app.deferrals.deferralsStream(any())).thenAnswer((_) => Stream.value([
          Deferral(_day(-110), id: 'x1', reason: 'low_haemoglobin', at: _day(-140)),
        ]));
    final appeal = appealFor('O-', bankPhone: '03-2615 5555', hoursEn: 'Monday to Friday, 8 am to 5 pm');
    when(() => app.appeals.appealStream(any())).thenAnswer((_) => Stream.value(appeal));
    when(() => app.appeals.openAppealsStream()).thenAnswer((_) => Stream.value([appeal]));
    when(() => app.events.eventStream(any())).thenAnswer((_) => Stream.value(eventIn(120, currentBookings: 120)));
    when(() => app.events.upcomingEventsStream()).thenAnswer((_) => Stream.value([eventIn(120)]));
    app.booked.value = [BookingModel(id: 'u1_e1', userId: 'u1', eventId: 'e1', status: 'booked', bookedAt: DateTime.now())];
    const pages = {
      'home': '/home', 'events': '/events', 'event_booked': '/events/e1', 'appeal': '/emergency/a1',
      'history': '/profile/donations', 'record': '/profile/donations/d1', 'deferral': '/profile/deferrals/x1',
    };
    await draw(tester, app, {for (final p in pages.entries) 'new_${p.key}': p.value}, height: 1300);
    app.profile.value = app.profile.value!.copyWith(language: 'ms');
    await draw(tester, app, {for (final p in pages.entries) 'new_ms_${p.key}': p.value}, height: 1300);
  });

  testWidgets('a full event, location switched off, and picking the day', (tester) async {
    const channel = MethodChannel('flutter.baseflow.com/geolocator');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async => 0);
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    final app = DonorApp();
    final appeal = appealFor('O+', bankPhone: '03-2615 5555', hoursEn: 'Monday to Friday, 8 am to 5 pm');
    when(() => app.appeals.appealStream(any())).thenAnswer((_) => Stream.value(appeal));
    when(() => app.events.eventStream(any())).thenAnswer((_) => Stream.value(eventIn(7, currentBookings: 120)));
    when(() => app.events.upcomingEventsStream()).thenAnswer((_) => Stream.value([eventIn(7)]));
    for (final language in ['en', 'ms']) {
      app.profile.value = app.profile.value!.copyWith(language: language);
      await draw(tester, app, {'new_${language}_full': '/events/e1', 'new_${language}_no_location': '/events', 'new_${language}_open': '/emergency/a1'}, height: 900);
      await tester.tap(find.byIcon(Icons.volunteer_activism_outlined).first);
      await DonorApp.settle(tester);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/new_${language}_pick_day.png'));
      await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextButton)).last);
      await DonorApp.settle(tester);
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/profile/tips');
      await DonorApp.settle(tester);
      await tester.ensureVisible(find.byType(Tab).last);
      await DonorApp.settle(tester);
      await tester.tap(find.byType(Tab).last);
      await DonorApp.settle(tester);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/new_${language}_tips.png'));
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a pledged donor', (tester) {
    final app = _busyDonor();
    app.pledged.value = _day(24);
    return draw(tester, app, {'donor_appeal_pledged': '/emergency/a1'}, height: 1300);
  });

  testWidgets('donor sign in', (tester) => draw(tester, DonorApp(signedIn: false), {'donor_login': null}));
  testWidgets('donor register', (tester) => draw(tester, DonorApp(signedIn: false), {'donor_register': '/register'}, height: 1500));
}
