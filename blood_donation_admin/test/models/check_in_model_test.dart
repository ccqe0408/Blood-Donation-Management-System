import 'package:blood_donation_admin/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

CheckInModel _in(String userId, int minute, {bool booked = true}) =>
    CheckInModel(eventId: 'e', userId: userId, checkedInAt: DateTime(2026, 11, 2, 9, minute), booked: booked);

void main() {
  test('donors waiting are those checked in with no donation or deferral, first come first', () {
    final summary = OnSiteSummary.from(
      bookedUserIds: const {'a', 'b', 'c', 'd'},
      checkIns: [_in('c', 20), _in('a', 5), _in('b', 10), _in('w', 15, booked: false)],
      donatedUserIds: const {'a'},
      deferredUserIds: const {'b'},
    );
    expect(summary.waitingUserIds, ['w', 'c']);
    expect(summary.arrived, 4);
    expect(summary.donated, 1);
    expect(summary.deferred, 1);
    expect(summary.notArrived, 1); // d booked and has not come
    expect(summary.booked, 4);
  });

  test('a donation recorded without a check-in still counts as arriving', () {
    final summary = OnSiteSummary.from(
      bookedUserIds: const {'a'}, checkIns: const [], donatedUserIds: const {'a'}, deferredUserIds: const {},
    );
    expect(summary.arrived, 1);
    expect(summary.notArrived, 0);
  });

  test('a donor deferred and then allowed to donate counts as donated, not deferred', () {
    final summary = OnSiteSummary.from(
      bookedUserIds: const {}, checkIns: [_in('a', 1)], donatedUserIds: const {'a'}, deferredUserIds: const {'a'},
    );
    expect(summary.donated, 1);
    expect(summary.deferred, 0);
  });

  test('each number has its names', () {
    final summary = OnSiteSummary.from(
      bookedUserIds: const {'a', 'd'}, checkIns: [_in('b', 5), _in('a', 1)], donatedUserIds: const {'a'}, deferredUserIds: const {'c'},
    );
    expect(summary.arrivedUserIds, {'a', 'b', 'c'});
    expect(summary.notArrivedUserIds, {'d'});
    expect(summary.deferredUserIds, {'c'});
  });

  test('a scanned donor is at one step, the latest that applies', () {
    DonorStep at({bool off = false, bool donated = false, bool deferred = false, bool checkedIn = false, bool can = true}) =>
        DonorStep.of(switchedOff: off, donated: donated, deferred: deferred, checkedIn: checkedIn, canDonate: can);
    expect(at(), DonorStep.arrived);
    expect(at(can: false), DonorStep.refused);
    // Checked in anyway by someone who wrote down why: still goes on.
    expect(at(checkedIn: true, can: false), DonorStep.waiting);
    // Having donated puts them in recovery, which is not a refusal here.
    expect(at(checkedIn: true, donated: true, can: false), DonorStep.donated);
    expect(at(checkedIn: true, deferred: true, can: false), DonorStep.deferred);
    expect(at(off: true, checkedIn: true), DonorStep.switchedOff);
  });

  test('one check-in per donor per event', () {
    expect(CheckInModel.idFor('e1', 'u1'), 'e1_u1');
  });
}
