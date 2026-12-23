import 'package:blood_donation_admin/features/emergency/utils/appeal_filter.dart';
import 'package:blood_donation_admin/features/events/utils/event_filter.dart';
import 'package:blood_donation_admin/features/events/widgets/on_site_view.dart';
import 'package:blood_donation_admin/models/models.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

EventModel _event(DateTime start, DateTime end, {String status = 'upcoming', String state = '', String address = ''}) => EventModel(
      id: 'e', name: 'Mega Drive', organizer: 'PDN', description: '', location: const GeoPoint(0, 0), locationName: 'Town Hall',
      address: address, state: state, startTime: start, endTime: end, status: status, createdBy: '', createdAt: start,
    );

AppealModel _appeal(String id, {String hospital = 'Hospital A', String type = 'O-', List<String> gives = const ['O-'], String urgency = 'normal', int got = 0, int days = 5, String status = 'active'}) =>
    AppealModel(
      id: id, bloodType: type, compatibleBloodTypes: gives, hospital: hospital, hospitalAddress: '', unitsNeeded: 2, unitsCollected: got,
      urgency: urgency, expiredAt: DateTime(2026, 11, 3 + days), createdAt: DateTime(2026, 11, 1), status: status,
    );

void main() {
  final now = DateTime(2026, 11, 4, 10); // a Wednesday

  group('events', () {
    test('a tab goes by date alone, so a cancelled event stays at its date', () {
      expect(eventTab(_event(DateTime(2026, 11, 4, 8), DateTime(2026, 11, 4, 9)), now), 'today');
      expect(eventTab(_event(DateTime(2026, 11, 5, 8), DateTime(2026, 11, 5, 9), status: 'cancelled'), now), 'upcoming');
      expect(eventTab(_event(DateTime(2026, 11, 3, 8), DateTime(2026, 11, 3, 9)), now), 'past');
      expect(eventTab(_event(DateTime(2026, 11, 3, 8), DateTime(2026, 11, 5, 9)), now), 'today');
    });

    test('this week runs Monday to Sunday, this month to its last day', () {
      final week = quickDates('week', now)!;
      expect((week.start, week.end), (DateTime(2026, 11, 2), DateTime(2026, 11, 8)));
      expect(quickDates('month', now)!.end, DateTime(2026, 11, 30));
      bool inWeek(int day) => eventMatches(_event(DateTime(2026, 11, day, 9), DateTime(2026, 11, day, 17)), number: '', dates: week);
      expect([1, 2, 8, 9].map(inWeek), [false, true, true, false]);
    });

    test('search finds name, number, organizer and place', () {
      final e = _event(now, now);
      for (final q in ['mega', 'evt-2026-0007', 'pdn', ' town ']) {
        expect(eventMatches(e, number: 'EVT-2026-0007', query: q), isTrue, reason: q);
      }
      expect(eventMatches(e, number: 'EVT-2026-0007', query: 'campus'), isFalse);
    });

    test('the state is the one chosen, else read from the address', () {
      expect(eventMatches(_event(now, now, state: 'Johor', address: 'Kuala Lumpur'), number: '', state: 'Johor'), isTrue);
      expect(eventMatches(_event(now, now, address: 'Jalan 1, Skudai'), number: '', state: 'Johor'), isTrue);
    });
  });

  group('appeals', () {
    test('are grouped by blood bank however its name was typed, the most urgent bank first', () {
      final groups = AppealModel.byHospital([
        _appeal('1', hospital: 'Hospital A'), _appeal('2', hospital: 'Hospital B', urgency: 'critical'), _appeal('3', hospital: ' hospital  a ', urgency: 'high'),
      ]);
      expect(groups.map((g) => g.appeals.map((a) => a.id).toList()), [['2'], ['3', '1']]);
    });

    test('filters combine', () {
      final a = _appeal('1', urgency: 'high', got: 2);
      bool fits(Map<String, String> chosen) => appealMatches(a, number: 'APL-2026-0001', now: now, chosen: chosen);
      expect(fits({'status': 'fulfilled', 'urgency': 'high', 'hospital': 'hospital a'}), isTrue);
      expect(fits({'status': 'active'}), isFalse);
      expect(fits({'type': 'low_inventory'}), isFalse);
    });

    ({List<AppealModel> options, AppealModel? suggested}) pick(String blood, {Set<String> pledged = const {}, String? from}) => AppealModel.optionsFor(
          [
            _appeal('normal', days: 2), _appeal('critical', urgency: 'critical'),
            _appeal('o+', type: 'O+', gives: const ['O+', 'O-'], urgency: 'high'),
            _appeal('full', urgency: 'critical', got: 2), _appeal('closed', status: 'closed'), _appeal('elsewhere', hospital: 'Hospital B', urgency: 'critical'),
          ],
          hospital: 'HOSPITAL A', bloodType: blood, now: now, pledgedIds: pledged, preferredId: from,
        );

    test('a scanned donor is offered only open appeals here that can use their blood', () {
      expect(pick('O-').options.map((a) => a.id), ['critical', 'o+', 'normal']);
      expect(pick('O+').options.map((a) => a.id), ['o+']);
      expect(pick('B+').options, isEmpty);
      expect(pick('').suggested, isNull);
    });

    test('the one scanned from comes first, then one pledged to, then the most urgent', () {
      expect(pick('O-').suggested!.id, 'critical');
      expect(pick('O-', pledged: {'normal'}).suggested!.id, 'normal');
      expect(pick('O-', pledged: {'normal'}, from: 'o+').suggested!.id, 'o+');
      // Their blood does not suit the one scanned from.
      expect(pick('O+', from: 'critical').suggested!.id, 'o+');
    });
  });

  test('how long a donor has waited', () {
    expect(waitedText(const Duration(seconds: 30)), 'just now');
    expect(waitedText(const Duration(minutes: 12)), '12 min');
    expect(waitedText(const Duration(minutes: 65)), '1 h 5 min');
    expect(waitedText(const Duration(hours: 2)), '2 h');
  });
}
