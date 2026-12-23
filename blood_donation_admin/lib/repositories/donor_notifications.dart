import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

typedef DonorMessage = ({String title, String body, String titleMs, String bodyMs});

/// Sends [userIds] one notification in English and Malay, and keeps who got it
/// (notificationRecipients) as the web console does, so it can be withdrawn
/// there. Never throws: a missed notification must not undo the record it is
/// about.
Future<void> notifyDonors(
  FirebaseFirestore firestore, {
  required Iterable<String> userIds,
  required DonorMessage message,
  required String type,
  required String relatedId,
  required String sentBy,
}) async {
  final to = userIds.toSet().toList();
  if (to.isEmpty) return;
  try {
    final shared = firestore.collection('notifications').doc();
    final writes = <(DocumentReference<Map<String, dynamic>>, Map<String, dynamic>)>[
      (shared, {
        'title': message.title, 'body': message.body, 'titleMs': message.titleMs, 'bodyMs': message.bodyMs,
        'type': type, 'relatedId': relatedId, 'priority': 'normal', 'targetBloodTypes': null,
        'createdAt': FieldValue.serverTimestamp(),
      }),
      (firestore.collection('notificationRecipients').doc(shared.id), {
        'relatedId': relatedId, 'type': type, 'title': message.title,
        'userIds': to, 'count': to.length, 'sentBy': sentBy, 'sentAt': FieldValue.serverTimestamp(),
      }),
      for (final uid in to)
        (firestore.collection('users').doc(uid).collection('notifications').doc(shared.id),
            {'read': false, 'receivedAt': FieldValue.serverTimestamp()}),
    ];
    // One batch holds 500 writes.
    for (var i = 0; i < writes.length; i += 500) {
      final batch = firestore.batch();
      for (final (ref, data) in writes.skip(i).take(500)) {
        batch.set(ref, data);
      }
      await batch.commit().timeout(const Duration(seconds: 12));
    }
  } catch (e) {
    debugPrint('Failed to notify donors: $e');
  }
}
