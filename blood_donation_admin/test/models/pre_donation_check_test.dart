import 'package:blood_donation_admin/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  List<String> reasons({double kg = 60, double hb = 14, int sys = 120, int dia = 80, DonorSex sex = DonorSex.male, String type = 'whole_blood'}) =>
      PreDonationCheck(weightKg: kg, haemoglobin: hb, systolic: sys, diastolic: dia, sex: sex, donationType: type)
          .problems.map((p) => p.reason).toList();

  test('within the limits, edges included, nothing is wrong', () {
    expect(reasons(), isEmpty);
    expect(reasons(kg: 45, hb: 13.5, sys: 100, dia: 70), isEmpty);
    expect(reasons(hb: 18, sys: 150, dia: 100), isEmpty);
    expect(reasons(hb: 12.5, sex: DonorSex.female), isEmpty);
  });

  test('each measurement outside its limit gives its deferral reason', () {
    expect(reasons(hb: 13.4), ['low_haemoglobin']);
    expect(reasons(hb: 12.4, sex: DonorSex.female), ['low_haemoglobin']);
    expect(reasons(hb: 18.1), ['other']);
    expect(reasons(sys: 151), ['blood_pressure']);
    expect(reasons(dia: 69), ['blood_pressure']);
    expect(reasons(kg: 44.9), ['low_weight']);
    expect(reasons(kg: 50, type: 'component'), ['other']);
    expect(reasons(hb: 10, sys: 90).length, 2);
  });

  test('every reason is one the deferral form knows', () {
    for (final r in [...reasons(kg: 40, hb: 10, sys: 90), ...reasons(hb: 19)]) {
      expect(DeferralModel.reasons, contains(r));
    }
  });

  test('a MyKad tells which Hb limit applies, a passport does not', () {
    expect(PreDonationCheck.sexFromId('990312105677'), DonorSex.male);
    expect(PreDonationCheck.sexFromId('990312105678'), DonorSex.female);
    expect(PreDonationCheck.sexFromId('A1234567'), isNull);
  });

  test('a slipped decimal point is not taken for a measurement', () {
    expect(PreDonationCheck.parse('125', min: 3, max: 25), isNull);
    expect(PreDonationCheck.parse('12,5', min: 3, max: 25), 12.5);
  });

  test('a bag number is stored the same however it is typed or scanned', () {
    expect(normaliseBagNo('=w0000 26-123 456'), 'W000026123456');
    expect(normaliseBagNo('12'), isNull);
    expect(normaliseBagNo('A' * 31), isNull);
  });
}
