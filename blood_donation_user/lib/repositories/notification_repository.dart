import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/models.dart';

class NotificationRepository {
  final FirebaseFirestore _firestore;

  NotificationRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  /// Shared notifications already checked against the server this session.
  final _verified = <String>{};

  /// Corrections already seen: a new one means an earlier notice was
  /// withdrawn, so the cached ones are checked again.
  final _corrections = <String>{};

  Stream<List<AppNotificationModel>> userNotificationsStream(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('notifications')
        .orderBy('receivedAt', descending: true)
        .snapshots()
        .asyncExpand((userNotifsSnapshot) => _resolve(userNotifsSnapshot.docs));
  }

  /// Emits the list straight away from what is cached, then - if any of it came
  /// from the cache - once more after checking those against the server, so a
  /// notification withdrawn or deleted on the server is not shown as it was.
  Stream<List<AppNotificationModel>> _resolve(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> userNotifDocs,
  ) async* {
    // Fetched together, not one after another: each read is a round trip to
    // the database, so awaiting them in turn cost (count x round trip).
    final reads = await Future.wait(
      userNotifDocs.map((userNotifDoc) => _getNotification(userNotifDoc.id)),
    );
    final notifDocs = [for (final r in reads) r.doc];
    for (final d in notifDocs) {
      if (d.exists && d.data()?['type'] == 'correction' && _corrections.add(d.id)) _verified.clear();
    }
    yield _build(notifDocs, userNotifDocs);

    final unchecked = [
      for (var i = 0; i < reads.length; i++)
        if (reads[i].fromCache && !_verified.contains(notifDocs[i].id)) i,
    ];
    if (unchecked.isEmpty) return;
    var changed = false;
    await Future.wait(unchecked.map((i) async {
      try {
        final fresh = await notifDocs[i].reference.get(const GetOptions(source: Source.server));
        _verified.add(fresh.id);
        if (fresh.exists != notifDocs[i].exists || !_sameContent(fresh, notifDocs[i], userNotifDocs[i])) {
          notifDocs[i] = fresh;
          changed = true;
        }
      } on FirebaseException {
        // Offline: keep the cached copy and check again next time.
      }
    }));
    if (changed) yield _build(notifDocs, userNotifDocs);
  }

  static bool _sameContent(DocumentSnapshot a, DocumentSnapshot b, DocumentSnapshot userDoc) =>
      !a.exists || AppNotificationModel.fromFirestore(a, userDoc) == AppNotificationModel.fromFirestore(b, userDoc);

  List<AppNotificationModel> _build(
    List<DocumentSnapshot<Map<String, dynamic>>> notifDocs,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> userNotifDocs,
  ) => [
        for (var i = 0; i < notifDocs.length; i++)
          if (notifDocs[i].exists) AppNotificationModel.fromFirestore(notifDocs[i], userNotifDocs[i]),
      ];

  /// Shared notification documents change only when the blood bank withdraws
  /// one, so a cached copy is shown at once and checked afterwards; only
  /// documents not cached yet need a network read before showing.
  Future<({DocumentSnapshot<Map<String, dynamic>> doc, bool fromCache})> _getNotification(String id) async {
    final ref = _firestore.collection('notifications').doc(id);
    try {
      final cached = await ref.get(const GetOptions(source: Source.cache));
      if (cached.exists) return (doc: cached, fromCache: true);
    } on FirebaseException {
      // Not in the local cache yet.
    }
    final fetched = await ref.get();
    _verified.add(id);
    return (doc: fetched, fromCache: false);
  }

  Future<void> markAsRead(String userId, String notificationId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('notifications')
        .doc(notificationId)
        .update({'read': true});
  }

  Future<void> markAllAsRead(String userId) async {
    final snapshot = await _firestore
        .collection('users')
        .doc(userId)
        .collection('notifications')
        .where('read', isEqualTo: false)
        .get();
    final batch = _firestore.batch();
    for (final doc in snapshot.docs) {
      batch.update(doc.reference, {'read': true});
    }
    await batch.commit();
  }

  /// Counted from the same list the notifications screen shows, so a delivery
  /// whose shared notification was deleted never leaves a badge behind.
  Stream<int> unreadCountStream(String userId) =>
      userNotificationsStream(userId).map((list) => list.where((n) => !n.read).length).distinct();
}
