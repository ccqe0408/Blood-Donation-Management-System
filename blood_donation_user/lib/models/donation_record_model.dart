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
  /// Why staff cancelled the record.
  final String? cancelReason;

  /// The appeal this donation answered; then [eventName] is the hospital's
  /// name and [location] its address.
  final String? appealId;

  /// Measured before the donation; null on records made before they were kept.
  final double? weightKg;
  final double? haemoglobin;
  final int? bpSystolic;
  final int? bpDiastolic;

  const DonationRecordModel({
    required this.id, required this.userId, required this.eventId,
    required this.bloodType, required this.volumeMl, required this.donationDate,
    required this.location, required this.eventName,
    this.donationType = 'whole_blood', this.nextEligibleDate,
    this.notes, required this.recordedBy, required this.createdAt,
    this.status = 'active', this.cancelReason,
    this.appealId, this.weightKg, this.haemoglobin, this.bpSystolic, this.bpDiastolic,
  });

  factory DonationRecordModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return DonationRecordModel(
      id: doc.id,
      userId: data['userId'] ?? '',
      eventId: data['eventId'] ?? '',
      bloodType: data['bloodType'] ?? '',
      volumeMl: data['volumeMl'] ?? 0,
      donationDate: (data['donationDate'] as Timestamp).toDate(),
      location: data['location'] ?? '',
      eventName: data['eventName'] ?? '',
      donationType: data['donationType'] ?? 'whole_blood',
      nextEligibleDate: (data['nextEligibleDate'] as Timestamp?)?.toDate(),
      notes: data['notes'],
      recordedBy: data['recordedBy'] ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      status: data['status'] ?? 'active',
      cancelReason: data['cancelReason'],
      appealId: data['appealId'] as String?,
      weightKg: (data['weightKg'] as num?)?.toDouble(),
      haemoglobin: (data['haemoglobin'] as num?)?.toDouble(),
      bpSystolic: (data['bpSystolic'] as num?)?.toInt(),
      bpDiastolic: (data['bpDiastolic'] as num?)?.toInt(),
    );
  }

  static DateTime calculateNextEligible(DateTime donationDate, String donationType) {
    final days = donationType == 'component' ? 14 : 90;
    return donationDate.add(Duration(days: days));
  }

  @override
  List<Object?> get props => [id, userId, eventId, bloodType, volumeMl, donationDate, location, eventName, donationType, nextEligibleDate, notes, recordedBy, createdAt, status, cancelReason, appealId, weightKg, haemoglobin, bpSystolic, bpDiastolic];
}
