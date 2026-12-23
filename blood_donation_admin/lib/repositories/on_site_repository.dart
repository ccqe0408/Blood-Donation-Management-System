import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import 'audit_log.dart';
import 'donor_limit_sync.dart';
import 'donor_notifications.dart';
import 'server_reads.dart';
import 'transactions.dart';

String _switchedOff(String? reason) => 'This donor account is switched off${reason == null ? '' : ': $reason'}. '
    'It can only be switched back on in the web console.';

/// The blood bank has switched this donor's account off.
class DonorSwitchedOffException implements Exception {
  final String? reason;
  const DonorSwitchedOffException([this.reason]);
  @override
  String toString() => _switchedOff(reason);
}

/// The donor as stored now, refusing one whose account, or an earlier account
/// with the same IC or passport, is switched off.
Future<UserModel> activeDonor(FirebaseFirestore firestore, Transaction tx, String userId) async {
  final doc = await tx.getOnce(firestore.collection('users').doc(userId));
  if (!doc.exists) throw Exception('This donor has deleted their account.');
  final donor = UserModel.fromFirestore(doc);
  if (donor.deactivated) throw DonorSwitchedOffException(donor.deactivationReason);
  final limit = DonorLimit.fromData((await tx.getOnce(firestore.collection('donorLimits').doc(donor.identityId))).data());
  if (limit.deactivated) throw const DonorSwitchedOffException();
  return donor;
}

/// Reads whether the donor is already checked in at [eventId] and had booked,
/// and returns the write that checks them in (and, once they have given blood,
/// marks the booking attended).
Future<({bool already, void Function() write})> prepareCheckIn(
  FirebaseFirestore firestore,
  Transaction tx, {
  required String eventId,
  required String userId,
  required String adminId,
  bool attended = false,
  String? overrideReason,
}) async {
  if (eventId.isEmpty) return (already: false, write: () {});
  final ref = firestore.collection('checkIns').doc(CheckInModel.idFor(eventId, userId));
  final bookingRef = firestore.collection('bookings').doc('${userId}_$eventId');
  final already = (await tx.get(ref)).exists;
  final booked = (await tx.get(bookingRef)).data()?['status'] == 'booked';
  return (
    already: already,
    write: () {
      if (!already) {
        tx.set(ref, {
          'eventId': eventId, 'userId': userId, 'checkedInBy': adminId,
          'checkedInAt': FieldValue.serverTimestamp(), 'booked': booked,
          if (overrideReason != null) 'overrideReason': overrideReason,
        });
      }
      if (attended && booked) tx.update(bookingRef, {'attendedAt': FieldValue.serverTimestamp()});
    },
  );
}

/// Reads the donor's check-in and bookings at two events and returns the write
/// that moves their arrival and attendance from [fromId] to [toId], when a
/// donation turns out to have been recorded under the wrong event.
Future<void Function()> prepareMove(
  FirebaseFirestore firestore,
  Transaction tx, {
  required String userId,
  required String fromId,
  required String toId,
  required String adminId,
}) async {
  DocumentReference<Map<String, dynamic>> checkIn(String eventId) => firestore.collection('checkIns').doc(CheckInModel.idFor(eventId, userId));
  DocumentReference<Map<String, dynamic>> booking(String eventId) => firestore.collection('bookings').doc('${userId}_$eventId');
  final arrived = await tx.get(checkIn(fromId));
  final alreadyThere = (await tx.get(checkIn(toId))).exists;
  final oldBooking = await tx.get(booking(fromId));
  final newBooking = await tx.get(booking(toId));
  final booked = newBooking.data()?['status'] == 'booked';
  return () {
    if (arrived.exists) tx.delete(arrived.reference);
    if (!alreadyThere) {
      tx.set(checkIn(toId), {
        'eventId': toId, 'userId': userId, 'checkedInBy': adminId, 'booked': booked,
        'checkedInAt': arrived.data()?['checkedInAt'] ?? FieldValue.serverTimestamp(),
        if (arrived.data()?['overrideReason'] != null) 'overrideReason': arrived.data()!['overrideReason'],
      });
    }
    if (oldBooking.data()?['attendedAt'] != null) tx.update(oldBooking.reference, {'attendedAt': null});
    if (booked) tx.update(newBooking.reference, {'attendedAt': oldBooking.data()?['attendedAt'] ?? FieldValue.serverTimestamp()});
  };
}

/// Whether a donor may give blood, as found on the server just now.
class DonorStatus {
  final UserModel donor;
  /// Switched off by the blood bank: no check-in and no donation at all.
  final bool switchedOff;
  /// Why they should not donate, or null when they may. Staff can still go
  /// ahead for a reason they write down, unless [switchedOff].
  final String? problem;
  /// [problem] when the weight in the profile is left aside, for when the
  /// donor has just been weighed.
  final String? problemBesidesWeight;
  /// What staff must see first: parental consent, a doctor's letter.
  final List<String> papers;
  /// The donor's donations and deferrals this was worked out from.
  final DonorEntries entries;
  const DonorStatus({
    required this.donor, this.switchedOff = false, this.problem, this.problemBesidesWeight, this.papers = const [],
    this.entries = const DonorEntries([], []),
  });

  bool get canDonate => problem == null;

  factory DonorStatus.of(UserModel donor, DonorEntries entries, DonorLimit limit, DateTime on) {
    if (donor.deactivated || limit.deactivated) {
      final off = _switchedOff(donor.deactivationReason);
      return DonorStatus(donor: donor, switchedOff: true, problem: off, problemBesidesWeight: off, entries: entries);
    }
    final latest = entries.latestDonation;
    String? problem({int? weightKg}) => DonorEligibility.reasonNotEligible(
          dateOfBirth: donor.dateOfBirth,
          weightKg: weightKg,
          hasDonatedBefore: latest != null,
          nextEligibleDate: latest == null ? null : DonorLimit.freedBy(latest),
          on: on,
          deferrals: entries.deferrals,
          limit: limit,
        );
    return DonorStatus(
      donor: donor,
      entries: entries,
      papers: DonorEligibility.papersToCheck(dateOfBirth: donor.dateOfBirth, on: on),
      problem: problem(weightKg: donor.weightKg),
      problemBesidesWeight: problem(),
    );
  }
}

/// What happens to donors on the day: arriving (check-in) and being turned
/// away for a while (deferral).
class OnSiteRepository {
  final FirebaseFirestore _firestore;
  OnSiteRepository({FirebaseFirestore? firestore}) : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _checkIns => _firestore.collection('checkIns');
  CollectionReference<Map<String, dynamic>> get _deferrals => _firestore.collection('deferrals');

  /// Whether [donor] may give blood on [on], from the server.
  Future<DonorStatus> statusOf(UserModel donor, {required DateTime on}) async {
    final (entries, limit) = await (
      DonorEntries.load(_firestore, donor.id),
      _firestore.collection('donorLimits').doc(donor.identityId).getFresh(),
    ).wait;
    return DonorStatus.of(donor, entries, DonorLimit.fromData(limit.data()), on);
  }

  Future<CheckInModel?> getCheckIn(String eventId, String userId) async {
    final doc = await _checkIns.doc(CheckInModel.idFor(eventId, userId)).getFresh();
    return doc.exists ? CheckInModel.fromFirestore(doc) : null;
  }

  /// Checks the donor in; false when they were already checked in.
  /// [overrideReason] is why staff let in a donor who may not donate.
  Future<bool> checkIn({required String eventId, required String userId, required String adminId, String? overrideReason}) {
    return _firestore.transact((tx) async {
      await activeDonor(_firestore, tx, userId);
      final checkIn = await prepareCheckIn(_firestore, tx, eventId: eventId, userId: userId, adminId: adminId, overrideReason: overrideReason);
      checkIn.write();
      return !checkIn.already;
    });
  }

  Future<void> undoCheckIn(String eventId, String userId) => _firestore.transact((tx) async {
        final ref = _checkIns.doc(CheckInModel.idFor(eventId, userId));
        if ((await tx.get(ref)).exists) tx.delete(ref);
      });

  Stream<List<CheckInModel>> checkInsStream(String eventId) => _checkIns
      .where('eventId', isEqualTo: eventId)
      .snapshots()
      .map((s) => s.docs.map(CheckInModel.fromFirestore).toList());

  Stream<List<DeferralModel>> eventDeferralsStream(String eventId) => _deferrals
      .where('eventId', isEqualTo: eventId)
      .snapshots()
      .map((s) => s.docs.map(DeferralModel.fromFirestore).where((d) => d.status == 'active').toList());

  /// Records the deferral, checks the donor in at its event, holds it against
  /// their IC or passport, and tells the donor when they may come back.
  Future<void> defer(DeferralModel deferral) async {
    final ref = _deferrals.doc();
    final entries = await DonorEntries.load(_firestore, deferral.userId);
    await _firestore.transact((tx) async {
      final donor = await activeDonor(_firestore, tx, deferral.userId);
      final checkIn = await prepareCheckIn(_firestore, tx,
          eventId: deferral.eventId, userId: deferral.userId, adminId: deferral.recordedBy);
      final saveLimit = await prepareLimitUpdate(_firestore, tx,
          donor: donor, before: entries, after: entries.having(deferral: deferral), adminId: deferral.recordedBy);
      tx.set(ref, deferral.toFirestore());
      checkIn.write();
      saveLimit();
    });

    final (reasonEn, reasonMs) = DeferralModel.reasons[deferral.reason] ?? DeferralModel.reasons['other']!;
    final until = deferral.deferredUntil;
    await notifyDonors(
      _firestore,
      userIds: [deferral.userId],
      type: 'donor_deferred',
      relatedId: ref.id,
      sentBy: deferral.recordedBy,
      message: (
        title: 'Thank you for coming',
        titleMs: 'Terima kasih kerana datang',
        body: until == null
            ? 'You could not donate today ($reasonEn). Please contact the blood bank before donating again.'
            : 'You could not donate today ($reasonEn). You may donate again from ${DateFormat('d MMM yyyy').format(until)}.',
        bodyMs: until == null
            ? 'Anda tidak dapat menderma hari ini ($reasonMs). Sila hubungi pusat darah sebelum menderma semula.'
            : 'Anda tidak dapat menderma hari ini ($reasonMs). Anda boleh menderma semula mulai ${DateFormat('dd/MM/yyyy').format(until)}.',
      ),
    );
  }

  /// Cancels a deferral entered by mistake; the donor may give blood again.
  Future<void> cancelDeferral(DeferralModel deferral, String adminId) async {
    final ref = _deferrals.doc(deferral.id);
    final entries = await DonorEntries.load(_firestore, deferral.userId);
    final left = DonorEntries(entries.donations, entries.deferrals.where((d) => d.id != deferral.id).toList());
    await _firestore.transact((tx) async {
      final stored = (await tx.get(ref)).data();
      if (stored == null || stored['status'] == 'cancelled') return;
      final userDoc = await tx.get(_firestore.collection('users').doc(deferral.userId));
      final donor = userDoc.exists ? UserModel.fromFirestore(userDoc) : null;
      final saveLimit = donor == null
          ? () {}
          : await prepareLimitUpdate(_firestore, tx, donor: donor, before: entries, after: left, adminId: adminId);
      tx.update(ref, {'status': 'cancelled', 'cancelledBy': adminId, 'cancelledAt': FieldValue.serverTimestamp()});
      AuditLog.add(_firestore, tx,
          actorId: adminId, action: 'deferral.cancel', targetType: 'deferral', targetId: deferral.id,
          targetLabel: donor?.fullName ?? '', before: {'status': 'active'}, after: {'status': 'cancelled'});
      saveLimit();
    });
  }
}
