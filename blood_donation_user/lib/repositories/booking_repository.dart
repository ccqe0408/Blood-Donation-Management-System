import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/models.dart';
import 'transactions.dart';

enum BookingResult {
  booked,
  full,

  /// Cancelled, voided or already over.
  closed,
  notFound,
}

class BookingRepository {
  final FirebaseFirestore _firestore;

  BookingRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference get _bookingsRef => _firestore.collection('bookings');

  /// Takes a place, checking again at that moment that the event still takes
  /// donors: it may have been cancelled, ended or filled since the screen loaded.
  Future<BookingResult> createBooking(BookingModel booking) async {
    final eventRef = _firestore.collection('events').doc(booking.eventId);

    return _firestore.transact<BookingResult>((transaction) async {
      final eventDoc = await transaction.get(eventRef);
      if (!eventDoc.exists) return BookingResult.notFound;

      final eventData = eventDoc.data()!;
      final end = (eventData['endTime'] as Timestamp?)?.toDate();
      if (eventData['status'] == 'cancelled' || eventData['voided'] == true || end == null || !end.isAfter(DateTime.now())) {
        return BookingResult.closed;
      }
      final currentBookings = eventData['currentBookings'] ?? 0;
      final maxCapacity = eventData['maxCapacity'];

      if (maxCapacity != null && currentBookings >= maxCapacity) {
        return BookingResult.full;
      }

      transaction.set(_bookingsRef.doc(booking.id), booking.toFirestore());
      transaction.update(eventRef, {'currentBookings': currentBookings + 1});
      return BookingResult.booked;
    });
  }

  Future<void> cancelBooking(String bookingId, String eventId) async {
    final eventRef = _firestore.collection('events').doc(eventId);

    await _firestore.transact((transaction) async {
      final eventDoc = await transaction.get(eventRef);
      if (!eventDoc.exists) return;

      final currentBookings = eventDoc.data()!['currentBookings'] ?? 0;
      transaction.update(_bookingsRef.doc(bookingId), {'status': 'cancelled'});
      transaction.update(eventRef, {'currentBookings': (currentBookings - 1).clamp(0, double.infinity).toInt()});
    });
  }

  /// Gives back the donor's places at events that have not ended, so a deleted
  /// account does not keep seats other donors could take.
  Future<void> cancelActiveBookings(String userId) async {
    final snapshot = await _bookingsRef
        .where('userId', isEqualTo: userId)
        .where('status', isEqualTo: 'booked')
        .get();
    for (final doc in snapshot.docs) {
      final booking = BookingModel.fromFirestore(doc);
      final event = await _firestore.collection('events').doc(booking.eventId).get();
      final end = (event.data()?['endTime'] as Timestamp?)?.toDate();
      if (end != null && end.isAfter(DateTime.now())) {
        await cancelBooking(booking.id, booking.eventId);
      }
    }
  }

  Stream<List<BookingModel>> userBookingsStream(String userId) {
    return _bookingsRef
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
          final list = snapshot.docs.map((doc) => BookingModel.fromFirestore(doc)).toList();
          list.sort((a, b) => b.bookedAt.compareTo(a.bookedAt));
          return list;
        });
  }

  /// Start times of the events the donor still holds a place at, other than
  /// [exceptEventId]: not cancelled, not ended, and not attended yet.
  Future<List<DateTime>> otherBookedEventStarts(String userId, {required String exceptEventId}) async {
    final snapshot = await _bookingsRef
        .where('userId', isEqualTo: userId)
        .where('status', isEqualTo: 'booked')
        .get();
    final eventIds = [
      for (final doc in snapshot.docs)
        if ((doc.data() as Map<String, dynamic>)['attendedAt'] == null)
          (doc.data() as Map<String, dynamic>)['eventId'] as String?,
    ].whereType<String>().where((id) => id != exceptEventId).toList();
    final events = await Future.wait(eventIds.map((id) => _firestore.collection('events').doc(id).get()));
    final now = DateTime.now();
    return [
      for (final event in events)
        if (event.exists && event.data()!['status'] != 'cancelled'
            && (event.data()!['endTime'] as Timestamp).toDate().isAfter(now))
          (event.data()!['startTime'] as Timestamp).toDate(),
    ];
  }

  /// The donor's booking at one event, as it changes; null when they hold none.
  Stream<BookingModel?> eventBookingStream(String userId, String eventId) => userBookingsStream(userId)
      .map((bookings) => bookings.where((b) => b.eventId == eventId && b.status == 'booked').firstOrNull);
}
