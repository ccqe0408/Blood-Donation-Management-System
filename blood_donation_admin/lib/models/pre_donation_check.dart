import 'deferral_model.dart';
import 'donor_identity.dart';

enum DonorSex { male, female }

/// The measurements taken before a donation and whether they are within the
/// National Blood Centre's limits.
///
/// Source: Transfusion Practice Guidelines, 4th edition (National Blood
/// Centre, Ministry of Health Malaysia, June 2016), section 2.0 "Weight and
/// Haemoglobin Level" and "Blood Pressure", and Appendix 1.
class PreDonationCheck {
  static const minWeightWholeBlood = 45.0;
  static const minWeightComponent = 55.0;
  static const minHbMale = 13.5;
  static const minHbFemale = 12.5;
  static const maxHb = 18.0;
  static const minSystolic = 100, maxSystolic = 150;
  static const minDiastolic = 70, maxDiastolic = 100;

  final double weightKg;
  final double haemoglobin;
  final int systolic;
  final int diastolic;
  final DonorSex sex;
  final String donationType;

  const PreDonationCheck({
    required this.weightKg, required this.haemoglobin, required this.systolic, required this.diastolic,
    required this.sex, required this.donationType,
  });

  /// A MyKad's last digit is odd for men and even for women; null for a
  /// passport, where staff say which limit applies.
  static DonorSex? sexFromId(String id) =>
      DonorIdentity.isMyKad(id) ? (int.parse(id[11]).isOdd ? DonorSex.male : DonorSex.female) : null;

  /// What is outside the limits, each with the deferral reason it calls for
  /// (a [DeferralModel.reasons] code). Empty when the donor may give blood.
  List<({String reason, String message})> get problems {
    final minWeight = donationType == 'component' ? minWeightComponent : minWeightWholeBlood;
    final minHb = sex == DonorSex.male ? minHbMale : minHbFemale;
    return [
      if (haemoglobin < minHb)
        (reason: 'low_haemoglobin', message: 'Hb ${show(haemoglobin)} g/dL is below $minHb g/dL.'),
      if (haemoglobin > maxHb)
        (reason: 'other', message: 'Hb ${show(haemoglobin)} g/dL is above $maxHb g/dL.'),
      if (systolic < minSystolic || systolic > maxSystolic || diastolic < minDiastolic || diastolic > maxDiastolic)
        (
          reason: 'blood_pressure',
          message: 'Blood pressure $systolic/$diastolic mmHg is outside $minSystolic-$maxSystolic / $minDiastolic-$maxDiastolic.',
        ),
      if (weightKg < minWeight)
        (
          // The stored reason reads "Under 45 kg", so 45 to 55 kg is "other".
          reason: weightKg < minWeightWholeBlood ? 'low_weight' : 'other',
          message: 'Weight ${show(weightKg)} kg is below the ${show(minWeight)} kg needed for '
              '${donationType == 'component' ? 'a component donation' : 'whole blood'}.',
        ),
    ];
  }

  /// 58 rather than 58.0, but 12.4 as it is.
  static String show(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  /// [text] as a number between [min] and [max], or null: catches a slip such
  /// as 125 typed for an Hb of 12.5. A comma counts as a decimal point.
  static double? parse(String text, {required double min, required double max}) {
    final v = double.tryParse(text.trim().replaceAll(',', '.'));
    return v == null || v < min || v > max ? null : v;
  }
}

/// A blood bag's number as it is stored: capitals and digits only, whatever
/// spacing or symbols the label or the scanner adds. Null when too short or
/// long to be one.
String? normaliseBagNo(String raw) {
  final s = raw.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
  return s.length < 4 || s.length > 30 ? null : s;
}
