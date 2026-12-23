// ignore_for_file: subtype_of_sealed_class
import 'package:blood_donation_user/repositories/user_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../support/fakes.dart';

class _Firestore extends Mock implements FirebaseFirestore {}

class _Collection extends Mock implements CollectionReference<Map<String, dynamic>> {}

class _Ref extends Mock implements DocumentReference<Map<String, dynamic>> {}

class _Snapshot extends Mock implements DocumentSnapshot<Map<String, dynamic>> {}

class _Metadata extends Mock implements SnapshotMetadata {}

class _Batch extends Mock implements WriteBatch {}

void main() {
  late _Firestore firestore;
  late Map<String, _Ref> refs;

  _Ref ref(String path) => refs.putIfAbsent(path, _Ref.new);

  setUp(() {
    firestore = _Firestore();
    refs = {};
    when(() => firestore.collection(any())).thenAnswer((c) {
      final collection = _Collection();
      when(() => collection.doc(any())).thenAnswer((d) => ref('${c.positionalArguments[0]}/${d.positionalArguments[0]}'));
      return collection;
    });
  });

  _Snapshot doc({String? name, bool cached = false, bool pending = false}) {
    final metadata = _Metadata();
    when(() => metadata.isFromCache).thenReturn(cached);
    when(() => metadata.hasPendingWrites).thenReturn(pending);
    final snapshot = _Snapshot();
    when(() => snapshot.metadata).thenReturn(metadata);
    when(() => snapshot.exists).thenReturn(name != null);
    when(() => snapshot.id).thenReturn('u1');
    when(() => snapshot.data()).thenReturn(name == null ? null : {'fullName': name});
    return snapshot;
  }

  Future<List<String?>> names(List<_Snapshot> sent) {
    when(() => ref('users/u1').snapshots(includeMetadataChanges: true)).thenAnswer((_) => Stream.fromIterable(sent));
    return UserRepository(firestore: firestore).userStream('u1').map((u) => u?.fullName).toList();
  }

  test('a profile missing only from the phone is not taken for missing', () async {
    expect(await names([doc(cached: true), doc(name: 'Ali')]), ['Ali']);
    expect(await names([doc(cached: true), doc()]), [null]);
  });

  test('a new profile counts once the server has taken it, not when it is refused', () async {
    expect(await names([doc(), doc(name: 'Ali', pending: true), doc()]), [null]);
    expect(await names([doc(), doc(name: 'Ali', pending: true), doc(name: 'Ali')]), [null, 'Ali']);
  });

  test('an edit shows at once', () async {
    expect(await names([doc(name: 'Ali'), doc(name: 'Abu', pending: true)]), ['Ali', 'Abu']);
  });

  group('registering', () {
    late List<_Batch> batches;

    /// Each commit is refused or goes through, in turn.
    void commits(List<bool> accepted) {
      batches = [];
      when(() => firestore.batch()).thenAnswer((_) {
        final ok = accepted[batches.length];
        final batch = _Batch();
        when(() => batch.commit()).thenAnswer((_) async {
          if (!ok) throw FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied');
        });
        batches.add(batch);
        return batch;
      });
    }

    test('a blood number another donor holds is drawn again', () async {
      commits([false, true]);
      when(() => ref('bloodNumbers/BD-000001').get()).thenThrow(FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'));
      final draws = ['BD-000001', 'BD-000002'];
      await UserRepository(firestore: firestore).createUser(donor(), draw: () => draws.removeAt(0));
      verify(() => batches.last.set<Map<String, dynamic>>(ref('bloodNumbers/BD-000002'), any())).called(1);
      verify(() => batches.last.set<Map<String, dynamic>>(ref('identities/ic_900101015555'), any())).called(1);
    });

    test('an IC another account holds is reported, not retried', () async {
      commits([false]);
      final free = doc();
      when(() => ref('bloodNumbers/BD-000001').get()).thenAnswer((_) async => free);
      await expectLater(UserRepository(firestore: firestore).createUser(donor(), draw: () => 'BD-000001'), throwsA(isA<IdentityTakenException>()));
    });
  });

  test('a drawn blood number has the form the rules ask for', () {
    expect(UserRepository.drawBloodNo(), matches(RegExp(r'^BD-[0-9A-F]{6}$')));
  });
}
