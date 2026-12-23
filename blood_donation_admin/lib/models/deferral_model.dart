import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

/// A donor turned away on site - low haemoglobin, blood pressure and so on -
/// until [deferredUntil], or for good when it is null. A deferral entered by
/// mistake is cancelled, never deleted.
class DeferralModel extends Equatable {
  /// Reason codes as stored, with the English and Malay wording shown to staff
  /// and in the donor's notification.
  static const reasons = <String, (String, String)>{
    'low_haemoglobin': ('Low haemoglobin', 'Hemoglobin rendah'),
    'low_weight': ('Under 45 kg', 'Berat badan kurang 45 kg'),
    'blood_pressure': ('Blood pressure out of range', 'Tekanan darah tidak normal'),
    'unwell': ('Unwell or recent illness', 'Kurang sihat atau baru sembuh'),
    'medication': ('On medication', 'Sedang mengambil ubat'),
    'recent_procedure': ('Recent tattoo, piercing or surgery', 'Baru bertatu, bertindik atau menjalani pembedahan'),
    'recent_travel': ('Recent travel abroad', 'Baru pulang dari luar negara'),
    'other': ('Other', 'Lain-lain'),
  };

  final String id;
  final String userId;
  final String reason;
  final String? notes;
  final DateTime? deferredUntil;
  final String eventId;
  final String? appealId;
  final String recordedBy;
  final DateTime createdAt;
  final String status;

  const DeferralModel({
    required this.id, required this.userId, required this.reason, this.notes,
    required this.deferredUntil, this.eventId = '', this.appealId,
    required this.recordedBy, required this.createdAt, this.status = 'active',
  });

  bool get permanent => deferredUntil == null;

  String get reasonLabel => reasons[reason]?.$1 ?? reason;

  /// Whether this deferral keeps the donor from giving blood on [on]: it is
  /// active and permanent, or [on] is before the day it ends.
  bool blocks(DateTime on) {
    if (status != 'active') return false;
    if (deferredUntil == null) return true;
    final until = DateTime(deferredUntil!.year, deferredUntil!.month, deferredUntil!.day);
    return on.isBefore(until);
  }

  /// The deferral that keeps the donor out longest on [on], or null: a
  /// permanent one first, else the one ending last.
  static DeferralModel? blocking(Iterable<DeferralModel> deferrals, DateTime on) {
    DeferralModel? worst;
    for (final d in deferrals.where((d) => d.blocks(on))) {
      if (d.permanent) return d;
      if (worst == null || d.deferredUntil!.isAfter(worst.deferredUntil!)) worst = d;
    }
    return worst;
  }

  factory DeferralModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return DeferralModel(
      id: doc.id,
      userId: data['userId'] ?? '',
      reason: data['reason'] ?? 'other',
      notes: data['notes'] as String?,
      deferredUntil: (data['deferredUntil'] as Timestamp?)?.toDate(),
      eventId: data['eventId'] ?? '',
      appealId: data['appealId'] as String?,
      recordedBy: data['recordedBy'] ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      status: data['status'] == 'cancelled' ? 'cancelled' : 'active',
    );
  }

  Map<String, dynamic> toFirestore() => {
        'userId': userId,
        'reason': reason,
        'notes': notes,
        'deferredUntil': deferredUntil == null ? null : Timestamp.fromDate(deferredUntil!),
        'eventId': eventId,
        if (appealId != null) 'appealId': appealId,
        'recordedBy': recordedBy,
        'createdAt': FieldValue.serverTimestamp(),
        'status': 'active',
      };

  @override
  List<Object?> get props => [id, userId, reason, notes, deferredUntil, eventId, appealId, recordedBy, createdAt, status];
}
