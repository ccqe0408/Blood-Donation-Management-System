import 'package:blood_donation_user/models/models.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

EventModel event({required DateTime start, required DateTime end, String status = 'upcoming'}) => EventModel(
      id: 'e1',
      name: 'Drive',
      organizer: 'Hospital',
      description: '',
      location: const GeoPoint(1.5, 103.7),
      locationName: 'Hall',
      address: 'Johor Bahru',
      startTime: start,
      endTime: end,
      status: status,
      createdBy: 'a1',
      createdAt: DateTime(2026, 1, 1),
    );

void main() {
  final now = DateTime.now();

  test('an event is upcoming before it starts, ongoing while it runs, completed after it ends', () {
    expect(event(start: now.add(const Duration(days: 1)), end: now.add(const Duration(days: 1, hours: 4))).derivedStatus, 'upcoming');
    expect(event(start: now.subtract(const Duration(hours: 1)), end: now.add(const Duration(hours: 3))).derivedStatus, 'ongoing');
    expect(event(start: now.subtract(const Duration(days: 2)), end: now.subtract(const Duration(days: 1))).derivedStatus, 'completed');
  });

  test('a cancelled event stays cancelled whatever the time', () {
    expect(event(start: now.add(const Duration(days: 1)), end: now.add(const Duration(days: 2)), status: 'cancelled').derivedStatus, 'cancelled');
  });
}
