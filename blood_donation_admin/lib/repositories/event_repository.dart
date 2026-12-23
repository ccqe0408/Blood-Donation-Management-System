import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/models.dart';
import 'server_reads.dart';

class EventRepository {
  final FirebaseFirestore _firestore;
  EventRepository({FirebaseFirestore? firestore}) : _firestore = firestore ?? FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _eventsRef => _firestore.collection('events');

  /// Every event, newest first, with the voided ones: event numbers are
  /// counted over all of them. Screens leave the voided ones out.
  Stream<List<EventModel>> eventsStream() => _eventsRef
      .orderBy('startTime', descending: true)
      .snapshots()
      .map((s) => s.docs.map(EventModel.fromFirestore).toList());

  /// Events that have not ended before [from], in no particular order.
  Stream<List<EventModel>> eventsEndingFromStream(DateTime from) => _eventsRef
      .where('endTime', isGreaterThanOrEqualTo: Timestamp.fromDate(from))
      .snapshots()
      .map((s) => s.docs.map(EventModel.fromFirestore).where((e) => !e.voided).toList());

  /// The events that took or take place on [day], earliest first.
  Future<List<EventModel>> eventsOn(DateTime day) async {
    final s = await _eventsRef
        .where('startTime', isLessThan: Timestamp.fromDate(DateTime(day.year, day.month, day.day + 1)))
        .orderBy('startTime', descending: true)
        .limit(50)
        .getFresh();
    return EventModel.today(s.docs.map(EventModel.fromFirestore), day);
  }

  Stream<EventModel?> eventStream(String eventId) =>
      _eventsRef.doc(eventId).watch().map((doc) => doc == null ? null : EventModel.fromFirestore(doc));

  Stream<List<BookingModel>> eventBookingsStream(String eventId) {
    return _firestore.collection('bookings').where('eventId', isEqualTo: eventId).where('status', isEqualTo: 'booked')
        .snapshots().map((snapshot) => snapshot.docs.map((doc) => BookingModel.fromFirestore(doc)).toList());
  }

  /// Today's other events this donor has booked: they may be at the wrong one.
  Future<List<EventModel>> bookedElsewhereToday(String userId, {required String thanEventId}) async {
    final others = (await eventsOn(DateTime.now())).where((e) => e.id != thanEventId).toList();
    final bookings = await Future.wait(others.map((e) => getBooking(e.id, userId)));
    return [for (final (i, e) in others.indexed) if (bookings[i]?.status == 'booked') e];
  }

  /// The donor's booking for the event, cancelled or not, if they ever booked.
  Future<BookingModel?> getBooking(String eventId, String userId) async {
    final doc = await _firestore.collection('bookings').doc('${userId}_$eventId').getFresh();
    return doc.exists ? BookingModel.fromFirestore(doc) : null;
  }
}
