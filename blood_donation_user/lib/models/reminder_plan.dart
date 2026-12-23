import 'appeal_model.dart';
import 'donor_stats.dart';
import 'event_model.dart';
import 'upcoming_booking.dart';

enum ReminderKind {
  /// The evening before a booked event.
  nightBefore,

  /// Shortly before a booked event starts.
  startingSoon,

  /// The morning the donor may give blood again.
  eligibleAgain,

  /// The evening before the day the donor pledged to give for an appeal.
  pledgeNightBefore,

  /// The morning of the day the donor pledged to give for an appeal.
  pledgeDay,
}

/// An open appeal the donor pledged to give for on [plannedDate].
class PledgedAppeal {
  final AppealModel appeal;
  final DateTime plannedDate;
  const PledgedAppeal(this.appeal, this.plannedDate);
}

/// A notification the phone shows on its own at [at], with no server: push
/// needs Cloud Functions, which the project does not deploy.
class PlannedReminder {
  /// Stable within one plan, so the next plan replaces it.
  final int id;
  final ReminderKind kind;
  final DateTime at;

  /// The booked event, for the booking reminders.
  final EventModel? event;

  /// The appeal, for the pledge reminders.
  final AppealModel? appeal;

  const PlannedReminder(this.id, this.kind, this.at, [this.event, this.appeal]);

  /// Where a tap on the notification opens the app.
  String get route => event != null
      ? '/events/${event!.id}'
      : appeal != null ? '/emergency/${appeal!.id}' : '/events';
}

/// A reminder ready to show: its plan entry with the words in the donor's
/// language.
class ReminderNotice {
  final PlannedReminder reminder;
  final String title;
  final String body;
  const ReminderNotice(this.reminder, this.title, this.body);

  /// Stored with the notification: where a tap opens the app, and when it is
  /// due, so a later plan can tell a reminder just due from one dropped.
  String get payload => '${reminder.route}|${reminder.at.millisecondsSinceEpoch}';

  static String? routeOf(String? payload) {
    if (payload == null || payload.isEmpty) return null;
    final bar = payload.lastIndexOf('|');
    return bar < 0 ? payload : payload.substring(0, bar);
  }

  static DateTime? dueOf(String? payload) {
    final bar = payload?.lastIndexOf('|') ?? -1;
    final ms = bar < 0 ? null : int.tryParse(payload!.substring(bar + 1));
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }
}

/// A notification the phone already holds, waiting to be shown.
class HeldReminder {
  final int id;
  final String? title;
  final String? body;
  final String? payload;
  const HeldReminder(this.id, this.title, this.body, this.payload);
}

/// What to change so the phone holds a new plan.
class ReminderChanges {
  final List<int> cancel;
  final List<ReminderNotice> schedule;
  const ReminderChanges(this.cancel, this.schedule);

  /// Android may show a reminder up to an hour after it is due; one held that
  /// long past its time has been missed.
  static const dueGrace = Duration(hours: 1);

  /// Reminders already held unchanged are left alone. One that has dropped out
  /// of the plan is cancelled - unless it dropped out only because its time
  /// has come and Android has not shown it yet: opening the app, or pulling
  /// down the notifications, just after it was due must not lose it.
  static ReminderChanges between(List<HeldReminder> held, List<ReminderNotice> wanted, DateTime now) {
    final byId = {for (final w in wanted) w.reminder.id: w};
    final cancel = <int>[];
    final unchanged = <int>{};
    for (final h in held) {
      if (h.id < ReminderPlan.firstId || h.id >= ReminderPlan.firstId + ReminderPlan.maxReminders) continue;
      final w = byId[h.id];
      if (w != null) {
        if (w.title == h.title && w.body == h.body && w.payload == h.payload) unchanged.add(h.id);
        continue;
      }
      final due = ReminderNotice.dueOf(h.payload);
      final justDue = due != null && !due.isAfter(now) && now.difference(due) < dueGrace;
      if (!justDue) cancel.add(h.id);
    }
    return ReminderChanges(cancel, wanted.where((w) => !unchanged.contains(w.reminder.id)).toList());
  }
}

/// Which reminders the phone should hold for the donor right now.
class ReminderPlan {
  /// Notification ids [firstId] onwards are reminders; anything else is a push
  /// message shown while the app was open.
  static const firstId = 1000;

  /// At most this many booked events get reminders, keeping well inside the
  /// number of alarms a phone lets one app hold.
  static const maxBookings = 3;
  static const maxPledges = 3;
  static const _eligibleId = firstId + maxBookings * 2;
  static const _firstPledgeId = _eligibleId + 1;
  static const _firstPledgeNightId = _firstPledgeId + maxPledges;
  static const maxReminders = maxBookings * 2 + 1 + maxPledges * 2;

  static const nightBeforeHour = 20;
  static const startingSoonLead = Duration(hours: 2);
  static const eligibleHour = 9;

  /// The night before (at 8 pm) and two hours before each of the soonest
  /// [bookings]; 8 pm the night before and 9 am on each of the soonest
  /// [pledges]' days; and 9 am on the
  /// day [stats] says the donor may give again - unless they are already
  /// booked, or pledged, from that day. Times already past are left out.
  static List<PlannedReminder> build({
    required List<UpcomingBooking> bookings,
    required DonorStats stats,
    required DateTime now,
    List<PledgedAppeal> pledges = const [],
  }) {
    final plan = <PlannedReminder>[];
    var id = firstId;
    for (final b in bookings.take(maxBookings)) {
      final start = b.event.startTime;
      final nightBefore = DateTime(start.year, start.month, start.day - 1, nightBeforeHour);
      final soon = start.subtract(startingSoonLead);
      if (nightBefore.isAfter(now)) plan.add(PlannedReminder(id, ReminderKind.nightBefore, nightBefore, b.event));
      if (soon.isAfter(now)) plan.add(PlannedReminder(id + 1, ReminderKind.startingSoon, soon, b.event));
      id += 2;
    }
    final next = stats.nextEligibleDate;
    if (next != null && !stats.deferredForGood) {
      final at = DateTime(next.year, next.month, next.day, eligibleHour);
      final day = DateTime(next.year, next.month, next.day);
      final alreadyPlanned = bookings.any((b) => !b.event.startTime.isBefore(day)) ||
          pledges.any((p) => !p.plannedDate.isBefore(day));
      if (at.isAfter(now) && !alreadyPlanned) plan.add(PlannedReminder(_eligibleId, ReminderKind.eligibleAgain, at));
    }
    final soonest = [...pledges]..sort((a, b) => a.plannedDate.compareTo(b.plannedDate));
    for (final (i, p) in soonest.take(maxPledges).indexed) {
      final d = p.plannedDate;
      final night = DateTime(d.year, d.month, d.day - 1, nightBeforeHour);
      if (night.isAfter(now)) plan.add(PlannedReminder(_firstPledgeNightId + i, ReminderKind.pledgeNightBefore, night, null, p.appeal));
      final at = DateTime(d.year, d.month, d.day, eligibleHour);
      if (at.isAfter(now)) plan.add(PlannedReminder(_firstPledgeId + i, ReminderKind.pledgeDay, at, null, p.appeal));
    }
    return plan;
  }
}
