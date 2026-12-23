import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../config/theme.dart';
import '../l10n/app_localizations.dart';
import '../models/models.dart';
import 'quick_actions.dart';

/// When the blood bank takes donors and its phone (a tap calls it), so nobody
/// pledges a day it is closed. Staff give them with the appeal; whatever is
/// missing, the donor is told to contact the blood bank first.
class AppealHours extends StatelessWidget {
  final AppealModel appeal;

  /// Opens Help & Contact; left out where the donor is in a dialog.
  final bool linkToHelp;
  const AppealHours(this.appeal, {super.key, this.linkToHelp = true});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final hours = appeal.hours(Localizations.localeOf(context).languageCode);
    final phone = appeal.bankPhone;
    final style = Theme.of(context).textTheme.bodyMedium;
    Widget line(IconData icon, Widget child) => Row(children: [
          Icon(icon, size: 18, color: AppTheme.muted),
          const SizedBox(width: 10),
          Expanded(child: child),
        ]);
    Widget link(String label, VoidCallback onPressed) => Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 40), alignment: Alignment.centerLeft),
            onPressed: onPressed,
            child: Text(label),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      line(Icons.schedule_rounded, hours.isEmpty ? Text(l10n.contactBeforeGoing, style: style) : Text('${l10n.donationHours}: $hours', style: style)),
      if (phone.isNotEmpty)
        line(Icons.call_outlined, link(phone, () => openExternal(context, telUriOf(phone), l10n.cannotOpenLink)))
      else if (hours.isEmpty && linkToHelp)
        line(Icons.support_agent_rounded, link(l10n.contactBloodBank, () => context.push('/profile/help'))),
    ]);
  }
}
