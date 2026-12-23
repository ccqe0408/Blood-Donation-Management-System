import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'deferral_model.dart';
import 'donation_record_model.dart';
import 'donor_limit.dart';

/// Who may give blood on a given day, following Pusat Darah Negara: aged 17 to 70 (first-time donors only up to 60), at least 45 kg,
/// not deferred on site, and past the recovery period of their last donation.
class DonorEligibility {
  static const minAge = 17;
  static const maxAge = 70;

  /// The oldest a donor may give blood for the first time.
  static const firstTimeMaxAge = 60;

  static const minWeightKg = 45;

  static int ageOn(DateTime dateOfBirth, DateTime day) {
    var age = day.year - dateOfBirth.year;
    if (day.month < dateOfBirth.month || (day.month == dateOfBirth.month && day.day < dateOfBirth.day)) age--;
    return age;
  }

  /// Why the donor cannot donate on [on], or null when they can. A missing
  /// date of birth or weight is not held against accounts made before they were
  /// asked for. [hasDonatedBefore] is whether the donor has a donation on record:
  /// only they may give past [firstTimeMaxAge].
  /// An unknown blood type does not stop anyone: the lab finds it.
  /// [deferrals] are the donor's deferrals; the one keeping them out longest
  /// is reported.
  static String? reasonNotEligible({
    required DateTime? dateOfBirth,
    required DateTime? nextEligibleDate,
    required DateTime on,
    int? weightKg,
    bool hasDonatedBefore = false,
    Iterable<DeferralModel> deferrals = const [],
    DonorLimit? limit,
  }) {
    if (dateOfBirth != null) {
      final age = ageOn(dateOfBirth, on);
      if (age < minAge) return 'Donors must be at least $minAge years old.';
      if (age > maxAge) return 'Donors must be $maxAge or younger.';
      if (age > firstTimeMaxAge && !hasDonatedBefore) {
        return 'First-time donors must be $firstTimeMaxAge or younger, and there is no earlier donation on record.';
      }
    }
    if (weightKg != null && weightKg < minWeightKg) {
      return 'Donors must weigh at least $minWeightKg kg; the profile says $weightKg kg. Weigh the donor.';
    }
    final deferral = DeferralModel.blocking(deferrals, on);
    if (deferral != null) {
      return deferral.permanent
          ? 'Deferred for good: ${deferral.reasonLabel}.'
          : 'Deferred until ${DateFormat('d MMM yyyy').format(deferral.deferredUntil!)}: ${deferral.reasonLabel}.';
    }
    if (nextEligibleDate != null) {
      final from = DateTime(nextEligibleDate.year, nextEligibleDate.month, nextEligibleDate.day);
      if (on.isBefore(from)) return 'This donor can donate again from ${DateFormat('d MMM yyyy').format(from)}.';
    }
    // Kept against the IC or passport, so it also covers an earlier account
    // the person has deleted.
    if (limit != null && limit.blocks(on)) {
      return limit.permanent
          ? 'Deferred for good: kept on file for this IC or passport.'
          : 'This donor can donate again from ${DateFormat('d MMM yyyy').format(limit.earliestDate!)}: kept on file for this IC or passport.';
    }
    return null;
  }

  /// What staff must see before the donor gives blood on [on]: written
  /// parental consent at 17, and over 60 a yearly medical check-up or a
  /// doctor's letter saying they are fit to donate.
  static List<String> papersToCheck({required DateTime? dateOfBirth, required DateTime on}) {
    if (dateOfBirth == null) return const [];
    final age = ageOn(dateOfBirth, on);
    return [
      if (age == minAge) 'Aged 17: check written consent from a parent or guardian.',
      if (age > firstTimeMaxAge) "Over 60: check this year's medical check-up results or a doctor's letter.",
    ];
  }

  /// Donors whose latest counted donation in [records] (raw donationRecords
  /// data) still has them in their recovery period at [now]. Cancelled
  /// records are mistakes, not donations, and are ignored.
  static Set<String> recoveringDonorIds(Iterable<Map<String, dynamic>> records, DateTime now) {
    DateTime? asDate(Object? v) => v is Timestamp ? v.toDate() : v is DateTime ? v : null;
    final ids = <String>{};
    for (final r in records) {
      if (r['status'] == 'cancelled') continue;
      final userId = r['userId'] as String?;
      final donated = asDate(r['donationDate']);
      if (userId == null || donated == null) continue;
      final next = asDate(r['nextEligibleDate']) ??
          DonationRecordModel.calculateNextEligible(donated, (r['donationType'] as String?) ?? 'whole_blood');
      if (now.isBefore(next)) ids.add(userId);
    }
    return ids;
  }
}
