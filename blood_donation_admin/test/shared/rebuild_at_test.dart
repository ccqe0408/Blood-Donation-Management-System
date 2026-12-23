import 'package:blood_donation_admin/models/models.dart';
import 'package:blood_donation_admin/shared/rebuild_at.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

EventModel _event(DateTime start, DateTime end, {String status = 'upcoming'}) => EventModel(
      id: 'e', name: 'Drive', organizer: '', description: '', location: const GeoPoint(0, 0), locationName: '',
      address: '', startTime: start, endTime: end, status: status, createdBy: '', createdAt: start,
    );

void main() {
  test('donors are scanned on the day, until the event ends', () {
    final e = _event(DateTime(2026, 12, 21, 9), DateTime(2026, 12, 21, 17));
    expect(e.takesDonors(DateTime(2026, 12, 20, 23)), isFalse);
    expect(e.takesDonors(DateTime(2026, 12, 21, 7)), isTrue, reason: 'setting up before it starts');
    expect(e.takesDonors(DateTime(2026, 12, 21, 17)), isTrue);
    expect(e.takesDonors(DateTime(2026, 12, 21, 17, 0, 1)), isFalse);
    expect(_event(e.startTime, e.endTime, status: 'cancelled').takesDonors(DateTime(2026, 12, 21, 12)), isFalse);
  });

  testWidgets('a page left open changes as the event ends', (tester) async {
    // The event ends 3 s from now. The first frame can take about a second on a
    // busy computer, and the page must still show the event as ongoing then.
    final e = _event(DateTime.now().subtract(const Duration(hours: 1)), DateTime.now().add(const Duration(seconds: 3)));
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(home: RebuildAt(times: [e.startTime, e.endTime], builder: (_) => Text(e.derivedStatus))));
      expect(find.text('ongoing'), findsOneWidget);
      // Wait until just after the end; the page has to build again by itself.
      await Future<void>.delayed(e.endTime.difference(DateTime.now()) + const Duration(milliseconds: 300));
    });
    await tester.pump();
    expect(find.text('completed'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
