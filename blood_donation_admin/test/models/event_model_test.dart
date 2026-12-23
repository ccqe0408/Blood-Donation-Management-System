import 'package:blood_donation_admin/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final start = DateTime(2026, 10, 26, 9);
  final end = DateTime(2026, 10, 26, 13);
  String at(DateTime now, {String stored = 'upcoming'}) => EventModel.statusAt(stored: stored, start: start, end: end, now: now);

  test('an event is upcoming before it starts, ongoing while it runs, completed after it ends', () {
    expect(at(DateTime(2026, 10, 26, 8)), 'upcoming');
    expect(at(DateTime(2026, 10, 26, 11)), 'ongoing');
    expect(at(DateTime(2026, 10, 26, 14)), 'completed');
  });

  test('a cancelled event stays cancelled whatever the time', () {
    expect(at(DateTime(2026, 10, 26, 8), stored: 'cancelled'), 'cancelled');
    expect(at(DateTime(2026, 10, 26, 14), stored: 'cancelled'), 'cancelled');
  });
}
