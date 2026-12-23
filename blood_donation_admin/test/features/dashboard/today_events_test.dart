import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:blood_donation_admin/models/models.dart';

EventModel _event(String id, DateTime start, DateTime end, {String status = 'upcoming'}) => EventModel(
      id: id, name: id, organizer: '', description: '', location: const GeoPoint(0, 0), locationName: '',
      address: '', startTime: start, endTime: end, status: status, createdBy: '', createdAt: start,
    );

void main() {
  final now = DateTime(2026, 11, 3, 10);

  test('keeps events running today, earliest first', () {
    final events = [
      _event('afternoon', DateTime(2026, 11, 3, 14), DateTime(2026, 11, 3, 17)),
      _event('morning', DateTime(2026, 11, 3, 8), DateTime(2026, 11, 3, 12)),
      _event('twoDays', DateTime(2026, 11, 2, 9), DateTime(2026, 11, 3, 13)),
      _event('ended', DateTime(2026, 11, 3, 7), DateTime(2026, 11, 3, 9)),
    ];
    expect(EventModel.today(events, now).map((e) => e.id), ['twoDays', 'ended', 'morning', 'afternoon']);
  });

  test('leaves out other days and cancelled events', () {
    final events = [
      _event('yesterday', DateTime(2026, 11, 2, 9), DateTime(2026, 11, 2, 17)),
      _event('tomorrow', DateTime(2026, 11, 4, 9), DateTime(2026, 11, 4, 17)),
      _event('cancelled', DateTime(2026, 11, 3, 9), DateTime(2026, 11, 3, 17), status: 'cancelled'),
    ];
    expect(EventModel.today(events, now), isEmpty);
  });
}
