import 'package:blood_donation_admin/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 10, 27, 10);
  Map<String, dynamic> record(String userId, DateTime date, {String type = 'whole_blood', String? status, DateTime? nextEligible}) => {
        'userId': userId, 'donationDate': date, 'donationType': type,
        if (status != null) 'status': status, if (nextEligible != null) 'nextEligibleDate': nextEligible,
      };

  test('donors still recovering from a recent donation are left out of an emergency alert', () {
    final ids = DonorEligibility.recoveringDonorIds([
      record('recent', DateTime(2026, 10, 1)),
      record('long-ago', DateTime(2026, 6, 1)),
      record('component', DateTime(2026, 10, 1), type: 'component'),
      record('mistake', DateTime(2026, 10, 20), status: 'cancelled'),
      record('stored-date', DateTime(2026, 9, 1), nextEligible: DateTime(2026, 11, 30)),
    ], now);
    expect(ids, {'recent', 'stored-date'});
  });

  test('the recording admin is warned about a donor too young to give blood', () {
    expect(
      DonorEligibility.reasonNotEligible(dateOfBirth: DateTime(2012, 1, 1), nextEligibleDate: null, on: now),
      contains('17'),
    );
  });

  test('PDN age limits: up to 70, but a first-time donor only up to 60', () {
    String? reason(DateTime dob, {bool before = false}) => DonorEligibility.reasonNotEligible(
        dateOfBirth: dob, nextEligibleDate: null, on: now, hasDonatedBefore: before);
    expect(reason(DateTime(1961, 1, 1)), contains('First-time'));
    expect(reason(DateTime(1961, 1, 1), before: true), isNull);
    expect(reason(DateTime(1955, 1, 1), before: true), contains('70'));
  });

  test('a donor who entered a weight under 45 kg is flagged', () {
    String? reason(int? kg) => DonorEligibility.reasonNotEligible(
        dateOfBirth: null, nextEligibleDate: null, on: now, weightKg: kg);
    expect(reason(42), contains('45 kg'));
    expect(reason(45), isNull);
    expect(reason(null), isNull);
  });

  test('staff are told to check parental consent at 17 and a medical letter past 60', () {
    expect(DonorEligibility.papersToCheck(dateOfBirth: DateTime(2009, 1, 1), on: now).single, contains('parent'));
    expect(DonorEligibility.papersToCheck(dateOfBirth: DateTime(1960, 1, 1), on: now).single, contains('medical'));
    expect(DonorEligibility.papersToCheck(dateOfBirth: DateTime(1990, 1, 1), on: now), isEmpty);
  });
}
