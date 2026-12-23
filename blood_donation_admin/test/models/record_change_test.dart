import 'package:flutter_test/flutter_test.dart';
import 'package:blood_donation_admin/models/models.dart';

DonationRecordModel _record({String bloodType = 'O+', int volumeMl = 450, String donationType = 'whole_blood', String? notes}) =>
    DonationRecordModel(
      id: 'r1', userId: 'u1', eventId: 'e1', bloodType: bloodType, volumeMl: volumeMl,
      donationDate: DateTime(2026, 11, 3), location: 'Hall', eventName: 'Drive', donationType: donationType,
      notes: notes, recordedBy: 'a1', createdAt: DateTime(2026, 11, 3),
    );

void main() {
  group('RecordChange.diff', () {
    test('lists only the fields that changed, before and after', () {
      final changes = RecordChange.diff(_record(), _record(bloodType: 'B+', volumeMl: 350));
      expect(changes.keys, ['bloodType', 'volumeMl']);
      expect(changes['bloodType'], (from: 'O+', to: 'B+'));
      expect(changes['volumeMl'], (from: 450, to: 350));
    });

    test('a move to another event shows both names, even when they are the same', () {
      final moved = _record().copyWith(eventId: 'e2', eventName: 'Campus Drive', location: 'Campus');
      final changes = RecordChange.diff(_record(), moved);
      expect(changes, {'eventName': (from: 'Drive', to: 'Campus Drive')});
      expect(RecordChange.donorSummary(changes), (en: 'Event Drive → Campus Drive', ms: 'Acara Drive → Campus Drive'));
      expect(RecordChange.diff(_record(), _record().copyWith(eventId: 'e2')).keys, ['eventName']);
    });

    test('treats empty and missing notes as the same', () {
      expect(RecordChange.diff(_record(notes: null), _record(notes: '  ')), isEmpty);
      expect(RecordChange.diff(_record(notes: null), _record(notes: 'Hb 12.5')).keys, ['notes']);
    });
  });

  test('describes an edit in words', () {
    final change = RecordChange(
      id: 'h1', action: 'edited', by: 'a1', at: DateTime(2026, 11, 3),
      changes: RecordChange.diff(_record(), _record(volumeMl: 350, donationType: 'component')),
    );
    expect(change.changeSummary, 'Volume 450 ml → 350 ml; Donation type Whole blood → Component');
    expect(change.actionLabel, 'Edited');
  });
}
