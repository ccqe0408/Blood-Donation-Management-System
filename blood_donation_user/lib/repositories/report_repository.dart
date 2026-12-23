import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/models.dart';
import 'transactions.dart';

/// What a donor can see and say about one of their donation records: its
/// history, and the report they sent when something in it is wrong.
class ReportRepository {
  final FirebaseFirestore _firestore;
  ReportRepository({FirebaseFirestore? firestore}) : _firestore = firestore ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _report(String recordId) => _firestore.collection('donationReports').doc(recordId);

  /// Newest first, leaving out edits that only touched staff notes.
  Stream<List<RecordChange>> historyStream(String recordId) => _firestore
      .collection('donationRecords')
      .doc(recordId)
      .collection('history')
      .orderBy('at', descending: true)
      .snapshots()
      .map((s) => s.docs.map((d) => RecordChange.fromMap(d.data())).whereType<RecordChange>().toList());

  Stream<DonationReport?> reportStream(String recordId) =>
      _report(recordId).snapshots().map((doc) => doc.exists ? DonationReport.fromMap(doc.data()!) : null);

  /// Sends the donor's message. Once an earlier report has been answered, a
  /// new one continues the same log.
  Future<void> send(String recordId, {required String userId, required String message, DateTime? now}) async {
    final sent = now ?? DateTime.now();
    final text = message.trim();
    final fields = {
      'message': text,
      'status': 'submitted',
      'submittedAt': FieldValue.serverTimestamp(),
      'dueAt': Timestamp.fromDate(DonationReport.dueDate(sent)),
    };
    final line = {'kind': 'submitted', 'text': text, 'at': Timestamp.fromDate(sent)};
    final ref = _report(recordId);
    await _firestore.transact<void>((tx) async {
      final existing = await tx.get(ref);
      if (!existing.exists) {
        tx.set(ref, {'recordId': recordId, 'userId': userId, ...fields, 'log': [line]});
        return;
      }
      tx.update(ref, {
        ...fields,
        'log': [...existing.data()!['log'] as List<dynamic>, line],
        for (final answered in ['delayReason', 'outcome', 'reply', 'resolvedAt']) answered: FieldValue.delete(),
      });
    });
  }
}
