import 'package:cloud_firestore/cloud_firestore.dart';
import 'deferral_model.dart';
import 'donation_record_model.dart';

/// What keeps a person from giving blood, held against their IC or passport
/// (donorLimits/{identityId}) rather than their account: deleting the account
/// and registering again does not clear it. Holds no name.
class DonorLimit {
  final DateTime? earliestDate;
  final bool permanent;
  final bool deactivated;

  const DonorLimit({this.earliestDate, this.permanent = false, this.deactivated = false});

  factory DonorLimit.fromData(Map<String, dynamic>? data) => DonorLimit(
        earliestDate: (data?['earliestDate'] as Timestamp?)?.toDate(),
        permanent: data?['permanent'] == true,
        deactivated: data?['deactivated'] == true,
      );

  bool blocks(DateTime on) {
    if (permanent) return true;
    final from = earliestDate;
    return from != null && on.isBefore(DateTime(from.year, from.month, from.day));
  }

  static DateTime? _later(DateTime? a, DateTime? b) => a == null ? b : (b == null || a.isAfter(b) ? a : b);

  /// When a counted donation frees the donor again.
  static DateTime freedBy(DonationRecordModel r) =>
      r.nextEligibleDate ?? DonationRecordModel.calculateNextEligible(r.donationDate, r.donationType);

  /// What [donations] and [deferrals] of one account add up to; cancelled ones
  /// are mistakes and do not count.
  static DonorLimit from({
    Iterable<DonationRecordModel> donations = const [],
    Iterable<DeferralModel> deferrals = const [],
  }) {
    DateTime? earliest;
    for (final d in donations.where((d) => d.status != 'cancelled')) {
      earliest = _later(earliest, freedBy(d));
    }
    final active = deferrals.where((d) => d.status == 'active');
    for (final d in active) {
      earliest = _later(earliest, d.deferredUntil);
    }
    return DonorLimit(earliestDate: earliest, permanent: active.any((d) => d.permanent));
  }

  /// This limit after the account's entries changed from [before] to [after].
  ///
  /// Part of it may come from an account since deleted, whose entries cannot be
  /// seen here. So it is only eased where this account was what set it;
  /// otherwise the stricter of the two stays.
  DonorLimit updated({required DonorLimit before, required DonorLimit after}) {
    final ours = earliestDate == null || (before.earliestDate != null && earliestDate!.isAtSameMomentAs(before.earliestDate!));
    return DonorLimit(
      earliestDate: ours ? after.earliestDate : _later(earliestDate, after.earliestDate),
      permanent: after.permanent || (permanent && !before.permanent),
      deactivated: deactivated,
    );
  }
}
