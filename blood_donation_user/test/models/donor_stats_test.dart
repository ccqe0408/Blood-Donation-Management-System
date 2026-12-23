import 'package:blood_donation_user/models/models.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

DonationRecordModel record(DateTime date, {String type = 'whole_blood', String status = 'active', int ml = 450}) => DonationRecordModel(
      id: '${date.millisecondsSinceEpoch}', userId: 'u1', eventId: 'e1', bloodType: 'O+', volumeMl: ml,
      donationDate: date, location: 'Hall', eventName: 'Drive', donationType: type,
      recordedBy: 'a1', createdAt: date, status: status,
    );

void main() {
  final now = DateTime(2026, 10, 27);

  test('totals counted donations and gives the next date the donor may give blood', () {
    final stats = DonorStats.from([
      record(DateTime(2026, 9, 1)),
      record(DateTime(2026, 3, 1), ml: 400),
      record(DateTime(2026, 10, 20), status: 'cancelled'),
    ], now);
    expect(stats.donationCount, 2);
    expect(stats.totalVolumeMl, 850);
    expect(stats.nextEligibleDate, DateTime(2026, 11, 30));
  });

  test('a donor past their recovery period can donate now', () {
    expect(DonorStats.from([record(DateTime(2026, 1, 1))], now).nextEligibleDate, isNull);
  });

  test('a donor with no donations has nothing counted', () {
    final stats = DonorStats.from([], now);
    expect([stats.donationCount, stats.totalVolumeMl, stats.nextEligibleDate], [0, 0, null]);
  });

  test('a deferral ending after the recovery period moves the next date and is named', () {
    final stats = DonorStats.from([record(DateTime(2026, 9, 1))], now, deferrals: [Deferral(DateTime(2026, 12, 15, 10))]);
    expect(stats.nextEligibleDate, DateTime(2026, 12, 15));
    expect(stats.deferred, isTrue);
  });

  test('a deferral ending before the recovery period changes nothing', () {
    final stats = DonorStats.from([record(DateTime(2026, 9, 1))], now, deferrals: [Deferral(DateTime(2026, 11, 5))]);
    expect(stats.nextEligibleDate, DateTime(2026, 11, 30));
    expect(stats.deferred, isFalse);
  });

  test('a deferral already over is ignored', () {
    final stats = DonorStats.from([], now, deferrals: [Deferral(DateTime(2026, 10, 1))]);
    expect([stats.nextEligibleDate, stats.deferred], [null, false]);
  });

  test('a deferral with no end means the donor is not told they can donate', () {
    final stats = DonorStats.from([record(DateTime(2026, 1, 1))], now, deferrals: [const Deferral(null)]);
    expect(stats.deferredForGood, isTrue);
    expect(stats.nextEligibleDate, isNull);
  });

  test('the saved location is refreshed only after the donor moves more than a kilometre', () {
    const home = GeoPoint(1.4927, 103.7414);
    expect(DonorStats.shouldSaveLocation(null, home), isTrue);
    expect(DonorStats.shouldSaveLocation(home, const GeoPoint(1.4930, 103.7416)), isFalse);
    expect(DonorStats.shouldSaveLocation(home, const GeoPoint(1.5600, 103.6400)), isTrue);
  });
}
