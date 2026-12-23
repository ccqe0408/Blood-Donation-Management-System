import 'reminder_plan.dart';

/// The donor's pledges as My Bookings and the home screen list them.
extension DonorPledges on List<PledgedAppeal> {
  /// Still to come: the appeal is open and the day has not passed. Soonest first.
  List<PledgedAppeal> upcoming(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    return where((p) => p.appeal.isOpen(now) && !p.plannedDate.isBefore(today)).toList()
      ..sort((a, b) => a.plannedDate.compareTo(b.plannedDate));
  }

  /// Everything else, most recent first.
  List<PledgedAppeal> past(DateTime now) {
    final coming = upcoming(now).toSet();
    return where((p) => !coming.contains(p)).toList()
      ..sort((a, b) => b.plannedDate.compareTo(a.plannedDate));
  }
}
