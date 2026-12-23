import 'package:blood_donation_admin/models/blood_collection.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _record(String type, int ml, DateTime date, {String status = 'active'}) =>
    {'bloodType': type, 'volumeMl': ml, 'donationDate': Timestamp.fromDate(date), 'status': status};

void main() {
  final now = DateTime(2026, 11, 2, 15);

  test('the window is today and the 34 days before it, across a month end', () {
    expect(BloodCollection.windowStart(now), DateTime(2026, 9, 29));
  });

  test('counts only records inside the window that were not cancelled', () {
    final totals = BloodCollection.totals([
      _record('O+', 450, DateTime(2026, 11, 1)),
      _record('O+', 350, DateTime(2026, 9, 29, 8)),
      _record('O+', 450, DateTime(2026, 9, 28, 23)),
      _record('O+', 450, DateTime(2026, 10, 30), status: 'cancelled'),
      _record('A-', 450, DateTime(2026, 10, 15)),
    ], now);
    expect(totals['O+'], 800);
    expect(totals['A-'], 450);
    expect(totals['B+'], 0);
  });

  test('the 1st of a month does not empty the figures', () {
    final firstOfMonth = DateTime(2026, 12, 1, 9);
    final totals = BloodCollection.totals([_record('B+', 450, DateTime(2026, 11, 28))], firstOfMonth);
    expect(totals['B+'], 450);
  });

  test('a rare type is measured against its own, smaller target', () {
    expect(BloodCollection.level('AB-', 450), CollectionLevel.sufficient);
    expect(BloodCollection.level('O+', 450), CollectionLevel.low);
    expect(BloodCollection.level('O+', 0), CollectionLevel.low);
    expect(BloodCollection.level('O+', 5400), CollectionLevel.medium);
  });
}
