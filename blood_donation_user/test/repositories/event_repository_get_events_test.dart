// ignore_for_file: subtype_of_sealed_class
import 'dart:async';

import 'package:blood_donation_user/repositories/event_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockFirestore extends Mock implements FirebaseFirestore {}

class _MockCollection extends Mock implements CollectionReference<Map<String, dynamic>> {}

class _MockDocRef extends Mock implements DocumentReference<Map<String, dynamic>> {}

class _MockDocSnapshot extends Mock implements DocumentSnapshot<Map<String, dynamic>> {}

void main() {
  setUpAll(() => registerFallbackValue(const GetOptions()));

  test('fetches the events behind a donor\'s bookings at once, keyed by id', () async {
    final firestore = _MockFirestore();
    final events = _MockCollection();
    when(() => firestore.collection('events')).thenReturn(events);
    final reads = <String, Completer<DocumentSnapshot<Map<String, dynamic>>>>{};
    when(() => events.doc(any())).thenAnswer((inv) {
      final id = inv.positionalArguments.first as String;
      final ref = _MockDocRef();
      when(() => ref.get(any())).thenAnswer((_) => (reads[id] = Completer()).future);
      return ref;
    });
    DocumentSnapshot<Map<String, dynamic>> doc(String id, {bool exists = true}) {
      final snap = _MockDocSnapshot();
      when(() => snap.id).thenReturn(id);
      when(() => snap.exists).thenReturn(exists);
      when(() => snap.data()).thenReturn({
        'name': 'Drive $id',
        'location': const GeoPoint(1.5, 103.7),
        'startTime': Timestamp.fromDate(DateTime(2026, 11, 1, 9)),
        'endTime': Timestamp.fromDate(DateTime(2026, 11, 1, 13)),
      });
      return snap;
    }

    final result = EventRepository(firestore: firestore).getEvents(['e1', 'e2', 'gone']);
    await Future<void>.delayed(Duration.zero);

    // Nothing has been answered yet, so every read must already be in flight.
    expect(reads.keys, unorderedEquals(['e1', 'e2', 'gone']));
    reads['gone']!.complete(doc('gone', exists: false));
    reads['e2']!.complete(doc('e2'));
    reads['e1']!.complete(doc('e1'));

    final byId = await result;
    expect(byId['e1']?.name, 'Drive e1');
    expect(byId['e2']?.name, 'Drive e2');
    expect(byId['gone'], isNull);
  });
}
