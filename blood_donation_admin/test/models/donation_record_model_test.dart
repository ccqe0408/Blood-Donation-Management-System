import 'package:blood_donation_admin/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a recorded donation counts towards totals', () {
    expect(DonationRecordModel.counts({'status': 'active', 'volumeMl': 450}), isTrue);
  });

  test('a record from before cancelling existed counts', () {
    expect(DonationRecordModel.counts({'volumeMl': 450}), isTrue);
  });

  test('a cancelled record does not count', () {
    expect(DonationRecordModel.counts({'status': 'cancelled', 'volumeMl': 450}), isFalse);
  });

  group('timeOnDay', () {
    final now = DateTime(2026, 11, 2, 15, 30);
    test('a donation recorded for today happens now', () {
      expect(DonationRecordModel.timeOnDay(DateTime(2026, 11, 2), now), now);
    });
    test('one entered later for an earlier day is put at midday', () {
      expect(DonationRecordModel.timeOnDay(DateTime(2026, 10, 20), now), DateTime(2026, 10, 20, 12));
    });
    test('and kept inside the hours of an evening event that day', () {
      expect(
        DonationRecordModel.timeOnDay(DateTime(2026, 10, 20), now,
            from: DateTime(2026, 10, 20, 18), until: DateTime(2026, 10, 20, 22)),
        DateTime(2026, 10, 20, 18),
      );
    });
  });

  test('suggests the whole-blood bag size for the donor\'s weight', () {
    expect(DonationRecordModel.suggestedVolumeMl(null), isNull);
    expect(DonationRecordModel.suggestedVolumeMl(45), 350);
    expect(DonationRecordModel.suggestedVolumeMl(50), 350);
    expect(DonationRecordModel.suggestedVolumeMl(51), 450);
  });
}
