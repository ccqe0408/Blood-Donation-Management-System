import 'package:blood_donation_admin/features/dashboard/utils/dashboard_alerts.dart';
import 'package:blood_donation_admin/features/dashboard/widgets/kpi_row.dart';
import 'package:blood_donation_admin/models/appeal_model.dart';
import 'package:blood_donation_admin/models/blood_collection.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

AppealModel _appeal(String id, DateTime expiredAt, {String status = 'active'}) => AppealModel(
      id: id, bloodType: 'O-', hospital: 'HKL', hospitalAddress: '', unitsNeeded: 4,
      expiredAt: expiredAt, status: status, createdAt: DateTime(2026, 10, 1),
    );

Map<String, dynamic> _event(DateTime start, DateTime end, {String status = 'upcoming'}) =>
    {'startTime': Timestamp.fromDate(start), 'endTime': Timestamp.fromDate(end), 'status': status};

void main() {
  final now = DateTime(2026, 11, 2, 10);

  test('open appeals come first, soonest deadline first, and closed or expired ones are left out', () {
    final alerts = dashboardAlerts(records: const [], now: now, appeals: [
      _appeal('later', DateTime(2026, 11, 9)),
      _appeal('sooner', DateTime(2026, 11, 3)),
      _appeal('expired', DateTime(2026, 11, 1)),
      _appeal('closed', DateTime(2026, 11, 5), status: 'closed'),
    ]);
    final appeals = alerts.where((a) => a.kind == DashboardAlertKind.appeal).map((a) => a.appealId);
    expect(appeals, ['sooner', 'later']);
    expect(alerts.first.kind, DashboardAlertKind.appeal);
  });

  test('a type that met its target raises no collection alert', () {
    final records = [
      for (final t in BloodCollection.types)
        {'bloodType': t, 'volumeMl': BloodCollection.targetMl[t], 'donationDate': Timestamp.fromDate(now), 'status': 'active'},
    ];
    final alerts = dashboardAlerts(records: records, appeals: const [], now: now);
    expect(alerts, isEmpty);
  });

  test('a blood type already under appeal gets no second, low-collection alert', () {
    final alerts = dashboardAlerts(records: const [], now: now, appeals: [_appeal('a', DateTime(2026, 11, 9))]);
    final low = alerts.where((a) => a.kind == DashboardAlertKind.collection).map((a) => a.message.split(' ').first);
    expect(low, isNot(contains('O-')));
    expect(low, contains('O+'));
  });

  test('events today and upcoming are counted apart, cancelled ones not at all', () {
    final counts = eventDayCounts([
      _event(DateTime(2026, 11, 2, 9), DateTime(2026, 11, 2, 17)),
      _event(DateTime(2026, 11, 2, 7), DateTime(2026, 11, 2, 9)),
      _event(DateTime(2026, 11, 2, 18), DateTime(2026, 11, 2, 22)),
      _event(DateTime(2026, 11, 3, 9), DateTime(2026, 11, 3, 17)),
      _event(DateTime(2026, 11, 20, 9), DateTime(2026, 11, 20, 17)),
      _event(DateTime(2026, 11, 2, 9), DateTime(2026, 11, 2, 17), status: 'cancelled'),
    ], now);
    expect(counts.today, 3);
    expect(counts.upcoming, 2);
  });
}
