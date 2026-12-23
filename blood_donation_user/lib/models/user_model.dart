import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';
import 'mykad.dart';
import 'privacy_notice.dart';

class UserModel extends Equatable {
  final String id;
  final String fullName;
  final String idType; // 'ic' or 'passport'
  final String icPassport;
  final String? passportCountry;
  final String? bloodNo;
  final DateTime? dateOfBirth;
  /// As the donor last told us; staff weigh them again on site.
  final int? weightKg;
  final String bloodType;
  /// The blood bank confirmed [bloodType] from a lab result. Only admins set
  /// it, so it is read but never written back.
  final bool bloodTypeConfirmed;
  /// 'deactivated' when the blood bank switched the account off, with why.
  /// Only officers set these, so they are read but never written back.
  final String accountStatus;
  final String deactivationReason;
  final String addressLine1;
  final String addressLine2;
  final String postcode;
  final String city;
  final String state;
  final String mobile;
  final String race;
  final bool profileCompleted;
  final String? profileImageUrl;
  final GeoPoint? location;
  final String language;
  /// Whether the phone reminds the donor of booked events and of when they
  /// may give again. Absent means on.
  final bool remindersEnabled;

  /// The app has already explained reminders and asked the phone to allow them.
  final bool reminderPermissionAsked;
  final String? fcmToken;
  /// The [PrivacyNotice.version] the donor agreed to, and when: the record of
  /// consent the PDPA asks a data user to keep.
  final String? privacyConsentVersion;
  final DateTime? privacyConsentAt;
  final DateTime createdAt;

  const UserModel({
    required this.id,
    required this.fullName,
    this.idType = 'ic',
    required this.icPassport,
    this.passportCountry,
    this.bloodNo,
    this.dateOfBirth,
    this.weightKg,
    this.bloodType = '',
    this.bloodTypeConfirmed = false,
    this.accountStatus = 'active',
    this.deactivationReason = '',
    this.addressLine1 = '',
    this.addressLine2 = '',
    this.postcode = '',
    this.city = '',
    this.state = '',
    this.mobile = '',
    this.race = '',
    this.profileCompleted = false,
    this.profileImageUrl,
    this.location,
    this.language = 'en',
    this.remindersEnabled = true,
    this.reminderPermissionAsked = false,
    this.privacyConsentVersion,
    this.privacyConsentAt,
    this.fcmToken,
    required this.createdAt,
  });

  /// The IC/passport register entry that ties this identity to one account,
  /// matching `identityId` in the security rules.
  static String identityIdFor(String idType, String icPassport, String? passportCountry) =>
      idType == 'passport'
          ? 'passport_${passportCountry ?? ''}_${icPassport.toUpperCase()}'
          : 'ic_$icPassport';

  /// A donor registering now, before their blood number is drawn and the rest
  /// of their profile is filled in.
  factory UserModel.registering({
    required String id,
    required String fullName,
    required String idType,
    required String icPassport,
    String? passportCountry,
    String? privacyConsentVersion,
    String language = 'en',
  }) {
    final now = DateTime.now();
    return UserModel(
      id: id,
      fullName: fullName,
      idType: idType,
      icPassport: idType == 'passport' ? icPassport.toUpperCase() : icPassport,
      passportCountry: passportCountry,
      dateOfBirth: idType == 'ic' ? MyKad.dateOfBirth(icPassport) : null,
      language: language,
      createdAt: now,
      privacyConsentVersion: privacyConsentVersion,
      privacyConsentAt: privacyConsentVersion != null ? now : null,
    );
  }

  bool get isDeactivated => accountStatus == 'deactivated';

  /// Only the last four characters left readable, as the blood bank's own
  /// screens show it: ******-**-5678.
  String get maskedId {
    if (RegExp(r'^\d{12}$').hasMatch(icPassport)) return '******-**-${icPassport.substring(8)}';
    if (icPassport.length <= 4) return icPassport;
    return '*' * (icPassport.length - 4) + icPassport.substring(icPassport.length - 4);
  }

  String get identityId => identityIdFor(idType, icPassport, passportCountry);

  /// Whether the donor has agreed to the privacy notice as it now stands.
  bool get hasCurrentPrivacyConsent => privacyConsentVersion == PrivacyNotice.version;

  /// Whether [dateOfBirth] comes from the MyKad number, so the donor cannot
  /// change it.
  bool get dateOfBirthFromIc => idType == 'ic' && MyKad.dateOfBirth(icPassport) != null;

  /// A MyKad holder's date of birth is read from their IC number, whatever
  /// was saved: older accounts may have none, or one typed by hand.
  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final idType = data['idType'] ?? 'ic';
    final icPassport = data['icPassport'] ?? '';
    return UserModel(
      id: doc.id,
      fullName: data['fullName'] ?? '',
      idType: idType,
      icPassport: icPassport,
      passportCountry: data['passportCountry'],
      bloodNo: data['bloodNo'],
      dateOfBirth: (idType == 'ic' ? MyKad.dateOfBirth(icPassport) : null) ?? (data['dateOfBirth'] as Timestamp?)?.toDate(),
      weightKg: (data['weightKg'] as num?)?.toInt(),
      bloodType: data['bloodType'] ?? '',
      bloodTypeConfirmed: data['bloodTypeConfirmed'] == true,
      accountStatus: data['accountStatus'] ?? 'active',
      deactivationReason: data['deactivationReason'] ?? '',
      addressLine1: data['addressLine1'] ?? data['contactAddress'] ?? '',
      addressLine2: data['addressLine2'] ?? '',
      postcode: data['postcode'] ?? '',
      city: data['city'] ?? '',
      state: data['state'] ?? '',
      mobile: data['mobile'] ?? '',
      race: data['race'] ?? '',
      profileCompleted: data['profileCompleted'] ?? false,
      profileImageUrl: data['profileImageUrl'],
      location: data['location'] as GeoPoint?,
      language: data['language'] ?? 'en',
      remindersEnabled: data['remindersEnabled'] != false,
      reminderPermissionAsked: data['reminderPermissionAsked'] == true,
      privacyConsentVersion: data['privacyConsentVersion'] as String?,
      privacyConsentAt: (data['privacyConsentAt'] as Timestamp?)?.toDate(),
      fcmToken: data['fcmToken'],
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'fullName': fullName,
      'idType': idType,
      'icPassport': icPassport,
      'passportCountry': passportCountry,
      'bloodNo': bloodNo,
      'dateOfBirth': dateOfBirth != null ? Timestamp.fromDate(dateOfBirth!) : null,
      'weightKg': weightKg,
      'bloodType': bloodType,
      'addressLine1': addressLine1,
      'addressLine2': addressLine2,
      'postcode': postcode,
      'city': city,
      'state': state,
      'mobile': mobile,
      'race': race,
      'profileCompleted': profileCompleted,
      'profileImageUrl': profileImageUrl,
      'location': location,
      'language': language,
      'fcmToken': fcmToken,
      'privacyConsentVersion': privacyConsentVersion,
      'privacyConsentAt': privacyConsentAt != null ? Timestamp.fromDate(privacyConsentAt!) : null,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  UserModel copyWith({
    String? fullName, String? idType, String? icPassport, String? passportCountry,
    String? bloodNo, DateTime? dateOfBirth, int? weightKg, String? bloodType,
    String? addressLine1, String? addressLine2, String? postcode, String? city, String? state,
    String? mobile, String? race, bool? profileCompleted,
    String? profileImageUrl, GeoPoint? location, String? language, bool? remindersEnabled, String? fcmToken,
  }) {
    return UserModel(
      id: id, fullName: fullName ?? this.fullName,
      idType: idType ?? this.idType, icPassport: icPassport ?? this.icPassport,
      passportCountry: passportCountry ?? this.passportCountry,
      bloodNo: bloodNo ?? this.bloodNo, dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      weightKg: weightKg ?? this.weightKg,
      bloodType: bloodType ?? this.bloodType,
      bloodTypeConfirmed: bloodTypeConfirmed, accountStatus: accountStatus, deactivationReason: deactivationReason,
      addressLine1: addressLine1 ?? this.addressLine1,
      addressLine2: addressLine2 ?? this.addressLine2,
      postcode: postcode ?? this.postcode, city: city ?? this.city,
      state: state ?? this.state, mobile: mobile ?? this.mobile,
      race: race ?? this.race, profileCompleted: profileCompleted ?? this.profileCompleted,
      profileImageUrl: profileImageUrl ?? this.profileImageUrl,
      location: location ?? this.location, language: language ?? this.language, remindersEnabled: remindersEnabled ?? this.remindersEnabled,
      reminderPermissionAsked: reminderPermissionAsked,
      privacyConsentVersion: privacyConsentVersion, privacyConsentAt: privacyConsentAt,
      fcmToken: fcmToken ?? this.fcmToken, createdAt: createdAt,
    );
  }

  @override
  List<Object?> get props => [id, fullName, idType, icPassport, passportCountry, bloodNo, dateOfBirth, weightKg, bloodType, bloodTypeConfirmed, accountStatus, deactivationReason, addressLine1, addressLine2, postcode, city, state, mobile, race, profileCompleted, profileImageUrl, location, language, remindersEnabled, reminderPermissionAsked, fcmToken, privacyConsentVersion, privacyConsentAt, createdAt];
}
