import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import '../../../shared/location_helper.dart';
import 'package:table_calendar/table_calendar.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../../features/auth/bloc/auth_bloc.dart';
import '../../../features/auth/bloc/auth_state.dart';
import '../../../shared/donor_standing_scope.dart';
import '../../../shared/failure.dart';
import '../../../shared/reason_note.dart';
import '../widgets/event_card.dart';
import '../../../l10n/app_localizations.dart';
import 'package:blood_donation_user/shared/app_map.dart';

/// Blood donation events, list first: donors pick one by date and place, so the
/// list is the screen and the map is one tap away (the "Map" button), not a
/// block that pushes the list half off the screen.
class EventsScreen extends StatefulWidget {
  const EventsScreen({super.key});
  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen> with WidgetsBindingObserver {
  Position? _userPosition;

  /// Why [_userPosition] is missing; null while still looking.
  LocationProblem? _locationProblem;
  final _search = TextEditingController();
  String _searchQuery = '';
  bool _sortByDistance = false;
  DateTime? _filterDate;
  String? _filterState;

  static const _malaysianStates = [
    'Johor', 'Kedah', 'Kelantan', 'Kuala Lumpur', 'Labuan', 'Melaka',
    'Negeri Sembilan', 'Pahang', 'Penang', 'Perak', 'Perlis', 'Putrajaya',
    'Sabah', 'Sarawak', 'Selangor', 'Terengganu',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _getUserLocation();
  }

  /// Back from the phone's settings, location may be on now.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _locationProblem != null) _getUserLocation(ask: false);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _search.dispose();
    super.dispose();
  }

  Future<void> _getUserLocation({bool ask = true}) async {
    final (position, problem) = await locate(ask: ask);
    if (!mounted) return;
    setState(() {
      _userPosition = position ?? _userPosition;
      _locationProblem = problem;
    });
  }

  Future<void> _turnOnLocation() async {
    // A browser has no settings page the app can open; asking again works as
    // soon as the donor has allowed this site.
    if (!kIsWeb && _locationProblem == LocationProblem.blocked) {
      await Geolocator.openAppSettings();
    } else if (!kIsWeb && _locationProblem == LocationProblem.off) {
      await Geolocator.openLocationSettings();
    } else {
      await _getUserLocation();
    }
  }

  double? _calculateDistance(EventModel event) => kmBetween(_userPosition, event.location);

  bool get _hasFilters => _filterDate != null || _filterState != null;

  List<EventModel> _applyFilters(List<EventModel> events) {
    final query = _searchQuery.trim().toLowerCase();
    final filtered = events.where((e) {
      if (query.isNotEmpty && !e.name.toLowerCase().contains(query) && !e.locationName.toLowerCase().contains(query)) return false;
      if (_filterDate != null && !isSameDay(e.startTime, _filterDate)) return false;
      if (_filterState != null && e.inState != _filterState) return false;
      return true;
    }).toList();
    if (_sortByDistance && _userPosition != null) {
      filtered.sort((a, b) => (_calculateDistance(a) ?? double.infinity).compareTo(_calculateDistance(b) ?? double.infinity));
    } else {
      filtered.sort((a, b) => a.startTime.compareTo(b.startTime));
    }
    return filtered;
  }

  void _clearFilters() => setState(() {
        _filterDate = null;
        _filterState = null;
      });

  void _openMap(List<EventModel> events, Set<String> booked) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => _EventsMapScreen(events: events, booked: booked, userPosition: _userPosition, distanceOf: _calculateDistance),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthBloc>().state;
    final userId = auth is AuthAuthenticated ? auth.userId : '';
    // The list does not wait for the donor's bookings, which only mark it.
    return StreamBuilder<List<BookingModel>>(
      stream: _bookingsOf(userId),
      builder: (context, bookings) => _buildPage(context, {
        for (final b in bookings.data ?? const <BookingModel>[])
          if (b.status == 'booked') b.eventId,
      }),
    );
  }

  String? _bookingsUser;
  Stream<List<BookingModel>>? _bookings;

  /// One subscription for the page, not one per rebuild.
  Stream<List<BookingModel>> _bookingsOf(String userId) {
    if (_bookingsUser != userId) {
      _bookingsUser = userId;
      _bookings = context.read<BookingRepository>().userBookingsStream(userId);
    }
    return _bookings!;
  }

  Widget _buildPage(BuildContext context, Set<String> booked) {
    final l10n = AppLocalizations.of(context)!;
    return LiveData<List<EventModel>>(
      create: () => context.read<EventRepository>().upcomingEventsStream(),
      builder: (context, events) {
        final filtered = _applyFilters(events);
        return Stack(children: [
          CustomScrollView(slivers: [
            SliverToBoxAdapter(child: _buildToolbar(context, l10n, events)),
            if (filtered.isEmpty)
              SliverFillRemaining(hasScrollBody: false, child: _buildEmpty(context, l10n, events.isEmpty))
            else
              ..._buildGroupedList(context, filtered, booked),
            // Room for the Map button.
            const SliverToBoxAdapter(child: SizedBox(height: 84)),
          ]),
          if (events.isNotEmpty)
            Positioned(
              left: 0,
              right: 0,
              bottom: 14,
              child: Center(
                child: FloatingActionButton.extended(
                  heroTag: 'events-map',
                  onPressed: () => _openMap(filtered.isEmpty ? events : filtered, booked),
                  icon: const Icon(Icons.map_outlined),
                  label: Text(l10n.showMap),
                ),
              ),
            ),
        ]);
      },
    );
  }

  /// Search, the filter button, and one row of chips: how the list is sorted
  /// plus the filters in effect, each removable in place.
  Widget _buildToolbar(BuildContext context, AppLocalizations l10n, List<EventModel> events) {
    final locale = Localizations.localeOf(context).languageCode;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: l10n.searchEvents,
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchQuery.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded),
                        tooltip: l10n.clearFilter,
                        onPressed: () => setState(() {
                          _search.clear();
                          _searchQuery = '';
                        }),
                      ),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: const BorderSide(color: AppTheme.hairlineStrong)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: const BorderSide(color: AppTheme.hairlineStrong)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: const BorderSide(color: AppTheme.brand, width: 2)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              ),
              onChanged: (v) => setState(() => _searchQuery = v),
            ),
          ),
          const SizedBox(width: 10),
          Badge(
            isLabelVisible: _hasFilters,
            smallSize: 9,
            child: IconButton.outlined(
              tooltip: l10n.filter,
              style: IconButton.styleFrom(
                minimumSize: const Size(52, 52),
                backgroundColor: AppTheme.card,
                side: const BorderSide(color: AppTheme.hairlineStrong),
              ),
              icon: const Icon(Icons.tune_rounded),
              onPressed: () => _showFilterSheet(context, events),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            ChoiceChip(
              label: Text(l10n.sortSoonest),
              selected: !_sortByDistance,
              onSelected: (_) => setState(() => _sortByDistance = false),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              avatar: Icon(Icons.near_me_outlined, size: 16, color: _sortByDistance ? AppTheme.card : AppTheme.inkSecondary),
              label: Text(l10n.sortNearest),
              selected: _sortByDistance,
              // Nearest needs the donor's location.
              onSelected: _userPosition == null ? null : (_) => setState(() => _sortByDistance = true),
            ),
            if (_filterState != null) ...[
              const SizedBox(width: 8),
              InputChip(
                label: Text(_filterState!),
                onDeleted: () => setState(() => _filterState = null),
                deleteIcon: const Icon(Icons.close_rounded, size: 16),
              ),
            ],
            if (_filterDate != null) ...[
              const SizedBox(width: 8),
              InputChip(
                label: Text(DateFormat('d MMM', locale).format(_filterDate!)),
                onDeleted: () => setState(() => _filterDate = null),
                deleteIcon: const Icon(Icons.close_rounded, size: 16),
              ),
            ],
          ]),
        ),
        if (_userPosition == null && _locationProblem != null) ...[
          const SizedBox(height: 12),
          ReasonNote(
            switch (_locationProblem!) {
              LocationProblem.unavailable => l10n.nearestNoPosition,
              LocationProblem.blocked when kIsWeb => l10n.locationBlockedInBrowser,
              _ => l10n.nearestNeedsLocation,
            },
            actionLabel: _locationProblem == LocationProblem.unavailable || (kIsWeb && _locationProblem == LocationProblem.blocked)
                ? l10n.retry
                : l10n.turnOnLocation,
            onAction: _turnOnLocation,
          ),
        ],
      ]),
    );
  }

  /// The list in month sections, so a long list stays easy to scan.
  List<Widget> _buildGroupedList(BuildContext context, List<EventModel> events, Set<String> booked) {
    final locale = Localizations.localeOf(context).languageCode;
    // Sorted by distance, months would interleave; show one plain list.
    if (_sortByDistance) {
      return [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          sliver: SliverList.builder(
            itemCount: events.length,
            itemBuilder: (context, i) => _card(events[i], booked),
          ),
        ),
      ];
    }
    final groups = <String, List<EventModel>>{};
    for (final e in events) {
      groups.putIfAbsent(DateFormat('MMMM yyyy', locale).format(e.startTime), () => []).add(e);
    }
    return [
      for (final entry in groups.entries) ...[
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
            child: Text(entry.key, style: Theme.of(context).textTheme.titleSmall?.copyWith(color: AppTheme.muted)),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList.builder(itemCount: entry.value.length, itemBuilder: (context, i) => _card(entry.value[i], booked)),
        ),
      ],
    ];
  }

  Widget _card(EventModel event, Set<String> booked) => EventCard(
        event: event,
        booked: booked.contains(event.id),
        distanceKm: _calculateDistance(event),
        onTap: () => context.go('/events/${event.id}'),
      );

  Widget _buildEmpty(BuildContext context, AppLocalizations l10n, bool noEventsAtAll) {
    final filtered = !noEventsAtAll && (_hasFilters || _searchQuery.isNotEmpty);
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 96),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(filtered ? Icons.search_off_rounded : Icons.event_busy_outlined, size: 40, color: AppTheme.muted),
        const SizedBox(height: 12),
        Text(filtered ? l10n.noMatchingEvents : l10n.noUpcomingEvents,
            textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
        if (filtered) ...[
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: () => setState(() {
              _search.clear();
              _searchQuery = '';
              _filterDate = null;
              _filterState = null;
            }),
            child: Text(l10n.clearFilter),
          ),
        ],
      ]),
    );
  }

  void _showFilterSheet(BuildContext context, List<EventModel> events) {
    final l10n = AppLocalizations.of(context)!;

    final eventDates = <DateTime>{
      for (final event in events) DateTime(event.startTime.year, event.startTime.month, event.startTime.day),
    };

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return Builder(
          builder: (ctx) {
            // Green for the days the donor may give blood: past their recovery
            // and any deferral. Uncoloured while that is not known.
            final standing = DonorStandingScope.of(ctx);
            final known = standing != null && (standing.confirmed || standing.deactivated);
            final never = known && (standing.deactivated || standing.deferredForGood);

            return StatefulBuilder(
              builder: (context, setSheetState) {
                void update(VoidCallback fn) {
                  setState(fn);
                  setSheetState(() {});
                }

                return DraggableScrollableSheet(
                  initialChildSize: 0.85,
                  maxChildSize: 0.95,
                  minChildSize: 0.5,
                  expand: false,
                  builder: (context, scrollController) {
                    return ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                      children: [
                        Row(children: [
                          Expanded(child: Text(l10n.filter, style: Theme.of(context).textTheme.titleLarge)),
                          if (_hasFilters) TextButton(onPressed: () => update(_clearFilters), child: Text(l10n.clearFilter)),
                        ]),
                        const SizedBox(height: 20),
                        Text(l10n.stateFilter, style: Theme.of(context).textTheme.titleSmall),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String?>(
                          initialValue: _filterState,
                          isExpanded: true,
                          items: [
                            DropdownMenuItem<String?>(value: null, child: Text(l10n.allStates)),
                            ..._malaysianStates.map((s) => DropdownMenuItem<String?>(value: s, child: Text(s))),
                          ],
                          onChanged: (val) => update(() => _filterState = val),
                        ),
                        const SizedBox(height: 24),
                        Text(l10n.selectDate, style: Theme.of(context).textTheme.titleSmall),
                        const SizedBox(height: 8),
                        TableCalendar(
                          locale: Localizations.localeOf(context).languageCode,
                          firstDay: DateTime.now(),
                          lastDay: DateTime.now().add(const Duration(days: 365)),
                          focusedDay: _filterDate ?? DateTime.now(),
                          selectedDayPredicate: (day) => _filterDate != null && isSameDay(day, _filterDate),
                          onDaySelected: (selectedDay, focusedDay) => update(() {
                            _filterDate = (_filterDate != null && isSameDay(_filterDate!, selectedDay)) ? null : selectedDay;
                          }),
                          calendarStyle: CalendarStyle(
                            todayDecoration: BoxDecoration(border: Border.all(color: AppTheme.brand), shape: BoxShape.circle),
                            todayTextStyle: const TextStyle(color: AppTheme.ink),
                            selectedDecoration: const BoxDecoration(color: AppTheme.brand, shape: BoxShape.circle),
                          ),
                          calendarBuilders: CalendarBuilders(
                            defaultBuilder: (context, day, focusedDay) {
                              final hasEvent = eventDates.contains(DateTime(day.year, day.month, day.day));
                              final isEligible = known && !never && standing.blockedUntil(day) == null;
                              return Container(
                                margin: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: !known ? null : isEligible ? AppTheme.okSoft : AppTheme.sunken,
                                  shape: BoxShape.circle,
                                ),
                                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                  Text('${day.day}', style: TextStyle(color: !known ? AppTheme.ink : isEligible ? AppTheme.ok : AppTheme.muted)),
                                  if (hasEvent) Container(width: 5, height: 5, decoration: const BoxDecoration(color: AppTheme.brand, shape: BoxShape.circle)),
                                ]),
                              );
                            },
                          ),
                          headerStyle: const HeaderStyle(formatButtonVisible: false, titleCentered: true),
                        ),
                        const SizedBox(height: 12),
                        Wrap(spacing: 16, runSpacing: 8, children: [
                          _LegendItem(color: AppTheme.okSoft, borderColor: AppTheme.ok, label: l10n.eligibleToDonate),
                          _LegendItem(color: AppTheme.sunken, borderColor: AppTheme.muted, label: l10n.recoveryPeriod),
                          Row(mainAxisSize: MainAxisSize.min, children: [
                            Container(width: 8, height: 8, decoration: const BoxDecoration(color: AppTheme.brand, shape: BoxShape.circle)),
                            const SizedBox(width: 8),
                            Text(l10n.eventAvailable, style: Theme.of(context).textTheme.bodySmall),
                          ]),
                        ]),
                        const SizedBox(height: 24),
                        ElevatedButton(onPressed: () => Navigator.of(sheetContext).pop(), child: Text(l10n.done)),
                      ],
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final Color borderColor;
  final String label;
  const _LegendItem({required this.color, required this.borderColor, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 14, height: 14, decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: borderColor, width: 1.5))),
      const SizedBox(width: 8),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ]);
  }
}

/// The events on a full-screen map. Tapping a pin shows that event in a card
/// at the bottom instead of leaving the map straight away.
class _EventsMapScreen extends StatefulWidget {
  final List<EventModel> events;
  final Set<String> booked;
  final Position? userPosition;
  final double? Function(EventModel) distanceOf;
  const _EventsMapScreen({required this.events, required this.booked, required this.userPosition, required this.distanceOf});

  @override
  State<_EventsMapScreen> createState() => _EventsMapScreenState();
}

class _EventsMapScreenState extends State<_EventsMapScreen> {
  EventModel? _selected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final user = widget.userPosition;
    final events = widget.events;
    final center = user != null
        ? LatLng(user.latitude, user.longitude)
        : (events.isNotEmpty ? LatLng(events.first.location.latitude, events.first.location.longitude) : const LatLng(3.1390, 101.6869));
    return Scaffold(
      appBar: AppBar(title: Text(l10n.eventsMap)),
      body: Stack(children: [
        FlutterMap(
          options: MapOptions(
            initialCenter: center,
            initialZoom: 11,
            onTap: (_, __) => setState(() => _selected = null),
          ),
          children: [
            const AppMapTiles(),
            MarkerLayer(markers: [
              if (user != null) userLocationDot(LatLng(user.latitude, user.longitude)),
              ...events.map((event) => appMapPin(
                    LatLng(event.location.latitude, event.location.longitude),
                    color: event.id == _selected?.id ? AppTheme.brandPressed : AppTheme.brand,
                    onTap: () => setState(() => _selected = event),
                  )),
            ]),
          ],
        ),
        if (_selected != null)
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: SafeArea(
              top: false,
              child: Container(
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(AppTheme.radiusCard), boxShadow: AppTheme.floatShadow),
                child: EventCard(
                  event: _selected!,
                  booked: widget.booked.contains(_selected!.id),
                  distanceKm: widget.distanceOf(_selected!),
                  onTap: () {
                    final id = _selected!.id;
                    Navigator.of(context).pop();
                    context.go('/events/$id');
                  },
                ),
              ),
            ),
          ),
      ]),
    );
  }
}
