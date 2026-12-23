import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'donation_record_model.dart';
import 'eligibility.dart';

/// What the home screen tells a donor about their own giving.
class DonorStats {
  final int donationCount;
  final int totalVolumeMl;

  /// The day the donor may give blood again, or null when they already can (or
  /// never can again: see [deferredForGood]).
  final DateTime? nextEligibleDate;

  /// Whether [nextEligibleDate] comes from a deferral staff recorded on site
  /// rather than from the recovery after a donation.
  final bool deferred;

  /// Staff deferred the donor with no end date.
  final bool deferredForGood;

  /// The day of the latest counted donation, for the recovery ring.
  final DateTime? lastDonationDate;

  /// How far the donor is through their recovery (0..1), or null when the
  /// wait comes from a deferral or there is nothing to wait for.
  double? recoveryProgress(DateTime now) {
    final next = nextEligibleDate;
    final last = lastDonationDate;
    if (next == null || last == null || deferred) return null;
    final total = next.difference(DateTime(last.year, last.month, last.day)).inDays;
    if (total <= 0) return null;
    final done = DateTime(now.year, now.month, now.day).difference(DateTime(last.year, last.month, last.day)).inDays;
    return (done / total).clamp(0.0, 1.0);
  }

  /// Whole days left until [nextEligibleDate] (0 when none).
  int daysLeft(DateTime now) {
    final next = nextEligibleDate;
    if (next == null) return 0;
    final d = next.difference(DateTime(now.year, now.month, now.day)).inDays;
    return d < 0 ? 0 : d;
  }

  /// Length of the recovery in days, from the last donation to [nextEligibleDate].
  int recoveryDays() {
    final next = nextEligibleDate;
    final last = lastDonationDate;
    if (next == null || last == null) return 0;
    return next.difference(DateTime(last.year, last.month, last.day)).inDays;
  }

  const DonorStats({
    required this.donationCount, required this.totalVolumeMl, required this.nextEligibleDate,
    this.deferred = false, this.deferredForGood = false, this.lastDonationDate,
  });

  /// The day recovery ends after the latest counted donation, or the later
  /// [earliestDate] kept with the donor's IC. Null when there is neither.
  static DateTime? recoveryEnd(List<DonationRecordModel> records, {DateTime? earliestDate}) {
    DateTime? end;
    DonationRecordModel? latest;
    for (final r in records) {
      if (r.status != 'cancelled' && (latest == null || r.donationDate.isAfter(latest.donationDate))) latest = r;
    }
    if (latest != null) {
      end = latest.nextEligibleDate ?? DonationRecordModel.calculateNextEligible(latest.donationDate, latest.donationType);
    }
    if (earliestDate != null && (end == null || earliestDate.isAfter(end))) end = earliestDate;
    return end == null ? null : DateTime(end.year, end.month, end.day);
  }

  /// Cancelled records are mistakes, not donations, and are left out. The
  /// donor may give again once both their recovery and any [deferrals] end,
  /// and never before the [earliestDate] kept with their IC.
  factory DonorStats.from(List<DonationRecordModel> records, DateTime now, {Iterable<Deferral> deferrals = const [], DateTime? earliestDate}) {
    final counted = records.where((r) => r.status != 'cancelled').toList()
      ..sort((a, b) => b.donationDate.compareTo(a.donationDate));
    DateTime? next;
    final recovered = recoveryEnd(records);
    if (recovered != null && now.isBefore(recovered)) next = recovered;
    final deferral = Deferral.longest(deferrals, now);
    final forGood = deferral?.forGood ?? false;
    var deferred = forGood;
    if (deferral != null && !forGood) {
      final until = DateTime(deferral.until!.year, deferral.until!.month, deferral.until!.day);
      if (next == null || until.isAfter(next)) {
        next = until;
        deferred = true;
      }
    }
    // Kept with the IC: normally the same day as above, later only when it
    // comes from an account the donor deleted.
    final kept = recoveryEnd(const [], earliestDate: earliestDate);
    if (kept != null && now.isBefore(kept) && (next == null || kept.isAfter(next))) {
      next = kept;
      deferred = forGood;
    }
    return DonorStats(
      donationCount: counted.length,
      totalVolumeMl: counted.fold(0, (total, r) => total + r.volumeMl),
      nextEligibleDate: forGood ? null : next,
      deferred: deferred,
      deferredForGood: forGood,
      lastDonationDate: counted.isEmpty ? null : counted.first.donationDate,
    );
  }

  /// How long after giving blood the home screen shows how to look after oneself.
  static const aftercare = Duration(hours: 48);

  /// Whether the donor gave blood within the last [aftercare].
  static bool justDonated(List<DonationRecordModel> records, DateTime now) => records.any((r) =>
      r.status != 'cancelled' && !r.donationDate.isAfter(now) && now.difference(r.donationDate) < aftercare);

  /// Whether [current] is far enough (over 1 km) from the [stored] location to
  /// be worth a write; nearby events are sorted from the stored location.
  static bool shouldSaveLocation(GeoPoint? stored, GeoPoint current) {
    if (stored == null) return true;
    const earthRadiusKm = 6371.0;
    double rad(double deg) => deg * pi / 180;
    final dLat = rad(current.latitude - stored.latitude);
    final dLng = rad(current.longitude - stored.longitude);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(rad(stored.latitude)) * cos(rad(current.latitude)) * sin(dLng / 2) * sin(dLng / 2);
    return earthRadiusKm * 2 * atan2(sqrt(a), sqrt(1 - a)) > 1.0;
  }
}
