import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart' show Position;
import '../../../shared/location_helper.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import '../../../config/theme.dart';
import '../../../shared/cplus.dart';
import '../../../shared/directions.dart';
import '../../../shared/donor_notes.dart';
import '../../../shared/donor_standing_scope.dart';
import '../../../shared/eligibility_text.dart';
import '../../../shared/failure.dart';
import '../../../shared/quick_actions.dart';
import '../../../shared/reason_note.dart';
import '../../../shared/reminder_permission.dart';
import '../../../shared/share_links.dart';
import '../../../models/models.dart';

import '../../../repositories/repositories.dart';
import '../../../features/auth/bloc/auth_bloc.dart';
import '../../../features/auth/bloc/auth_state.dart';
import '../../../l10n/app_localizations.dart';
import 'package:blood_donation_user/shared/app_map.dart';

/// One blood donation event. Top to bottom in the order a donor decides: when and
/// where (hero card), book (the one main button), get there or tell friends
/// (quick actions), then the place on a small map and the details.
class EventDetailScreen extends StatefulWidget {
  final String eventId;
  const EventDetailScreen({super.key, required this.eventId});

  @override
  State<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends State<EventDetailScreen> {
  Position? _userPosition;

  @override
  void initState() {
    super.initState();
    _getUserLocation();
  }

  Future<void> _getUserLocation() async {
    final position = await getCurrentPositionOrNull();
    if (position != null && mounted) setState(() => _userPosition = position);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;
    final authState = context.read<AuthBloc>().state as AuthAuthenticated;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.eventDetails)),
      body: LiveData<EventModel?>(
        create: () => context.read<EventRepository>().eventStream(widget.eventId),
        watch: widget.eventId,
        builder: (context, event) {
          if (event == null) {
            return Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(l10n.eventNotFound, textAlign: TextAlign.center)));
          }
          final eventLatLng = LatLng(event.location.latitude, event.location.longitude);
          final distanceKm = kmBetween(_userPosition, event.location);
          final place = '${event.locationName}, ${event.address}';
          final sameDay = DateUtils.isSameDay(event.startTime, event.endTime);
          final time = sameDay
              ? '${DateFormat('h:mm a', locale).format(event.startTime)} – ${DateFormat('h:mm a', locale).format(event.endTime)}'
              : '${DateFormat('d MMM, h:mm a', locale).format(event.startTime)} – ${DateFormat('d MMM, h:mm a', locale).format(event.endTime)}';

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              HeroCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (event.maxCapacity != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: StatusChip(
                        label: event.isFull ? l10n.full : l10n.spotsLeft(event.spotsLeft!),
                        tone: event.isFull ? ChipTone.muted : ChipTone.ok,
                        onNight: true,
                      ),
                    ),
                  Text(event.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w500, height: 1.25, letterSpacing: -0.4, color: Colors.white)),
                  const SizedBox(height: 16),
                  Text(DateFormat('EEE, d MMM', locale).format(event.startTime),
                      style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w300, height: 1.05, letterSpacing: -1.2, color: Colors.white)),
                  const SizedBox(height: 6),
                  Text(time, style: const TextStyle(fontSize: 15, color: AppTheme.nightMuted)),
                  const SizedBox(height: 18),
                  const HeroDivider(),
                  const SizedBox(height: 14),
                  Row(children: [
                    const Icon(Icons.place_outlined, size: 18, color: AppTheme.nightMuted),
                    const SizedBox(width: 8),
                    Expanded(child: Text(event.locationName, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, color: Colors.white))),
                    if (distanceKm != null)
                      Text(kmText(distanceKm),
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white)),
                  ]),
                ]),
              ),
              const SizedBox(height: 16),
              _BookingSection(event: event, userId: authState.userId),
              if (event.isOpen) ...[const SizedBox(height: 16), const DonorNotes()],
              const SizedBox(height: 20),
              QuickActionRow(actions: [
                QuickAction(icon: Icons.navigation_outlined, label: 'Waze', onTap: () => openExternal(context, wazeUri(event.location, place), l10n.cannotOpenMaps)),
                QuickAction(icon: Icons.directions_outlined, label: 'Google Maps', onTap: () => openExternal(context, googleMapsUri(event.location, place), l10n.cannotOpenMaps)),
                QuickAction(
                  icon: Icons.share_outlined,
                  label: l10n.shareShort,
                  onTap: () => openExternal(
                    context,
                    whatsAppUri(l10n.shareEventText(
                      event.name,
                      DateFormat('EEE, d MMM yyyy, h:mm a', locale).format(event.startTime),
                      event.locationName,
                      googleMapsUri(event.location, place).toString(),
                      sharedLink('/events/${event.id}'),
                    )),
                    l10n.cannotOpenLink,
                  ),
                ),
                QuickAction(
                  icon: Icons.event_available_outlined,
                  label: l10n.calendarShort,
                  onTap: () => openExternal(
                    context,
                    googleCalendarUri(title: event.name, start: event.startTime, end: event.endTime, location: place, details: l10n.calendarEventDetails(event.organizer)),
                    l10n.cannotOpenLink,
                  ),
                ),
              ]),
              const SizedBox(height: 24),
              SectionHeader(l10n.whereLabel),
              CPlusCard(
                padding: EdgeInsets.zero,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  PlaceMapPreview(point: eventLatLng, onTap: () => openExternal(context, googleMapsUri(event.location, place), l10n.cannotOpenMaps)),
                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(event.locationName, style: Theme.of(context).textTheme.titleMedium),
                      if (event.address.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(event.address, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppTheme.muted)),
                      ],
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 24),
              SectionHeader(l10n.aboutEvent),
              CPlusCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Icon(Icons.apartment_rounded, size: 18, color: AppTheme.muted),
                    const SizedBox(width: 8),
                    Text(l10n.organizer, style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(width: 8),
                    Expanded(child: Text(event.organizer, textAlign: TextAlign.end, style: Theme.of(context).textTheme.titleSmall)),
                  ]),
                  if (event.description.trim().isNotEmpty) ...[
                    const SizedBox(height: 14),
                    const Divider(),
                    const SizedBox(height: 14),
                    Text(event.description, style: Theme.of(context).textTheme.bodyLarge),
                  ],
                ]),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The one main action: book; or what the donor can do once booked; or why
/// they cannot book.
class _BookingSection extends StatefulWidget {
  final EventModel event;
  final String userId;
  const _BookingSection({required this.event, required this.userId});

  @override
  State<_BookingSection> createState() => _BookingSectionState();
}

class _BookingSectionState extends State<_BookingSection> {
  /// Found out only on tapping Book: another booking too close to this one.
  Ineligibility? _foundOnTap;

  Future<void> _book() async {
    final event = widget.event;
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;
    final bookings = context.read<BookingRepository>();
    final appeals = context.read<AppealRepository>();
    // The newest answer: staff may have deferred the donor a minute ago.
    final standing = await DonorStandingScope.refresh(context);
    if (!mounted || standing == null || !standing.confirmed) return;
    final others = await bookings.otherBookedEventStarts(widget.userId, exceptEventId: event.id).timeout(actionTimeout);
    if (!mounted) return;
    final reason = standing.check(event.startTime, otherBookings: others);
    setState(() => _foundOnTap = reason?.kind == IneligibleKind.bookingTooClose ? reason : null);
    if (reason != null) return;

    final papers = DonorEligibility.papersFor(dateOfBirth: standing.user.dateOfBirth, on: event.startTime);
    if (!await confirmPapers(context, papers)) return;
    final pledges = await appeals.myPledgesStream(widget.userId).first.timeout(actionTimeout);
    if (!mounted) return;
    final pledged = DonorEligibility.tooClose(event.startTime, pledges.upcoming(DateTime.now()).map((p) => p.plannedDate));
    if (pledged != null &&
        !await askToGoOn(
          context,
          title: l10n.tooCloseTitle(DonorEligibility.bookingGapDays),
          message: l10n.bookingNearPledge(DateFormat('d MMM yyyy', locale).format(pledged)),
          goOn: l10n.continueAnyway,
        )) {
      return;
    }

    final result = await bookings
        .createBooking(BookingModel(
          id: '${widget.userId}_${event.id}', userId: widget.userId, eventId: event.id, status: 'booked', bookedAt: DateTime.now(),
        ))
        .timeout(actionTimeout);
    if (!mounted) return;
    if (result != BookingResult.booked) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(switch (result) {
          BookingResult.full => l10n.eventFullNow,
          BookingResult.notFound => l10n.eventNotFound,
          _ => l10n.eventClosedNow,
        }),
        backgroundColor: AppTheme.error,
      ));
      return;
    }
    showDone(context, l10n.bookingDone);
    await offerReminders(context, standing.user);
  }

  Future<void> _cancel(BookingModel booking) async {
    final l10n = AppLocalizations.of(context)!;
    final repo = context.read<BookingRepository>();
    final done = await confirmAction(
      context,
      title: l10n.cancelBooking,
      message: l10n.cancelBookingConfirm,
      confirmLabel: l10n.cancelBooking,
      action: () => repo.cancelBooking(booking.id, booking.eventId),
    );
    if (done && mounted) showDone(context, l10n.bookingCancelled);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final event = widget.event;
    return LiveData<BookingModel?>(
      create: () => context.read<BookingRepository>().eventBookingStream(widget.userId, event.id),
      watch: (widget.userId, event.id),
      loading: const SizedBox(height: 52, child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
      builder: (context, booking) {
        if (booking != null && booking.attended) {
          return Center(child: StatusChip(label: l10n.statusAttended, tone: ChipTone.ok));
        }
        if (!event.isOpen) {
          final cancelled = event.derivedStatus == 'cancelled';
          return Center(
            child: StatusChip(label: cancelled ? l10n.eventCancelled : l10n.statusEnded, tone: cancelled ? ChipTone.crimson : ChipTone.wait),
          );
        }
        if (booking != null) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            CPlusCard(
              padding: const EdgeInsets.fromLTRB(18, 14, 8, 14),
              child: Row(children: [
                const Icon(Icons.check_circle_rounded, color: AppTheme.ok),
                const SizedBox(width: 10),
                Expanded(child: Text(l10n.alreadyBooked, style: Theme.of(context).textTheme.titleSmall)),
                TextButton(onPressed: () => context.push('/profile/bookings'), child: Text(l10n.viewMyBookings)),
              ]),
            ),
            const SizedBox(height: 4),
            Wrap(alignment: WrapAlignment.spaceBetween, children: [
              TextButton.icon(
                onPressed: () => context.push('/profile/qr'),
                icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                label: Text(l10n.myQrCode),
              ),
              if (event.startTime.isAfter(DateTime.now()))
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: AppTheme.muted),
                  onPressed: () => _cancel(booking),
                  child: Text(l10n.cancelBooking),
                ),
            ]),
          ]);
        }

        final standing = DonorStandingScope.of(context);
        final reason = standing?.check(event.startTime);
        final Widget? note = standing == null
            ? null
            : reason != null && (standing.confirmed || standing.deactivated)
                ? ReasonNote.forReason(context, reason)
                : !standing.confirmed
                    ? ReasonNote(l10n.cannotConfirmBody, actionLabel: l10n.retry, onAction: () => DonorStandingScope.refresh(context))
                    : null;
        final full = event.isFull
            ? ReasonNote(l10n.fullOnlineNote, actionLabel: l10n.contactBloodBank, onAction: () => context.push('/profile/help'))
            : null;
        final shown = note ?? full ?? (_foundOnTap == null ? null : ReasonNote.forReason(context, _foundOnTap!));
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ActionButton(
            label: event.isFull ? l10n.full : l10n.book,
            onPressed: event.isFull || standing == null || note != null ? null : _book,
          ),
          if (shown != null) ...[const SizedBox(height: 12), shown],
        ]);
      },
    );
  }
}
