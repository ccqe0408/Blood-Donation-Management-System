import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

/// A blood bank's appeal for a blood type it is short of. Blood bank staff raise
/// it; donors whose blood can help pledge a day to go and donate.
class AppealModel extends Equatable {
  final String id;
  final String bloodType;
  /// Donor blood types whose red cells the patients can receive.
  final List<String> compatibleBloodTypes;
  final String hospital;
  final String hospitalAddress;
  final GeoPoint hospitalLocation;
  final int unitsNeeded;
  final int unitsCollected;
  /// Donors who have pledged a day, kept by their own pledges and withdrawals.
  final int pledgeCount;
  /// 'critical', 'high' or 'normal'.
  final String urgency;
  /// 'emergency', or 'low_inventory' when the blood bank is topping up stock.
  final String appealType;
  final String? description;
  /// The blood bank's phone and when it takes donors, as staff gave them for
  /// this appeal; empty when they did not.
  final String bankPhone;
  final String hoursEn;
  final String hoursMs;
  final DateTime expiredAt;
  /// Only 'active' or 'closed' is stored; see [displayStatus].
  final String status;
  final DateTime createdAt;

  const AppealModel({
    required this.id, required this.bloodType, this.compatibleBloodTypes = const [],
    required this.hospital, required this.hospitalAddress, required this.hospitalLocation,
    required this.unitsNeeded, this.unitsCollected = 0, this.pledgeCount = 0, this.urgency = 'normal', this.appealType = 'emergency',
    this.description, this.bankPhone = '', this.hoursEn = '', this.hoursMs = '', required this.expiredAt, this.status = 'active', required this.createdAt,
  });

  factory AppealModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    String text(String key) => (data[key] as String? ?? '').trim();
    return AppealModel(
      id: doc.id,
      bloodType: data['bloodType'] ?? '',
      compatibleBloodTypes: List<String>.from(data['compatibleBloodTypes'] ?? []),
      hospital: data['hospital'] ?? '',
      hospitalAddress: data['hospitalAddress'] ?? '',
      hospitalLocation: data['hospitalLocation'] as GeoPoint? ?? const GeoPoint(0, 0),
      unitsNeeded: (data['unitsNeeded'] as num?)?.toInt() ?? 0,
      unitsCollected: (data['unitsCollected'] as num?)?.toInt() ?? 0,
      pledgeCount: (data['pledgeCount'] as num?)?.toInt() ?? 0,
      urgency: data['urgency'] ?? 'normal',
      appealType: data['appealType'] == 'low_inventory' ? 'low_inventory' : 'emergency',
      description: data['description'],
      bankPhone: text('bankPhone'),
      hoursEn: text('hoursEn'),
      hoursMs: text('hoursMs').isEmpty ? text('hoursEn') : text('hoursMs'),
      expiredAt: (data['expiredAt'] as Timestamp?)?.toDate() ?? DateTime.fromMillisecondsSinceEpoch(0),
      status: data['status'] == 'closed' ? 'closed' : 'active',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  /// 'active', 'fulfilled', 'expired' or 'closed' - the same rules as the web
  /// console, so fulfilled and expired never go stale in the database.
  String displayStatus(DateTime now) {
    if (status == 'closed') return 'closed';
    if (unitsNeeded > 0 && unitsCollected >= unitsNeeded) return 'fulfilled';
    if (expiredAt.isBefore(now)) return 'expired';
    return 'active';
  }

  String hours(String language) => language == 'ms' ? hoursMs : hoursEn;

  bool get isLowInventory => appealType == 'low_inventory';

  /// Worth the words "needed urgently": Critical and Urgent emergencies only.
  bool get isUrgent => !isLowInventory && (urgency == 'critical' || urgency == 'high');

  bool isOpen(DateTime now) => displayStatus(now) == 'active';

  /// The days a donor may pick to go and donate: from today - or the day their
  /// recovery ends, if later - up to the deadline. Null when no day fits.
  PledgeDays? pledgeDays({required DateTime now, DateTime? nextEligibleDate}) {
    final today = DateTime(now.year, now.month, now.day);
    var first = today;
    if (nextEligibleDate != null) {
      final recovered = DateTime(nextEligibleDate.year, nextEligibleDate.month, nextEligibleDate.day);
      if (recovered.isAfter(first)) first = recovered;
    }
    final last = DateTime(expiredAt.year, expiredAt.month, expiredAt.day);
    return first.isAfter(last) ? null : PledgeDays(first, last);
  }

  @override
  List<Object?> get props => [id, bloodType, compatibleBloodTypes, hospital, hospitalAddress, hospitalLocation, unitsNeeded, unitsCollected, pledgeCount, urgency, appealType, description, bankPhone, hoursEn, hoursMs, expiredAt, status, createdAt];
}

class PledgeDays {
  final DateTime first;
  final DateTime last;
  const PledgeDays(this.first, this.last);
}
