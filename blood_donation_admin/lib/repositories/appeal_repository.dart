import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/models.dart';
import 'server_reads.dart';

/// Appeals are raised and closed in the web console; on site the admin app
/// shows them, who pledged, and records the donations that count towards them.
class AppealRepository {
  final FirebaseFirestore _firestore;
  AppealRepository({FirebaseFirestore? firestore}) : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _appeals => _firestore.collection('emergencyAppeals');

  Stream<List<AppealModel>> appealsStream() {
    return _appeals.orderBy('createdAt', descending: true).snapshots()
        .map((s) => s.docs.map((d) => AppealModel.fromFirestore(d)).toList());
  }

  /// Appeals not closed, unordered so no composite index is needed.
  Stream<List<AppealModel>> openAppealsStream() {
    return _appeals.where('status', isEqualTo: 'active').snapshots()
        .map((s) => s.docs.map((d) => AppealModel.fromFirestore(d)).toList());
  }

  Stream<AppealModel?> appealStream(String appealId) =>
      _appeals.doc(appealId).watch().map((d) => d == null ? null : AppealModel.fromFirestore(d));

  /// Every appeal, from the server now: the closed ones are needed for the
  /// numbers, which are counted over all of them.
  Future<List<AppealModel>> allAppeals() async => (await _appeals.getFresh()).docs.map(AppealModel.fromFirestore).toList();

  /// Which of [appealIds] the donor has pledged to.
  Future<Set<String>> pledgedAmong(Iterable<String> appealIds, String userId) async {
    final ids = appealIds.toList();
    final pledges = await Future.wait(ids.map((id) => _appeals.doc(id).collection('pledges').doc(userId).getFresh()));
    return {for (final (i, p) in pledges.indexed) if (p.exists) ids[i]};
  }

  /// Donors who pledged to [appealId], soonest planned day first.
  Stream<List<Map<String, dynamic>>> pledgesStream(String appealId) {
    return _appeals.doc(appealId).collection('pledges').snapshots()
        .map((s) => s.docs.map((d) => d.data()).toList()
          ..sort((a, b) => ((a['plannedDate'] as Timestamp?)?.toDate() ?? DateTime(9999))
              .compareTo((b['plannedDate'] as Timestamp?)?.toDate() ?? DateTime(9999))));
  }
}
