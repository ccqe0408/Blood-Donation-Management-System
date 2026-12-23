import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../shared/cplus.dart';

/// What staff have typed of the measurements so far. Anything that cannot be
/// right (an Hb of 125) counts as not filled in yet.
class ScreeningInput extends ChangeNotifier {
  final weight = TextEditingController();
  final haemoglobin = TextEditingController();
  final systolic = TextEditingController();
  final diastolic = TextEditingController();
  DonorSex? _sex;

  ScreeningInput() {
    for (final c in [weight, haemoglobin, systolic, diastolic]) {
      c.addListener(notifyListeners);
    }
  }

  DonorSex? get sex => _sex;
  set sex(DonorSex? v) { _sex = v; notifyListeners(); }

  double? get weightKg => PreDonationCheck.parse(weight.text, min: 30, max: 250);
  double? get hb => PreDonationCheck.parse(haemoglobin.text, min: 3, max: 25);
  int? get sys => PreDonationCheck.parse(systolic.text, min: 50, max: 260)?.round();
  int? get dia => PreDonationCheck.parse(diastolic.text, min: 30, max: 160)?.round();

  /// The finished check, or null while something is missing.
  PreDonationCheck? check(String donationType) {
    final w = weightKg, h = hb, s = sys, d = dia, x = _sex;
    if (w == null || h == null || s == null || d == null || x == null || d >= s) return null;
    return PreDonationCheck(weightKg: w, haemoglobin: h, systolic: s, diastolic: d, sex: x, donationType: donationType);
  }

  /// Cleared for the next donor; a MyKad says which Hb limit applies.
  void startFor(UserModel? donor) {
    for (final c in [weight, haemoglobin, systolic, diastolic]) {
      c.clear();
    }
    sex = donor == null ? null : PreDonationCheck.sexFromId(donor.icPassport);
  }

  @override
  void dispose() {
    for (final c in [weight, haemoglobin, systolic, diastolic]) {
      c.dispose();
    }
    super.dispose();
  }
}

/// Weight, haemoglobin and blood pressure, measured just before the donation.
class ScreeningFields extends StatelessWidget {
  final ScreeningInput input;
  final UserModel donor;
  const ScreeningFields({super.key, required this.input, required this.donor});

  static final _number = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))];

  Widget _field(TextEditingController controller, String label, String unit, Object? value, {String? hint}) => TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.next,
        inputFormatters: _number,
        decoration: InputDecoration(
          labelText: label, suffixText: unit, hintText: hint,
          errorText: controller.text.isNotEmpty && value == null ? 'Check this' : null,
        ),
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: input,
      builder: (context, _) {
        final sys = input.sys, dia = input.dia;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SectionHeader('Check before donating'),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: _field(input.weight, 'Weight', 'kg', input.weightKg,
                hint: donor.weightKg == null ? null : 'Was ${donor.weightKg}')),
            const SizedBox(width: 10),
            Expanded(child: _field(input.haemoglobin, 'Hb', 'g/dL', input.hb)),
          ]),
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: _field(input.systolic, 'BP systolic', 'mmHg', sys)),
            const SizedBox(width: 10),
            Expanded(child: _field(input.diastolic, 'BP diastolic', 'mmHg', dia)),
          ]),
          if (sys != null && dia != null && dia >= sys)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('Systolic is the higher of the two numbers.', style: TextStyle(fontSize: 13, color: AppTheme.crimson)),
            ),
          // A MyKad says this itself; a passport does not.
          if (!DonorIdentity.isMyKad(donor.icPassport)) ...[
            const SizedBox(height: 12),
            const Text('Haemoglobin limit for', style: TextStyle(fontSize: 13, color: AppTheme.muted)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, children: [
              for (final (sex, label) in const [(DonorSex.male, 'Male'), (DonorSex.female, 'Female')])
                ChoiceChip(label: Text(label), selected: input.sex == sex, onSelected: (_) => input.sex = sex),
            ]),
          ],
        ]);
      },
    );
  }
}
