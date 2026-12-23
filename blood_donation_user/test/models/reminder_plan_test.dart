import 'package:blood_donation_user/models/models.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

UpcomingBooking booked(String id, DateTime start) => UpcomingBooking(
      BookingModel(id: 'u1_$id', userId: 'u1', eventId: id, status: 'booked', bookedAt: DateTime(2026, 10, 1)),
      EventModel(
        id: id, name: 'Drive $id', organizer: 'HSA', description: '', location: const GeoPoint(1.5, 103.7),
        locationName: 'Hall', address: 'JB', startTime: start, endTime: start.add(const Duration(hours: 4)),
        status: 'upcoming', createdBy: 'a1', createdAt: DateTime(2026, 1, 1),
      ),
    );

DonorStats canGiveFrom(DateTime? next, {bool forGood = false}) =>
    DonorStats(donationCount: 1, totalVolumeMl: 450, nextEligibleDate: next, deferredForGood: forGood);

void main() {
  final now = DateTime(2026, 11, 3, 9);
  const none = DonorStats(donationCount: 0, totalVolumeMl: 0, nextEligibleDate: null);

  test('a booked event is reminded at 8 pm the night before and 2 hours before it starts', () {
    final plan = ReminderPlan.build(bookings: [booked('e1', DateTime(2026, 11, 10, 9))], stats: none, now: now);
    expect(plan.map((r) => (r.kind, r.at)), [
      (ReminderKind.nightBefore, DateTime(2026, 11, 9, 20)),
      (ReminderKind.startingSoon, DateTime(2026, 11, 10, 7)),
    ]);
    expect(plan.first.route, '/events/e1');
  });

  test('reminders already past are left out', () {
    final plan = ReminderPlan.build(bookings: [booked('today', DateTime(2026, 11, 3, 14))], stats: none, now: now);
    expect(plan.map((r) => r.kind), [ReminderKind.startingSoon]);
    expect(ReminderPlan.build(bookings: [booked('now', DateTime(2026, 11, 3, 10))], stats: none, now: now), isEmpty);
  });

  test('only the soonest bookings get reminders, each with its own ids', () {
    final plan = ReminderPlan.build(
      bookings: [for (var d = 10; d < 15; d++) booked('e$d', DateTime(2026, 11, d, 9))],
      stats: none, now: now,
    );
    expect(plan.map((r) => r.event!.id).toSet(), {'e10', 'e11', 'e12'});
    expect(plan.map((r) => r.id).toSet(), hasLength(plan.length));
    expect(plan.every((r) => r.id >= ReminderPlan.firstId && r.id < ReminderPlan.firstId + ReminderPlan.maxReminders), isTrue);
  });

  test('the donor is told at 9 am on the day they may give blood again', () {
    final plan = ReminderPlan.build(bookings: const [], stats: canGiveFrom(DateTime(2027, 2, 1)), now: now);
    expect(plan.single.kind, ReminderKind.eligibleAgain);
    expect(plan.single.at, DateTime(2027, 2, 1, 9));
    expect(plan.single.route, '/events');
  });

  test('no eligibility reminder when already booked from that day, deferred for good, or eligible now', () {
    final day = DateTime(2026, 11, 20);
    final bookedThatDay = ReminderPlan.build(bookings: [booked('e1', DateTime(2026, 11, 20, 9))], stats: canGiveFrom(day), now: now);
    expect(bookedThatDay.map((r) => r.kind), isNot(contains(ReminderKind.eligibleAgain)));
    final bookedBefore = ReminderPlan.build(bookings: [booked('e1', DateTime(2026, 11, 12, 9))], stats: canGiveFrom(day), now: now);
    expect(bookedBefore.map((r) => r.kind), contains(ReminderKind.eligibleAgain));
    expect(ReminderPlan.build(bookings: const [], stats: canGiveFrom(null, forGood: true), now: now), isEmpty);
    expect(ReminderPlan.build(bookings: const [], stats: none, now: now), isEmpty);
  });

  group('pledges to appeals', () {
    AppealModel appeal(String id) => AppealModel(
          id: id, bloodType: 'O-', hospital: 'HKL', hospitalAddress: 'KL', hospitalLocation: const GeoPoint(3.17, 101.7),
          unitsNeeded: 5, expiredAt: DateTime(2026, 12, 1), createdAt: DateTime(2026, 1, 1),
        );

    test('the donor is reminded at 8 pm the night before and 9 am on the day they pledged; a tap opens the appeal', () {
      final plan = ReminderPlan.build(bookings: const [], stats: none, now: now, pledges: [PledgedAppeal(appeal('a1'), DateTime(2026, 11, 6))]);
      expect(plan.map((r) => (r.kind, r.at)), [
        (ReminderKind.pledgeNightBefore, DateTime(2026, 11, 5, 20)),
        (ReminderKind.pledgeDay, DateTime(2026, 11, 6, 9)),
      ]);
      expect(plan.map((r) => r.route).toSet(), {'/emergency/a1'});
    });

    test('pledging today for today leaves only the morning reminder', () {
      final plan = ReminderPlan.build(bookings: const [], stats: none, now: DateTime(2026, 11, 3, 8),
          pledges: [PledgedAppeal(appeal('a1'), DateTime(2026, 11, 3))]);
      expect(plan.map((r) => r.kind), [ReminderKind.pledgeDay]);
    });

    test('a pledge today after 9 am, or in the past, gets no reminder', () {
      expect(ReminderPlan.build(bookings: const [], stats: none, now: DateTime(2026, 11, 3, 10),
          pledges: [PledgedAppeal(appeal('a1'), DateTime(2026, 11, 3))]), isEmpty);
    });

    test('pledges have ids of their own, apart from bookings and eligibility', () {
      final plan = ReminderPlan.build(
        bookings: [for (var d = 10; d < 13; d++) booked('e$d', DateTime(2026, 11, d, 9))],
        stats: canGiveFrom(DateTime(2026, 11, 5)), now: now,
        pledges: [for (var d = 20; d < 25; d++) PledgedAppeal(appeal('a$d'), DateTime(2026, 11, d))],
      );
      expect(plan.where((r) => r.kind == ReminderKind.pledgeDay).map((r) => r.appeal!.id), ['a20', 'a21', 'a22']);
      expect(plan.map((r) => r.id).toSet(), hasLength(plan.length));
      expect(plan.every((r) => r.id < ReminderPlan.firstId + ReminderPlan.maxReminders), isTrue);
    });

    test('no "you can donate again" reminder when the donor already pledged from that day', () {
      final plan = ReminderPlan.build(bookings: const [], stats: canGiveFrom(DateTime(2026, 11, 20)), now: now,
          pledges: [PledgedAppeal(appeal('a1'), DateTime(2026, 11, 21))]);
      expect(plan.map((r) => r.kind), [ReminderKind.pledgeNightBefore, ReminderKind.pledgeDay]);
    });
  });

  group('changing what the phone holds', () {
    ReminderNotice notice(int id, DateTime at, [String title = 'Soon']) =>
        ReminderNotice(PlannedReminder(id, ReminderKind.startingSoon, at), title, 'Body');
    HeldReminder held(ReminderNotice n) => HeldReminder(n.reminder.id, n.title, n.body, n.payload);

    test('a reminder held unchanged is left alone; a changed one is replaced', () {
      final same = notice(1000, DateTime(2026, 11, 9, 22));
      final moved = notice(1001, DateTime(2026, 11, 9, 23));
      final changes = ReminderChanges.between(
        [held(same), held(notice(1001, DateTime(2026, 11, 9, 22, 30)))], [same, moved], now);
      expect(changes.cancel, isEmpty);
      expect(changes.schedule.map((n) => n.reminder.id), [1001]);
    });

    test('a reminder just due but not yet shown is kept, not cancelled', () {
      final at = DateTime(2026, 11, 9, 22, 5);
      final changes = ReminderChanges.between([held(notice(1001, at))], const [], at.add(const Duration(seconds: 20)));
      expect(changes.cancel, isEmpty);
    });

    test('a reminder dropped from the plan, or long past, is cancelled', () {
      final later = notice(1000, DateTime(2026, 11, 10, 9));
      final stale = notice(1001, DateTime(2026, 11, 3, 7));
      final changes = ReminderChanges.between([held(later), held(stale), const HeldReminder(1002, 'Old', 'x', '/events')], const [], now);
      expect(changes.cancel, [1000, 1001, 1002]);
    });

    test('push messages shown while the app was open are not touched', () {
      expect(ReminderChanges.between([const HeldReminder(42, 'Push', '', null)], const [], now).cancel, isEmpty);
    });

    test('a tap opens the route stored with the reminder', () {
      final n = notice(1000, DateTime(2026, 11, 9, 22));
      expect(ReminderNotice.routeOf(n.payload), '/events');
      expect(ReminderNotice.dueOf(n.payload), DateTime(2026, 11, 9, 22));
      expect(ReminderNotice.routeOf('/events/e1'), '/events/e1');
    });
  });
}
