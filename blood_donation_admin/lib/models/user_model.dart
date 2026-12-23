import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

class UserModel extends Equatable {
  final String id;
  final String fullName;
  final String icPassport;
  /// 'ic' or 'passport'; with [passportCountry] it makes up [identityId].
  final String idType;
  final String passportCountry;
  final String? bloodNo;
  final DateTime? dateOfBirth;
  /// As the donor last entered it in their app.
  final int? weightKg;
  final String bloodType;
  /// Whether the blood bank's lab has confirmed [bloodType]; until then it
  /// is what the donor said when registering.
  final bool bloodTypeConfirmed;
  final String contactAddress;
  final String postcode;
  final String mobile;
  final String race;
  final String? profileImageUrl;
  final GeoPoint? location;
  final String language;
  final String? fcmToken;
  final DateTime createdAt;
  /// Switched off by the blood bank in the web console, and why: the donor
  /// cannot be checked in or donate until it is switched back on there.
  final bool deactivated;
  final String? deactivationReason;

  const UserModel({
    required this.id,
    required this.fullName,
    required this.icPassport,
    this.idType = 'ic',
    this.passportCountry = '',
    this.bloodNo,
    this.dateOfBirth,
    this.weightKg,
    required this.bloodType,
    this.bloodTypeConfirmed = false,
    required this.contactAddress,
    required this.postcode,
    required this.mobile,
    required this.race,
    this.profileImageUrl,
    this.location,
    this.language = 'en',
    this.fcmToken,
    required this.createdAt,
    this.deactivated = false,
    this.deactivationReason,
  });

  /// The register entry (identities, donorLimits) for this person's IC or
  /// passport, the same whatever account they use. Mirrors firestore.rules.
  String get identityId =>
      idType == 'passport' ? 'passport_${passportCountry}_${icPassport.toUpperCase()}' : 'ic_$icPassport';

  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return UserModel(
      id: doc.id,
      fullName: data['fullName'] ?? '',
      icPassport: data['icPassport'] ?? '',
      idType: data['idType'] ?? 'ic',
      passportCountry: data['passportCountry'] ?? '',
      bloodNo: data['bloodNo'],
      dateOfBirth: (data['dateOfBirth'] as Timestamp?)?.toDate(),
      weightKg: (data['weightKg'] as num?)?.toInt(),
      bloodType: data['bloodType'] ?? '',
      bloodTypeConfirmed: data['bloodTypeConfirmed'] == true,
      contactAddress: data['contactAddress'] ?? '',
      postcode: data['postcode'] ?? '',
      mobile: data['mobile'] ?? '',
      race: data['race'] ?? '',
      profileImageUrl: data['profileImageUrl'],
      location: data['location'] as GeoPoint?,
      language: data['language'] ?? 'en',
      fcmToken: data['fcmToken'],
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      deactivated: data['accountStatus'] == 'deactivated',
      deactivationReason: _textOrNull(data['deactivationReason']),
    );
  }

  static String? _textOrNull(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;

  @override
  List<Object?> get props => [id, fullName, icPassport, bloodNo, dateOfBirth, weightKg, bloodType, bloodTypeConfirmed, contactAddress, postcode, mobile, race, profileImageUrl, location, language, fcmToken, createdAt, idType, passportCountry, deactivated, deactivationReason];
}
