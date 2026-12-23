import 'package:blood_donation_user/models/models.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

EventModel event(String id, DateTime start, {String status = 'upcoming'}) => EventModel(
      id: id, name: 'Drive $id', organizer: 'HSA', description: '', location: const GeoPoint(1.5, 103.7),
      locationName: 'Hall', address: 'JB', startTime: start, endTime: start.add(const Duration(hours: 4)),
      status: status, createdBy: 'a1', createdAt: DateTime(2026, 1, 1),
    );
BookingModel booking(String eventId, {String status = 'booked'}) =>
    BookingModel(id: 'u1_$eventId', userId: 'u1', eventId: eventId, status: status, bookedAt: DateTime(2026, 10, 1));

void main() {
  final now = DateTime(2026, 10, 27, 9);

  test('the reminder shows the soonest booked event that has not ended', () {
    final next = UpcomingBooking.find(
      [booking('later'), booking('soon'), booking('past'), booking('dropped', status: 'cancelled'), booking('called-off')],
      {
        'later': event('later', DateTime(2026, 11, 20, 9)),
        'soon': event('soon', DateTime(2026, 10, 28, 9)),
        'past': event('past', DateTime(2026, 10, 1, 9)),
        'dropped': event('dropped', DateTime(2026, 10, 27, 12)),
        'called-off': event('called-off', DateTime(2026, 10, 27, 15), status: 'cancelled'),
      },
      now,
    );
    expect(next?.event.id, 'soon');
    expect(next?.daysUntil(now), 1);
  });

  test('there is nothing to remind about without an upcoming booking', () {
    expect(UpcomingBooking.find([booking('past')], {'past': event('past', DateTime(2026, 10, 1))}, now), isNull);
  });

  test('an event later today says today', () {
    final next = UpcomingBooking.find([booking('today')], {'today': event('today', DateTime(2026, 10, 27, 14))}, now);
    expect(next?.daysUntil(now), 0);
  });
}
