import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../config/theme.dart';
import '../l10n/app_localizations.dart';
import '../models/models.dart';
import 'cplus.dart';
import 'eligibility_text.dart';

/// Why a button is greyed out, in words, with the one thing the donor can do
/// about it.
class ReasonNote extends StatelessWidget {
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;
  const ReasonNote(this.text, {super.key, this.actionLabel, this.onAction});

  factory ReasonNote.forReason(BuildContext context, Ineligibility reason) {
    final l10n = AppLocalizations.of(context)!;
    final text = ineligibilityText(l10n, reason, Localizations.localeOf(context).languageCode);
    return switch (reason.kind) {
      IneligibleKind.deactivated || IneligibleKind.deferredForGood || IneligibleKind.tooOldFirstTime =>
        ReasonNote(text, actionLabel: l10n.contactBloodBank, onAction: () => context.push('/profile/help')),
      IneligibleKind.noBloodType || IneligibleKind.underweight =>
        ReasonNote(text, actionLabel: l10n.editProfile, onAction: () => context.push('/profile/edit')),
      IneligibleKind.bookingTooClose =>
        ReasonNote(text, actionLabel: l10n.viewMyBookings, onAction: () => context.push('/profile/bookings')),
      _ => ReasonNote(text),
    };
  }

  @override
  Widget build(BuildContext context) {
    return CPlusCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.info_outline_rounded, color: AppTheme.wait, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(text, style: Theme.of(context).textTheme.bodyMedium),
            if (actionLabel != null)
              TextButton(
                style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 40), alignment: Alignment.centerLeft),
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
          ]),
        ),
      ]),
    );
  }
}
