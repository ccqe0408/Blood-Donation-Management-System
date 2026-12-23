enum IneligibleKind { deactivated, noBloodType, tooYoung, tooOld, tooOldFirstTime, underweight, deferred, deferredForGood, recovering, bookingTooClose }

/// Papers PDN asks some donors to bring on the day; staff check them at the
/// registration desk.
enum DonorPaper {
  /// Donors aged 17 need written consent from a parent or guardian.
  parentalConsent,

  /// Regular donors over 60 need a yearly medical check-up or a doctor's
  /// letter saying they are fit to donate.
  medicalClearance,
}

/// Why a donor cannot give blood on a given day; the screens turn it into text
/// in the donor's language.
class Ineligibility {
  final IneligibleKind kind;

  /// For [IneligibleKind.recovering] and [IneligibleKind.deferred]: the first
  /// day the donor may give again.
  /// For [IneligibleKind.bookingTooClose]: the day of the other booking.
  final DateTime? until;
  const Ineligibility(this.kind, [this.until]);
}

/// A deferral staff recorded on site (low haemoglobin, blood pressure, ...):
/// the donor may not give blood until [until], or ever again when it is null.
class Deferral {
  final DateTime? until;

  /// Null for a limit kept from an account the donor deleted: there is no
  /// entry to open.
  final String? id;

  /// A reason code, e.g. 'low_haemoglobin'.
  final String reason;

  /// The day the donor was turned away.
  final DateTime? at;
  const Deferral(this.until, {this.id, this.reason = 'other', this.at});

  bool get forGood => until == null;

  /// Whether it still applies on [on]; the day it ends is free.
  bool blocks(DateTime on) => until == null || on.isBefore(DateTime(until!.year, until!.month, until!.day));

  /// The deferral keeping the donor out longest on [on], or null.
  static Deferral? longest(Iterable<Deferral> deferrals, DateTime on) {
    Deferral? worst;
    for (final d in deferrals.where((d) => d.blocks(on))) {
      if (d.forGood) return d;
      if (worst == null || d.until!.isAfter(worst.until!)) worst = d;
    }
    return worst;
  }
}

/// Who may give blood on a given day, following Pusat Darah Negara: a known
/// blood type, aged 17 to 70 (first-time donors only up to 60), at least 45 kg,
/// not deferred on site, and past the recovery period of their last donation.
class DonorEligibility {
  static const minAge = 17;
  static const maxAge = 70;

  /// The oldest a donor may give blood for the first time.
  static const firstTimeMaxAge = 60;

  static const minWeightKg = 45;

  /// Days between two whole blood donations; a booking does not say which kind
  /// the donor will give, so two bookings must be at least this far apart.
  static const bookingGapDays = 90;

  /// The soonest of [days] closer than [bookingGapDays] to [day], or null.
  static DateTime? tooClose(DateTime day, Iterable<DateTime> days) {
    final on = DateTime(day.year, day.month, day.day);
    final close = [
      for (final d in days)
        if (DateTime(d.year, d.month, d.day).difference(on).inDays.abs() < bookingGapDays) DateTime(d.year, d.month, d.day),
    ]..sort();
    return close.isEmpty ? null : close.first;
  }

  static int ageOn(DateTime dateOfBirth, DateTime day) {
    var age = day.year - dateOfBirth.year;
    if (day.month < dateOfBirth.month || (day.month == dateOfBirth.month && day.day < dateOfBirth.day)) age--;
    return age;
  }

  /// Why the donor cannot donate on [on], or null when they can. A missing
  /// date of birth or weight is not held against accounts made before they were
  /// asked for. [hasDonatedBefore] is whether the donor has a donation on record:
  /// only they may give past [firstTimeMaxAge]. [otherBookings] are the days of the donor's other events still booked: a
  /// donation at one would leave them still recovering at the other.
  static Ineligibility? check({
    required String bloodType,
    required DateTime? dateOfBirth,
    required DateTime? nextEligibleDate,
    required DateTime on,
    int? weightKg,
    bool hasDonatedBefore = false,
    Iterable<DateTime> otherBookings = const [],
    Iterable<Deferral> deferrals = const [],
  }) {
    if (bloodType.isEmpty) return const Ineligibility(IneligibleKind.noBloodType);
    if (dateOfBirth != null) {
      final age = ageOn(dateOfBirth, on);
      if (age < minAge) return const Ineligibility(IneligibleKind.tooYoung);
      if (age > maxAge) return const Ineligibility(IneligibleKind.tooOld);
      if (age > firstTimeMaxAge && !hasDonatedBefore) return const Ineligibility(IneligibleKind.tooOldFirstTime);
    }
    if (weightKg != null && weightKg < minWeightKg) return const Ineligibility(IneligibleKind.underweight);
    final deferral = Deferral.longest(deferrals, on);
    if (deferral != null) {
      if (deferral.forGood) return const Ineligibility(IneligibleKind.deferredForGood);
      final until = DateTime(deferral.until!.year, deferral.until!.month, deferral.until!.day);
      // When recovery ends later than the deferral, that is the day to give.
      if (nextEligibleDate == null || !nextEligibleDate.isAfter(until)) {
        return Ineligibility(IneligibleKind.deferred, until);
      }
    }
    if (nextEligibleDate != null) {
      final from = DateTime(nextEligibleDate.year, nextEligibleDate.month, nextEligibleDate.day);
      if (on.isBefore(from)) return Ineligibility(IneligibleKind.recovering, from);
    }
    final close = tooClose(on, otherBookings);
    return close == null ? null : Ineligibility(IneligibleKind.bookingTooClose, close);
  }

  /// The papers the donor must bring to give blood on [on].
  static List<DonorPaper> papersFor({required DateTime? dateOfBirth, required DateTime on}) {
    if (dateOfBirth == null) return const [];
    final age = ageOn(dateOfBirth, on);
    return [
      if (age == minAge) DonorPaper.parentalConsent,
      if (age > firstTimeMaxAge) DonorPaper.medicalClearance,
    ];
  }
}
