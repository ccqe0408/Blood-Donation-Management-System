import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import '../models/models.dart';

/// Another account already holds this IC or passport number.
class IdentityTakenException implements Exception {
  @override
  String toString() => 'identity-taken';
}

class UserRepository {
  final FirebaseFirestore _firestore;

  UserRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference get _usersRef => _firestore.collection('users');

  Future<UserModel?> getUser(String userId) async {
    final doc = await _usersRef.doc(userId).get();
    if (!doc.exists) return null;
    return UserModel.fromFirestore(doc);
  }

  /// The profile as it changes; null once the server says there is none. With
  /// no connection a profile not kept on the phone is unknown, not missing,
  /// so nothing is sent until the server answers. Nor does a profile being
  /// created count before the server has taken it: it may yet refuse an IC
  /// another account holds.
  Stream<UserModel?> userStream(String userId) {
    var missing = false;
    return _usersRef
        .doc(userId)
        .snapshots(includeMetadataChanges: true)
        .where((doc) {
          if (!doc.exists) return !doc.metadata.isFromCache && (missing = true);
          if (missing && doc.metadata.hasPendingWrites) return false;
          missing = false;
          return true;
        })
        .map((doc) => doc.exists ? UserModel.fromFirestore(doc) : null)
        .distinct();
  }

  DocumentReference<Map<String, dynamic>> _identity(String id) => _firestore.collection('identities').doc(id);

  DocumentReference<Map<String, dynamic>> _bloodNumber(String bloodNo) => _firestore.collection('bloodNumbers').doc(bloodNo);

  /// BD- and six hex digits, which the security rules also check.
  static String drawBloodNo([Random? random]) {
    final r = random ?? Random.secure();
    return 'BD-${List.generate(6, (_) => r.nextInt(16).toRadixString(16).toUpperCase()).join()}';
  }

  /// Creates the profile together with its IC/passport and blood number
  /// register entries; the security rules refuse the lot when another account
  /// holds either. A blood number already taken is drawn again.
  Future<void> createUser(UserModel user, {String Function() draw = drawBloodNo}) async {
    for (var attempt = 0; attempt < 5; attempt++) {
      final bloodNo = draw();
      final entry = {'userId': user.id, 'createdAt': FieldValue.serverTimestamp()};
      final batch = _firestore.batch()
        ..set(_usersRef.doc(user.id), user.copyWith(bloodNo: bloodNo).toFirestore())
        ..set(_identity(user.identityId), entry)
        ..set(_bloodNumber(bloodNo), entry);
      try {
        await batch.commit();
        return;
      } on FirebaseException catch (e) {
        if (e.code != 'permission-denied') rethrow;
        if (!await _bloodNumberTaken(bloodNo)) throw IdentityTakenException();
      }
    }
    throw FirebaseException(plugin: 'cloud_firestore', code: 'aborted', message: 'No free blood number was found.');
  }

  /// An entry held by someone else cannot be read; a free number reads as missing.
  Future<bool> _bloodNumberTaken(String bloodNo) async {
    try {
      return (await _bloodNumber(bloodNo).get()).exists;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') return true;
      rethrow;
    }
  }

  /// Adds the register entry for an account made before entries existed. Left
  /// alone when another account already holds the number.
  Future<void> ensureIdentity(UserModel user) async {
    if (user.icPassport.isNotEmpty) await _ensureEntry(_identity(user.identityId), user.id);
    final bloodNo = user.bloodNo ?? '';
    if (bloodNo.isNotEmpty) await _ensureEntry(_bloodNumber(bloodNo), user.id);
  }

  Future<void> _ensureEntry(DocumentReference<Map<String, dynamic>> ref, String userId) async {
    try {
      if ((await ref.get()).data()?['userId'] == userId) return;
    } on FirebaseException {
      // Missing entries cannot be read; fall through and add it.
    }
    try {
      await ref.set({'userId': userId, 'createdAt': FieldValue.serverTimestamp()});
    } on FirebaseException catch (e) {
      // Held by another account.
      debugPrint('Register: ${ref.path} could not be added (${e.code})');
    }
  }

  Future<void> updateUser(String userId, Map<String, dynamic> data) {
    return _usersRef.doc(userId).set(data, SetOptions(merge: true));
  }

  Future<void> updateFcmToken(String userId, String token) {
    return _usersRef.doc(userId).update({'fcmToken': token});
  }

  Future<void> updateLocation(String userId, GeoPoint location) {
    return _usersRef.doc(userId).update({'location': location});
  }

  /// Records that the donor agreed to the current privacy notice, at the
  /// server's time.
  Future<void> acceptPrivacyNotice(String userId) {
    return _usersRef.doc(userId).update({
      'privacyConsentVersion': PrivacyNotice.version,
      'privacyConsentAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateReminders(String userId, bool enabled) {
    return _usersRef.doc(userId).update({'remindersEnabled': enabled});
  }

  Future<void> updateLanguage(String userId, String language) {
    return _usersRef.doc(userId).update({'language': language});
  }

  /// Deletes the profile and the donor's notifications, and releases its
  /// IC/passport so the person can register again later. What still stops
  /// them donating (donorLimits) and the blood number stay.
  Future<void> deleteUser(String userId) async {
    await _deleteNotifications(userId);
    final user = await getUser(userId);
    if (user != null && user.icPassport.isNotEmpty) {
      try {
        await _identity(user.identityId).delete();
      } on FirebaseException {
        // No entry of this account's to release.
      }
    }
    await _usersRef.doc(userId).delete();
  }

  /// The donor's own notifications go with the account. Until the rules that
  /// allow it are live, a refusal must not stop the account being deleted.
  Future<void> _deleteNotifications(String userId) async {
    try {
      final inbox = await _usersRef.doc(userId).collection('notifications').get();
      for (var i = 0; i < inbox.docs.length; i += 400) {
        final batch = _firestore.batch();
        for (final doc in inbox.docs.skip(i).take(400)) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      }
    } on FirebaseException {
      // Left behind; nothing else reads them once the account is gone.
    }
  }
}
