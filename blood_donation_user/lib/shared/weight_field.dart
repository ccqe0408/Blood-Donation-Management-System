import 'package:flutter/widgets.dart';
import '../l10n/app_localizations.dart';

/// Checks a weight typed in kg. A donor below PDN's minimum may still save it:
/// they are told so when they try to book, not here.
String? validateWeight(BuildContext context, String? value, {required bool required}) {
  final l10n = AppLocalizations.of(context)!;
  if (value == null || value.isEmpty) return required ? l10n.required : null;
  final kg = int.tryParse(value);
  if (kg == null || kg < 30 || kg > 250) return l10n.weightInvalid;
  return null;
}
