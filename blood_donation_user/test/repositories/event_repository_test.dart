// ignore_for_file: subtype_of_sealed_class
import 'package:blood_donation_user/repositories/event_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockFirestore extends Mock implements FirebaseFirestore {}

class _MockCollection extends Mock implements CollectionReference<Map<String, dynamic>> {}

class _MockQuery extends Mock implements Query<Map<String, dynamic>> {}

class _MockQuerySnapshot extends Mock implements QuerySnapshot<Map<String, dynamic>> {}

class _MockQueryDocSnapshot extends Mock implements QueryDocumentSnapshot<Map<String, dynamic>> {}

void main() {
  setUpAll(() => registerFallbackValue(''));

  late _MockCollection events;
  late EventRepository repo;
  final now = DateTime.now();

  /// Answers any query on `events` with [docs] - the repository must leave out
  /// whatever should not be shown, even if the query lets it through.
  void serve(Map<String, Map<String, dynamic>> docs) {
    final query = _MockQuery();
    when(() => events.where(
          any(),
          isEqualTo: any(named: 'isEqualTo'),
          isGreaterThan: any(named: 'isGreaterThan'),
          whereIn: any(named: 'whereIn'),
        )).thenReturn(query);
    when(() => query.orderBy(any(), descending: any(named: 'descending'))).thenReturn(query);
    final docSnapshots = [
      for (final entry in docs.entries)
        () {
          final doc = _MockQueryDocSnapshot();
          when(() => doc.id).thenReturn(entry.key);
          when(() => doc.data()).thenReturn(entry.value);
          return doc;
        }(),
    ];
    final snapshot = _MockQuerySnapshot();
    when(() => snapshot.docs).thenReturn(docSnapshots);
    when(() => query.snapshots()).thenAnswer((_) => Stream.value(snapshot));
  }

  Map<String, dynamic> event(Duration startsIn, Duration lasts, {String status = 'upcoming'}) => {
        'name': 'Drive',
        'organizer': 'Hospital',
        'location': const GeoPoint(1.5, 103.7),
        'startTime': Timestamp.fromDate(now.add(startsIn)),
        'endTime': Timestamp.fromDate(now.add(startsIn + lasts)),
        'status': status,
      };

  setUp(() {
    final firestore = _MockFirestore();
    events = _MockCollection();
    when(() => firestore.collection('events')).thenReturn(events);
    repo = EventRepository(firestore: firestore);
  });

  test('lists events that have not ended - running ones included - soonest first', () async {
    serve({
      'next-week': event(const Duration(days: 7), const Duration(hours: 4)),
      'ended-yesterday': event(const Duration(days: -1), const Duration(hours: 4)),
      'running-now': event(const Duration(hours: -1), const Duration(hours: 4)),
      'tomorrow-cancelled': event(const Duration(days: 1), const Duration(hours: 4), status: 'cancelled'),
      'tomorrow': event(const Duration(days: 1), const Duration(hours: 4)),
    });

    final listed = await repo.upcomingEventsStream().first;

    expect(listed.map((e) => e.id), ['running-now', 'tomorrow', 'next-week']);
    verify(() => events.where('endTime', isGreaterThan: any(named: 'isGreaterThan'))).called(1);
  });

  test('recommends only events that have not ended', () async {
    serve({
      'ended-yesterday': event(const Duration(days: -1), const Duration(hours: 4), status: 'ongoing'),
      'tomorrow': event(const Duration(days: 1), const Duration(hours: 4)),
    });

    final recommended = await repo.recommendedEventsStream(null).first;

    expect(recommended.map((e) => e.id), ['tomorrow']);
  });
}
