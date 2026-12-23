import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/models.dart';

/// The activity log shared with the web console (its lib/data/audit-log.ts):
/// who did what, when and why. Entries are only ever added.
class AuditLog {
  AuditLog._();

  static Map<String, dynamic> _entry({
    required String actorId,
    required String action,
    required String targetType,
    required String targetId,
    required String targetLabel,
    Map<String, dynamic>? before,
    Map<String, dynamic>? after,
    String? reason,
  }) => {
        'actorId': actorId, 'action': action, 'targetType': targetType, 'targetId': targetId, 'targetLabel': targetLabel,
        'before': before, 'after': after, 'reason': reason, 'at': FieldValue.serverTimestamp(),
      };

  /// Adds an entry to the transaction that makes the change it is about, so
  /// neither is ever saved without the other.
  static void add(
    FirebaseFirestore firestore,
    Transaction tx, {
    required String actorId,
    required String action,
    required String targetType,
    required String targetId,
    required String targetLabel,
    Map<String, dynamic>? before,
    Map<String, dynamic>? after,
    String? reason,
  }) =>
      tx.set(firestore.collection('auditLog').doc(), _entry(
        actorId: actorId, action: action, targetType: targetType, targetId: targetId, targetLabel: targetLabel,
        before: before, after: after, reason: reason,
      ));

  /// Notes that [actorId] looked at a donor's full IC or passport number.
  /// Offline it is kept on the phone and sent once the connection is back.
  static Future<void> viewedId(FirebaseFirestore firestore, {required String actorId, required UserModel donor}) async {
    try {
      await firestore.collection('auditLog').add(_entry(
        actorId: actorId, action: 'donor.view_id', targetType: 'donor', targetId: donor.id,
        targetLabel: '${donor.bloodNo ?? ''} · ${donor.fullName}',
      ));
    } catch (e) {
      debugPrint('Could not log that an IC number was viewed: $e');
    }
  }

  static Future<void> passwordChanged(FirebaseFirestore firestore, {required String adminId, required String name}) async {
    try {
      await firestore.collection('auditLog').add(_entry(
        actorId: adminId, action: 'admin.password_change', targetType: 'admin', targetId: adminId, targetLabel: name,
      ));
    } catch (e) {
      debugPrint('Could not log the password change: $e');
    }
  }
}
