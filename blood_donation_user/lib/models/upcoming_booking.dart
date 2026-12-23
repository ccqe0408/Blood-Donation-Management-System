import 'booking_model.dart';
import 'event_model.dart';

/// The donor's next booked event, for the reminder on the home screen.
class UpcomingBooking {
  final BookingModel booking;
  final EventModel event;
  const UpcomingBooking(this.booking, this.event);

  /// The soonest event the donor still holds a place at and that is still
  /// open (not cancelled, not ended), or null.
  static UpcomingBooking? find(List<BookingModel> bookings, Map<String, EventModel?> eventsById, DateTime now) {
    final upcoming = all(bookings, eventsById, now);
    return upcoming.isEmpty ? null : upcoming.first;
  }

  /// Every such booking, soonest first.
  static List<UpcomingBooking> all(List<BookingModel> bookings, Map<String, EventModel?> eventsById, DateTime now) {
    final upcoming = <UpcomingBooking>[];
    for (final b in bookings) {
      if (b.status != 'booked' || b.attended) continue;
      final e = eventsById[b.eventId];
      if (e == null || e.status == 'cancelled' || !e.endTime.isAfter(now)) continue;
      upcoming.add(UpcomingBooking(b, e));
    }
    return upcoming..sort((a, b) => a.event.startTime.compareTo(b.event.startTime));
  }

  int daysUntil(DateTime now) => daysFrom(now, event.startTime);

  /// Whole days from [now]'s day to [to]'s: 0 is today, 1 tomorrow.
  static int daysFrom(DateTime now, DateTime to) {
    final days = DateTime.utc(to.year, to.month, to.day).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
    return days < 0 ? 0 : days;
  }
}
