import 'package:blood_donation_user/features/events/screens/events_screen.dart';
import 'package:blood_donation_user/features/events/screens/event_detail_screen.dart';
import 'package:blood_donation_user/features/home/screens/home_screen.dart';
import 'package:blood_donation_user/models/models.dart';
import 'package:blood_donation_user/shared/share_links.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

import 'support/fakes.dart';

const settle = DonorApp.settle;

class _Credential extends Mock implements UserCredential {}

/// Answers for the phone's location: [permission] is what Geolocator reports
/// (0 denied, 1 denied for good, 2 while in use).
void phoneLocation(WidgetTester tester, {required int Function() permission, int Function()? onRequest, List<String>? calls}) {
  const channel = MethodChannel('flutter.baseflow.com/geolocator');
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
    calls?.add(call.method);
    return switch (call.method) {
      'checkPermission' => permission(),
      'requestPermission' => (onRequest ?? permission)(),
      // About 5 km north of the sample events.
      'getCurrentPosition' => {'latitude': 3.184, 'longitude': 101.6869, 'timestamp': 0, 'accuracy': 1.0, 'altitude': 0.0, 'heading': 0.0, 'speed': 0.0, 'speed_accuracy': 0.0},
      _ => true,
    };
  });
  addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
}

void main() {
  setUpAll(DonorApp.registerFallbacks);

  BookingModel booking(String eventId) =>
      BookingModel(id: 'u1_$eventId', userId: 'u1', eventId: eventId, status: 'booked', bookedAt: DateTime.now());

  DonorApp withRecords(List<DonationRecordModel> records, {UserModel? user}) {
    final app = DonorApp(user: user);
    when(() => app.donations.userDonationsStream(any())).thenAnswer((_) => Stream.value(records));
    return app;
  }

  group('home', () {
    testWidgets('an appeal already pledged to gives way to the next one, or to nothing', (tester) async {
      final app = DonorApp();
      final first = appealFor('O+');
      when(() => app.appeals.openAppealsStream()).thenAnswer((_) => Stream.value([first, appealFor('O+', id: 'a2', hospital: 'Hospital Selayang', urgency: 'high')]));
      when(() => app.appeals.myPledgesStream(any())).thenAnswer((_) => Stream.value([PledgedAppeal(first, DateTime.now().add(const Duration(days: 2)))]));
      await app.open(tester);
      expect(find.text("I'll donate"), findsOneWidget);
      expect(find.text('Hospital Selayang'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      when(() => app.appeals.openAppealsStream()).thenAnswer((_) => Stream.value([first]));
      await app.open(tester);
      expect(find.text("I'll donate"), findsNothing);
      expect(find.text('Your next pledge'), findsOneWidget);
    });

    testWidgets('going back from an event opened on Home returns Home; from the list, to the list', (tester) async {
      final app = DonorApp();
      when(() => app.events.recommendedEventsStream(any())).thenAnswer((_) => Stream.value([eventIn(7)]));
      when(() => app.events.upcomingEventsStream()).thenAnswer((_) => Stream.value([eventIn(7)]));
      when(() => app.events.eventStream('e1')).thenAnswer((_) => Stream.value(eventIn(7)));
      await app.open(tester);
      await tester.tap(find.text('PJ Community Event'));
      await settle(tester);
      expect(find.byType(EventDetailScreen), findsOneWidget);
      await tester.pageBack();
      await settle(tester);
      expect(find.byType(EventDetailScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);

      GoRouter.of(tester.element(find.byType(HomeScreen))).go('/events');
      await settle(tester);
      await tester.tap(find.text('PJ Community Event'));
      await settle(tester);
      await tester.pageBack();
      await settle(tester);
      expect(find.byType(EventsScreen), findsOneWidget);
    });

    testWidgets('for two days after giving blood, how to look after oneself', (tester) async {
      await withRecords([donation(1)]).open(tester);
      expect(find.text('After your donation'), findsOneWidget);
      expect(find.textContaining('Keep the bandage on'), findsOneWidget);
      expect(find.text('Call the blood bank'), findsOneWidget);

      for (final records in [[donation(3)], [donation(1, status: 'cancelled')]]) {
        await tester.pumpWidget(const SizedBox());
        await withRecords(records).open(tester);
        expect(find.text('After your donation'), findsNothing);
      }

      await tester.pumpWidget(const SizedBox());
      final noPhone = withRecords([donation(1)]);
      when(() => noPhone.contact.contactStream()).thenAnswer((_) => Stream.value(const BloodBankContact()));
      await noPhone.open(tester);
      expect(find.text('After your donation'), findsOneWidget);
      expect(find.text('Call the blood bank'), findsNothing);
    });
  });

  group('events', () {
    test('the state staff chose decides the filter; older events go by their address', () {
      EventModel at(String state, String address) => EventModel(
          id: 'e', name: '', organizer: '', description: '', location: kl, locationName: '', address: address, state: state,
          startTime: DateTime(2026), endTime: DateTime(2026), status: 'upcoming', createdBy: '', createdAt: DateTime(2026));
      expect(at('Selangor', 'Jalan Ampang, Kuala Lumpur').inState, 'Selangor');
      expect(at('', 'Jalan Pahang, 50586 Kuala Lumpur').inState, 'Kuala Lumpur');
      expect(at('', 'Somewhere').inState, isNull);
    });

    testWidgets('booked events are marked, and the page shows what to bring and the QR code', (tester) async {
      final app = DonorApp();
      app.booked.value = [booking('e1')];
      when(() => app.events.upcomingEventsStream()).thenAnswer((_) => Stream.value([eventIn(7), eventIn(9, id: 'e2', name: 'Other event')]));
      when(() => app.events.eventStream('e1')).thenAnswer((_) => Stream.value(eventIn(7)));
      await app.open(tester, '/events');
      expect(find.text('Booked'), findsOneWidget);
      await app.open(tester, '/events/e1');
      expect(find.text('Before you donate'), findsOneWidget);
      await tester.tap(find.text('My QR Code'));
      await settle(tester);
      expect(find.text('Show this to the organizer'), findsOneWidget);
    });

    testWidgets('a full event says to ask about places on the day', (tester) async {
      final app = DonorApp();
      when(() => app.events.eventStream('e1')).thenAnswer((_) => Stream.value(eventIn(7, currentBookings: 120)));
      await app.open(tester, '/events/e1');
      expect(find.textContaining('All online places are taken'), findsOneWidget);
      await tester.tap(find.text('Contact the blood bank'));
      await settle(tester);
      expect(find.text('03-2613 2688'), findsOneWidget);
    });

    testWidgets('without location, Nearest says why and turning it on makes it work', (tester) async {
      var permission = 0;
      phoneLocation(tester, permission: () => permission);
      final app = DonorApp();
      when(() => app.events.upcomingEventsStream()).thenAnswer((_) => Stream.value([eventIn(7)]));
      await app.open(tester, '/events');
      bool nearest() => tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Nearest')).onSelected != null;
      expect(nearest(), isFalse);
      expect(find.textContaining('needs your location'), findsOneWidget);

      permission = 2;
      await tester.tap(find.text('Turn on location'));
      await settle(tester);
      expect(nearest(), isTrue);
      expect(find.text('Turn on location'), findsNothing);
      expect(find.text('5.0 km'), findsOneWidget);
    });

    testWidgets('location refused for good opens the phone settings', (tester) async {
      final calls = <String>[];
      phoneLocation(tester, permission: () => 1, calls: calls);
      final app = DonorApp();
      when(() => app.events.upcomingEventsStream()).thenAnswer((_) => Stream.value([eventIn(7)]));
      await app.open(tester, '/events');
      await tester.tap(find.text('Turn on location'));
      await settle(tester);
      expect(calls, contains('openAppSettings'));
    });
  });

  group('appeals', () {
    testWidgets('the list marks pledges and shows how far', (tester) async {
      phoneLocation(tester, permission: () => 2);
      final app = DonorApp();
      final mine = appealFor('O+');
      when(() => app.appeals.openAppealsStream()).thenAnswer((_) => Stream.value([mine, appealFor('O+', id: 'a2', hospital: 'Hospital Selayang')]));
      when(() => app.appeals.myPledgesStream(any())).thenAnswer((_) => Stream.value([PledgedAppeal(mine, DateTime.now())]));
      await app.open(tester, '/emergency');
      expect(find.text('Pledged'), findsOneWidget);
      expect(find.text('5.0 km'), findsNWidgets(2));
    });

    testWidgets('hours and phone show on the page and when picking the day', (tester) async {
      final app = DonorApp();
      when(() => app.appeals.appealStream('a1')).thenAnswer((_) => Stream.value(appealFor('O+', bankPhone: '03-2615 5555', hoursEn: 'Mon to Fri, 8 am to 5 pm')));
      await app.open(tester, '/emergency/a1');
      expect(find.text('Donation hours: Mon to Fri, 8 am to 5 pm'), findsOneWidget);
      expect(find.text('03-2615 5555'), findsOneWidget);
      await tester.tap(find.text("I'll donate"));
      await settle(tester);
      expect(find.descendant(of: find.byType(AlertDialog), matching: find.text('Donation hours: Mon to Fri, 8 am to 5 pm')), findsOneWidget);
    });

    testWidgets('the day picked in the calendar is the day pledged', (tester) async {
      final app = DonorApp();
      when(() => app.appeals.appealStream('a1')).thenAnswer((_) => Stream.value(appealFor('O+')));
      when(() => app.appeals.pledge(any(), userId: any(named: 'userId'), fullName: any(named: 'fullName'),
          bloodType: any(named: 'bloodType'), plannedDate: any(named: 'plannedDate'))).thenAnswer((_) async {});
      await app.open(tester, '/emergency/a1');
      await tester.tap(find.text("I'll donate"));
      await settle(tester);
      final now = DateTime.now();
      final day = DateTime(now.year, now.month, now.day + 1);
      if (day.month != now.month) {
        await tester.tap(find.byTooltip('Next month'));
        await settle(tester);
      }
      await tester.tap(find.text('${day.day}').last);
      await settle(tester);
      await tester.tap(find.text('OK'));
      await settle(tester);
      verify(() => app.appeals.pledge('a1', userId: 'u1', fullName: 'Ali', bloodType: 'O+', plannedDate: day)).called(1);
    });

    testWidgets('without hours or phone, the donor is told to ask first', (tester) async {
      final app = DonorApp();
      when(() => app.appeals.appealStream('a1')).thenAnswer((_) => Stream.value(appealFor('O+')));
      await app.open(tester, '/emergency/a1');
      expect(find.text('Please contact the blood bank before you go.'), findsOneWidget);
    });
  });

  group('donation record', () {
    testWidgets('shows what was measured beside the accepted range', (tester) async {
      final app = withRecords([donation(10, weightKg: 58, haemoglobin: 13.2, bpSystolic: 128, bpDiastolic: 82)]);
      await app.open(tester, '/profile/donations/d1');
      expect(find.text('58 kg'), findsOneWidget);
      expect(find.text('National Blood Centre range: at least 45 kg'), findsOneWidget);
      expect(find.text('13.2 g/dL'), findsOneWidget);
      // The sample IC ends in an odd digit: a man.
      expect(find.text('National Blood Centre range: 13.5–18 g/dL'), findsOneWidget);
      expect(find.text('128/82 mmHg'), findsOneWidget);
      expect(find.text('National Blood Centre range: 100–150 / 70–100 mmHg'), findsOneWidget);
    });

    testWidgets('an older record, or a cancelled one, shows no measurements', (tester) async {
      await withRecords([donation(10)]).open(tester, '/profile/donations/d1');
      expect(find.text('Your checks that day'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await withRecords([donation(10, status: 'cancelled', haemoglobin: 13.2)]).open(tester, '/profile/donations/d1');
      expect(find.text('Your checks that day'), findsNothing);
    });

    test('a passport does not say which haemoglobin range applies', () {
      expect(DonationLimits.isMale('900101015555'), isTrue);
      expect(DonationLimits.isMale('900101015556'), isFalse);
      expect(DonationLimits.isMale('A1234567'), isNull);
    });

    testWidgets('given for an appeal, it names the hospital and opens the appeal', (tester) async {
      final app = withRecords([donation(10, appealId: 'a1')]);
      when(() => app.appeals.appealStream('a1')).thenAnswer((_) => Stream.value(appealFor('O+')));
      await app.open(tester, '/profile/donations/d1');
      expect(find.text('Event Information'), findsNothing);
      expect(find.text('Blood Appeal'), findsOneWidget);
      await tester.tap(find.text('PJ Community Event'));
      await settle(tester);
      expect(find.text('No. A-2026-0007'), findsOneWidget);
    });
  });

  group('deferrals', () {
    final now = DateTime.now();
    final until = DateTime(now.year, now.month, now.day + 30);
    final low = Deferral(until, id: 'x1', reason: 'low_haemoglobin', at: now.subtract(const Duration(days: 2)));

    testWidgets('are listed with the donations and open from Home and the history', (tester) async {
      final app = withRecords([donation(200)]);
      when(() => app.deferrals.activeDeferrals(any())).thenAnswer((_) async => [low]);
      when(() => app.deferrals.deferralsStream(any())).thenAnswer((_) => Stream.value([low]));
      await app.open(tester);
      await tester.tap(find.text('View details'));
      await settle(tester);
      expect(find.text('Low haemoglobin'), findsOneWidget);
      expect(find.text('You may donate again from'), findsOneWidget);

      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/profile/donations');
      await settle(tester);
      expect(find.text('PJ Community Event'), findsOneWidget);
      expect(find.textContaining('You may donate again from '), findsOneWidget);
    });

    testWidgets('one with no end says to contact the blood bank', (tester) async {
      final app = DonorApp();
      when(() => app.deferrals.deferralsStream(any())).thenAnswer((_) => Stream.value([Deferral(null, id: 'x1', at: now)]));
      await app.open(tester, '/profile/deferrals/x1');
      expect(find.text('Contact the blood bank'), findsNWidgets(2));
    });

    testWidgets('a cancelled one is gone, and failing to read them still shows the donations', (tester) async {
      final app = withRecords([donation(200)]);
      await app.open(tester, '/profile/deferrals/x1');
      expect(find.textContaining('This deferral was cancelled'), findsOneWidget);
      when(() => app.deferrals.deferralsStream(any()))
          .thenAnswer((_) => Stream.error(FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied')));
      await app.open(tester, '/profile/donations');
      expect(find.text('PJ Community Event'), findsOneWidget);
      expect(find.text('Your deferrals could not be loaded.'), findsOneWidget);
    });
  });

  testWidgets('a state saved as Pulau Pinang is still chosen when editing the profile', (tester) async {
    await DonorApp(user: donor().copyWith(state: 'Pulau Pinang')).open(tester, '/profile/edit');
    expect(find.text('Penang', skipOffstage: false), findsWidgets);
    expect(tester.widgetList<DropdownButtonFormField<String>>(find.byType(DropdownButtonFormField<String>, skipOffstage: false)).map((d) => d.initialValue), contains('Penang'));
  });

  testWidgets('tips give the waiting times, and send tattoo questions to the blood bank', (tester) async {
    await DonorApp().open(tester, '/profile/tips');
    await tester.ensureVisible(find.text("Don't Do"));
    await settle(tester);
    await tester.tap(find.text("Don't Do"));
    await settle(tester);
    expect(find.textContaining('3 months after minor surgery'), findsOneWidget);
    expect(find.textContaining('2 weeks from your last dose'), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('Source: National Blood Centre'), 200, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('Tattoo, Piercing or Childbirth'));
    await settle(tester);
    expect(find.text('03-2613 2688'), findsOneWidget);
  });

  testWidgets('a shared link opens its event after signing in and completing the profile', (tester) async {
    final app = DonorApp(user: donor().copyWith(profileCompleted: false), signedIn: false);
    final credential = _Credential();
    final user = MockFirebaseUser();
    when(() => user.uid).thenReturn('u1');
    when(() => credential.user).thenReturn(user);
    when(() => app.auth.signIn(any(), any())).thenAnswer((_) async => credential);
    when(() => app.events.eventStream('e1')).thenAnswer((_) => Stream.value(eventIn(7)));
    expect(sharedLink('/events/e1'), 'https://blood-donation2-donor.web.app/#/events/e1');
    await app.open(tester, '/events/e1');
    await tester.enterText(find.byType(TextFormField).at(0), 'ali@example.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'whatever1');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign in'));
    await settle(tester);
    expect(find.text('Complete Your Profile'), findsWidgets);
    // Saving is reported twice: when written on the phone, then by the server.
    app.profile.value = app.profile.value!.copyWith(profileCompleted: true);
    app.profile.value = app.profile.value!.copyWith(city: 'Ipoh');
    await settle(tester);
    expect(find.byType(EventDetailScreen), findsOneWidget);

    // Only once: Home is Home from then on.
    await tester.tap(find.text('Home'));
    await settle(tester);
    expect(find.byType(HomeScreen), findsOneWidget);
  });
}
