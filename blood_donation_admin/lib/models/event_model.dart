import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

class EventModel extends Equatable {
  final String id;
  final String name;
  final String organizer;
  final String description;
  final GeoPoint location;
  final String locationName;
  final String address;
  /// Chosen in the web console; empty on events from before it was asked for.
  final String state;
  final DateTime startTime;
  final DateTime endTime;
  final int? maxCapacity;
  final int currentBookings;
  final String status;
  final String createdBy;
  final DateTime createdAt;
  /// Made by mistake and voided in the web console: never shown here.
  final bool voided;

  const EventModel({
    required this.id, required this.name, required this.organizer,
    required this.description, required this.location, required this.locationName,
    required this.address, required this.startTime, required this.endTime,
    this.maxCapacity, this.currentBookings = 0, required this.status,
    required this.createdBy, required this.createdAt,
    this.state = '', this.voided = false,
  });

  /// Whether the event takes place, at least partly, on [day].
  bool runsOn(DateTime day) =>
      startTime.isBefore(DateTime(day.year, day.month, day.day + 1)) && !endTime.isBefore(DateTime(day.year, day.month, day.day));

  /// Events on [now]'s day that take place, earliest first.
  static List<EventModel> today(Iterable<EventModel> events, DateTime now) => events
      .where((e) => e.status != 'cancelled' && !e.voided && e.runsOn(now))
      .toList()
    ..sort((a, b) => a.startTime.compareTo(b.startTime));

  /// Donors are scanned on the day, until the event ends.
  bool takesDonors(DateTime now) => status != 'cancelled' && !voided && runsOn(now) && !now.isAfter(endTime);

  int? get spotsLeft => maxCapacity != null ? maxCapacity! - currentBookings : null;

  String get derivedStatus => statusAt(stored: status, start: startTime, end: endTime);

  /// The stored status is only ever 'upcoming' or 'cancelled'; whether an event
  /// is upcoming, ongoing or completed follows from the clock.
  static String statusAt({required String stored, required DateTime start, required DateTime end, DateTime? now}) {
    if (stored == 'cancelled') return 'cancelled';
    now ??= DateTime.now();
    if (now.isBefore(start)) return 'upcoming';
    if (!now.isAfter(end)) return 'ongoing';
    return 'completed';
  }

  factory EventModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return EventModel(
      id: doc.id, name: data['name'] ?? '', organizer: data['organizer'] ?? '',
      description: data['description'] ?? '', location: data['location'] as GeoPoint? ?? const GeoPoint(0, 0),
      locationName: data['locationName'] ?? '', address: data['address'] ?? '',
      startTime: (data['startTime'] as Timestamp).toDate(),
      endTime: (data['endTime'] as Timestamp).toDate(),
      maxCapacity: (data['maxCapacity'] as num?)?.toInt(), currentBookings: (data['currentBookings'] as num?)?.toInt() ?? 0,
      status: data['status'] ?? 'upcoming', createdBy: data['createdBy'] ?? '',
      createdAt: (data['createdAt'] as Timestamp? ?? data['startTime'] as Timestamp).toDate(),
      state: data['state'] ?? '', voided: data['voided'] == true,
    );
  }

  @override
  List<Object?> get props => [id, name, organizer, description, location, locationName, address, startTime, endTime, maxCapacity, currentBookings, status, createdBy, createdAt, state, voided];
}
