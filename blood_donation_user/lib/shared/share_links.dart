import '../config/constants.dart';

/// [path] in the app on the web, for someone who may not have the app. They
/// sign in or register first, and then land on that page (see SharedPage).
String sharedLink(String path) => '${AppConstants.webUrl}/#$path';

/// Opens WhatsApp with [text] ready to send to a chat or group of the donor's
/// choosing; without WhatsApp, its web page.
Uri whatsAppUri(String text) => Uri.https('wa.me', '/', {'text': text});

/// Opens Google Calendar (the app, else the browser) with the event filled in,
/// for the donor to save. No calendar plugin needed.
Uri googleCalendarUri({required String title, required DateTime start, required DateTime end, required String location, String details = ''}) =>
    Uri.https('calendar.google.com', '/calendar/render', {
      'action': 'TEMPLATE',
      'text': title,
      'dates': '${_calendarTime(start)}/${_calendarTime(end)}',
      'location': location,
      if (details.isNotEmpty) 'details': details,
    });

/// 20261110T010000Z: the form Google Calendar takes, in UTC.
String _calendarTime(DateTime t) {
  final u = t.toUtc();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${u.year}${two(u.month)}${two(u.day)}T${two(u.hour)}${two(u.minute)}${two(u.second)}Z';
}
