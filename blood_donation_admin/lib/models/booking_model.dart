import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

class BookingModel extends Equatable {
  final String id;
  final String userId;
  final String eventId;
  final String status;
  final DateTime bookedAt;

  /// Set when a donation is recorded for this donor at this event; a booking
  /// without it after the event has ended is a no-show.
  final DateTime? attendedAt;

  const BookingModel({required this.id, required this.userId, required this.eventId, required this.status, required this.bookedAt, this.attendedAt});

  factory BookingModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return BookingModel(
      id: doc.id, userId: data['userId'] ?? '', eventId: data['eventId'] ?? '', status: data['status'] ?? 'booked',
      bookedAt: (data['bookedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      attendedAt: (data['attendedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {'userId': userId, 'eventId': eventId, 'status': status, 'bookedAt': Timestamp.fromDate(bookedAt)};
  }

  @override
  List<Object?> get props => [id, userId, eventId, status, bookedAt, attendedAt];
}
