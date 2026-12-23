import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/donor_limit.dart';
import '../models/eligibility.dart';

/// The donor's own deferrals, recorded by staff on site when they could not
/// give blood. Read only: staff record and cancel them.
class DeferralRepository {
  final FirebaseFirestore _firestore;
  DeferralRepository({FirebaseFirestore? firestore}) : _firestore = firestore ?? FirebaseFirestore.instance;

  Query<Map<String, dynamic>> _active(String userId) => _firestore
      .collection('deferrals')
      .where('userId', isEqualTo: userId)
      .where('status', isEqualTo: 'active');

  /// Staff notes and who recorded it are left out: they are not for the donor.
  static Deferral _read(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return Deferral(
      (data['deferredUntil'] as Timestamp?)?.toDate(),
      id: doc.id,
      reason: data['reason'] as String? ?? 'other',
      at: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  /// Every deferral that was not cancelled, over or not, newest first.
  Stream<List<Deferral>> deferralsStream(String userId) => _active(userId)
      .snapshots()
      .map((s) => s.docs.map(_read).toList()..sort((a, b) => b.at!.compareTo(a.at!)));

  Future<List<Deferral>> activeDeferrals(String userId) async {
    final snapshot = await _active(userId).get();
    final deferrals = snapshot.docs.map(_read).toList();
    // Without a connection Firestore answers from what the phone kept, which
    // may miss a deferral: only one that still applies can be trusted.
    if (snapshot.metadata.isFromCache && Deferral.longest(deferrals, DateTime.now()) == null) {
      throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable', message: 'Deferrals could not be checked.');
    }
    return deferrals;
  }

  /// What is kept against the donor's IC or passport, from this account or
  /// one they deleted; nothing kept means nothing holds them back.
  Future<DonorLimit> limit(String identityId) async {
    final doc = await _firestore.collection('donorLimits').doc(identityId).get();
    final limit = DonorLimit.fromMap(doc.data());
    if (doc.metadata.isFromCache && limit == DonorLimit.none) {
      throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable', message: 'Donor limits could not be checked.');
    }
    return limit;
  }

  /// Tells when [limit] may have changed, starting with now. Recording or
  /// cancelling a donation or deferral, and deactivating, all write it.
  Stream<void> limitChanges(String identityId) => _firestore.collection('donorLimits').doc(identityId).snapshots().map((_) {});
}
