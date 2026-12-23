import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../config/formats.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../../shared/cplus.dart';
import '../../../shared/list_controls.dart';
import '../../../shared/stream_view.dart';
import '../utils/event_filter.dart';

/// Every event by date, today's first. Searching looks through all of them,
/// whatever the tab.
class EventListScreen extends StatefulWidget {
  const EventListScreen({super.key});
  @override
  State<EventListScreen> createState() => _EventListScreenState();
}

class _EventListScreenState extends State<EventListScreen> {
  String _tab = 'today';
  final _search = TextEditingController();
  final _chosen = <String, String>{};
  DateTimeRange? _customDates;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _filter(String key, String? value) async {
    if (value == 'custom') {
      final now = DateTime.now();
      final range = await showDateRangePicker(
        context: context, firstDate: DateTime(now.year - 5), lastDate: DateTime(now.year + 2), initialDateRange: _customDates);
      if (range == null || !mounted) return;
      _customDates = range;
    }
    setState(() => value == null ? _chosen.remove(key) : _chosen[key] = value);
  }

  void _clear() {
    _search.clear();
    setState(_chosen.clear);
  }

  @override
  Widget build(BuildContext context) {
    return StreamView<List<EventModel>>(
      stream: () => context.read<EventRepository>().eventsStream(),
      builder: (context, all) {
        final now = DateTime.now();
        // Voided events keep their number, as in the web console.
        final numbers = sequenceNumbers(all.map((e) => (id: e.id, createdAt: e.createdAt)), 'EVT');
        final shown = all.where((e) => !e.voided).toList();
        int count(String tab) => shown.where((e) => eventTab(e, now) == tab).length;
        final searching = _search.text.trim().isNotEmpty;
        final dates = _chosen['dates'] == 'custom' ? _customDates : quickDates(_chosen['dates'], now);
        final events = shown.where((e) =>
            (searching || _tab == 'all' || eventTab(e, now) == _tab) &&
            eventMatches(e, number: numbers[e.id] ?? '', query: _search.text,
                status: _chosen['status'], dates: dates, state: _chosen['state'])).toList();
        // Newest first, except what is still to come: the next event is the one staff need.
        if (!searching && (_tab == 'today' || _tab == 'upcoming')) events.sort((a, b) => a.startTime.compareTo(b.startTime));
        return Column(children: [
          ListControls(
            tabs: [('today', 'Today', count('today')), ('upcoming', 'Upcoming', count('upcoming')), ('past', 'Past', count('past')), ('all', 'All', shown.length)],
            tab: _tab,
            onTab: (v) => setState(() => _tab = v),
            search: _search,
            hint: 'Name, number, organizer or place',
            what: 'events',
            groups: eventFilterGroups,
            chosen: _chosen,
            labels: {
              if (_chosen['dates'] == 'custom' && _customDates != null)
                'dates': '${AppFormats.date.format(_customDates!.start)} – ${AppFormats.date.format(_customDates!.end)}',
            },
            onFilter: _filter,
          ),
          Expanded(
            child: events.isEmpty
                ? NothingFound(
                    narrowed: searching || _chosen.isNotEmpty,
                    empty: _tab == 'today' ? 'No event today.' : 'No events.',
                    onClear: _clear,
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    itemCount: events.length,
                    itemBuilder: (context, i) => _EventTile(event: events[i], number: numbers[events[i].id] ?? ''),
                  ),
          ),
        ]);
      },
    );
  }
}

class _EventTile extends StatelessWidget {
  final EventModel event;
  final String number;
  const _EventTile({required this.event, required this.number});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        onTap: () => context.push('/events/${event.id}'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [

            // A light date chip, as on the donor app's drives list.
            SizedBox(
              width: 46,
              child: Column(children: [
                Text(DateFormat('d').format(event.startTime), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w300, height: 1.05, letterSpacing: -0.7, color: AppTheme.ink, fontFeatures: [FontFeature.tabularFigures()])),
                Text(DateFormat('MMM').format(event.startTime), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: AppTheme.muted)),
              ]),
            ),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(number, style: const TextStyle(fontSize: 12, color: AppTheme.muted, fontFeatures: [FontFeature.tabularFigures()])),
              Text(event.name, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 16, color: AppTheme.ink)),
              if (event.status == 'cancelled')
                const Padding(padding: EdgeInsets.only(top: 4), child: StatusChip(label: 'Cancelled', tone: ChipTone.crimson)),
              const SizedBox(height: 4),
              Row(children: [
                const Icon(Icons.location_on_outlined, size: 14, color: AppTheme.muted),
                const SizedBox(width: 4),
                Expanded(child: Text(event.locationName, style: const TextStyle(fontSize: 13, color: AppTheme.muted), overflow: TextOverflow.ellipsis)),
              ]),
              const SizedBox(height: 2),
              Row(children: [
                const Icon(Icons.access_time, size: 14, color: AppTheme.muted),
                const SizedBox(width: 4),
                Text(AppFormats.time.format(event.startTime), style: const TextStyle(fontSize: 13, color: AppTheme.muted)),
                const SizedBox(width: 12),
                const Icon(Icons.people_outline, size: 14, color: AppTheme.muted),
                const SizedBox(width: 4),
                Text('${event.currentBookings}${event.maxCapacity != null ? "/${event.maxCapacity}" : ""} booked', style: const TextStyle(fontSize: 13, color: AppTheme.muted)),
              ]),
            ])),
            const Icon(Icons.chevron_right),
          ]),
        ),
      ),
    );
  }
}
