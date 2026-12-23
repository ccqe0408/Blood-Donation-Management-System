import 'package:blood_donation_user/features/auth/screens/login_screen.dart';
import 'package:blood_donation_user/features/notifications/screens/notifications_screen.dart';
import 'package:blood_donation_user/models/models.dart';
import 'package:blood_donation_user/repositories/repositories.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'support/fakes.dart';

const settle = DonorApp.settle;

void main() {
  setUpAll(DonorApp.registerFallbacks);

  BookingModel booking({String eventId = 'e1', String status = 'booked', DateTime? attendedAt}) => BookingModel(
      id: 'u1_$eventId', userId: 'u1', eventId: eventId, status: status, bookedAt: DateTime.now(), attendedAt: attendedAt);

  bool enabled(WidgetTester tester, String label) =>
      tester.widget<ButtonStyleButton>(find.ancestor(of: find.text(label), matching: find.bySubtype<ButtonStyleButton>()).first).onPressed != null;

  group('booking an event', () {
    DonorApp at(EventModel event, {UserModel? user}) {
      final app = DonorApp(user: user);
      when(() => app.events.eventStream('e1')).thenAnswer((_) => Stream.value(event));
      when(() => app.bookings.createBooking(any())).thenAnswer((i) async {
        app.booked.value = [i.positionalArguments[0] as BookingModel];
        return BookingResult.booked;
      });
      return app;
    }

    testWidgets('books a place and says so', (tester) async {
      final app = at(eventIn(7));
      await app.open(tester, '/events/e1');
      await tester.tap(find.text('Book Now'));
      await settle(tester);

      final saved = verify(() => app.bookings.createBooking(captureAny())).captured.single as BookingModel;
      expect((saved.id, saved.status), ('u1_e1', 'booked'));
      expect(find.text('Booked. See you there!'), findsOneWidget);
      expect(find.text('Already Booked'), findsOneWidget);
    });

    testWidgets('an event that closed or filled up meanwhile is explained', (tester) async {
      final app = at(eventIn(7));
      when(() => app.bookings.createBooking(any())).thenAnswer((_) async => BookingResult.full);
      await app.open(tester, '/events/e1');
      await tester.tap(find.text('Book Now'));
      await settle(tester);
      expect(find.text('The last place was just taken.'), findsOneWidget);
    });

    testWidgets('a failure is shown with Retry, and Retry books', (tester) async {
      final app = at(eventIn(7));
      var tries = 0;
      when(() => app.bookings.createBooking(any())).thenAnswer((_) async {
        if (tries++ == 0) throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
        return BookingResult.booked;
      });
      await app.open(tester, '/events/e1');
      await tester.tap(find.text('Book Now'));
      await settle(tester);
      expect(find.text('No connection. Check your internet and try again.'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await settle(tester);
      expect(tries, 2);
      expect(find.text('Booked. See you there!'), findsOneWidget);
    });

    testWidgets('a deactivated donor sees why on every page and cannot book', (tester) async {
      final app = at(eventIn(7), user: donor(status: 'deactivated', reason: 'Duplicate account'));
      await app.open(tester, '/events');
      expect(find.text('Account deactivated'), findsOneWidget);
      expect(find.text('Reason: Duplicate account'), findsOneWidget);
      await app.open(tester, '/events/e1');
      expect(enabled(tester, 'Book Now'), isFalse);
      expect(find.textContaining('you cannot book or pledge'), findsOneWidget);
    });

    testWidgets('a limit kept from a deleted account still applies', (tester) async {
      final app = at(eventIn(7));
      when(() => app.deferrals.limit(any())).thenAnswer((_) async => DonorLimit(earliestDate: DateTime.now().add(const Duration(days: 40))));
      await app.open(tester, '/events/e1');
      expect(enabled(tester, 'Book Now'), isFalse);
    });

    testWidgets('when deferrals cannot be checked, nobody is told they may donate', (tester) async {
      final app = at(eventIn(7));
      when(() => app.deferrals.activeDeferrals(any())).thenAnswer((_) async => throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'));
      await app.open(tester);
      expect(find.text('Cannot confirm right now'), findsOneWidget);
      expect(find.text('Eligible'), findsNothing);
      await app.open(tester, '/events/e1');
      expect(enabled(tester, 'Book Now'), isFalse);
    });

    testWidgets('a pledge within 90 days is warned about; going back books nothing', (tester) async {
      final app = at(eventIn(7));
      final soon = DateTime.now().add(const Duration(days: 3));
      when(() => app.appeals.myPledgesStream(any()))
          .thenAnswer((_) => Stream.value([PledgedAppeal(appealFor('O+'), DateTime(soon.year, soon.month, soon.day))]));
      await app.open(tester, '/events/e1');
      await tester.tap(find.text('Book Now'));
      await settle(tester);
      expect(find.text('Less than 90 days apart'), findsOneWidget);
      await tester.tap(find.text('Go back'));
      await settle(tester);
      verifyNever(() => app.bookings.createBooking(any()));

      await tester.tap(find.text('Book Now'));
      await settle(tester);
      await tester.tap(find.text('Continue anyway'));
      await settle(tester);
      verify(() => app.bookings.createBooking(any())).called(1);
    });

    testWidgets('cancelling asks first, then gives the place back', (tester) async {
      final app = at(eventIn(7));
      app.booked.value = [booking()];
      when(() => app.bookings.cancelBooking(any(), any())).thenAnswer((_) async => app.booked.value = [booking(status: 'cancelled')]);
      await app.open(tester, '/events/e1');
      await tester.tap(find.text('Cancel Booking'));
      await settle(tester);
      verifyNever(() => app.bookings.cancelBooking(any(), any()));
      await tester.tap(find.text('Cancel Booking').last);
      await settle(tester);
      verify(() => app.bookings.cancelBooking('u1_e1', 'e1')).called(1);
      expect(find.text('Your booking is cancelled.'), findsOneWidget);
    });

    testWidgets('a place already used cannot be cancelled', (tester) async {
      final app = at(eventIn(0));
      app.booked.value = [booking(attendedAt: DateTime.now())];
      await app.open(tester, '/events/e1');
      expect(find.text('Attended'), findsOneWidget);
      expect(find.text('Cancel Booking'), findsNothing);
    });
  });

  group('pledging to an appeal', () {
    DonorApp at(AppealModel appeal, {UserModel? user}) {
      final app = DonorApp(user: user);
      when(() => app.appeals.appealStream('a1')).thenAnswer((_) => Stream.value(appeal));
      when(() => app.appeals.pledge(any(), userId: any(named: 'userId'), fullName: any(named: 'fullName'),
          bloodType: any(named: 'bloodType'), plannedDate: any(named: 'plannedDate'))).thenAnswer((i) async {
        app.pledged.value = i.namedArguments[#plannedDate] as DateTime;
      });
      return app;
    }

    testWidgets('pledges a day, then says what to do at the counter', (tester) async {
      final app = at(appealFor('O+'));
      await app.open(tester, '/emergency/a1');
      expect(find.text('Before you donate'), findsOneWidget);
      expect(find.text('No. A-2026-0007'), findsOneWidget);
      await tester.tap(find.text("I'll donate"));
      await settle(tester);
      await tester.tap(find.text('OK'));
      await settle(tester);

      verify(() => app.appeals.pledge('a1', userId: 'u1', fullName: 'Ali', bloodType: 'O+', plannedDate: any(named: 'plannedDate'))).called(1);
      expect(find.text('Thank you! Your pledge is saved.'), findsOneWidget);
      expect(find.textContaining('tell the staff you are answering the O+ appeal'), findsOneWidget);
    });

    testWidgets('withdrawing asks first', (tester) async {
      final app = at(appealFor('O+'));
      app.pledged.value = DateTime.now().add(const Duration(days: 2));
      when(() => app.appeals.withdrawPledge(any(), any())).thenAnswer((_) async => app.pledged.value = null);
      await app.open(tester, '/emergency/a1');
      await tester.tap(find.text('I can no longer go'));
      await settle(tester);
      verifyNever(() => app.appeals.withdrawPledge(any(), any()));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Withdraw pledge'));
      await settle(tester);
      verify(() => app.appeals.withdrawPledge('a1', 'u1')).called(1);
      expect(find.text("I'll donate"), findsOneWidget);
    });

    testWidgets('changing the day keeps the pledge', (tester) async {
      final app = at(appealFor('O+'));
      final now = DateTime.now();
      app.pledged.value = DateTime(now.year, now.month, now.day);
      when(() => app.appeals.changePledgeDate(any(), any(), any())).thenAnswer((_) async {});
      await app.open(tester, '/emergency/a1');
      await tester.tap(find.text('Change date'));
      await settle(tester);
      // Today is chosen already; leaving it changes nothing.
      await tester.tap(find.text('OK'));
      await settle(tester);
      verifyNever(() => app.appeals.changePledgeDate(any(), any(), any()));
      verifyNever(() => app.appeals.withdrawPledge(any(), any()));
    });

    testWidgets('blood that does not match, or is not known yet, cannot pledge and is told why', (tester) async {
      await at(appealFor('AB-')).open(tester, '/emergency/a1');
      expect(enabled(tester, "I'll donate"), isFalse);
      expect(find.textContaining('cannot be given for this appeal'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await at(appealFor('O+'), user: donor(bloodType: 'Unknown')).open(tester, '/emergency/a1');
      expect(enabled(tester, "I'll donate"), isFalse);
      expect(find.textContaining('The lab confirms your blood type'), findsOneWidget);
    });

    testWidgets('a donor recovering past the deadline is told the day they may give again', (tester) async {
      final app = at(appealFor('O+'));
      when(() => app.donations.userDonationsStream(any())).thenAnswer((_) => Stream.value([donation(10)]));
      await app.open(tester, '/emergency/a1');
      expect(enabled(tester, "I'll donate"), isFalse);
      expect(find.textContaining('after this appeal ends'), findsOneWidget);
    });
  });

  group('home', () {
    testWidgets('a limit staff ease or set shows without leaving the app', (tester) async {
      final app = DonorApp();
      final records = LiveDoc([donation(10)]);
      when(() => app.donations.userDonationsStream(any())).thenAnswer((_) => records.stream());
      app.limit.value = DonorLimit(earliestDate: records.value.single.nextEligibleDate);
      await app.open(tester);
      expect(find.text('Next donation from'), findsOneWidget);

      records.value = [donation(10, status: 'cancelled')];
      app.limit.value = DonorLimit.none;
      await settle(tester);
      expect(find.text('You can donate now'), findsOneWidget);

      // Deferred on site: no record changes, only the deferral and the limit.
      final until = DateTime.now().add(const Duration(days: 30));
      when(() => app.deferrals.activeDeferrals(any())).thenAnswer((_) async => [Deferral(until)]);
      app.limit.value = DonorLimit(earliestDate: until);
      await settle(tester);
      expect(find.text('You can donate now'), findsNothing);
    });

    testWidgets('low stock is not called urgent', (tester) async {
      final app = DonorApp();
      when(() => app.appeals.openAppealsStream())
          .thenAnswer((_) => Stream.value([appealFor('O+', appealType: 'low_inventory', urgency: 'normal')]));
      await app.open(tester);
      expect(find.text('O+ stock is low'), findsOneWidget);
      expect(find.text('O+ needed urgently'), findsNothing);
    });

    testWidgets('a recovering donor is not shown an appeal they cannot answer', (tester) async {
      final app = DonorApp();
      when(() => app.donations.userDonationsStream(any())).thenAnswer((_) => Stream.value([donation(10)]));
      when(() => app.appeals.openAppealsStream()).thenAnswer((_) => Stream.value([appealFor('O+')]));
      when(() => app.events.recommendedEventsStream(any())).thenAnswer((_) => Stream.value([eventIn(7)]));
      await app.open(tester);
      expect(find.text('O+ needed urgently'), findsNothing);
      expect(find.textContaining('You cannot donate on this day yet'), findsOneWidget);
    });
  });

  testWidgets('My Bookings lists bookings and pledges with what became of them', (tester) async {
    final app = DonorApp();
    app.booked.value = [booking(), booking(eventId: 'e2'), booking(eventId: 'e3', attendedAt: DateTime.now())];
    when(() => app.events.getEvents(any())).thenAnswer((_) async => {
          'e1': eventIn(7),
          'e2': eventIn(9, id: 'e2', name: 'Called off', status: 'cancelled'),
          'e3': eventIn(-3, id: 'e3', name: 'Been there'),
        });
    final soon = DateTime.now().add(const Duration(days: 2));
    when(() => app.appeals.myPledgesStream(any())).thenAnswer((_) => Stream.value([PledgedAppeal(appealFor('O+'), soon)]));
    await app.open(tester, '/profile/bookings');
    expect(find.text('PJ Community Event'), findsOneWidget);
    expect(find.text('O+ appeal'), findsOneWidget);
    expect(find.text('Pledged'), findsOneWidget);
    expect(find.text('Called off'), findsNothing);
    await tester.tap(find.text('Past'));
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Event cancelled'), findsOneWidget);
    expect(find.text('Attended'), findsOneWidget);
  });

  group('donation record', () {
    testWidgets('a problem is reported and its answer shown; staff notes are not', (tester) async {
      final app = DonorApp();
      final report = LiveDoc<DonationReport?>(null);
      when(() => app.donations.userDonationsStream(any())).thenAnswer((_) => Stream.value([donation(10)]));
      when(() => app.reports.reportStream('d1')).thenAnswer((_) => report.stream());
      when(() => app.reports.historyStream('d1')).thenAnswer((_) => Stream.value([
            const RecordChange(action: 'edited', reason: 'Typed wrongly', changes: {'volumeMl': (from: 350, to: 450), 'eventName': (from: 'Event A', to: 'Event B')}),
          ]));
      when(() => app.reports.send(any(), userId: any(named: 'userId'), message: any(named: 'message'))).thenAnswer((i) async {
        report.value = DonationReport(status: 'submitted', dueAt: DateTime.now().add(const Duration(days: 3)), log: [
          ReportStep(kind: 'submitted', text: i.namedArguments[#message] as String, at: DateTime.now()),
        ]);
      });
      await app.open(tester, '/profile/donations/d1');
      expect(find.text('staff only note'), findsNothing);
      expect(find.text('Volume: 350 ml → 450 ml'), findsOneWidget);
      expect(find.text('Event: Event A → Event B'), findsOneWidget);
      expect(find.text('Reason: Typed wrongly'), findsOneWidget);

      await tester.tap(find.text('Report a problem'));
      await settle(tester);
      await tester.enterText(find.byType(TextField), 'I gave 350 ml');
      await tester.tap(find.text('Send'));
      await settle(tester);
      verify(() => app.reports.send('d1', userId: 'u1', message: 'I gave 350 ml')).called(1);
      expect(find.text('I gave 350 ml'), findsOneWidget);
      expect(find.text('Report a problem'), findsNothing);

      report.value = const DonationReport(status: 'resolved', log: [ReportStep(kind: 'resolved', outcome: 'corrected', text: 'Fixed, sorry')]);
      await settle(tester);
      expect(find.text('The record was corrected.'), findsOneWidget);
      expect(find.text('Report again'), findsOneWidget);
    });

    testWidgets('what was typed stays when sending fails', (tester) async {
      final app = DonorApp();
      when(() => app.donations.userDonationsStream(any())).thenAnswer((_) => Stream.value([donation(10)]));
      when(() => app.reports.send(any(), userId: any(named: 'userId'), message: any(named: 'message')))
          .thenAnswer((_) async => throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'));
      await app.open(tester, '/profile/donations/d1');
      await tester.tap(find.text('Report a problem'));
      await settle(tester);
      await tester.enterText(find.byType(TextField), 'I gave 350 ml');
      await tester.tap(find.text('Send'));
      await settle(tester);
      expect(find.text('No connection. Check your internet and try again.'), findsOneWidget);
      expect(find.text('I gave 350 ml'), findsOneWidget);
    });

    testWidgets('a cancelled record says why', (tester) async {
      final app = DonorApp();
      when(() => app.donations.userDonationsStream(any()))
          .thenAnswer((_) => Stream.value([donation(10, status: 'cancelled', cancelReason: 'Wrong donor')]));
      await app.open(tester, '/profile/donations/d1');
      expect(find.textContaining('Reason: Wrong donor'), findsOneWidget);
    });
  });

  group('notifications', () {
    AppNotificationModel notice(String id, String type, {String? relatedId, bool withdrawn = false, String? reason, String? correctionId, String? correctionOf}) =>
        AppNotificationModel(id: id, title: 'Title $id', body: 'Body $id', titleMs: 'Tajuk $id', bodyMs: 'Isi $id', type: type, relatedId: relatedId,
            priority: 'normal', createdAt: DateTime.now(), read: true, withdrawn: withdrawn, withdrawReason: reason,
            correctionId: correctionId, correctionOf: correctionOf);

    test('each notice opens the page it is about', () {
      String? route(AppNotificationModel n, [List<AppNotificationModel> all = const []]) => noticeRoute(n, all);
      expect(route(notice('1', 'event_updated', relatedId: 'e1')), '/events/e1');
      expect(route(notice('1', 'emergency', relatedId: 'a1')), '/emergency/a1');
      expect(route(notice('1', 'donation_report', relatedId: 'd1')), '/profile/donations/d1');
      expect(route(notice('1', 'account_status')), '/profile');
      expect(route(notice('1', 'donor_deferred', relatedId: 'x')), '/profile/deferrals/x');
      expect(route(notice('1', 'donor_deferred')), isNull);
      final wrong = notice('1', 'emergency', relatedId: 'a1', withdrawn: true, correctionId: '2');
      final fixed = notice('2', 'correction', correctionOf: '1');
      expect(route(fixed, [wrong, fixed]), '/emergency/a1');
      expect(route(fixed, [fixed]), isNull);
    });

    testWidgets('a withdrawn notice says so and opens its correction', (tester) async {
      final app = DonorApp();
      when(() => app.notifications.userNotificationsStream(any())).thenAnswer((_) => Stream.value([
            notice('2', 'correction', correctionOf: '1'),
            notice('1', 'emergency', relatedId: 'a1', withdrawn: true, reason: 'Wrong hospital', correctionId: '2'),
          ]));
      await app.open(tester, '/notifications');
      expect(find.text('This notice was withdrawn'), findsOneWidget);
      expect(find.text('Reason: Wrong hospital'), findsOneWidget);
      expect(tester.widget<Text>(find.text('Body 1')).style?.decoration, TextDecoration.lineThrough);
      await tester.tap(find.text('Title 1'));
      await settle(tester);
      expect(find.descendant(of: find.byType(AlertDialog), matching: find.text('Body 2')), findsOneWidget);
      expect(find.text('Open'), findsOneWidget);
    });
  });

  group('account', () {
    testWidgets('deleting the account checks the password, then clears everything in order', (tester) async {
      final app = DonorApp();
      when(() => app.auth.reauthenticate('wrong')).thenAnswer((_) async => throw FirebaseAuthException(code: 'wrong-password'));
      when(() => app.auth.reauthenticate('right')).thenAnswer((_) async {});
      when(() => app.bookings.cancelActiveBookings('u1')).thenAnswer((_) async {});
      when(() => app.appeals.withdrawOpenPledges('u1')).thenAnswer((_) async {});
      when(() => app.users.deleteUser('u1')).thenAnswer((_) async => app.profile.value = null);
      when(() => app.auth.deleteCurrentUser()).thenAnswer((_) async => when(() => app.auth.currentUser).thenReturn(null));
      await app.open(tester, '/profile');
      await tester.tap(find.text('Delete Account'));
      await settle(tester);

      await tester.enterText(find.byType(TextField), 'wrong');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Delete'));
      await settle(tester);
      expect(find.text('Incorrect password.'), findsOneWidget);
      verifyNever(() => app.users.deleteUser(any()));

      await tester.enterText(find.byType(TextField), 'right');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Delete'));
      await settle(tester);
      await settle(tester);
      verifyInOrder([
        () => app.bookings.cancelActiveBookings('u1'),
        () => app.appeals.withdrawOpenPledges('u1'),
        () => app.users.deleteUser('u1'),
        () => app.auth.deleteCurrentUser(),
      ]);
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('changing the password needs the current one', (tester) async {
      final app = DonorApp();
      when(() => app.auth.reauthenticate(any())).thenAnswer((_) async {});
      when(() => app.auth.updatePassword(any())).thenAnswer((_) async {});
      await app.open(tester, '/profile/account');
      final button = find.widgetWithText(ElevatedButton, 'Change password');
      await tester.tap(button);
      await settle(tester);
      verifyNever(() => app.auth.reauthenticate(any()));
      await tester.enterText(find.byType(TextFormField).at(0), 'old12345');
      await tester.enterText(find.byType(TextFormField).at(1), 'new12345');
      await tester.enterText(find.byType(TextFormField).at(2), 'new12345');
      await tester.tap(button);
      await settle(tester);
      verifyInOrder([() => app.auth.reauthenticate('old12345'), () => app.auth.updatePassword('new12345')]);
      expect(find.text('Your password is changed.'), findsOneWidget);
    });

    testWidgets('the IC is masked on the profile, and help shows the blood bank', (tester) async {
      final app = DonorApp();
      await app.open(tester, '/profile');
      expect(find.textContaining('900101015555'), findsNothing);
      expect(find.textContaining('5555'), findsOneWidget);
      await app.open(tester, '/profile/help');
      expect(find.text('03-2613 2688'), findsOneWidget);
      expect(find.text('Mon–Fri 8 am–5 pm'), findsOneWidget);
    });

    testWidgets('a phone clock that is far out is pointed out beside the QR code', (tester) async {
      final app = DonorApp();
      when(() => app.auth.clockError()).thenAnswer((_) async => const Duration(minutes: -25));
      await app.open(tester, '/profile/qr');
      expect(find.textContaining('off by about 25 minutes'), findsOneWidget);
    });
  });
}
