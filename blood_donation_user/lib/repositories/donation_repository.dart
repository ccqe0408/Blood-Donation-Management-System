import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/models.dart';

class DonationRepository {
  final FirebaseFirestore _firestore;

  DonationRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference get _recordsRef => _firestore.collection('donationRecords');

  Stream<List<DonationRecordModel>> userDonationsStream(String userId) {
    return _recordsRef
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
          final list = snapshot.docs
              .map((doc) => DonationRecordModel.fromFirestore(doc))
              .toList();
          list.sort((a, b) => b.donationDate.compareTo(a.donationDate));
          return list;
        });
  }

  Future<List<DonationRecordModel>> getUserDonations(String userId) async {
    final snapshot = await _recordsRef
        .where('userId', isEqualTo: userId)
        .get();
    final list = snapshot.docs
        .map((doc) => DonationRecordModel.fromFirestore(doc))
        .toList();
    list.sort((a, b) => b.donationDate.compareTo(a.donationDate));
    return list;
  }

  Future<DonationRecordModel?> getLatestDonation(String userId) async {
    final snapshot = await _recordsRef
        .where('userId', isEqualTo: userId)
        .get();
    // A record an admin cancelled was a mistake, not a donation.
    final list = snapshot.docs
        .map((doc) => DonationRecordModel.fromFirestore(doc))
        .where((record) => record.status != 'cancelled')
        .toList();
    if (list.isEmpty) return null;
    list.sort((a, b) => b.donationDate.compareTo(a.donationDate));
    return list.first;
  }
}
