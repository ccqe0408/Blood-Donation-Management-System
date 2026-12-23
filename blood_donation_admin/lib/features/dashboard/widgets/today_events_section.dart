import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../config/formats.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../../shared/cplus.dart';
import '../../../shared/rebuild_at.dart';
import '../../../shared/stream_view.dart';

/// Today's events at the top of the Today tab. Tapping one opens its page,
/// where donors are scanned and recorded.
class TodayEventsSection extends StatelessWidget {
  const TodayEventsSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionHeader("Today's events"),
      StreamView<List<EventModel>>(
        stream: () => context.read<EventRepository>().eventsEndingFromStream(DateUtils.dateOnly(DateTime.now())),
        builder: (context, events) => RebuildAt(times: [for (final e in events) ...[e.startTime, e.endTime]], builder: (context) {
          final now = DateTime.now();
          final today = EventModel.today(events, now);
          if (today.isNotEmpty) {
            return Column(children: [
              for (final event in today) Padding(padding: const EdgeInsets.only(bottom: 12), child: _TodayEventCard(event: event)),
            ]);
          }
          final next = (events.where((e) => e.status != 'cancelled' && e.startTime.isAfter(now)).toList()
                ..sort((a, b) => a.startTime.compareTo(b.startTime)))
              .firstOrNull;
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: CPlusCard(
              onTap: next == null ? null : () => context.push('/events/${next.id}'),
              child: Text(next == null
                  ? 'No event today.'
                  : 'No event today. Next: ${next.name}, ${AppFormats.weekdayDate.format(next.startTime)}.'),
            ),
          );
        }),
      ),
    ]);
  }
}

class _TodayEventCard extends StatelessWidget {
  final EventModel event;
  const _TodayEventCard({required this.event});

  @override
  Widget build(BuildContext context) {
    final time = AppFormats.time;
    final status = event.derivedStatus;
    // An event later today has not started: it is not "Live" yet.
    final (String chip, ChipTone tone) = switch (status) {
      'completed' => ('Completed', ChipTone.muted),
      'ongoing' => ('Live', ChipTone.ok),
      _ => ('Starts ${time.format(event.startTime)}', ChipTone.info),
    };
    return CPlusCard(
        onTap: () => context.push('/events/${event.id}'),
        child: Padding(
          padding: EdgeInsets.zero,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(event.name, style: Theme.of(context).textTheme.titleMedium)),
              StatusChip(label: chip, tone: tone),
              const Icon(Icons.chevron_right),
            ]),
            const SizedBox(height: 2),
            Text('${time.format(event.startTime)} - ${time.format(event.endTime)}  ·  ${event.locationName}',
                style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
            Text(
              '${event.currentBookings}${event.maxCapacity != null ? ' / ${event.maxCapacity}' : ''} booked',
              style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
            ),
          ]),
        ),
    );
  }
}
