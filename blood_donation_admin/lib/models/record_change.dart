import 'package:cloud_firestore/cloud_firestore.dart';
import 'donation_record_model.dart';

/// One entry in a donation record's history: who recorded, edited or
/// cancelled it, when, why, and for an edit what changed. Entries are only
/// ever added, so the history cannot be rewritten afterwards.
class RecordChange {
  final String id;
  /// 'created', 'edited' or 'cancelled'.
  final String action;
  final String by;
  final DateTime at;
  /// Why it was edited or cancelled, or why staff recorded a donor the
  /// eligibility check warned about.
  final String? reason;
  /// For an edit: field to its value before and after.
  final Map<String, ({Object? from, Object? to})> changes;

  const RecordChange({
    required this.id, required this.action, required this.by, required this.at,
    this.reason, this.changes = const {},
  });

  static const _labels = {
    'bloodType': 'Blood type', 'volumeMl': 'Volume', 'donationType': 'Donation type', 'notes': 'Notes', 'bagNo': 'Bag No',
    'eventName': 'Event',
  };

  /// What the donor sees in their app, with the Malay wording; notes and the
  /// bag number are for staff.
  static const _donorLabelsMs = {'bloodType': 'Jenis darah', 'volumeMl': 'Isipadu', 'donationType': 'Jenis derma', 'eventName': 'Acara'};

  /// The fields staff can edit that differ between [before] and [after].
  static Map<String, ({Object? from, Object? to})> diff(DonationRecordModel before, DonationRecordModel after) {
    String? notes(DonationRecordModel r) => (r.notes ?? '').trim().isEmpty ? null : r.notes!.trim();
    final pairs = <String, (Object?, Object?)>{
      'bloodType': (before.bloodType, after.bloodType),
      'volumeMl': (before.volumeMl, after.volumeMl),
      'donationType': (before.donationType, after.donationType),
      'notes': (notes(before), notes(after)),
      'bagNo': (before.bagNo, after.bagNo),
    };
    return {
      for (final MapEntry(key: field, value: (from, to)) in pairs.entries)
        if (from != to) field: (from: from, to: to),
      // Two events may share a name, so the id says whether it changed.
      if (before.eventId != after.eventId) 'eventName': (from: before.eventName, to: after.eventName),
    };
  }

  static String _show(String field, Object? value) {
    if (value == null) return '(none)';
    if (field == 'volumeMl') return '$value ml';
    if (field == 'donationType') return value == 'component' ? 'Component' : 'Whole blood';
    return '$value';
  }

  /// "Blood type A+ → B+; Volume 350 ml → 450 ml".
  String get changeSummary => changes.entries
      .map((e) => '${_labels[e.key] ?? e.key} ${_show(e.key, e.value.from)} → ${_show(e.key, e.value.to)}')
      .join('; ');

  static String _showMs(String field, Object? value) =>
      field == 'donationType' ? (value == 'component' ? 'Komponen' : 'Darah penuh') : _show(field, value);

  /// What the donor is told was corrected, worded as the web console does; or
  /// null when nothing they can see has changed.
  static ({String en, String ms})? donorSummary(Map<String, ({Object? from, Object? to})> changes) {
    final shown = _donorLabelsMs.keys.where(changes.containsKey).toList();
    if (shown.isEmpty) return null;
    return (
      en: shown.map((f) => '${_labels[f]} ${_show(f, changes[f]!.from)} → ${_show(f, changes[f]!.to)}').join('; '),
      ms: shown.map((f) => '${_donorLabelsMs[f]} ${_showMs(f, changes[f]!.from)} → ${_showMs(f, changes[f]!.to)}').join('; '),
    );
  }

  String get actionLabel => switch (action) {
        'created' => 'Recorded',
        'edited' => 'Edited',
        'cancelled' => 'Cancelled',
        _ => action,
      };

  Map<String, dynamic> toFirestore() => {
        'action': action,
        'by': by,
        'at': FieldValue.serverTimestamp(),
        if (reason != null) 'reason': reason,
        if (changes.isNotEmpty)
          'changes': {for (final e in changes.entries) e.key: {'from': e.value.from, 'to': e.value.to}},
      };

  factory RecordChange.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final changes = (data['changes'] as Map<String, dynamic>?) ?? const {};
    return RecordChange(
      id: doc.id,
      action: data['action'] ?? '',
      by: data['by'] ?? '',
      // Null for a moment while a new entry waits for the server's time.
      at: (data['at'] as Timestamp?)?.toDate() ?? DateTime.now(),
      reason: data['reason'] as String?,
      changes: {
        for (final e in changes.entries)
          e.key: (from: (e.value as Map)['from'], to: (e.value as Map)['to']),
      },
    );
  }
}
