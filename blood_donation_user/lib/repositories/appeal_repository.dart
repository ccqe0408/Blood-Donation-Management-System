import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/models.dart';
import 'transactions.dart';

class AppealRepository {
  final FirebaseFirestore _firestore;

  AppealRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _appeals => _firestore.collection('emergencyAppeals');

  /// Appeals not closed; the screen leaves out those already met or past their
  /// deadline. Unordered, so no composite index is needed.
  Stream<List<AppealModel>> openAppealsStream() {
    return _appeals
        .where('status', isEqualTo: 'active')
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => AppealModel.fromFirestore(doc)).toList());
  }

  Stream<AppealModel?> appealStream(String appealId) {
    return _appeals
        .doc(appealId)
        .snapshots(includeMetadataChanges: true)
        // Not kept on the phone is not the same as gone: wait for the server.
        .where((doc) => doc.exists || !doc.metadata.isFromCache)
        .map((doc) => doc.exists ? AppealModel.fromFirestore(doc) : null)
        .distinct();
  }

  DocumentReference<Map<String, dynamic>> _pledge(String appealId, String userId) =>
      _appeals.doc(appealId).collection('pledges').doc(userId);

  /// The donor promises to go and donate for the appeal on [plannedDate]. Only
  /// they and the blood bank's staff can see who pledged; everyone sees how
  /// many, as the appeal's count rises in the same transaction.
  Future<void> pledge(String appealId, {
    required String userId,
    required String fullName,
    required String bloodType,
    required DateTime plannedDate,
  }) {
    final appealRef = _appeals.doc(appealId);
    return _firestore.transact<void>((tx) async {
      final appeal = await tx.get(appealRef);
      tx.set(_pledge(appealId, userId), {
        'userId': userId,
        'fullName': fullName,
        'bloodType': bloodType,
        'plannedDate': Timestamp.fromDate(plannedDate),
        'pledgedAt': FieldValue.serverTimestamp(),
      });
      tx.update(appealRef, {'pledgeCount': _count(appeal) + 1});
    }).then((_) => _pledgeChanged.add(appealId));
  }

  /// Moves the donor's pledge to another day; the count stays as it is.
  /// In a transaction, so without a connection it fails rather than waits.
  Future<void> changePledgeDate(String appealId, String userId, DateTime plannedDate) {
    final ref = _pledge(appealId, userId);
    return _firestore.transact<void>((tx) async {
      await tx.get(ref);
      tx.update(ref, {'plannedDate': Timestamp.fromDate(plannedDate)});
    }).then((_) => _pledgeChanged.add(appealId));
  }

  /// Appeals whose pledge this phone just changed: a new day does not touch
  /// the appeal itself, so [myPledgesStream] would not notice.
  final _pledgeChanged = StreamController<String>.broadcast();

  /// Takes the pledge back, and one off the count. A pledge made before the
  /// count existed leaves it at 0 rather than below.
  Future<void> withdrawPledge(String appealId, String userId) {
    final appealRef = _appeals.doc(appealId);
    return _firestore.transact<void>((tx) async {
      final count = _count(await tx.get(appealRef));
      tx.delete(_pledge(appealId, userId));
      if (count > 0) tx.update(appealRef, {'pledgeCount': count - 1});
    }).then((_) => _pledgeChanged.add(appealId));
  }

  /// Takes back the donor's pledges on appeals still open, when they delete
  /// their account, so the counts other donors and the blood bank see stay
  /// true. Pledges on closed appeals are left as the blood bank's history.
  Future<void> withdrawOpenPledges(String userId) async {
    final open = await _appeals.where('status', isEqualTo: 'active').get();
    for (final appeal in open.docs) {
      if ((await _pledge(appeal.id, userId).get()).exists) {
        await withdrawPledge(appeal.id, userId);
      }
    }
  }

  static int _count(DocumentSnapshot<Map<String, dynamic>> appeal) =>
      (appeal.data()?['pledgeCount'] as num?)?.toInt() ?? 0;

  /// How far back [myPledgesStream] looks for appeals that are over.
  static const pledgeHistory = Duration(days: 180);

  /// Every appeal the donor has pledged to, open or ended in the last
  /// [pledgeHistory]. Pledges sit under each appeal, so each is looked up once
  /// and again only when that appeal's pledge count moves.
  Stream<List<PledgedAppeal>> myPledgesStream(String userId) {
    final days = <String, DateTime?>{};
    final seenCount = <String, int>{};
    var appeals = const <AppealModel>[];
    var run = 0;
    StreamSubscription<void>? appealSub;
    StreamSubscription<void>? changeSub;
    late final StreamController<List<PledgedAppeal>> out;

    Future<void> emit() async {
      final mine = ++run;
      final stale = appeals.where((a) => seenCount[a.id] != a.pledgeCount).toList();
      try {
        final found = await Future.wait(stale.map((a) => pledgedDate(a.id, userId)));
        for (var i = 0; i < stale.length; i++) {
          days[stale[i].id] = found[i];
          seenCount[stale[i].id] = stale[i].pledgeCount;
        }
      } catch (e, st) {
        if (!out.isClosed && mine == run) out.addError(e, st);
        return;
      }
      if (out.isClosed || mine != run) return;
      out.add([for (final a in appeals) if (days[a.id] != null) PledgedAppeal(a, days[a.id]!)]);
    }

    out = StreamController<List<PledgedAppeal>>(
      onListen: () {
        appealSub = _appeals
            .where('expiredAt', isGreaterThan: Timestamp.fromDate(DateTime.now().subtract(pledgeHistory)))
            .snapshots()
            .listen((s) {
          appeals = s.docs.map(AppealModel.fromFirestore).toList();
          emit();
        }, onError: out.addError);
        changeSub = _pledgeChanged.stream.listen((id) {
          seenCount.remove(id);
          emit();
        });
      },
      onCancel: () {
        appealSub?.cancel();
        changeSub?.cancel();
      },
    );
    return out.stream;
  }

  /// The appeal's number as the web console shows it, e.g. APL-2026-0012:
  /// counted per year in the order appeals were raised, ties by id.
  Future<String> appealNumber(AppealModel appeal) async {
    final at = appeal.createdAt;
    final (earlier, together) = await (
      _appeals
          .where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(DateTime(at.year)))
          .where('createdAt', isLessThan: Timestamp.fromDate(at))
          .count()
          .get(),
      _appeals.where('createdAt', isEqualTo: Timestamp.fromDate(at)).get(),
    ).wait;
    final tied = together.docs.map((d) => d.id).toList()..sort();
    final n = (earlier.count ?? 0) + (tied.contains(appeal.id) ? tied.indexOf(appeal.id) + 1 : 1);
    return 'APL-${at.year}-${'$n'.padLeft(4, '0')}';
  }

  /// The day the donor pledged to go for the appeal, or null.
  Future<DateTime?> pledgedDate(String appealId, String userId) async {
    final doc = await _pledge(appealId, userId).get();
    return doc.exists ? (doc.data()?['plannedDate'] as Timestamp?)?.toDate() : null;
  }

  /// The day the donor pledged to go, or null when they have not pledged.
  Stream<DateTime?> pledgedDateStream(String appealId, String userId) {
    return _pledge(appealId, userId).snapshots().map((doc) {
      if (!doc.exists) return null;
      return (doc.data()?['plannedDate'] as Timestamp?)?.toDate() ?? DateTime.now();
    });
  }
}
