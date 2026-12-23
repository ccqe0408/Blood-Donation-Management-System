import 'package:equatable/equatable.dart';
import 'privacy_notice.dart';

/// What the phone app dials for [phone]: digits and a leading +.
Uri telUriOf(String phone) => Uri(scheme: 'tel', path: phone.replaceAll(RegExp(r'[^0-9+]'), ''));

/// How donors reach the blood bank, set by a super admin in the web console
/// (settings/contact).
class BloodBankContact extends Equatable {
  final String phone;
  final String email;
  final String hoursEn;
  final String hoursMs;
  const BloodBankContact({this.phone = '', this.email = PrivacyNotice.contactEmail, this.hoursEn = '', this.hoursMs = ''});

  factory BloodBankContact.fromMap(Map<String, dynamic>? data) {
    String text(String key) => (data?[key] as String? ?? '').trim();
    final hoursEn = text('hoursEn');
    return BloodBankContact(
      phone: text('phone'),
      email: text('email').isEmpty ? PrivacyNotice.contactEmail : text('email'),
      hoursEn: hoursEn,
      hoursMs: text('hoursMs').isEmpty ? hoursEn : text('hoursMs'),
    );
  }

  String hours(String language) => language == 'ms' ? hoursMs : hoursEn;

  Uri get telUri => telUriOf(phone);
  Uri get mailUri => Uri(scheme: 'mailto', path: email);

  @override
  List<Object?> get props => [phone, email, hoursEn, hoursMs];
}
