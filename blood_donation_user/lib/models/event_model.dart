import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';
import 'malaysia_postcode.dart';

class EventModel extends Equatable {
  final String id;
  final String name;
  final String organizer;
  final String description;
  final GeoPoint location;
  final String locationName;
  final String address;

  /// As chosen in the web console; empty on events made before it was asked.
  final String state;
  final DateTime startTime;
  final DateTime endTime;
  final int? maxCapacity;
  final int currentBookings;
  final String status;
  final String createdBy;
  final DateTime createdAt;

  const EventModel({
    required this.id, required this.name, required this.organizer,
    required this.description, required this.location, required this.locationName,
    required this.address, this.state = '', required this.startTime, required this.endTime,
    this.maxCapacity, this.currentBookings = 0, required this.status,
    required this.createdBy, required this.createdAt,
  });

  /// The state the event is in: the one staff chose, else worked out from the
  /// address; null when neither tells.
  String? get inState => state.isNotEmpty ? state : MalaysiaPostcode.stateOfAddress('$address $locationName');

  bool get isFull => maxCapacity != null && currentBookings >= maxCapacity!;
  int? get spotsLeft => maxCapacity != null ? maxCapacity! - currentBookings : null;

  /// The stored status is only ever 'upcoming' or 'cancelled'; whether an event
  /// is upcoming, ongoing or completed follows from the clock.
  String get derivedStatus {
    if (status == 'cancelled') return 'cancelled';
    final now = DateTime.now();
    if (now.isBefore(startTime)) return 'upcoming';
    if (!now.isAfter(endTime)) return 'ongoing';
    return 'completed';
  }

  bool get isOpen => derivedStatus == 'upcoming' || derivedStatus == 'ongoing';

  factory EventModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return EventModel(
      id: doc.id, name: data['name'] ?? '', organizer: data['organizer'] ?? '',
      description: data['description'] ?? '', location: data['location'] as GeoPoint,
      locationName: data['locationName'] ?? '', address: data['address'] ?? '',
      state: (data['state'] as String? ?? '').trim(),
      startTime: (data['startTime'] as Timestamp).toDate(),
      endTime: (data['endTime'] as Timestamp).toDate(),
      maxCapacity: data['maxCapacity'] as int?, currentBookings: data['currentBookings'] ?? 0,
      status: data['status'] ?? 'upcoming', createdBy: data['createdBy'] ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name, 'organizer': organizer, 'description': description,
      'location': location, 'locationName': locationName, 'address': address,
      'state': state,
      'startTime': Timestamp.fromDate(startTime), 'endTime': Timestamp.fromDate(endTime),
      'maxCapacity': maxCapacity, 'currentBookings': currentBookings,
      'status': status, 'createdBy': createdBy, 'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  @override
  List<Object?> get props => [id, name, organizer, description, location, locationName, address, state, startTime, endTime, maxCapacity, currentBookings, status, createdBy, createdAt];
}
