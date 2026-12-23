import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import 'audit_log.dart';
import 'donor_limit_sync.dart';
import 'donor_notifications.dart';
import 'on_site_repository.dart';
import 'server_reads.dart';
import 'transactions.dart';

/// Why a donation could not be recorded or cancelled, worded for the admin.
class DonationException implements Exception {
  final String message;
  const DonationException(this.message);
  @override
  String toString() => message;
}

/// One page of donation records, newest first. [cursor] fetches the next one;
/// null when there are no more.
typedef DonationPage = ({List<DonationRecordModel> records, DocumentSnapshot? cursor});

class DonationRepository {
  final FirebaseFirestore _firestore;
  DonationRepository({FirebaseFirestore? firestore}) : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _records => _firestore.collection('donationRecords');
  CollectionReference<Map<String, dynamic>> get _appeals => _firestore.collection('emergencyAppeals');

  static final _day = DateFormat('d MMM yyyy');

  /// Records a donation in one transaction with everything that follows from
  /// it: the blood bag's number taken, the donor checked in and their booking
  /// attended, the appeal's unit, and the limit held against their IC. It
  /// needs the server, so nothing is half saved when the signal drops.
  Future<void> createDonationRecord(DonationRecordModel record) async {
    final recordRef = _records.doc(record.id);
    final entries = await DonorEntries.load(_firestore, record.userId);
    final reachedTarget = await _firestore.transact<bool>((tx) async {
      final donor = await activeDonor(_firestore, tx, record.userId);
      final takeBag = await _prepareBag(tx, record, adminId: record.recordedBy);
      final checkIn = await prepareCheckIn(_firestore, tx,
          eventId: record.eventId, userId: record.userId, adminId: record.recordedBy, attended: true);
      final appealRef = record.appealId == null ? null : _appeals.doc(record.appealId);
      final appeal = appealRef == null ? null : (await tx.get(appealRef)).data();
      final saveLimit = await prepareLimitUpdate(_firestore, tx,
          donor: donor, before: entries, after: entries.having(donation: record), adminId: record.recordedBy);
      var reached = false;
      if (appealRef != null) {
        if (appeal == null) throw const DonationException('This appeal no longer exists.');
        final compatible = List<String>.from(appeal['compatibleBloodTypes'] ?? const []);
        if (compatible.isNotEmpty && !compatible.contains(record.bloodType)) {
          throw DonationException('${record.bloodType} blood cannot be used for this '
              '${appeal['bloodType'] ?? ''} appeal. Record it at an event instead.');
        }
        final collected = (appeal['unitsCollected'] as num?)?.toInt() ?? 0;
        final needed = (appeal['unitsNeeded'] as num?)?.toInt() ?? 0;
        tx.update(appealRef, {'unitsCollected': collected + 1});
        reached = needed > 0 && collected < needed && collected + 1 >= needed;
      }
      tx.set(recordRef, {
        'userId': record.userId, 'eventId': record.eventId, 'bloodType': record.bloodType,
        'volumeMl': record.volumeMl, 'donationDate': Timestamp.fromDate(record.donationDate),
        'location': record.location, 'eventName': record.eventName,
        'donationType': record.donationType,
        'nextEligibleDate': record.nextEligibleDate != null ? Timestamp.fromDate(record.nextEligibleDate!) : null,
        'notes': record.notes,
        'recordedBy': record.recordedBy, 'createdAt': FieldValue.serverTimestamp(),
        'status': 'active',
        if (record.appealId != null) 'appealId': record.appealId,
        if (record.eligibilityIssue != null) 'eligibilityIssue': record.eligibilityIssue,
        if (record.overrideReason != null) 'overrideReason': record.overrideReason,
        if (record.weightKg != null) 'weightKg': record.weightKg,
        if (record.haemoglobin != null) 'haemoglobin': record.haemoglobin,
        if (record.bpSystolic != null) 'bpSystolic': record.bpSystolic,
        if (record.bpDiastolic != null) 'bpDiastolic': record.bpDiastolic,
        if (record.bagNo != null) 'bagNo': record.bagNo,
      });
      tx.set(recordRef.collection('history').doc(), RecordChange(
        id: '', action: 'created', by: record.recordedBy, at: record.createdAt, reason: record.overrideReason,
      ).toFirestore());
      takeBag();
      checkIn.write();
      saveLimit();
      return reached;
    });
    if (reachedTarget) await _announceFulfilled(record.appealId!, record.recordedBy);

    final what = [if (record.bloodType.isNotEmpty) record.bloodType, '${record.volumeMl} ml'].join(' · ');
    await _notify(record.userId, (
      title: 'Donation Recorded Successfully',
      body: '$what at ${record.eventName}. Thank you for your donation!',
      titleMs: 'Derma Darah Berjaya Direkodkan',
      bodyMs: '$what di ${record.eventName}. Terima kasih atas derma anda!',
    ), type: 'donation_recorded', relatedId: record.id, sentBy: record.recordedBy);
  }

  /// Checks that the bag number on [record] is free and returns the write that
  /// takes it. A number is free again once its record was cancelled or given
  /// another bag, so a mistake can be entered afresh.
  Future<void Function()> _prepareBag(Transaction tx, DonationRecordModel record, {required String adminId}) async {
    final bagNo = record.bagNo;
    if (bagNo == null) return () {};
    final ref = _firestore.collection('bloodBags').doc(bagNo);
    final holder = (await tx.get(ref)).data()?['recordId'] as String?;
    if (holder == record.id) return () {};
    if (holder != null) {
      final held = (await tx.get(_records.doc(holder))).data();
      if (held != null && held['status'] != 'cancelled' && held['bagNo'] == bagNo) {
        throw DonationException('Bag $bagNo is already used for another donation. Check the number on the bag.');
      }
    }
    return () => tx.set(ref, {
          'recordId': record.id, 'userId': record.userId, 'createdAt': FieldValue.serverTimestamp(), 'createdBy': adminId,
        });
  }

  /// The record's history, newest first.
  Stream<List<RecordChange>> historyStream(String recordId) {
    return _records.doc(recordId).collection('history')
        .orderBy('at', descending: true)
        .snapshots()
        .map((s) => s.docs.map(RecordChange.fromFirestore).toList());
  }

  Stream<List<DonationRecordModel>> eventDonationsStream(String eventId) => _where('eventId', eventId);

  /// Donations recorded for an appeal, cancelled ones included, newest first.
  Stream<List<DonationRecordModel>> appealDonationsStream(String appealId) => _where('appealId', appealId);

  Stream<List<DonationRecordModel>> _where(String field, String id) => _records
      .where(field, isEqualTo: id)
      .snapshots()
      .map((s) => s.docs.map(DonationRecordModel.fromFirestore).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt)));

  /// Everything [adminId] recorded, cancelled ones included, newest first.
  /// Sorted here: the query needs no composite index.
  Stream<List<DonationRecordModel>> recordedByStream(String adminId) => _records
      .where('recordedBy', isEqualTo: adminId)
      .snapshots()
      .map((s) => s.docs.map(DonationRecordModel.fromFirestore).toList()..sort((a, b) => b.donationDate.compareTo(a.donationDate)));

  /// The latest few that count; cancelled ones are mistakes and left out.
  Stream<List<DonationRecordModel>> recentDonationsStream({int count = 5}) => _records
      .orderBy('donationDate', descending: true)
      .limit(count * 2)
      .snapshots()
      .map((s) => s.docs.map(DonationRecordModel.fromFirestore).where((d) => d.status != 'cancelled').take(count).toList());

  /// All donations, [size] at a time from [after].
  Future<DonationPage> donationsPage({DocumentSnapshot? after, int size = 30}) async {
    var query = _records.orderBy('donationDate', descending: true).limit(size);
    if (after != null) query = query.startAfterDocument(after);
    final s = await query.getFresh();
    return (
      records: s.docs.map(DonationRecordModel.fromFirestore).toList(),
      cursor: s.docs.length < size ? null : s.docs.last,
    );
  }

  /// The record, live; null when it does not exist.
  Stream<DonationRecordModel?> donationStream(String id) =>
      _records.doc(id).watch().map((d) => d == null ? null : DonationRecordModel.fromFirestore(d));

  /// The donor's report that something is wrong with this record, if any.
  Stream<DonationReport?> reportStream(String recordId) => _firestore
      .collection('donationReports')
      .doc(recordId)
      .snapshots()
      .map((d) => d.exists ? DonationReport.fromData(d.data()!) : null);

  static String _label(UserModel? donor, String eventName) =>
      [donor?.fullName ?? '', eventName].where((s) => s.isNotEmpty).join(' · ');

  Future<UserModel?> _donor(Transaction tx, String userId) async {
    final doc = await tx.get(_firestore.collection('users').doc(userId));
    return doc.exists ? UserModel.fromFirestore(doc) : null;
  }

  /// Saves staff's corrections to [before] and adds them, with [reason], to
  /// the record's history and the activity log. A record moves only to another
  /// event on the day of the donation, and the donor's check-in and attendance
  /// move with it. A donation given for an appeal
  /// can only take a blood type the appeal can use. The donor is told what
  /// changed and why, unless only staff's own details did.
  Future<void> updateDonationRecord(DonationRecordModel before, DonationRecordModel record,
      {required String reason, required String adminId}) async {
    final changes = RecordChange.diff(before, record);
    if (changes.isEmpty) return;
    final recordRef = _records.doc(record.id);
    final entries = await DonorEntries.load(_firestore, record.userId);
    final moved = before.eventId != record.eventId;
    if (moved && entries.donations.any((d) => d.id != record.id && d.eventId == record.eventId && d.status != 'cancelled')) {
      throw DonationException('This donor already has a donation recorded at ${record.eventName}.');
    }
    await _firestore.transact((tx) async {
      final stored = (await tx.get(recordRef)).data();
      if (stored == null) throw const DonationException('This record no longer exists.');
      if (stored['status'] == 'cancelled') {
        throw const DonationException('This record has been cancelled and can no longer be edited.');
      }
      if (record.appealId != null && changes.containsKey('bloodType')) {
        final appeal = (await tx.get(_appeals.doc(record.appealId))).data();
        final compatible = List<String>.from(appeal?['compatibleBloodTypes'] ?? const []);
        if (compatible.isNotEmpty && !compatible.contains(record.bloodType)) {
          throw DonationException('${record.bloodType} blood cannot be used for this '
              '${appeal?['bloodType'] ?? ''} appeal, which this donation was given for.');
        }
      }
      if (moved) {
        if (stored['eventId'] != before.eventId) throw const DonationException('Someone else has just changed the event. Open the record again.');
        final doc = await tx.get(_firestore.collection('events').doc(record.eventId));
        final event = doc.exists ? EventModel.fromFirestore(doc) : null;
        if (event == null || event.voided || event.status == 'cancelled' || !event.runsOn(record.donationDate)) {
          throw DonationException('${record.eventName} did not take place on ${_day.format(record.donationDate)}, the day of this donation.');
        }
      }
      final move = moved
          ? await prepareMove(_firestore, tx, userId: record.userId, fromId: before.eventId, toId: record.eventId, adminId: adminId)
          : () {};
      final donor = await _donor(tx, record.userId);
      final takeBag = changes.containsKey('bagNo') ? await _prepareBag(tx, record, adminId: adminId) : () {};
      // A donor who has deleted their account has no IC here to hold a limit against.
      final saveLimit = donor == null
          ? () {}
          : await prepareLimitUpdate(_firestore, tx,
              donor: donor, before: entries, after: entries.having(donation: record), adminId: adminId);
      tx.update(recordRef, {
        'bloodType': record.bloodType,
        'volumeMl': record.volumeMl,
        'donationType': record.donationType,
        'nextEligibleDate': record.nextEligibleDate != null ? Timestamp.fromDate(record.nextEligibleDate!) : null,
        'notes': record.notes,
        if (changes.containsKey('bagNo')) 'bagNo': record.bagNo,
        if (moved) ...{'eventId': record.eventId, 'eventName': record.eventName, 'location': record.location},
        'updatedBy': adminId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      tx.set(recordRef.collection('history').doc(),
          RecordChange(id: '', action: 'edited', by: adminId, at: DateTime.now(), reason: reason, changes: changes).toFirestore());
      AuditLog.add(_firestore, tx,
          actorId: adminId, action: 'donation.edit', targetType: 'donation', targetId: record.id,
          targetLabel: _label(donor, record.eventName), reason: reason,
          before: {for (final e in changes.entries) e.key: e.value.from},
          after: {for (final e in changes.entries) e.key: e.value.to});
      takeBag();
      move();
      saveLimit();
    });

    final summary = RecordChange.donorSummary(changes);
    if (summary == null) return;
    final day = _day.format(record.donationDate);
    await _notify(record.userId, (
      title: 'Donation Record Updated',
      body: 'Your donation on $day at ${record.eventName} was corrected: ${summary.en}. Reason: $reason',
      titleMs: 'Rekod Derma Dikemaskini',
      bodyMs: 'Derma anda pada $day di ${record.eventName} telah dibetulkan: ${summary.ms}. Sebab: $reason',
    ), type: 'donation_updated', relatedId: record.id, sentBy: adminId);
  }

  /// Cancels a record entered by mistake. A record that counts towards an
  /// appeal gives its unit back in the same transaction - but not one the lab
  /// result already took off the appeal's progress.
  Future<void> cancelDonationRecord(DonationRecordModel record, {required String reason, required String adminId}) async {
    final recordRef = _records.doc(record.id);
    final entries = await DonorEntries.load(_firestore, record.userId);
    final cancelled = await _firestore.transact<bool>((tx) async {
      final data = (await tx.get(recordRef)).data();
      if (data == null || data['status'] == 'cancelled') return false;
      final appealId = data['appealId'] as String?;
      final counts = appealId != null && data['countsTowardAppeal'] != false;
      final appealRef = counts ? _appeals.doc(appealId) : null;
      final appeal = appealRef == null ? null : (await tx.get(appealRef)).data();
      final donor = await _donor(tx, record.userId);
      final saveLimit = donor == null
          ? () {}
          : await prepareLimitUpdate(_firestore, tx,
              donor: donor, before: entries, after: entries.having(donation: record.copyWith(status: 'cancelled')), adminId: adminId);
      tx.update(recordRef, {
        'status': 'cancelled', 'cancelReason': reason, 'cancelledBy': adminId, 'cancelledAt': FieldValue.serverTimestamp(),
      });
      tx.set(recordRef.collection('history').doc(),
          RecordChange(id: '', action: 'cancelled', by: adminId, at: DateTime.now(), reason: reason).toFirestore());
      AuditLog.add(_firestore, tx,
          actorId: adminId, action: 'donation.cancel', targetType: 'donation', targetId: record.id,
          targetLabel: _label(donor, record.eventName), reason: reason,
          before: {'status': 'active'}, after: {'status': 'cancelled'});
      if (appeal != null) {
        final collected = (appeal['unitsCollected'] as num?)?.toInt() ?? 0;
        tx.update(appealRef!, {'unitsCollected': collected > 0 ? collected - 1 : 0});
      }
      saveLimit();
      return true;
    });
    if (!cancelled || record.userId.isEmpty) return;
    final day = _day.format(record.donationDate);
    await _notify(record.userId, (
      title: 'Donation Record Cancelled',
      body: 'Your donation record for $day at ${record.eventName} was cancelled and no longer counts as a donation. Reason: $reason',
      titleMs: 'Rekod Derma Dibatalkan',
      bodyMs: 'Rekod derma anda pada $day di ${record.eventName} telah dibatalkan dan tidak lagi dikira sebagai derma. Sebab: $reason',
    ), type: 'donation_cancelled', relatedId: record.id, sentBy: adminId);
  }

  /// The appeal has all its units: thanks the donors who gave for it, pledged
  /// or not, and tells those who pledged but have not come that they need not.
  Future<void> _announceFulfilled(String appealId, String adminId) async {
    try {
      final appeal = (await _appeals.doc(appealId).get()).data() ?? {};
      final type = appeal['bloodType'] as String? ?? '';
      final hospital = appeal['hospital'] as String? ?? '';
      final (donations, pledges) = await (
        _records.where('appealId', isEqualTo: appealId).get(),
        _appeals.doc(appealId).collection('pledges').get(),
      ).wait;
      final (:gave, :stillToCome) = fulfilledAudience(
        donations: donations.docs.map(DonationRecordModel.fromFirestore),
        pledgedUserIds: pledges.docs.map((p) => p.id),
      );
      await notifyDonors(_firestore, userIds: gave, sentBy: adminId, type: 'emergency_fulfilled', relatedId: appealId, message: (
        title: '$type appeal fulfilled: thank you',
        body: 'The $type appeal at $hospital has reached its target. Your donation helped patients. Thank you for your kindness and for taking part.',
        titleMs: 'Rayuan $type dipenuhi: terima kasih',
        bodyMs: 'Rayuan $type di $hospital telah mencapai sasaran. Derma anda telah membantu pesakit. Terima kasih atas keprihatinan dan penyertaan anda.',
      ));
      await notifyDonors(_firestore, userIds: stillToCome, sentBy: adminId, type: 'emergency_fulfilled', relatedId: appealId, message: (
        title: '$type appeal fulfilled: no need to come',
        body: 'The need for $type blood at $hospital has been met, so you no longer need to come. Thank you for offering to help. We will let you know next time.',
        titleMs: 'Rayuan $type dipenuhi: anda tidak perlu datang',
        bodyMs: 'Keperluan darah $type di $hospital telah dipenuhi, jadi anda tidak perlu datang lagi. Terima kasih kerana sudi membantu. Kami akan memaklumkan anda pada masa akan datang.',
      ));
    } catch (e) {
      debugPrint('Failed to announce the fulfilled appeal: $e');
    }
  }

  Future<void> _notify(String userId, DonorMessage message,
          {required String type, required String relatedId, required String sentBy}) =>
      notifyDonors(_firestore, userIds: [userId], message: message, type: type, relatedId: relatedId, sentBy: sentBy);
}

/// Who hears what when an appeal is fulfilled. A donor whose blood turned out
/// not to suit the appeal gets neither message: it did not count, and they
/// have already come.
({Set<String> gave, Set<String> stillToCome}) fulfilledAudience({
  required Iterable<DonationRecordModel> donations,
  required Iterable<String> pledgedUserIds,
}) {
  final counted = donations.where((d) => d.status != 'cancelled').toList();
  final came = counted.map((d) => d.userId).toSet();
  return (
    gave: counted.where((d) => d.countsTowardAppeal).map((d) => d.userId).toSet(),
    stillToCome: pledgedUserIds.toSet().difference(came),
  );
}
