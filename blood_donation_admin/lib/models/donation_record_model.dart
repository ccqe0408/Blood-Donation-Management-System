import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

class DonationRecordModel extends Equatable {
  final String id;
  final String userId;
  final String eventId;
  final String bloodType;
  final int volumeMl;
  final DateTime donationDate;
  final String location;
  final String eventName;
  final String donationType; 
  final DateTime? nextEligibleDate;
  final String? notes;
  final String recordedBy;
  final DateTime createdAt;
  final String status; 
  /// The appeal this donation answered, when it was recorded from one.
  final String? appealId;
  /// What the eligibility check warned about when staff recorded the donor
  /// anyway, and the reason they gave.
  final String? eligibilityIssue;
  final String? overrideReason;
  /// Why the record was cancelled.
  final String? cancelReason;
  /// False when the lab's blood type cannot be used for the appeal, so the
  /// donation came off its progress; [appealExclusion] says why.
  final bool countsTowardAppeal;
  final String? appealExclusion;
  /// Screening before the donation, as measured on the day.
  final double? weightKg;
  final double? haemoglobin;
  final int? bpSystolic;
  final int? bpDiastolic;
  /// The number on the blood bag, which the lab result is matched by.
  final String? bagNo;

  const DonationRecordModel({
    required this.id, required this.userId, required this.eventId,
    required this.bloodType, required this.volumeMl, required this.donationDate,
    required this.location, required this.eventName,
    this.donationType = 'whole_blood', this.nextEligibleDate,
    this.notes, required this.recordedBy, required this.createdAt,
    this.status = 'active', this.appealId,
    this.eligibilityIssue, this.overrideReason, this.cancelReason,
    this.countsTowardAppeal = true, this.appealExclusion,
    this.weightKg, this.haemoglobin, this.bpSystolic, this.bpDiastolic, this.bagNo,
  });

  factory DonationRecordModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return DonationRecordModel(
      id: doc.id,
      userId: data['userId'] ?? '',
      eventId: data['eventId'] ?? '',
      bloodType: data['bloodType'] ?? '',
      volumeMl: (data['volumeMl'] as num?)?.toInt() ?? 0,
      donationDate: (data['donationDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      location: data['location'] ?? '',
      eventName: data['eventName'] ?? '',
      donationType: data['donationType'] ?? 'whole_blood',
      nextEligibleDate: (data['nextEligibleDate'] as Timestamp?)?.toDate(),
      notes: data['notes'],
      recordedBy: data['recordedBy'] ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      status: data['status'] ?? 'active',
      appealId: data['appealId'] as String?,
      eligibilityIssue: data['eligibilityIssue'] as String?,
      overrideReason: data['overrideReason'] as String?,
      cancelReason: data['cancelReason'] as String?,
      countsTowardAppeal: data['countsTowardAppeal'] != false,
      appealExclusion: data['appealExclusion'] as String?,
      weightKg: (data['weightKg'] as num?)?.toDouble(),
      haemoglobin: (data['haemoglobin'] as num?)?.toDouble(),
      bpSystolic: (data['bpSystolic'] as num?)?.toInt(),
      bpDiastolic: (data['bpDiastolic'] as num?)?.toInt(),
      bagNo: data['bagNo'] as String?,
    );
  }

  DonationRecordModel copyWith({
    String? bloodType, int? volumeMl, String? donationType,
    DateTime? nextEligibleDate, String? notes, String? status, String? bagNo,
    String? eventId, String? eventName, String? location,
  }) {
    return DonationRecordModel(
      id: id, userId: userId, eventId: eventId ?? this.eventId,
      bloodType: bloodType ?? this.bloodType,
      volumeMl: volumeMl ?? this.volumeMl,
      donationDate: donationDate, location: location ?? this.location, eventName: eventName ?? this.eventName,
      donationType: donationType ?? this.donationType,
      nextEligibleDate: nextEligibleDate ?? this.nextEligibleDate,
      notes: notes ?? this.notes,
      recordedBy: recordedBy, createdAt: createdAt,
      status: status ?? this.status,
      appealId: appealId,
      eligibilityIssue: eligibilityIssue, overrideReason: overrideReason, cancelReason: cancelReason,
      countsTowardAppeal: countsTowardAppeal, appealExclusion: appealExclusion,
      weightKg: weightKg, haemoglobin: haemoglobin, bpSystolic: bpSystolic, bpDiastolic: bpDiastolic,
      bagNo: bagNo ?? this.bagNo,
    );
  }

  /// Whether a stored record counts towards totals: a record an admin
  /// cancelled was a mistake, not a donation.
  static bool counts(Map<String, dynamic> data) => data['status'] != 'cancelled';

  /// When a donation recorded for [day] took place: [now] if [day] is today;
  /// otherwise midday, moved inside [from]..[until] (the event's hours) when
  /// that falls on the same day. Lets a paper record be entered afterwards
  /// with the right date, so the next eligible date is right too.
  static DateTime timeOnDay(DateTime day, DateTime now, {DateTime? from, DateTime? until}) {
    if (day.year == now.year && day.month == now.month && day.day == now.day) return now;
    var at = DateTime(day.year, day.month, day.day, 12);
    bool sameDay(DateTime d) => d.year == day.year && d.month == day.month && d.day == day.day;
    if (from != null && sameDay(from) && at.isBefore(from)) at = from;
    if (until != null && sameDay(until) && at.isAfter(until)) at = until;
    return at;
  }

  /// The whole-blood bag a donor of [weightKg] gives under PDN rules: 350 ml
  /// from 45 to 50 kg, 450 ml above. Null when the weight is not known.
  static int? suggestedVolumeMl(num? weightKg) => weightKg == null ? null : (weightKg > 50 ? 450 : 350);

  static DateTime calculateNextEligible(DateTime donationDate, String donationType) {
    final days = donationType == 'component' ? 14 : 90;
    return donationDate.add(Duration(days: days));
  }

  @override
  List<Object?> get props => [id, userId, eventId, bloodType, volumeMl, donationDate, location, eventName, donationType, nextEligibleDate, notes, recordedBy, createdAt, status, appealId, eligibilityIssue, overrideReason, cancelReason, countsTowardAppeal, appealExclusion, weightKg, haemoglobin, bpSystolic, bpDiastolic, bagNo];
}
