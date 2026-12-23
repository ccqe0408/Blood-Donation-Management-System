import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../../features/auth/bloc/auth_bloc.dart';
import '../../../features/auth/bloc/auth_state.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/cplus.dart';
import '../../../shared/donor_plans.dart';
import '../../../shared/failure.dart';
import '../../events/widgets/event_card.dart';

/// Every day the donor means, or meant, to give blood: event bookings and the
/// days pledged to appeals, together in date order.
class MyBookingsScreen extends StatelessWidget {
  const MyBookingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final userId = (context.read<AuthBloc>().state as AuthAuthenticated).userId;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.myBookings),
          bottom: TabBar(tabs: [Tab(text: l10n.upcoming), Tab(text: l10n.past)]),
        ),
        body: LiveData<DonorPlans>(
          create: () => donorPlansStream(
            userId: userId,
            bookings: context.read<BookingRepository>(),
            events: context.read<EventRepository>(),
            appeals: context.read<AppealRepository>(),
          ),
          watch: userId,
          builder: (context, plans) {
            final now = DateTime.now();
            final upcoming = <(DateTime, Widget)>[];
            final past = <(DateTime, Widget)>[];
            for (final b in plans.bookings) {
              final event = plans.events[b.eventId];
              final status = bookingStatus(b, event, now);
              (status == BookingStatus.booked ? upcoming : past)
                  .add((event?.startTime ?? b.bookedAt, _BookingCard(booking: b, event: event, status: status)));
            }
            for (final p in plans.pledges.upcoming(now)) {
              upcoming.add((p.plannedDate, _PledgeRow(pledge: p, coming: true)));
            }
            for (final p in plans.pledges.past(now)) {
              past.add((p.plannedDate, _PledgeRow(pledge: p, coming: false)));
            }
            // Upcoming reads like a diary, soonest first; past, most recent first.
            upcoming.sort((a, b) => a.$1.compareTo(b.$1));
            past.sort((a, b) => b.$1.compareTo(a.$1));
            Widget list(List<(DateTime, Widget)> rows, String empty) => _PlanList(
                  rows: [for (final r in rows) r.$2],
                  emptyMessage: empty,
                  note: plans.pledgesFailed ? l10n.pledgesNotLoaded : null,
                );
            return TabBarView(children: [list(upcoming, l10n.noUpcomingBookings), list(past, l10n.noPastBookings)]);
          },
        ),
      ),
    );
  }
}

class _PlanList extends StatelessWidget {
  final List<Widget> rows;
  final String emptyMessage;
  final String? note;
  const _PlanList({required this.rows, required this.emptyMessage, this.note});

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.bookmark_border, size: 64, color: AppTheme.muted),
          const SizedBox(height: 16),
          Text(emptyMessage, style: Theme.of(context).textTheme.bodyLarge),
          if (note != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(note!, style: const TextStyle(color: AppTheme.error))),
        ]),
      );
    }
    return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), children: [
      if (note != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(note!, style: const TextStyle(color: AppTheme.error))),
      ...rows,
    ]);
  }
}

enum BookingStatus { booked, attended, ended, cancelled, eventCancelled }

/// What became of a booking, from the booking and its event as they are now.
BookingStatus bookingStatus(BookingModel booking, EventModel? event, DateTime now) {
  if (booking.attended) return BookingStatus.attended;
  if (booking.status == 'cancelled') return BookingStatus.cancelled;
  if (event == null || event.status == 'cancelled') return BookingStatus.eventCancelled;
  return event.endTime.isAfter(now) ? BookingStatus.booked : BookingStatus.ended;
}

/// The look both kinds of row share: the date, what and where, and a status.
class _PlanCard extends StatelessWidget {
  final DateTime date;
  final String title;
  final String? time;
  final String? place;
  final StatusChip chip;
  final bool faded;
  final Widget? action;
  final VoidCallback? onTap;
  const _PlanCard({required this.date, required this.title, this.time, this.place, required this.chip, required this.faded, this.action, this.onTap});

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    return CPlusCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 16, 12, 12),
      onTap: onTap,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Opacity(opacity: faded ? 0.45 : 1, child: DateBlock(date: date, locale: locale)),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium),
            if (time != null) ...[
              const SizedBox(height: 4),
              Text(time!, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodyMedium),
            ],
            if (place != null) ...[
              const SizedBox(height: 2),
              Text(place!, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppTheme.muted)),
            ],
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [chip, if (action != null) action!],
            ),
          ]),
        ),
        if (onTap != null)
          const Padding(
            padding: EdgeInsets.only(top: 2, left: 4),
            child: Icon(Icons.chevron_right_rounded, color: AppTheme.muted, size: 22),
          ),
      ]),
    );
  }
}

class _BookingCard extends StatelessWidget {
  final BookingModel booking;
  final EventModel? event;
  final BookingStatus status;
  const _BookingCard({required this.booking, required this.event, required this.status});

  Future<void> _cancel(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final repo = context.read<BookingRepository>();
    final messenger = ScaffoldMessenger.of(context);
    final done = await confirmAction(
      context,
      title: l10n.cancelBooking,
      message: l10n.cancelBookingConfirm,
      confirmLabel: l10n.cancelBooking,
      action: () => repo.cancelBooking(booking.id, booking.eventId),
    );
    // This row has moved to Past by now, so its own context is gone.
    if (done) messenger.showSnackBar(SnackBar(content: Text(l10n.bookingCancelled), backgroundColor: AppTheme.ok));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;
    final e = event;
    final (label, tone) = switch (status) {
      BookingStatus.booked => (l10n.booked, ChipTone.ok),
      BookingStatus.attended => (l10n.statusAttended, ChipTone.ok),
      BookingStatus.ended => (l10n.statusEnded, ChipTone.muted),
      BookingStatus.cancelled => (l10n.cancelled, ChipTone.muted),
      BookingStatus.eventCancelled => (l10n.eventCancelled, ChipTone.crimson),
    };
    return _PlanCard(
      date: e?.startTime ?? booking.bookedAt,
      title: e?.name ?? l10n.eventNotFound,
      time: e == null
          ? null
          : '${DateFormat('EEE', locale).format(e.startTime)} · '
              '${DateFormat('h:mm a', locale).format(e.startTime)} – ${DateFormat('h:mm a', locale).format(e.endTime)}',
      place: e?.locationName,
      chip: StatusChip(label: label, tone: tone),
      faded: status != BookingStatus.booked && status != BookingStatus.attended,
      onTap: e == null ? null : () => context.push('/events/${booking.eventId}'),
      action: status == BookingStatus.booked && e!.startTime.isAfter(DateTime.now())
          ? TextButton(
              style: TextButton.styleFrom(foregroundColor: AppTheme.muted, padding: const EdgeInsets.symmetric(horizontal: 8)),
              onPressed: () => _cancel(context),
              child: Text(l10n.cancelBooking),
            )
          : null,
    );
  }
}

/// A pledge. Its page is where the day is changed or the pledge withdrawn.
class _PledgeRow extends StatelessWidget {
  final PledgedAppeal pledge;
  final bool coming;
  const _PledgeRow({required this.pledge, required this.coming});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;
    final appeal = pledge.appeal;
    final (label, tone) = switch (appeal.displayStatus(DateTime.now())) {
      'fulfilled' => (l10n.appealStatusFulfilled, ChipTone.ok),
      'closed' => (l10n.appealStatusClosed, ChipTone.muted),
      'expired' => (l10n.appealStatusExpired, ChipTone.muted),
      _ => coming ? (l10n.statusPledged, ChipTone.ok) : (l10n.pledgeDayPassed, ChipTone.muted),
    };
    void open() => context.push('/emergency/${appeal.id}');
    return _PlanCard(
      date: pledge.plannedDate,
      title: l10n.pledgeFor(displayBloodType(appeal.bloodType)),
      time: DateFormat('EEEE', locale).format(pledge.plannedDate),
      place: appeal.hospital,
      chip: StatusChip(label: label, tone: tone),
      faded: !coming,
      onTap: open,
      action: coming
          ? TextButton(
              style: TextButton.styleFrom(foregroundColor: AppTheme.muted, padding: const EdgeInsets.symmetric(horizontal: 8)),
              onPressed: open,
              child: Text(l10n.changeDate),
            )
          : null,
    );
  }
}
