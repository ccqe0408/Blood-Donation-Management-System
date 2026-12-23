import 'package:blood_donation_user/models/eligibility.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final eventDay = DateTime(2026, 11, 20, 9);
  Ineligibility? check({String bloodType = 'O+', DateTime? dob, DateTime? nextEligible, int? weightKg, bool donatedBefore = false}) =>
      DonorEligibility.check(bloodType: bloodType, dateOfBirth: dob, nextEligibleDate: nextEligible, on: eventDay,
          weightKg: weightKg, hasDonatedBefore: donatedBefore);

  test('an adult with a blood type and no recent donation can donate', () {
    expect(check(dob: DateTime(1995, 5, 1)), isNull);
  });

  test('a donor without a blood type is asked to add one', () {
    expect(check(bloodType: '')?.kind, IneligibleKind.noBloodType);
  });

  test('a donor under 17 or over 70 on the day cannot donate', () {
    expect(check(dob: DateTime(2010, 1, 1))?.kind, IneligibleKind.tooYoung);
    expect(check(dob: DateTime(1955, 1, 1), donatedBefore: true)?.kind, IneligibleKind.tooOld);
  });

  test('only donors who have given before may donate past 60', () {
    final sixtyFive = DateTime(1961, 1, 1);
    expect(check(dob: sixtyFive)?.kind, IneligibleKind.tooOldFirstTime);
    expect(check(dob: sixtyFive, donatedBefore: true), isNull);
    // Turning 61 the day after the event: still 60, so a first-timer may go.
    expect(check(dob: DateTime(1965, 11, 21)), isNull);
  });

  test('a donor under 45 kg cannot donate; an unknown weight is not held against them', () {
    expect(check(weightKg: 44)?.kind, IneligibleKind.underweight);
    expect(check(weightKg: 45), isNull);
    expect(check(weightKg: null), isNull);
  });

  test('17-year-olds bring parental consent and over-60s a medical clearance', () {
    List<DonorPaper> papers(DateTime dob) => DonorEligibility.papersFor(dateOfBirth: dob, on: eventDay);
    expect(papers(DateTime(2009, 6, 1)), [DonorPaper.parentalConsent]);
    expect(papers(DateTime(2008, 6, 1)), isEmpty);
    expect(papers(DateTime(1960, 6, 1)), [DonorPaper.medicalClearance]);
    expect(papers(DateTime(1966, 6, 1)), isEmpty);
    expect(DonorEligibility.papersFor(dateOfBirth: null, on: eventDay), isEmpty);
  });

  test('a donor still in their recovery period cannot donate until the date given', () {
    final r = check(nextEligible: DateTime(2026, 12, 1, 15));
    expect(r?.kind, IneligibleKind.recovering);
    expect(r?.until, DateTime(2026, 12, 1));
    expect(check(nextEligible: DateTime(2026, 11, 20)), isNull);
  });

  test('a second booking within 90 days of another is refused, naming the other day', () {
    Ineligibility? withBooking(DateTime other) => DonorEligibility.check(
        bloodType: 'O+', dateOfBirth: null, nextEligibleDate: null, on: eventDay, otherBookings: [other]);
    final r = withBooking(DateTime(2026, 11, 30, 14));
    expect(r?.kind, IneligibleKind.bookingTooClose);
    expect(r?.until, DateTime(2026, 11, 30));
    // Before or after the event, both directions count.
    expect(withBooking(DateTime(2026, 9, 1))?.kind, IneligibleKind.bookingTooClose);
    expect(withBooking(DateTime(2027, 2, 18)), isNull);
    expect(withBooking(DateTime(2026, 8, 22)), isNull);
  });

  test('an unknown date of birth does not block an older account', () {
    expect(check(dob: null), isNull);
  });

  test('a donor deferred on site cannot book before the deferral ends', () {
    Ineligibility? deferred(List<Deferral> d) => DonorEligibility.check(
        bloodType: 'O+', dateOfBirth: null, nextEligibleDate: null, on: eventDay, deferrals: d);
    final r = deferred([Deferral(DateTime(2026, 12, 15, 18)), Deferral(DateTime(2026, 11, 25))]);
    expect(r?.kind, IneligibleKind.deferred);
    expect(r?.until, DateTime(2026, 12, 15));
    // The day it ends is free again.
    expect(deferred([Deferral(DateTime(2026, 11, 20))]), isNull);
  });

  test('a deferral for good is reported as such, whatever else applies', () {
    final r = DonorEligibility.check(
        bloodType: 'O+', dateOfBirth: null, nextEligibleDate: DateTime(2026, 12, 1), on: eventDay,
        deferrals: const [Deferral(null)]);
    expect(r?.kind, IneligibleKind.deferredForGood);
  });
}
