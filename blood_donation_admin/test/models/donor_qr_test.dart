import 'dart:convert';

import 'package:blood_donation_admin/models/donor_qr.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 11, 2, 10, 30);
  String code(Map<String, dynamic> data) => jsonEncode(data);

  test('accepts a code the donor app showed just now', () {
    final qr = DonorQr.read(code({'userId': 'u1', 'issuedAt': now.subtract(const Duration(seconds: 40)).millisecondsSinceEpoch}), now);
    expect(qr.userId, 'u1');
    expect(qr.problem, isNull);
  });

  test('turns away a code older than ten minutes, such as a screenshot', () {
    final qr = DonorQr.read(code({'userId': 'u1', 'issuedAt': now.subtract(const Duration(minutes: 11)).millisecondsSinceEpoch}), now);
    expect(qr.userId, isNull);
    expect(qr.problem, contains('out of date'));
  });

  test('turns away an old fixed code that has no time in it', () {
    expect(DonorQr.read(code({'userId': 'u1', 'name': 'Ali'}), now).userId, isNull);
  });

  test('says when the code is not a donor code at all', () {
    expect(DonorQr.read('https://example.com', now).problem, 'This is not a donor QR code.');
    expect(DonorQr.read(code({'issuedAt': now.millisecondsSinceEpoch}), now).problem, 'This is not a donor QR code.');
  });

  test('says a JSON list is not a donor code', () {
    expect(DonorQr.read('["u1"]', now).problem, 'This is not a donor QR code.');
  });
}
