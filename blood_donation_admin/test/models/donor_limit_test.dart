import 'package:blood_donation_admin/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

DonorLimit _until(int month, [int day = 1]) => DonorLimit(earliestDate: DateTime(2027, month, day));

void main() {
  test('blocks until the day it ends, not on that day', () {
    expect(_until(3, 10).blocks(DateTime(2027, 3, 9, 23)), isTrue);
    expect(_until(3, 10).blocks(DateTime(2027, 3, 10, 8)), isFalse);
    expect(const DonorLimit(permanent: true).blocks(DateTime(2099)), isTrue);
    expect(const DonorLimit().blocks(DateTime(2027)), isFalse);
  });

  group('updated', () {
    test('a new donation moves the date on', () {
      expect(const DonorLimit().updated(before: const DonorLimit(), after: _until(3)).earliestDate, DateTime(2027, 3));
    });

    test('cancelling what set the date eases it', () {
      expect(_until(3).updated(before: _until(3), after: const DonorLimit()).earliestDate, isNull);
      expect(_until(3).updated(before: _until(3), after: _until(1)).earliestDate, DateTime(2027));
    });

    test('a later date from a deleted account stays', () {
      expect(_until(6).updated(before: _until(3), after: const DonorLimit()).earliestDate, DateTime(2027, 6));
      expect(_until(6).updated(before: const DonorLimit(), after: _until(3)).earliestDate, DateTime(2027, 6));
    });

    test('a permanent deferral from a deleted account stays; one of this account can be cancelled', () {
      const permanent = DonorLimit(permanent: true);
      expect(permanent.updated(before: const DonorLimit(), after: const DonorLimit()).permanent, isTrue);
      expect(permanent.updated(before: permanent, after: const DonorLimit()).permanent, isFalse);
    });

    test('never switches a person back on', () {
      expect(const DonorLimit(deactivated: true).updated(before: const DonorLimit(), after: _until(3)).deactivated, isTrue);
    });
  });
}
