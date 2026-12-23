import 'package:cloud_firestore/cloud_firestore.dart';

/// One entry in a donation record's history, as the donor sees it: when it
/// was recorded, corrected or cancelled, what changed and why.
class RecordChange {
  /// 'created', 'edited' or 'cancelled'.
  final String action;
  final DateTime? at;
  final String? reason;

  /// Field name to its value before and after. Staff notes are left out.
  final Map<String, ({Object? from, Object? to})> changes;
  const RecordChange({required this.action, this.at, this.reason, this.changes = const {}});

  /// The fields a donor may see; notes are for staff only.
  static const donorFields = ['bloodType', 'volumeMl', 'donationType', 'eventName'];

  /// Null for an edit that only touched staff notes: the donor is not shown it.
  static RecordChange? fromMap(Map<String, dynamic> data) {
    final action = data['action'] as String? ?? 'created';
    final raw = data['changes'] as Map<String, dynamic>? ?? const {};
    final changes = {
      for (final field in donorFields)
        if (raw[field] is Map) field: (from: (raw[field] as Map)['from'] as Object?, to: (raw[field] as Map)['to'] as Object?),
    };
    if (action == 'edited' && changes.isEmpty) return null;
    final reason = (data['reason'] as String? ?? '').trim();
    return RecordChange(
      action: action,
      at: (data['at'] as Timestamp?)?.toDate(),
      reason: reason.isEmpty ? null : reason,
      changes: changes,
    );
  }
}
