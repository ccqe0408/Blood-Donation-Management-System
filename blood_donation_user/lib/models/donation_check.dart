import 'donation_record_model.dart';
import 'eligibility.dart';

/// What the National Blood Centre accepts before a donation. The same numbers
/// as the admin app, from Transfusion Practice Guidelines, 4th edition
/// (National Blood Centre, Ministry of Health Malaysia, June 2016), section 2.0.
class DonationLimits {
  static const minWeightWholeBlood = DonorEligibility.minWeightKg;
  static const minWeightComponent = 55;
  static const minHbMale = 13.5;
  static const minHbFemale = 12.5;
  static const maxHb = 18;
  static const minSystolic = 100, maxSystolic = 150;
  static const minDiastolic = 70, maxDiastolic = 100;

  static int minWeight(String donationType) => donationType == 'component' ? minWeightComponent : minWeightWholeBlood;

  static const hbMen = '$minHbMale–$maxHb g/dL';
  static const hbWomen = '$minHbFemale–$maxHb g/dL';
  static const bloodPressure = '$minSystolic–$maxSystolic / $minDiastolic–$maxDiastolic mmHg';

  /// True for a man, false for a woman, from a MyKad's last digit; null for a
  /// passport, where either haemoglobin range may apply.
  static bool? isMale(String ic) => RegExp(r'^\d{12}$').hasMatch(ic) ? int.parse(ic[11]).isOdd : null;

  /// 58 rather than 58.0, but 12.4 as it is.
  static String show(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  static bool any(DonationRecordModel r) =>
      r.weightKg != null || r.haemoglobin != null || (r.bpSystolic != null && r.bpDiastolic != null);
}
