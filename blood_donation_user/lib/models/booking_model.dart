import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

class BookingModel extends Equatable {
  final String id;
  final String userId;
  final String eventId;
  final String status;
  final DateTime bookedAt;
  /// When staff checked the donor in at the event, or null.
  final DateTime? attendedAt;

  const BookingModel({required this.id, required this.userId, required this.eventId, required this.status, required this.bookedAt, this.attendedAt});

  bool get attended => attendedAt != null;

  factory BookingModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return BookingModel(id: doc.id, userId: data['userId'] ?? '', eventId: data['eventId'] ?? '', status: data['status'] ?? 'booked', bookedAt: (data['bookedAt'] as Timestamp?)?.toDate() ?? DateTime.now(), attendedAt: (data['attendedAt'] as Timestamp?)?.toDate());
  }

  Map<String, dynamic> toFirestore() {
    return {'userId': userId, 'eventId': eventId, 'status': status, 'bookedAt': Timestamp.fromDate(bookedAt)};
  }

  @override
  List<Object?> get props => [id, userId, eventId, status, bookedAt, attendedAt];
}
