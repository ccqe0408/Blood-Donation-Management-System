import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/models.dart';

class EventRepository {
  final FirebaseFirestore _firestore;

  EventRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference get _eventsRef => _firestore.collection('events');

  /// Events that have not ended yet, upcoming or already running. Nothing ever
  /// moves an event's stored status on as time passes, so the query goes by
  /// end time and anything cancelled or finished is dropped here.
  Stream<List<EventModel>> _openEventsStream() {
    return _eventsRef
        .where('endTime', isGreaterThan: Timestamp.now())
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => EventModel.fromFirestore(doc))
            .where((event) => event.isOpen)
            .toList());
  }

  Stream<List<EventModel>> upcomingEventsStream() {
    return _openEventsStream().map((events) => events..sort((a, b) => a.startTime.compareTo(b.startTime)));
  }

  /// Returns upcoming + ongoing events, sorted by distance from [userLocation].
  /// If [userLocation] is null, falls back to sorting by startTime.
  Stream<List<EventModel>> recommendedEventsStream(GeoPoint? userLocation) {
    return _openEventsStream().map((events) {
      if (userLocation != null) {
        events.sort((a, b) {
          final distA = _distance(userLocation, a.location);
          final distB = _distance(userLocation, b.location);
          // Same place (or as near): the sooner event first.
          final byDistance = (distA - distB).abs() < 1e-6 ? 0 : distA.compareTo(distB);
          return byDistance != 0 ? byDistance : a.startTime.compareTo(b.startTime);
        });
      } else {
        events.sort((a, b) => a.startTime.compareTo(b.startTime));
      }
      return events;
    });
  }

  static double _distance(GeoPoint a, GeoPoint b) {
    final dLat = a.latitude - b.latitude;
    final dLng = a.longitude - b.longitude;
    return dLat * dLat + dLng * dLng;
  }

  Future<EventModel?> getEvent(String eventId) async {
    final doc = await _eventsRef.doc(eventId).get();
    if (!doc.exists) return null;
    return EventModel.fromFirestore(doc);
  }

  /// Several events by id, fetched together rather than one after another;
  /// an id whose event no longer exists maps to null.
  Future<Map<String, EventModel?>> getEvents(Iterable<String> eventIds) async {
    final ids = eventIds.toSet().toList();
    final docs = await Future.wait(ids.map((id) => _eventsRef.doc(id).get()));
    return {
      for (var i = 0; i < ids.length; i++) ids[i]: docs[i].exists ? EventModel.fromFirestore(docs[i]) : null,
    };
  }

  Stream<EventModel?> eventStream(String eventId) {
    return _eventsRef
        .doc(eventId)
        .snapshots(includeMetadataChanges: true)
        // Not kept on the phone is not the same as gone: wait for the server.
        .where((doc) => doc.exists || !doc.metadata.isFromCache)
        .map((doc) => doc.exists ? EventModel.fromFirestore(doc) : null)
        .distinct();
  }
}
