import 'dart:async';

import 'package:blood_donation_user/app.dart';
import 'package:blood_donation_user/features/auth/bloc/auth_bloc.dart';
import 'package:blood_donation_user/features/auth/bloc/auth_event.dart';
import 'package:blood_donation_user/models/models.dart';
import 'package:blood_donation_user/repositories/deferral_repository.dart';
import 'package:blood_donation_user/repositories/repositories.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

class MockAuth extends Mock implements AuthRepository {}

class MockUsers extends Mock implements UserRepository {}

class MockEvents extends Mock implements EventRepository {}

class MockNotifications extends Mock implements NotificationRepository {}

class MockDonations extends Mock implements DonationRepository {}

class MockBookings extends Mock implements BookingRepository {}

class MockDeferrals extends Mock implements DeferralRepository {}

class MockAppeals extends Mock implements AppealRepository {}

class MockReports extends Mock implements ReportRepository {}

class MockContact extends Mock implements ContactRepository {}

class MockFirebaseUser extends Mock implements User {}

/// A document as Firestore streams it: every listener first gets the current
/// value, then each later change.
class LiveDoc<T> {
  LiveDoc(this._current);
  T _current;
  final _changes = StreamController<T>.broadcast();

  T get value => _current;
  set value(T next) {
    _current = next;
    _changes.add(next);
  }

  Stream<T> stream() async* {
    yield _current;
    yield* _changes.stream;
  }
}

const kl = GeoPoint(3.139, 101.6869);

UserModel donor({String bloodType = 'O+', String status = 'active', String reason = '', DateTime? dateOfBirth}) => UserModel(
      id: 'u1',
      fullName: 'Ali',
      icPassport: '900101015555',
      bloodType: bloodType,
      dateOfBirth: dateOfBirth ?? DateTime(1990, 1, 1),
      profileCompleted: true,
      privacyConsentVersion: PrivacyNotice.version,
      accountStatus: status,
      deactivationReason: reason,
      createdAt: DateTime(2026, 1, 1),
    );

/// An event [inDays] days from today, 9 am to 4 pm.
EventModel eventIn(int inDays, {String id = 'e1', String name = 'PJ Community Event', String status = 'upcoming', int currentBookings = 3}) {
  final now = DateTime.now();
  return EventModel(
    id: id, name: name, organizer: 'Pusat Darah Negara', description: '', location: kl,
    locationName: 'Dewan Sivik MBPJ', address: 'Petaling Jaya',
    startTime: DateTime(now.year, now.month, now.day + inDays, 9),
    endTime: DateTime(now.year, now.month, now.day + inDays, 16),
    maxCapacity: 120, currentBookings: currentBookings, status: status, createdBy: 'a1', createdAt: now,
  );
}

AppealModel appealFor(String bloodType, {List<String>? from, int openDays = 10, String status = 'active', String appealType = 'emergency', String urgency = 'critical',
    String id = 'a1', String hospital = 'Hospital Kuala Lumpur', String bankPhone = '', String hoursEn = ''}) {
  final now = DateTime.now();
  return AppealModel(
    id: id, bloodType: bloodType, compatibleBloodTypes: from ?? [bloodType], hospital: hospital,
    bankPhone: bankPhone, hoursEn: hoursEn, hoursMs: hoursEn,
    hospitalAddress: 'Jalan Pahang', hospitalLocation: kl, unitsNeeded: 6, unitsCollected: 4, pledgeCount: 3,
    urgency: urgency, appealType: appealType, expiredAt: now.add(Duration(days: openDays)), status: status, createdAt: now,
  );
}

DonationRecordModel donation(int daysAgo, {String id = 'd1', String status = 'completed', String? cancelReason, String? appealId, double? weightKg, double? haemoglobin, int? bpSystolic, int? bpDiastolic}) {
  final now = DateTime.now();
  final date = DateTime(now.year, now.month, now.day - daysAgo, 10);
  return DonationRecordModel(
    id: id, userId: 'u1', eventId: 'e0', bloodType: 'O+', volumeMl: 450, donationDate: date,
    location: 'Petaling Jaya', eventName: 'PJ Community Event', nextEligibleDate: DateTime(date.year, date.month, date.day + 90),
    recordedBy: 'a1', createdAt: date, status: status, cancelReason: cancelReason, notes: 'staff only note',
    appealId: appealId, weightKg: weightKg, haemoglobin: haemoglobin, bpSystolic: bpSystolic, bpDiastolic: bpDiastolic,
  );
}

/// The whole app for a signed-in donor with nothing on record; each test sets
/// what it is about.
class DonorApp {
  final auth = MockAuth();
  final users = MockUsers();
  final events = MockEvents();
  final notifications = MockNotifications();
  final donations = MockDonations();
  final bookings = MockBookings();
  final deferrals = MockDeferrals();
  final appeals = MockAppeals();
  final reports = MockReports();
  final contact = MockContact();
  final LiveDoc<UserModel?> profile;
  final booked = LiveDoc<List<BookingModel>>(const []);
  final pledged = LiveDoc<DateTime?>(null);
  final limit = LiveDoc<DonorLimit>(DonorLimit.none);

  static Future<void> registerFallbacks() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // The app's own font: the test font is far wider and would overflow.
    await (FontLoader('Geist')..addFont(rootBundle.load('assets/fonts/Geist-Regular.ttf'))).load();
    registerFallbackValue(kl);
    registerFallbackValue(donor());
    registerFallbackValue(appealFor('O+'));
    registerFallbackValue(DateTime(2026));
    registerFallbackValue(BookingModel(id: 'b', userId: 'u1', eventId: 'e1', status: 'booked', bookedAt: DateTime(2026)));
  }

  DonorApp({UserModel? user, bool signedIn = true}) : profile = LiveDoc(user ?? donor()) {
    final firebaseUser = MockFirebaseUser();
    when(() => firebaseUser.uid).thenReturn('u1');
    when(() => firebaseUser.email).thenReturn('ali@example.com');
    when(() => auth.currentUser).thenReturn(signedIn ? firebaseUser : null);
    when(() => auth.needsEmailVerification).thenReturn(false);
    when(() => auth.clockError()).thenAnswer((_) async => null);
    when(() => auth.signOut()).thenAnswer((_) async {});
    when(() => users.userStream('u1')).thenAnswer((_) => profile.stream());
    when(() => users.getUser(any())).thenAnswer((_) async => profile.value);
    when(() => users.ensureIdentity(any())).thenAnswer((_) async {});
    when(() => users.updateFcmToken(any(), any())).thenAnswer((_) async {});
    when(() => users.updateLocation(any(), any())).thenAnswer((_) async {});
    when(() => events.recommendedEventsStream(any())).thenAnswer((_) => Stream.value(const []));
    when(() => events.upcomingEventsStream()).thenAnswer((_) => Stream.value(const []));
    when(() => events.getEvents(any())).thenAnswer((_) async => const {});
    when(() => notifications.unreadCountStream(any())).thenAnswer((_) => Stream.value(0));
    when(() => notifications.userNotificationsStream(any())).thenAnswer((_) => Stream.value(const []));
    when(() => notifications.markAsRead(any(), any())).thenAnswer((_) async {});
    when(() => donations.userDonationsStream(any())).thenAnswer((_) => Stream.value(const []));
    when(() => donations.getLatestDonation(any())).thenAnswer((_) async => null);
    when(() => bookings.userBookingsStream(any())).thenAnswer((_) => booked.stream());
    when(() => bookings.eventBookingStream(any(), any())).thenAnswer((i) => booked.stream().map((all) =>
        all.where((b) => b.eventId == i.positionalArguments[1] && b.status == 'booked').firstOrNull));
    when(() => bookings.otherBookedEventStarts(any(), exceptEventId: any(named: 'exceptEventId'))).thenAnswer((_) async => const []);
    when(() => deferrals.activeDeferrals(any())).thenAnswer((_) async => const []);
    when(() => deferrals.limit(any())).thenAnswer((_) async => limit.value);
    when(() => deferrals.limitChanges(any())).thenAnswer((_) => limit.stream());
    when(() => deferrals.deferralsStream(any())).thenAnswer((_) => Stream.value(const []));
    when(() => appeals.openAppealsStream()).thenAnswer((_) => Stream.value(const []));
    when(() => appeals.myPledgesStream(any())).thenAnswer((_) => Stream.value(const []));
    when(() => appeals.pledgedDateStream(any(), any())).thenAnswer((_) => pledged.stream());
    when(() => appeals.appealNumber(any())).thenAnswer((_) async => 'A-2026-0007');
    when(() => reports.historyStream(any())).thenAnswer((_) => Stream.value(const []));
    when(() => reports.reportStream(any())).thenAnswer((_) => Stream.value(null));
    when(() => contact.contactStream()).thenAnswer((_) => Stream.value(
          const BloodBankContact(phone: '03-2613 2688', email: 'help@example.com', hoursEn: 'Mon–Fri 8 am–5 pm', hoursMs: 'Isnin–Jumaat 8 pagi–5 petang'),
        ));
  }

  Widget widget() => MultiRepositoryProvider(
        providers: [
          RepositoryProvider<AuthRepository>.value(value: auth),
          RepositoryProvider<UserRepository>.value(value: users),
          RepositoryProvider<EventRepository>.value(value: events),
          RepositoryProvider<NotificationRepository>.value(value: notifications),
          RepositoryProvider<DonationRepository>.value(value: donations),
          RepositoryProvider<BookingRepository>.value(value: bookings),
          RepositoryProvider<DeferralRepository>.value(value: deferrals),
          RepositoryProvider<AppealRepository>.value(value: appeals),
          RepositoryProvider<ReportRepository>.value(value: reports),
          RepositoryProvider<ContactRepository>.value(value: contact),
        ],
        child: BlocProvider(
          create: (_) => AuthBloc(authRepository: auth, userRepository: users)..add(AuthCheckRequested()),
          child: const AppView(),
        ),
      );

  /// Opens the app, tall enough that nothing is scrolled out of reach, at [route].
  Future<void> open(WidgetTester tester, [String? route]) async {
    tester.view.physicalSize = const Size(420 * 2, 2000 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(widget());
    await settle(tester);
    if (route != null) {
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go(route);
      await settle(tester);
    }
  }

  /// Like pumpAndSettle, but a page with a spinner or a map never settles.
  static Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
}
