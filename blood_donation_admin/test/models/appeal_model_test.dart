import 'package:blood_donation_admin/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 11, 1, 12);
  AppealModel appeal({int collected = 0, int needed = 4, DateTime? until, String status = 'active'}) => AppealModel(
        id: 'a1', bloodType: 'O-', hospital: 'HKL', hospitalAddress: 'Jalan Pahang',
        unitsNeeded: needed, unitsCollected: collected, status: status,
        expiredAt: until ?? now.add(const Duration(days: 2)), createdAt: now,
      );

  group('AppealModel.displayStatus', () {
    test('is active while units are still needed before the deadline', () {
      expect(appeal(collected: 3).displayStatus(now), 'active');
    });

    test('is fulfilled once every unit is donated, even past the deadline', () {
      expect(appeal(collected: 4, until: now.subtract(const Duration(days: 1))).displayStatus(now), 'fulfilled');
    });

    test('is expired after the deadline', () {
      expect(appeal(collected: 1, until: now.subtract(const Duration(minutes: 1))).displayStatus(now), 'expired');
    });

    test('is closed when an admin closed it, whatever the numbers', () {
      expect(appeal(collected: 4, status: 'closed').displayStatus(now), 'closed');
    });
  });

  test('countActive counts only appeals still asking for donors', () {
    final appeals = [
      appeal(),
      appeal(collected: 4),
      appeal(until: now.subtract(const Duration(hours: 1))),
      appeal(status: 'closed'),
    ];
    expect(AppealModel.countActive(appeals, now), 1);
  });

  test('counts only blood the appeal can use', () {
    final appeal = AppealModel(
      id: 'a', bloodType: 'O-', compatibleBloodTypes: const ['O-'], hospital: '', hospitalAddress: '',
      unitsNeeded: 2, expiredAt: DateTime(2026, 12, 1), createdAt: DateTime(2026, 11, 1),
    );
    expect(appeal.accepts('O-'), isTrue);
    expect(appeal.accepts('A+'), isFalse);
  });
}
