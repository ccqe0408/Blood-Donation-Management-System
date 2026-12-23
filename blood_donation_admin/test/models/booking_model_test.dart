// ignore_for_file: subtype_of_sealed_class
import 'package:blood_donation_admin/models/models.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

class _Doc implements DocumentSnapshot<Map<String, dynamic>> {
  _Doc(this._data);
  final Map<String, dynamic> _data;
  @override
  String get id => 'u1_e1';
  @override
  Map<String, dynamic> data() => _data;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('a booking records when the donor turned up', () {
    final booking = BookingModel.fromFirestore(_Doc({
      'userId': 'u1', 'eventId': 'e1', 'status': 'booked',
      'bookedAt': Timestamp.fromDate(DateTime(2026, 10, 20)), 'attendedAt': Timestamp.fromDate(DateTime(2026, 11, 1, 10)),
    }));
    expect(booking.attendedAt, DateTime(2026, 11, 1, 10));
  });

  test('a booking the donor has not turned up for has no attendance time', () {
    final booking = BookingModel.fromFirestore(_Doc({'userId': 'u1', 'eventId': 'e1', 'status': 'booked'}));
    expect(booking.attendedAt, isNull);
  });
}
