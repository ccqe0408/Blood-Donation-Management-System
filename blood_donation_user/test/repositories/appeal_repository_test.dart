// ignore_for_file: subtype_of_sealed_class
import 'package:blood_donation_user/repositories/appeal_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockFirestore extends Mock implements FirebaseFirestore {}

class _MockCollection extends Mock implements CollectionReference<Map<String, dynamic>> {}

class _MockDocRef extends Mock implements DocumentReference<Map<String, dynamic>> {}

class _MockSnapshot extends Mock implements DocumentSnapshot<Map<String, dynamic>> {}

class _MockTransaction extends Mock implements Transaction {}

void main() {
  setUpAll(() => registerFallbackValue((Transaction _) async {}));

  late _MockFirestore firestore;
  late _MockDocRef appealRef;
  late _MockDocRef pledgeRef;
  late _MockTransaction tx;
  late _MockSnapshot appealSnap;

  setUp(() {
    firestore = _MockFirestore();
    final appeals = _MockCollection();
    appealRef = _MockDocRef();
    final pledges = _MockCollection();
    pledgeRef = _MockDocRef();
    tx = _MockTransaction();
    appealSnap = _MockSnapshot();
    when(() => firestore.collection('emergencyAppeals')).thenReturn(appeals);
    when(() => appeals.doc('a1')).thenReturn(appealRef);
    when(() => appealRef.collection('pledges')).thenReturn(pledges);
    when(() => pledges.doc('u2')).thenReturn(pledgeRef);
    when(() => firestore.runTransaction<void>(any())).thenAnswer((inv) async {
      final run = inv.positionalArguments[0] as Future<void> Function(Transaction);
      await run(tx);
    });
    when(() => tx.get(appealRef)).thenAnswer((_) async => appealSnap);
    when(() => tx.set<Map<String, dynamic>>(pledgeRef, any())).thenReturn(tx);
    when(() => tx.update(appealRef, any())).thenReturn(tx);
    when(() => tx.delete(pledgeRef)).thenReturn(tx);
  });

  test('a donor pledges under their own id, with the day they will go, and the count rises', () async {
    when(() => appealSnap.data()).thenReturn({'pledgeCount': 2});
    await AppealRepository(firestore: firestore)
        .pledge('a1', userId: 'u2', fullName: 'Ali', bloodType: 'O-', plannedDate: DateTime(2026, 11, 3));

    final saved = verify(() => tx.set<Map<String, dynamic>>(pledgeRef, captureAny())).captured.single as Map<String, dynamic>;
    expect(saved, containsPair('userId', 'u2'));
    expect(saved, containsPair('bloodType', 'O-'));
    expect(saved['plannedDate'], Timestamp.fromDate(DateTime(2026, 11, 3)));
    expect(saved.containsKey('pledgedAt'), isTrue);
    verify(() => tx.update(appealRef, {'pledgeCount': 3})).called(1);
  });

  test('withdrawing takes one off the count', () async {
    when(() => appealSnap.data()).thenReturn({'pledgeCount': 3});
    await AppealRepository(firestore: firestore).withdrawPledge('a1', 'u2');
    verify(() => tx.delete(pledgeRef)).called(1);
    verify(() => tx.update(appealRef, {'pledgeCount': 2})).called(1);
  });

  test('a pledge from before the count existed leaves it at 0', () async {
    when(() => appealSnap.data()).thenReturn({});
    await AppealRepository(firestore: firestore).withdrawPledge('a1', 'u2');
    verify(() => tx.delete(pledgeRef)).called(1);
    verifyNever(() => tx.update(appealRef, any()));
  });

  test('deleting an account takes back pledges only on open appeals the donor pledged to', () async {
    final appeals = firestore.collection('emergencyAppeals');
    final open = _MockQuery();
    final result = _MockQuerySnapshot();
    final pledged = _MockQueryDoc();
    final notPledged = _MockQueryDoc();
    when(() => appeals.where('status', isEqualTo: 'active')).thenReturn(open);
    when(() => open.get()).thenAnswer((_) async => result);
    when(() => result.docs).thenReturn([pledged, notPledged]);
    when(() => pledged.id).thenReturn('a1');
    when(() => notPledged.id).thenReturn('a2');

    final pledgeSnap = _MockSnapshot();
    when(() => pledgeSnap.exists).thenReturn(true);
    when(() => pledgeRef.get()).thenAnswer((_) async => pledgeSnap);

    final otherRef = _MockDocRef();
    final otherPledges = _MockCollection();
    final otherPledgeRef = _MockDocRef();
    final noPledge = _MockSnapshot();
    when(() => appeals.doc('a2')).thenReturn(otherRef);
    when(() => otherRef.collection('pledges')).thenReturn(otherPledges);
    when(() => otherPledges.doc('u2')).thenReturn(otherPledgeRef);
    when(() => noPledge.exists).thenReturn(false);
    when(() => otherPledgeRef.get()).thenAnswer((_) async => noPledge);
    when(() => appealSnap.data()).thenReturn({'pledgeCount': 1});

    await AppealRepository(firestore: firestore).withdrawOpenPledges('u2');

    verify(() => tx.delete(pledgeRef)).called(1);
    verify(() => tx.update(appealRef, {'pledgeCount': 0})).called(1);
    verifyNever(() => tx.delete(otherPledgeRef));
  });
}

class _MockQuery extends Mock implements Query<Map<String, dynamic>> {}

class _MockQuerySnapshot extends Mock implements QuerySnapshot<Map<String, dynamic>> {}

class _MockQueryDoc extends Mock implements QueryDocumentSnapshot<Map<String, dynamic>> {}
