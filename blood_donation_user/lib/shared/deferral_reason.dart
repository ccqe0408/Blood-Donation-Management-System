import '../l10n/app_localizations.dart';

/// A deferral's reason code in the donor's language, worded as in the notice
/// they got on the day.
String deferralReason(AppLocalizations l10n, String code) => switch (code) {
      'low_haemoglobin' => l10n.deferralLowHaemoglobin,
      'low_weight' => l10n.deferralLowWeight,
      'blood_pressure' => l10n.deferralBloodPressure,
      'unwell' => l10n.deferralUnwell,
      'medication' => l10n.deferralMedication,
      'recent_procedure' => l10n.deferralProcedure,
      'recent_travel' => l10n.deferralTravel,
      _ => l10n.deferralOther,
    };
