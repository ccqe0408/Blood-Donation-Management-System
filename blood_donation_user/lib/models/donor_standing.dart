import 'appeal_model.dart';
import 'donation_record_model.dart';
import 'donor_limit.dart';
import 'donor_stats.dart';
import 'eligibility.dart';
import 'user_model.dart';

/// Everything that decides whether this donor may give blood, in one place,
/// so the home screen, the event list, booking and pledging always agree.
class DonorStanding {
  final UserModel user;
  final List<DonationRecordModel> records;
  final List<Deferral> deferrals;
  final DonorLimit limit;

  /// False when the deferrals or limits could not be read: the donor must not
  /// be told they can donate, only that it cannot be confirmed right now.
  final bool confirmed;

  const DonorStanding({
    required this.user,
    this.records = const [],
    this.deferrals = const [],
    this.limit = DonorLimit.none,
    this.confirmed = true,
  });

  bool get deactivated => user.isDeactivated || limit.deactivated;

  /// The deferrals on this account, and one kept from an earlier account.
  List<Deferral> get allDeferrals => [...deferrals, if (limit.permanent) const Deferral(null)];

  bool get hasDonated => records.any((r) => r.status != 'cancelled');

  DonorStats stats(DateTime now) =>
      DonorStats.from(records, now, deferrals: allDeferrals, earliestDate: limit.earliestDate);

  /// The first day the donor may give again after recovery and deferrals, or
  /// null when nothing holds them back (or they are deferred for good).
  DateTime? earliestDay(DateTime now) => stats(now).nextEligibleDate;

  /// Why the donor cannot give blood on [on], or null when they can.
  Ineligibility? check(DateTime on, {Iterable<DateTime> otherBookings = const []}) {
    if (deactivated) return const Ineligibility(IneligibleKind.deactivated);
    return DonorEligibility.check(
      bloodType: user.bloodType,
      dateOfBirth: user.dateOfBirth,
      weightKg: user.weightKg,
      hasDonatedBefore: hasDonated,
      nextEligibleDate: DonorStats.recoveryEnd(records, earliestDate: limit.earliestDate),
      on: on,
      otherBookings: otherBookings,
      deferrals: allDeferrals,
    );
  }

  /// The day the donor is held back until, when [day] is too early for them.
  /// Null when that day is free; [deferredForGood] days have no such date.
  DateTime? blockedUntil(DateTime day) {
    final from = earliestDay(DateTime(day.year, day.month, day.day));
    return from != null && DateTime(day.year, day.month, day.day).isBefore(from) ? from : null;
  }

  bool get deferredForGood => allDeferrals.any((d) => d.forGood);

  /// Whether the donor could answer [appeal]: a blood type it can use, and a
  /// day before its deadline on which they may give.
  bool canHelp(AppealModel appeal, DateTime now) {
    if (!appeal.isOpen(now) || !appeal.compatibleBloodTypes.contains(user.bloodType)) return false;
    final days = appeal.pledgeDays(now: now, nextEligibleDate: earliestDay(now));
    return days != null && check(days.first) == null;
  }
}
