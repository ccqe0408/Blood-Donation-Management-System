import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../l10n/app_localizations.dart';
import '../models/eligibility.dart';

/// [reason] as a sentence in the donor's language.
String ineligibilityText(AppLocalizations l10n, Ineligibility reason, String locale) {
  switch (reason.kind) {
    case IneligibleKind.deactivated:
      return l10n.deactivatedReason;
    case IneligibleKind.noBloodType:
      return l10n.needBloodType;
    case IneligibleKind.tooYoung:
      return l10n.tooYoung(DonorEligibility.minAge);
    case IneligibleKind.tooOld:
      return l10n.tooOld(DonorEligibility.maxAge);
    case IneligibleKind.tooOldFirstTime:
      return l10n.tooOldFirstTime(DonorEligibility.firstTimeMaxAge);
    case IneligibleKind.underweight:
      return l10n.underweight(DonorEligibility.minWeightKg);
    case IneligibleKind.deferred:
      return l10n.deferredUntil(DateFormat('d MMM yyyy', locale).format(reason.until!));
    case IneligibleKind.deferredForGood:
      return l10n.deferredForGood;
    case IneligibleKind.recovering:
      return l10n.canDonateFrom(DateFormat('d MMM yyyy', locale).format(reason.until!));
    case IneligibleKind.bookingTooClose:
      return l10n.bookingTooClose(DateFormat('d MMM yyyy', locale).format(reason.until!), DonorEligibility.bookingGapDays);
  }
}

/// Tells the donor which [papers] to bring on the day and lets them go on
/// (true) or stop (false). With nothing to bring, goes on without asking.
Future<bool> confirmPapers(BuildContext context, List<DonorPaper> papers) async {
  if (papers.isEmpty) return true;
  final l10n = AppLocalizations.of(context)!;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.papersToBring),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final paper in papers)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.description_outlined, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text(switch (paper) {
                  DonorPaper.parentalConsent => l10n.paperParentalConsent,
                  DonorPaper.medicalClearance => l10n.paperMedicalClearance,
                })),
              ]),
            ),
          Text(l10n.papersCheckedOnSite, style: Theme.of(ctx).textTheme.bodySmall),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancel)),
        ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.papersWillBring)),
      ],
    ),
  );
  return ok ?? false;
}
