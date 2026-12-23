// ignore_for_file: subtype_of_sealed_class
import 'package:blood_donation_user/repositories/donation_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockFirestore extends Mock implements FirebaseFirestore {}

class _MockCollection extends Mock implements CollectionReference<Map<String, dynamic>> {}

class _MockQuery extends Mock implements Query<Map<String, dynamic>> {}

class _MockQuerySnapshot extends Mock implements QuerySnapshot<Map<String, dynamic>> {}

class _MockQueryDocSnapshot extends Mock implements QueryDocumentSnapshot<Map<String, dynamic>> {}

void main() {
  late DonationRepository repo;

  /// Donor u1's donation records, as Firestore would return them.
  void records(Map<String, Map<String, dynamic>> docs) {
    final firestore = _MockFirestore();
    final collection = _MockCollection();
    final query = _MockQuery();
    when(() => firestore.collection('donationRecords')).thenReturn(collection);
    when(() => collection.where('userId', isEqualTo: 'u1')).thenReturn(query);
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
    when(() => query.get()).thenAnswer((_) async => snapshot);
    repo = DonationRepository(firestore: firestore);
  }

  Map<String, dynamic> donation(DateTime date, {String? status}) => {
        'userId': 'u1',
        'eventId': 'e1',
        'bloodType': 'O+',
        'volumeMl': 450,
        'donationDate': Timestamp.fromDate(date),
        'donationType': 'whole_blood',
        'recordedBy': 'a1',
        'createdAt': Timestamp.fromDate(date),
        if (status != null) 'status': status,
      };

  test('the latest donation ignores a record an admin cancelled', () async {
    records({
      'june': donation(DateTime(2026, 6, 1)),
      'october-mistake': donation(DateTime(2026, 10, 20), status: 'cancelled'),
    });

    final latest = await repo.getLatestDonation('u1');

    expect(latest?.id, 'june');
  });

  test('a donor whose only record was cancelled has no latest donation', () async {
    records({'mistake': donation(DateTime(2026, 10, 20), status: 'cancelled')});

    expect(await repo.getLatestDonation('u1'), isNull);
  });
}
