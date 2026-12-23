import 'package:blood_donation_user/models/models.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

// ignore: subtype_of_sealed_class
class _MockSnapshot extends Mock implements DocumentSnapshot<Map<String, dynamic>> {}

void main() {
  UserModel read(Map<String, dynamic> data) {
    final doc = _MockSnapshot();
    when(() => doc.id).thenReturn('u1');
    when(() => doc.data()).thenReturn(data);
    return UserModel.fromFirestore(doc);
  }

  test('a blood type the blood bank confirmed is read, and survives copyWith', () {
    final user = read({'fullName': 'Ali', 'icPassport': '990101145678', 'bloodType': 'O+', 'bloodTypeConfirmed': true});
    expect(user.bloodTypeConfirmed, isTrue);
    expect(user.copyWith(mobile: '+60123').bloodTypeConfirmed, isTrue);
    expect(read({'fullName': 'Ali', 'icPassport': '990101145678'}).bloodTypeConfirmed, isFalse);
  });

  test('the donor never writes the confirmation, which only admins may set', () {
    final user = read({'fullName': 'Ali', 'icPassport': '990101145678', 'bloodTypeConfirmed': true});
    expect(user.toFirestore().keys.where((k) => k.startsWith('bloodTypeConfirmed')), isEmpty);
  });

  test('the privacy consent is kept with the version and time it was given', () {
    final agreed = read({'fullName': 'Ali', 'icPassport': '990101145678',
        'privacyConsentVersion': PrivacyNotice.version, 'privacyConsentAt': Timestamp.fromDate(DateTime(2026, 11, 9))});
    expect(agreed.hasCurrentPrivacyConsent, isTrue);
    expect(agreed.privacyConsentAt, DateTime(2026, 11, 9));
    expect(agreed.copyWith(mobile: '+60123').hasCurrentPrivacyConsent, isTrue);
    expect(agreed.toFirestore()['privacyConsentVersion'], PrivacyNotice.version);
    expect(read({'fullName': 'Ali', 'icPassport': '990101145678'}).hasCurrentPrivacyConsent, isFalse);
    expect(read({'fullName': 'Ali', 'icPassport': '990101145678', 'privacyConsentVersion': '2020-01-01'}).hasCurrentPrivacyConsent, isFalse);
  });

  test('the notice reads the same in Malay and English', () {
    expect(PrivacyNotice.sections('ms').length, PrivacyNotice.sections('en').length);
  });

  test("a MyKad holder's date of birth is read from the IC, whatever was saved", () {
    final typed = read({'fullName': 'Ali', 'icPassport': '900101145678', 'dateOfBirth': Timestamp.fromDate(DateTime(1985, 5, 5))});
    expect(typed.dateOfBirth, DateTime(1990, 1, 1));
    expect(typed.dateOfBirthFromIc, isTrue);
    final passport = read({'fullName': 'Ken', 'idType': 'passport', 'icPassport': 'TK1234567', 'dateOfBirth': Timestamp.fromDate(DateTime(1985, 5, 5))});
    expect(passport.dateOfBirth, DateTime(1985, 5, 5));
    expect(passport.dateOfBirthFromIc, isFalse);
  });
}
