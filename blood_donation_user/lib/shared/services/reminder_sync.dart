import 'dart:async';
import 'dart:ui';

import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';
import '../../models/models.dart';
import '../../repositories/deferral_repository.dart';
import '../../repositories/repositories.dart';
import 'notification_service.dart';

/// Keeps the reminders the phone holds in step with the signed-in donor's
/// bookings and donations, so they fire even while the app is closed.
class ReminderSync {
  ReminderSync({
    required ReminderScheduler scheduler,
    required BookingRepository bookings,
    required EventRepository events,
    required DonationRepository donations,
    required DeferralRepository deferrals,
    required AppealRepository appeals,
  })  : _scheduler = scheduler, _bookingRepo = bookings, _eventRepo = events,
        _donationRepo = donations, _deferralRepo = deferrals, _appealRepo = appeals;

  final ReminderScheduler _scheduler;
  final BookingRepository _bookingRepo;
  final EventRepository _eventRepo;
  final DonationRepository _donationRepo;
  final DeferralRepository _deferralRepo;
  final AppealRepository _appealRepo;

  String? _userId;
  String _language = 'en';
  StreamSubscription<List<BookingModel>>? _bookingSub;
  StreamSubscription<List<DonationRecordModel>>? _donationSub;
  StreamSubscription<List<AppealModel>>? _appealSub;
  List<BookingModel>? _bookings;
  List<DonationRecordModel>? _donations;
  List<AppealModel>? _appeals;

  /// Rebuilding one plan at a time keeps a slow one from overwriting a newer.
  Future<void> _work = Future.value();

  /// Follows [userId] (null when signed out), writing the reminders in
  /// [language]. With [enabled] false, or signed out, the phone holds none.
  void update({required String? userId, String language = 'en', bool enabled = true}) {
    final follow = enabled ? userId : null;
    if (follow == _userId) {
      if (language != _language) {
        _language = language;
        refresh();
      }
      return;
    }
    _userId = follow;
    _language = language;
    _stopListening();
    if (follow == null) {
      _work = _work.then((_) => _scheduler.cancelReminders()).catchError((_) {});
      return;
    }
    _bookingSub = _bookingRepo.userBookingsStream(follow).listen((b) {
      _bookings = b;
      refresh();
    }, onError: (_) {});
    _donationSub = _donationRepo.userDonationsStream(follow).listen((d) {
      _donations = d;
      refresh();
    }, onError: (_) {});
    // Pledging moves the appeal's count, so a new pledge arrives here too.
    _appealSub = _appealRepo.openAppealsStream().listen((a) {
      _appeals = a;
      refresh();
    }, onError: (_) {
      _appeals = const [];
      refresh();
    });
  }

  /// Plans again: an event's time may have moved, or a deferral been recorded.
  Future<void> refresh() => _work = _work.then((_) => _plan()).catchError((_) {});

  Future<void> _plan() async {
    final userId = _userId;
    final bookings = _bookings;
    final donations = _donations;
    final appeals = _appeals;
    if (userId == null || bookings == null || donations == null || appeals == null) return;
    final booked = bookings.where((b) => b.status == 'booked').toList();
    final eventsById = booked.isEmpty ? <String, EventModel?>{} : await _eventRepo.getEvents(booked.map((b) => b.eventId));
    final deferrals = await _deferralRepo.activeDeferrals(userId).catchError((_) => <Deferral>[]);
    final now = DateTime.now();
    final open = appeals.where((a) => a.isOpen(now)).toList();
    final days = await Future.wait(open.map((a) => _appealRepo.pledgedDate(a.id, userId).catchError((_) => null)));
    if (userId != _userId) return;
    final plan = ReminderPlan.build(
      bookings: UpcomingBooking.all(booked, eventsById, now),
      stats: DonorStats.from(donations, now, deferrals: deferrals),
      now: now,
      pledges: [for (var i = 0; i < open.length; i++) if (days[i] != null) PledgedAppeal(open[i], days[i]!)],
    );
    final l10n = lookupAppLocalizations(Locale(_language == 'ms' ? 'ms' : 'en'));
    await _scheduler.scheduleReminders(plan.map((r) => notice(r, l10n)).toList());
  }

  void _stopListening() {
    _bookingSub?.cancel();
    _donationSub?.cancel();
    _appealSub?.cancel();
    _bookingSub = null;
    _donationSub = null;
    _appealSub = null;
    _bookings = null;
    _donations = null;
    _appeals = null;
  }

  void dispose() => _stopListening();

  static ReminderNotice notice(PlannedReminder r, AppLocalizations l10n) {
    final event = r.event;
    final appeal = r.appeal;
    final time = event == null ? '' : DateFormat('h:mm a').format(event.startTime);
    return switch (r.kind) {
      ReminderKind.nightBefore =>
        ReminderNotice(r, l10n.reminderNightBeforeTitle, l10n.reminderNightBeforeBody(time, event!.locationName)),
      ReminderKind.startingSoon =>
        ReminderNotice(r, l10n.reminderStartingSoonTitle(time), l10n.reminderStartingSoonBody(event!.name, event.locationName)),
      ReminderKind.eligibleAgain =>
        ReminderNotice(r, l10n.reminderEligibleTitle, l10n.reminderEligibleBody),
      ReminderKind.pledgeNightBefore =>
        ReminderNotice(r, l10n.reminderPledgeNightTitle(appeal!.bloodType), l10n.reminderPledgeNightBody(appeal.hospital)),
      ReminderKind.pledgeDay =>
        ReminderNotice(r, l10n.reminderPledgeTitle(appeal!.bloodType), l10n.reminderPledgeBody(appeal.hospital)),
    };
  }
}
