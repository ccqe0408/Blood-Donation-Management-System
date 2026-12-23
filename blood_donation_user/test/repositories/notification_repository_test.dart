// ignore_for_file: subtype_of_sealed_class
import 'dart:async';

import 'package:blood_donation_user/models/models.dart';
import 'package:blood_donation_user/repositories/notification_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockFirestore extends Mock implements FirebaseFirestore {}

class _MockCollection extends Mock implements CollectionReference<Map<String, dynamic>> {}

class _MockDocRef extends Mock implements DocumentReference<Map<String, dynamic>> {}

class _MockQuery extends Mock implements Query<Map<String, dynamic>> {}

class _MockQuerySnapshot extends Mock implements QuerySnapshot<Map<String, dynamic>> {}

class _MockQueryDocSnapshot extends Mock implements QueryDocumentSnapshot<Map<String, dynamic>> {}

class _MockDocSnapshot extends Mock implements DocumentSnapshot<Map<String, dynamic>> {}

/// A fake Firestore holding one donor's notification list. Every network read of
/// a shared notification document is held open until the test releases it, so a
/// test can see how many reads are in flight at the same time.
class _Harness {
  _Harness() {
    final users = _MockCollection();
    final userDoc = _MockDocRef();
    final userNotifs = _MockCollection();
    final ordered = _MockQuery();
    final shared = _MockCollection();

    when(() => firestore.collection('users')).thenReturn(users);
    when(() => users.doc('u1')).thenReturn(userDoc);
    when(() => userDoc.collection('notifications')).thenReturn(userNotifs);
    when(() => userNotifs.orderBy('receivedAt', descending: true)).thenReturn(ordered);
    when(() => ordered.snapshots()).thenAnswer((_) => _stubs.stream);

    when(() => firestore.collection('notifications')).thenReturn(shared);
    when(() => shared.doc(any())).thenAnswer((inv) => _sharedRef(inv.positionalArguments.first as String));
  }

  final firestore = _MockFirestore();
  final _stubs = StreamController<QuerySnapshot<Map<String, dynamic>>>();

  /// Shared notification documents already in the device's local cache.
  final cached = <String>{};

  /// Network reads of shared notification documents that have started.
  final networkReads = <String, Completer<DocumentSnapshot<Map<String, dynamic>>>>{};

  /// Shared notification documents that have been deleted.
  final missing = <String>{};

  /// Cached documents deleted on the server since they were cached.
  final deletedOnServer = <String>{};

  _MockDocRef _sharedRef(String id) {
    final ref = _MockDocRef();
    when(() => ref.get(any())).thenAnswer((inv) {
      final options = inv.positionalArguments.isEmpty ? null : inv.positionalArguments.first as GetOptions?;
      if (options?.source == Source.cache) {
        return cached.contains(id)
            ? Future.value(_sharedDoc(id, ref))
            : Future.error(FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'));
      }
      final read = networkReads[id] = Completer();
      return read.future.then((_) => _sharedDoc(id, ref, fromServer: true));
    });
    return ref;
  }

  _MockDocSnapshot _sharedDoc(String id, _MockDocRef ref, {bool fromServer = false}) {
    final doc = _MockDocSnapshot();
    when(() => doc.id).thenReturn(id);
    when(() => doc.reference).thenReturn(ref);
    when(() => doc.exists).thenReturn(!missing.contains(id) && !(fromServer && deletedOnServer.contains(id)));
    when(() => doc.data()).thenReturn({
      'title': 'Title $id',
      'body': 'Body $id',
      'type': 'event',
      'priority': 'normal',
      'createdAt': Timestamp.fromDate(DateTime(2026, 10, 1)),
    });
    return doc;
  }

  /// Emits the donor's notification list, newest first, as Firestore would.
  void emitStubs(List<String> ids, {Set<String> read = const {}}) {
    final snapshot = _MockQuerySnapshot();
    final docs = [
      for (final id in ids)
        () {
          final doc = _MockQueryDocSnapshot();
          when(() => doc.id).thenReturn(id);
          when(() => doc.data()).thenReturn({'read': read.contains(id), 'receivedAt': Timestamp.now()});
          return doc;
        }(),
    ];
    when(() => snapshot.docs).thenReturn(docs);
    _stubs.add(snapshot);
  }

  /// Answers every held network read, last-listed first, round after round until
  /// none is left - however the repository chooses to issue them.
  Future<void> answerAllReads() async {
    while (true) {
      await _settle();
      final pending = [for (final e in networkReads.entries) if (!e.value.isCompleted) e.key];
      if (pending.isEmpty) return;
      for (final id in pending.reversed) {
        networkReads[id]!.complete(_MockDocSnapshot());
      }
    }
  }

  // Not awaited: a listener stuck on an unanswered read would never see "done".
  void close() => _stubs.close();
}

Future<void> _settle() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  setUpAll(() => registerFallbackValue(const GetOptions()));

  late _Harness h;
  late NotificationRepository repo;

  setUp(() {
    h = _Harness();
    repo = NotificationRepository(firestore: h.firestore);
  });

  tearDown(() => h.close());

  test('requests every shared notification at once rather than one after another', () async {
    final sub = repo.userNotificationsStream('u1').listen((_) {});
    h.emitStubs(['n1', 'n2', 'n3']);
    await _settle();

    // None of the reads has been answered yet, so all three must already be in
    // flight; awaiting them in turn would leave only n1 started.
    expect(h.networkReads.keys, unorderedEquals(['n1', 'n2', 'n3']));
    await h.answerAllReads();
    await sub.cancel();
  });

  test('keeps the newest-first order and per-donor read flag whatever order reads finish in', () async {
    final emitted = <List<AppNotificationModel>>[];
    final sub = repo.userNotificationsStream('u1').listen(emitted.add);
    h.emitStubs(['n1', 'n2', 'n3'], read: {'n2'});
    await h.answerAllReads();
    await _settle();

    expect(emitted, hasLength(1));
    expect(emitted.single.map((n) => n.id), ['n1', 'n2', 'n3']);
    expect(emitted.single.map((n) => n.read), [false, true, false]);
    await sub.cancel();
  });

  test('reads already-cached notifications locally instead of over the network', () async {
    h.cached.add('n1');
    final emitted = <List<AppNotificationModel>>[];
    final sub = repo.userNotificationsStream('u1').listen(emitted.add);
    h.emitStubs(['n1', 'n2']);
    await h.answerAllReads();
    await _settle();

    // n1 is shown from the cache first; n2 had to be fetched before showing.
    expect(emitted.first.map((n) => n.id), ['n1', 'n2']);
    expect(emitted.last.map((n) => n.id), ['n1', 'n2']);
    await sub.cancel();
  });

  test('leaves out a notification whose shared document has been deleted', () async {
    h.missing.add('n2');
    final emitted = <List<AppNotificationModel>>[];
    final sub = repo.userNotificationsStream('u1').listen(emitted.add);
    h.emitStubs(['n1', 'n2']);
    await h.answerAllReads();
    await _settle();

    expect(emitted.single.map((n) => n.id), ['n1']);
    await sub.cancel();
  });

  test('drops a cached notification once the server says it was deleted', () async {
    h.cached.addAll(['n1', 'n2']);
    h.deletedOnServer.add('n2');
    final emitted = <List<AppNotificationModel>>[];
    final sub = repo.userNotificationsStream('u1').listen(emitted.add);
    h.emitStubs(['n1', 'n2']);
    await h.answerAllReads();
    await _settle();

    expect(emitted.first.map((n) => n.id), ['n1', 'n2']);
    expect(emitted.last.map((n) => n.id), ['n1']);
    await sub.cancel();
  });

  test('checks each cached notification against the server only once', () async {
    h.cached.add('n1');
    final sub = repo.userNotificationsStream('u1').listen((_) {});
    h.emitStubs(['n1']);
    await h.answerAllReads();
    h.networkReads.clear();
    h.emitStubs(['n1'], read: {'n1'});
    await h.answerAllReads();

    expect(h.networkReads, isEmpty);
    await sub.cancel();
  });

  test('the unread badge clears when the only unread notification was deleted on the server', () async {
    h.cached.add('n1');
    h.deletedOnServer.add('n1');
    final counts = <int>[];
    final sub = repo.unreadCountStream('u1').listen(counts.add);
    h.emitStubs(['n1']);
    await h.answerAllReads();
    await _settle();

    expect(counts, [1, 0]);
    await sub.cancel();
  });

  test('the unread badge counts only notifications the donor can actually see', () async {
    h.missing.add('n2');
    final counts = <int>[];
    final sub = repo.unreadCountStream('u1').listen(counts.add);
    h.emitStubs(['n1', 'n2', 'n3'], read: {'n3'});
    await h.answerAllReads();
    await _settle();

    // n2's content was deleted, so it is not listed - and must not be counted.
    expect(counts.last, 1);
    await sub.cancel();
  });
}
