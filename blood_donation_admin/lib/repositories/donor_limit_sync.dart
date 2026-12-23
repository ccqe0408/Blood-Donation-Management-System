import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/models.dart';
import 'server_reads.dart';
import 'transactions.dart';

/// What one donor account has on record: every donation and deferral, read
/// before a transaction, since a transaction cannot run queries.
class DonorEntries {
  final List<DonationRecordModel> donations;
  final List<DeferralModel> deferrals;
  const DonorEntries(this.donations, this.deferrals);

  static Future<DonorEntries> load(FirebaseFirestore firestore, String userId) async {
    final (donations, deferrals) = await (
      firestore.collection('donationRecords').where('userId', isEqualTo: userId).getFresh(),
      firestore.collection('deferrals').where('userId', isEqualTo: userId).getFresh(),
    ).wait;
    return DonorEntries(
      donations.docs.map(DonationRecordModel.fromFirestore).toList(),
      deferrals.docs.map(DeferralModel.fromFirestore).toList(),
    );
  }

  DonorLimit get limit => DonorLimit.from(donations: donations, deferrals: deferrals);

  /// The most recent donation that counts (cancelled records are mistakes).
  DonationRecordModel? get latestDonation {
    final counted = donations.where((d) => d.status != 'cancelled').toList()
      ..sort((a, b) => b.donationDate.compareTo(a.donationDate));
    return counted.firstOrNull;
  }

  /// The entries once [donation] or [deferral] is added, or replaces the one
  /// with its id.
  DonorEntries having({DonationRecordModel? donation, DeferralModel? deferral}) => DonorEntries(
        donation == null ? donations : [...donations.where((d) => d.id != donation.id), donation],
        deferral == null ? deferrals : [...deferrals.where((d) => d.id != deferral.id), deferral],
      );
}

/// Reads the limit held against [donor]'s IC or passport inside [tx] and
/// returns the write that brings it in line with their entries changing from
/// [before] to [after]. All of a transaction's reads come before its writes,
/// hence the two steps.
Future<void Function()> prepareLimitUpdate(
  FirebaseFirestore firestore,
  Transaction tx, {
  required UserModel donor,
  required DonorEntries before,
  required DonorEntries after,
  required String adminId,
}) async {
  final ref = firestore.collection('donorLimits').doc(donor.identityId);
  final next = DonorLimit.fromData((await tx.getOnce(ref)).data()).updated(before: before.limit, after: after.limit);
  return () => tx.set(ref, {
        'earliestDate': next.earliestDate == null ? null : Timestamp.fromDate(next.earliestDate!),
        'permanent': next.permanent,
        'deactivated': next.deactivated,
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': adminId,
      });
}
