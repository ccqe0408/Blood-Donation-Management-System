import 'dart:convert';

import 'package:blood_donation_user/features/profile/screens/qr_code_screen.dart';
import 'package:blood_donation_user/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final issued = DateTime(2026, 11, 2, 10, 30);
  UserModel user({String name = 'Ali', String? bloodNo = 'BD-1A2B3C'}) =>
      UserModel(id: 'u1', fullName: name, icPassport: '990101145678', bloodNo: bloodNo, createdAt: issued);

  test('holds the donor id and when it was shown', () {
    final data = jsonDecode(donorQrPayload(user(), issued)) as Map<String, dynamic>;
    expect(data['userId'], 'u1');
    expect(data['bloodNo'], 'BD-1A2B3C');
    expect(data['issuedAt'], issued.millisecondsSinceEpoch);
  });

  test('stays valid JSON whatever is in the name', () {
    final data = jsonDecode(donorQrPayload(user(name: r'Ali "Abu" \ bin'), issued)) as Map<String, dynamic>;
    expect(data['name'], r'Ali "Abu" \ bin');
  });

  test('leaves out a missing blood number instead of writing "null"', () {
    final data = jsonDecode(donorQrPayload(user(bloodNo: null), issued)) as Map<String, dynamic>;
    expect(data.containsKey('bloodNo'), isFalse);
  });

  test('the IC register id matches the security rules', () {
    expect(UserModel.identityIdFor('ic', '990101145678', null), 'ic_990101145678');
    expect(UserModel.identityIdFor('passport', 'tk1234567', 'Japan'), 'passport_Japan_TK1234567');
  });
}
