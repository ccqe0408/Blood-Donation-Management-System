import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

/// A blood bank's appeal for a blood type it is short of, raised from the web
/// console. Only 'closed' is stored besides 'active': fulfilled and expired
/// follow from the units and the deadline, the same as the web console.
class AppealModel extends Equatable {
  final String id;
  final String bloodType;
  final List<String> compatibleBloodTypes;
  final String hospital;
  final String hospitalAddress;
  final GeoPoint? hospitalLocation;
  final int unitsNeeded;
  final int unitsCollected;
  /// 'critical', 'high' (shown as Urgent) or 'normal'.
  final String urgency;
  /// 'emergency' (patients need it now) or 'low_inventory'; null on appeals
  /// from before the type was asked for.
  final String? type;
  final String? description;
  final DateTime expiredAt;
  final String status;
  final DateTime createdAt;

  const AppealModel({
    required this.id, required this.bloodType, this.compatibleBloodTypes = const [],
    required this.hospital, required this.hospitalAddress, this.hospitalLocation,
    required this.unitsNeeded, this.unitsCollected = 0, this.urgency = 'normal', this.type,
    this.description, required this.expiredAt, this.status = 'active', required this.createdAt,
  });

  factory AppealModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return AppealModel(
      id: doc.id,
      bloodType: data['bloodType'] ?? '',
      compatibleBloodTypes: List<String>.from(data['compatibleBloodTypes'] ?? []),
      hospital: data['hospital'] ?? '',
      hospitalAddress: data['hospitalAddress'] ?? '',
      hospitalLocation: data['hospitalLocation'] as GeoPoint?,
      unitsNeeded: (data['unitsNeeded'] as num?)?.toInt() ?? 0,
      unitsCollected: (data['unitsCollected'] as num?)?.toInt() ?? 0,
      urgency: data['urgency'] ?? 'normal',
      type: data['type'] as String?,
      description: data['description'],
      expiredAt: (data['expiredAt'] as Timestamp?)?.toDate() ?? DateTime.fromMillisecondsSinceEpoch(0),
      status: data['status'] == 'closed' ? 'closed' : 'active',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  /// 'active', 'fulfilled', 'expired' or 'closed'.
  String displayStatus(DateTime now) {
    if (status == 'closed') return 'closed';
    if (unitsNeeded > 0 && unitsCollected >= unitsNeeded) return 'fulfilled';
    if (expiredAt.isBefore(now)) return 'expired';
    return 'active';
  }

  /// Whether blood of [bloodType] can count towards this appeal.
  bool accepts(String bloodType) => compatibleBloodTypes.isEmpty || compatibleBloodTypes.contains(bloodType);

  bool isOpen(DateTime now) => displayStatus(now) == 'active';

  String get urgencyLabel => switch (urgency) { 'critical' => 'Critical', 'high' => 'Urgent', _ => 'Normal' };

  String get typeLabel => type == 'low_inventory' ? 'Low inventory' : 'Emergency';

  static int _rank(String urgency) => switch (urgency) { 'critical' => 0, 'high' => 1, _ => 2 };

  /// Most urgent first, then the soonest deadline, as in the web console.
  static int byUrgency(AppealModel a, AppealModel b) {
    final rank = _rank(a.urgency).compareTo(_rank(b.urgency));
    return rank != 0 ? rank : a.expiredAt.compareTo(b.expiredAt);
  }

  static final _spaces = RegExp(r'\s+');

  /// The same blood bank however its name was typed, ignoring case and
  /// spacing, as the web console's sameName does.
  static String placeKey(String name) => name.trim().replaceAll(_spaces, ' ').toLowerCase();

  /// Open appeals by blood bank, the bank with the most urgent appeal first.
  static List<({String hospital, List<AppealModel> appeals})> byHospital(Iterable<AppealModel> appeals) {
    final groups = <String, List<AppealModel>>{};
    for (final a in appeals.toList()..sort(byUrgency)) {
      (groups[placeKey(a.hospital)] ??= []).add(a);
    }
    return [for (final g in groups.values) (hospital: g.first.hospital, appeals: g)];
  }

  /// The appeals at [hospital] blood of [bloodType] can count towards now,
  /// and the one to suggest: [preferredId] (the appeal staff scanned from),
  /// else one the donor pledged to, else the most urgent.
  static ({List<AppealModel> options, AppealModel? suggested}) optionsFor(
    Iterable<AppealModel> appeals, {
    required String hospital,
    required String bloodType,
    required DateTime now,
    Set<String> pledgedIds = const {},
    String? preferredId,
  }) {
    final options = appeals
        .where((a) => placeKey(a.hospital) == placeKey(hospital) && a.isOpen(now) && a.accepts(bloodType))
        .toList()
      ..sort(byUrgency);
    return (
      options: options,
      suggested: options.where((a) => a.id == preferredId).firstOrNull ??
          options.where((a) => pledgedIds.contains(a.id)).firstOrNull ??
          options.firstOrNull,
    );
  }

  static int countActive(Iterable<AppealModel> appeals, DateTime now) => appeals.where((a) => a.isOpen(now)).length;

  @override
  List<Object?> get props => [id, bloodType, compatibleBloodTypes, hospital, hospitalAddress, hospitalLocation, unitsNeeded, unitsCollected, urgency, type, description, expiredAt, status, createdAt];
}
