import 'package:blood_donation_admin/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

AppealModel _appeal(String id, String urgency, int day) => AppealModel(
    id: id, bloodType: 'O+', hospital: 'H', hospitalAddress: '', unitsNeeded: 5, urgency: urgency,
    expiredAt: DateTime(2027, 1, day), createdAt: DateTime(2026, 12, 1));

void main() {
  test('numbers count up by creation within each year', () {
    final numbers = sequenceNumbers([
      (id: 'c', createdAt: DateTime(2027, 1, 1)),
      (id: 'b', createdAt: DateTime(2026, 5, 2)),
      (id: 'a', createdAt: DateTime(2026, 5, 1)),
    ], 'APL');
    expect(numbers, {'a': 'APL-2026-0001', 'b': 'APL-2026-0002', 'c': 'APL-2027-0001'});
  });

  test('appeals go by urgency, then by deadline', () {
    final list = [_appeal('normal', 'normal', 1), _appeal('urgent', 'high', 2), _appeal('later', 'critical', 9), _appeal('sooner', 'critical', 3)]
      ..sort(AppealModel.byUrgency);
    expect(list.map((a) => a.id), ['sooner', 'later', 'urgent', 'normal']);
    expect(list[2].urgencyLabel, 'Urgent');
  });
}
