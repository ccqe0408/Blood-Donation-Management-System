import 'package:flutter/material.dart';
import '../../../models/event_model.dart';
import '../../../shared/list_controls.dart';

const malaysianStates = [
  'Johor', 'Kedah', 'Kelantan', 'Kuala Lumpur', 'Labuan', 'Melaka',
  'Negeri Sembilan', 'Pahang', 'Penang', 'Perak', 'Perlis', 'Putrajaya',
  'Sabah', 'Sarawak', 'Selangor', 'Terengganu',
];

/// The words the web console uses for the same statuses.
const eventStatuses = {'upcoming': 'Upcoming', 'ongoing': 'Ongoing', 'completed': 'Completed', 'cancelled': 'Cancelled'};

final eventFilterGroups = [
  const FilterGroup('status', 'Status', eventStatuses),
  const FilterGroup('dates', 'Date', {'week': 'This week', 'month': 'This month', 'custom': 'Choose dates'}),
  FilterGroup('state', 'State', {for (final s in malaysianStates) s: s}),
];

/// The tab an event belongs to, by its date alone: a cancelled event stays at
/// its date.
String eventTab(EventModel e, DateTime now) =>
    e.runsOn(now) ? 'today' : (e.startTime.isAfter(now) ? 'upcoming' : 'past');

/// The days 'week' (Monday to Sunday) or 'month' stand for around [now].
DateTimeRange? quickDates(String? choice, DateTime now) => switch (choice) {
      'week' => DateTimeRange(
          start: DateTime(now.year, now.month, now.day - now.weekday + 1), end: DateTime(now.year, now.month, now.day - now.weekday + 7)),
      'month' => DateTimeRange(start: DateTime(now.year, now.month), end: DateTime(now.year, now.month + 1, 0)),
      _ => null,
    };

/// Whether [e], numbered [number], fits what staff typed and chose. [dates]
/// counts whole days, and an event on any of them.
bool eventMatches(EventModel e, {required String number, String query = '', String? status, DateTimeRange? dates, String? state}) {
  final q = query.trim().toLowerCase();
  if (q.isNotEmpty && ![e.name, number, e.organizer, e.locationName].any((s) => s.toLowerCase().contains(q))) return false;
  if (status != null && e.derivedStatus != status) return false;
  if (dates != null) {
    final after = DateTime(dates.end.year, dates.end.month, dates.end.day + 1);
    if (!e.startTime.isBefore(after) || e.endTime.isBefore(DateUtils.dateOnly(dates.start))) return false;
  }
  return state == null || stateOf(e) == state;
}

/// The state staff chose for the event; for events from before that was
/// asked, a guess from the address.
String? stateOf(EventModel event) {
  if (event.state.isNotEmpty) return event.state;
  final text = '${event.address} ${event.locationName}'.toLowerCase();
  for (final state in malaysianStates) {
    if (text.contains(state.toLowerCase())) return state;
  }
  bool has(List<String> places) => places.any(text.contains);
  if (has(const ['johor bahru', 'jb ', 'skudai', 'tebrau', 'iskandar', 'pasir gudang', 'gelang patah', 'tampoi'])) return 'Johor';
  if (has(const ['kuala lumpur', ' kl', 'bukit bintang', 'klcc', 'setapak', 'jalan pahang', 'ampang'])) return 'Kuala Lumpur';
  if (has(const ['subang', 'shah alam', 'petaling', 'mid valley', 'batu caves', 'selayang', 'sungai buloh', 'kepong'])) return 'Selangor';
  return null;
}
