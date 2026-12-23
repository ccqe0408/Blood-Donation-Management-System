import 'package:blood_donation_user/features/profile/screens/my_bookings_screen.dart';
import 'package:blood_donation_user/models/models.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';

void main() {
  final now = DateTime.now();
  DateTime day(int from) => DateTime(now.year, now.month, now.day + from);

  test('a report is answered by the end of the third working day, Malaysian time', () {
    // Friday 18 December 2026, 10 am in Malaysia: Monday, Tuesday, Wednesday.
    expect(DonationReport.dueDate(DateTime.utc(2026, 12, 18, 2)), DateTime.utc(2026, 12, 23, 15, 59, 59));
    // Still Sunday in UTC, already Monday in Malaysia.
    expect(DonationReport.dueDate(DateTime.utc(2026, 12, 20, 17)), DateTime.utc(2026, 12, 24, 15, 59, 59));
  });

  test('a record change leaves staff notes out, and hides an edit of only those', () {
    final at = Timestamp.fromDate(now);
    expect(RecordChange.fromMap({'action': 'edited', 'at': at, 'changes': {'notes': {'from': 'a', 'to': 'b'}}}), isNull);
    final seen = RecordChange.fromMap({
      'action': 'edited', 'at': at, 'reason': ' Typed wrongly ',
      'changes': {'notes': {'from': 'a', 'to': 'b'}, 'volumeMl': {'from': 350, 'to': 450}},
    })!;
    expect(seen.changes.keys, ['volumeMl']);
    expect(seen.reason, 'Typed wrongly');
  });

  test('a record moved to another event shows which, and nothing staff-only', () {
    final seen = RecordChange.fromMap({
      'action': 'edited',
      'changes': {'eventName': {'from': 'Event A', 'to': 'Event B'}, 'notes': {'from': 'a', 'to': 'b'}},
    })!;
    expect(seen.changes, {'eventName': (from: 'Event A', to: 'Event B')});
  });

  test('two days under 90 apart are too close, whichever comes first', () {
    expect(DonorEligibility.tooClose(day(100), [day(11)]), day(11));
    expect(DonorEligibility.tooClose(day(0), [day(89), day(95)]), day(89));
    expect(DonorEligibility.tooClose(day(0), [day(90)]), isNull);
  });

  group('donor standing', () {
    test('a limit kept by IC counts like the donor\'s own records', () {
      final kept = DonorStanding(user: donor(), limit: DonorLimit(earliestDate: day(30)));
      expect(kept.check(day(29))!.kind, IneligibleKind.recovering);
      expect(kept.check(day(30)), isNull);
      expect(kept.blockedUntil(day(10)), day(30));
      expect(kept.blockedUntil(day(40)), isNull);
      expect(DonorStanding(user: donor(), limit: const DonorLimit(permanent: true)).check(day(0))!.kind, IneligibleKind.deferredForGood);
      expect(DonorStanding(user: donor(), limit: const DonorLimit(deactivated: true)).check(day(0))!.kind, IneligibleKind.deactivated);
    });

    test('a cancelled donation holds nobody back', () {
      expect(DonorStanding(user: donor(), records: [donation(10, status: 'cancelled')]).check(day(0)), isNull);
      expect(DonorStanding(user: donor(), records: [donation(10)]).check(day(0))!.kind, IneligibleKind.recovering);
    });

    test('an appeal can be answered only with matching blood and a free day before it ends', () {
      final standing = DonorStanding(user: donor(), records: [donation(80)]);
      expect(standing.canHelp(appealFor('O+', openDays: 20), now), isTrue);
      expect(standing.canHelp(appealFor('O+', openDays: 5), now), isFalse);
      expect(standing.canHelp(appealFor('AB-', openDays: 20), now), isFalse);
    });
  });

  test('a booking shows what became of it', () {
    BookingModel b({String status = 'booked', DateTime? attendedAt}) =>
        BookingModel(id: 'b', userId: 'u1', eventId: 'e1', status: status, bookedAt: now, attendedAt: attendedAt);
    expect(bookingStatus(b(), eventIn(2), now), BookingStatus.booked);
    expect(bookingStatus(b(attendedAt: now), eventIn(2), now), BookingStatus.attended);
    expect(bookingStatus(b(), eventIn(-2), now), BookingStatus.ended);
    expect(bookingStatus(b(), eventIn(2, status: 'cancelled'), now), BookingStatus.eventCancelled);
    expect(bookingStatus(b(), null, now), BookingStatus.eventCancelled);
    expect(bookingStatus(b(status: 'cancelled'), eventIn(2), now), BookingStatus.cancelled);
  });

  test('a pledge whose appeal has ended, or whose day has gone, is in the past', () {
    final pledges = [PledgedAppeal(appealFor('O+'), day(3)), PledgedAppeal(appealFor('O+', status: 'closed'), day(2)), PledgedAppeal(appealFor('O+'), day(-1))];
    expect(pledges.upcoming(now).map((p) => p.plannedDate), [day(3)]);
    expect(pledges.past(now).map((p) => p.plannedDate), [day(2), day(-1)]);
  });
}
