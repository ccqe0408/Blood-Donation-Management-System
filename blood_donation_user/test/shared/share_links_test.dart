import 'package:blood_donation_user/shared/share_links.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('WhatsApp opens with the message ready to send', () {
    final uri = whatsAppUri('Jom derma darah!\nDewan Bandaran');
    expect(uri.host, 'wa.me');
    expect(uri.queryParameters['text'], 'Jom derma darah!\nDewan Bandaran');
  });

  test('the calendar link carries the event in UTC, as Google Calendar wants', () {
    final uri = googleCalendarUri(
      title: 'Drive JB', location: 'Dewan Bandaran, JB', details: 'Bring your IC',
      start: DateTime.utc(2026, 11, 10, 1), end: DateTime.utc(2026, 11, 10, 5, 30),
    );
    expect(uri.host, 'calendar.google.com');
    expect(uri.queryParameters['action'], 'TEMPLATE');
    expect(uri.queryParameters['text'], 'Drive JB');
    expect(uri.queryParameters['dates'], '20261110T010000Z/20261110T053000Z');
    expect(uri.queryParameters['location'], 'Dewan Bandaran, JB');
    expect(uri.queryParameters['details'], 'Bring your IC');
  });
}
