import 'package:flutter/material.dart';
import '../config/theme.dart';
import '../l10n/app_localizations.dart';
import 'cplus.dart';

/// What every donor must know before coming, to an event or for an appeal;
/// always shown so it does not depend on staff remembering to write it.
class DonorNotes extends StatelessWidget {
  const DonorNotes({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return CPlusCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l10n.donorNotesTitle, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 10),
        for (final (icon, text) in [
          (Icons.badge_outlined, l10n.donorNote1),
          (Icons.restaurant_rounded, l10n.donorNote2),
          (Icons.sick_outlined, l10n.donorNote3),
        ])
          NoteLine(icon: icon, text: text),
      ]),
    );
  }
}

/// One line of advice: an icon and a sentence.
class NoteLine extends StatelessWidget {
  final IconData icon;
  final String text;
  const NoteLine({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: AppTheme.muted),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyMedium)),
        ]),
      );
}
