import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../config/formats.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../../shared/cplus.dart';
import '../../../shared/offline.dart';
import '../../../shared/rebuild_at.dart';
import '../../../shared/stream_view.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/bloc/auth_state.dart';
import '../widgets/event_donor_card.dart';
import '../widgets/not_today_card.dart';
import '../widgets/on_site_card.dart';
import '../widgets/scan_donor_page.dart';

/// Where staff stay all day: which event this is, how it is going, who is
/// waiting, and a big button to scan the next donor who arrives, until it ends.
class AdminEventDetailScreen extends StatelessWidget {
  final String eventId;
  const AdminEventDetailScreen({super.key, required this.eventId});

  @override
  Widget build(BuildContext context) {
    return StreamView<EventModel?>(
      stream: () => context.read<EventRepository>().eventStream(eventId),
      placeholder: (child) => Scaffold(appBar: AppBar(title: const Text('Event')), body: child),
      builder: (context, event) {
        if (event == null) {
          return Scaffold(appBar: AppBar(title: const Text('Event')), body: const Center(child: Text('This event no longer exists.')));
        }
        return RebuildAt(times: [event.startTime, event.endTime], builder: (context) => _page(context, event));
      },
    );
  }

  Widget _page(BuildContext context, EventModel event) {
    final status = event.derivedStatus;
    final cancelled = status == 'cancelled';
    final scanning = event.takesDonors(DateTime.now());
    final open = scanning || status == 'completed';
    final auth = context.watch<AuthBloc>().state;
    final staff = auth is AuthAuthenticated && auth.isStaff;
    final offline = OfflineScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Event')),
      bottomNavigationBar: !scanning
          ? null
          : Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SizedBox(height: 60, child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.crimson,
                    textStyle: const TextStyle(fontFamily: AppTheme.fontFamily, fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                  onPressed: offline ? null : () => context.push('/events/$eventId/scan'),
                  icon: const Icon(Icons.qr_code_scanner, size: 26),
                  label: const Text('Scan donor'),
                )),
                if (offline) const PaperNotice(),
              ]),
            ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
        _EventHero(event),
        const SizedBox(height: 20),
        if (open)
          OnSiteCard(event: event)
        else ...[
          if (!cancelled) ...[NotTodayCard(event: event), const SizedBox(height: 12)],
          CPlusCard(padding: const EdgeInsets.symmetric(vertical: 4), child: ListTile(
            leading: const Icon(Icons.groups_outlined),
            title: Text('Booked donors (${event.currentBookings})'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/events/$eventId/donors/booked'),
          )),
        ],
        if (open) ...[
          const SizedBox(height: 16),
          if (status == 'completed')
            OutlinedButton.icon(
              onPressed: () => context.push('/events/$eventId/record'),
              icon: const Icon(Icons.edit_note),
              label: const Text('Add a late or paper record'),
            ),
          // Staff see only the records they entered, on the Today tab.
          if (!staff)
            TextButton.icon(
              onPressed: () => context.push('/events/$eventId/history'),
              icon: const Icon(Icons.history, size: 18),
              label: const Text('Donations recorded at this event'),
            ),
        ],
      ]),
    );
  }
}

/// Place and time in large type: with two events on one day, staff see at a
/// glance which one they are at.
class _EventHero extends StatelessWidget {
  final EventModel event;
  const _EventHero(this.event);

  @override
  Widget build(BuildContext context) {
    const muted = TextStyle(fontSize: 14, color: AppTheme.nightMuted, height: 1.35);
    const large = TextStyle(fontSize: 24, fontWeight: FontWeight.w500, height: 1.2, letterSpacing: -0.5, color: Colors.white);
    final (String label, ChipTone tone) = switch (event.derivedStatus) {
      'ongoing' => ('Ongoing', ChipTone.ok),
      'completed' => ('Completed', ChipTone.muted),
      'cancelled' => ('Cancelled', ChipTone.crimson),
      _ => ('Upcoming', ChipTone.info),
    };
    final capacity = event.maxCapacity;
    return HeroCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(event.name, style: const TextStyle(fontSize: 15, color: AppTheme.nightMuted, height: 1.35))),
          const SizedBox(width: 8),
          StatusChip(label: label, tone: tone, onNight: true),
        ]),
        const SizedBox(height: 10),
        Text(event.locationName, style: large),
        const SizedBox(height: 4),
        Text('${AppFormats.time.format(event.startTime)} – ${AppFormats.time.format(event.endTime)}', style: large),
        const SizedBox(height: 6),
        Text(AppFormats.weekdayDate.format(event.startTime), style: muted),
        const SizedBox(height: 14),
        const HeroDivider(),
        const SizedBox(height: 12),
        if (event.address.isNotEmpty) Text(event.address, style: muted),
        if (event.organizer.isNotEmpty) Text(event.organizer, style: muted),
        Text(capacity == null ? '${event.currentBookings} booked' : '${event.currentBookings} of $capacity booked', style: muted),
      ]),
    );
  }
}

/// Scanning at an event: whoever is scanned counts towards this one.
class EventScanScreen extends StatelessWidget {
  final String eventId;
  const EventScanScreen({super.key, required this.eventId});

  static String? _closed(EventModel event) {
    final now = DateTime.now();
    if (event.takesDonors(now)) return null;
    if (event.status == 'cancelled' || event.voided) return 'This event has been cancelled.';
    if (now.isBefore(event.startTime)) return 'Scanning donors opens on the day, ${AppFormats.weekdayDate.format(event.startTime)}.';
    return 'This event ended at ${AppFormats.time.format(event.endTime)}, so no more donors can be scanned.\n\n'
        'Donors who had checked in are still under Waiting on the event page. For anyone else, use "Add a late or paper record" there.';
  }

  @override
  Widget build(BuildContext context) => StreamView<EventModel?>(
        stream: () => context.read<EventRepository>().eventStream(eventId),
        placeholder: (child) => Scaffold(appBar: AppBar(title: const Text('Scan donor')), body: child),
        builder: (context, event) => event == null
            ? Scaffold(appBar: AppBar(title: const Text('Scan donor')), body: const Center(child: Text('This event no longer exists.')))
            : RebuildAt(times: [event.endTime], builder: (context) => ScanDonorPage(
                  place: '${event.locationName} · ${event.name}',
                  closed: _closed(event),
                  card: (donor) => EventDonorCard(eventId: eventId, donor: donor),
                )),
      );
}
