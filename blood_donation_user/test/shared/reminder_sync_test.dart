import 'dart:async';

import 'package:blood_donation_user/models/models.dart';
import 'package:blood_donation_user/repositories/deferral_repository.dart';
import 'package:blood_donation_user/repositories/repositories.dart';
import 'package:blood_donation_user/shared/services/notification_service.dart';
import 'package:blood_donation_user/shared/services/reminder_sync.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockBookingRepository extends Mock implements BookingRepository {}

class _MockEventRepository extends Mock implements EventRepository {}

class _MockDonationRepository extends Mock implements DonationRepository {}

class _MockDeferralRepository extends Mock implements DeferralRepository {}

class _MockAppealRepository extends Mock implements AppealRepository {}

class _FakeScheduler implements ReminderScheduler {
  List<ReminderNotice>? held;

  @override
  Future<void> scheduleReminders(List<ReminderNotice> notices) async => held = notices;

  @override
  Future<void> cancelReminders() async => held = const [];
}

void main() {
  final start = DateTime.now().add(const Duration(days: 5));
  final event = EventModel(
    id: 'e1', name: 'Drive JB', organizer: 'HSA', description: '', location: const GeoPoint(1.5, 103.7),
    locationName: 'Dewan Bandaran', address: 'JB', startTime: start, endTime: start.add(const Duration(hours: 4)),
    status: 'upcoming', createdBy: 'a1', createdAt: DateTime(2026, 1, 1),
  );
  final booking = BookingModel(id: 'u1_e1', userId: 'u1', eventId: 'e1', status: 'booked', bookedAt: DateTime(2026, 10, 1));

  late _FakeScheduler scheduler;
  late ReminderSync sync;

  setUp(() {
    scheduler = _FakeScheduler();
    final bookings = _MockBookingRepository();
    final events = _MockEventRepository();
    final donations = _MockDonationRepository();
    final deferrals = _MockDeferralRepository();
    final appeals = _MockAppealRepository();
    final appeal = AppealModel(
      id: 'a1', bloodType: 'O-', hospital: 'Hospital Kuala Lumpur', hospitalAddress: 'KL',
      hospitalLocation: const GeoPoint(3.17, 101.7), unitsNeeded: 5,
      expiredAt: start.add(const Duration(days: 5)), createdAt: DateTime(2026, 1, 1),
    );
    when(() => appeals.openAppealsStream()).thenAnswer((_) => Stream.value([appeal]));
    when(() => appeals.pledgedDate('a1', 'u1')).thenAnswer((_) async => DateTime(start.year, start.month, start.day + 2));
    when(() => bookings.userBookingsStream('u1')).thenAnswer((_) => Stream.value([booking]));
    when(() => donations.userDonationsStream('u1')).thenAnswer((_) => Stream.value(const []));
    when(() => events.getEvents(any())).thenAnswer((_) async => {'e1': event});
    when(() => deferrals.activeDeferrals('u1')).thenAnswer((_) async => const []);
    sync = ReminderSync(scheduler: scheduler, bookings: bookings, events: events, donations: donations, deferrals: deferrals, appeals: appeals);
  });

  Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 10));

  test('a booked event is reminded in the donor language', () async {
    sync.update(userId: 'u1', language: 'ms');
    await settle();
    await sync.refresh();
    final held = scheduler.held!;
    expect(held.map((n) => n.reminder.kind), [ReminderKind.nightBefore, ReminderKind.startingSoon, ReminderKind.pledgeNightBefore, ReminderKind.pledgeDay]);
    expect(held.first.title, 'Anda menderma darah esok');
    expect(held.first.body, contains('Dewan Bandaran'));
    expect(held[1].body, startsWith('Drive JB'));
    expect(held[2].title, 'Esok anda berikrar untuk menderma bagi rayuan O-');
    expect(held.last.title, contains('O-'));
    expect(held.last.body, startsWith('Hospital Kuala Lumpur'));
    expect(held.last.reminder.route, '/emergency/a1');
  });

  test('signing out, or turning reminders off, clears them', () async {
    sync.update(userId: 'u1');
    await settle();
    await sync.refresh();
    expect(scheduler.held, isNotEmpty);
    sync.update(userId: 'u1', enabled: false);
    await sync.refresh();
    expect(scheduler.held, isEmpty);

    sync.update(userId: 'u1');
    await settle();
    await sync.refresh();
    expect(scheduler.held, isNotEmpty);
    sync.update(userId: null);
    await sync.refresh();
    expect(scheduler.held, isEmpty);
  });
}
