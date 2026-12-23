import 'package:blood_donation_user/models/models.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 11, 1, 15, 30);
  AppealModel appeal({int collected = 0, DateTime? until, String status = 'active'}) => AppealModel(
        id: 'a1', bloodType: 'O-', compatibleBloodTypes: const ['O-'], hospital: 'HKL',
        hospitalAddress: 'Jalan Pahang', hospitalLocation: const GeoPoint(3.17, 101.70),
        unitsNeeded: 4, unitsCollected: collected, status: status,
        expiredAt: until ?? DateTime(2026, 11, 5, 20), createdAt: now,
      );

  group('displayStatus', () {
    test('is active while units are still needed before the deadline', () {
      expect(appeal(collected: 3).displayStatus(now), 'active');
    });
    test('is fulfilled once every unit is donated', () {
      expect(appeal(collected: 4).displayStatus(now), 'fulfilled');
    });
    test('is expired after the deadline', () {
      expect(appeal(until: DateTime(2026, 11, 1, 9)).displayStatus(now), 'expired');
    });
    test('is closed when the blood bank closed it', () {
      expect(appeal(status: 'closed').displayStatus(now), 'closed');
    });
  });

  group('pledgeDays', () {
    test('runs from today to the deadline day for a donor free to give', () {
      final days = appeal().pledgeDays(now: now)!;
      expect(days.first, DateTime(2026, 11, 1));
      expect(days.last, DateTime(2026, 11, 5));
    });

    test('starts when the donor has recovered, if that is before the deadline', () {
      final days = appeal().pledgeDays(now: now, nextEligibleDate: DateTime(2026, 11, 3, 10))!;
      expect(days.first, DateTime(2026, 11, 3));
    });

    test('ignores a recovery that ended in the past', () {
      final days = appeal().pledgeDays(now: now, nextEligibleDate: DateTime(2026, 9, 1))!;
      expect(days.first, DateTime(2026, 11, 1));
    });

    test('allows the deadline day itself', () {
      final days = appeal().pledgeDays(now: now, nextEligibleDate: DateTime(2026, 11, 5))!;
      expect(days.first, DateTime(2026, 11, 5));
      expect(days.last, DateTime(2026, 11, 5));
    });

    test('has no day when the donor is still recovering after the deadline', () {
      expect(appeal().pledgeDays(now: now, nextEligibleDate: DateTime(2026, 11, 6)), isNull);
    });
  });
}
