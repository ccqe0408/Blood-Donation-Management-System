import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../config/theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../../shared/cplus.dart';
import '../../../shared/failure.dart';
import '../../../shared/quick_actions.dart';

/// How to reach the blood bank, as a super admin sets it in the web console.
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final language = Localizations.localeOf(context).languageCode;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.helpContact)),
      body: LiveData<BloodBankContact>(
        create: () => context.read<ContactRepository>().contactStream(),
        builder: (context, contact) {
          final hours = contact.hours(language);
          return ListView(padding: const EdgeInsets.all(18), children: [
            Text(l10n.helpIntro, style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 18),
            CPlusCard(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(children: [
                ListTile(
                  leading: const Icon(Icons.call_outlined, color: AppTheme.brand),
                  title: Text(l10n.phone),
                  subtitle: Text(contact.phone.isEmpty ? l10n.notProvided : contact.phone),
                  trailing: contact.phone.isEmpty ? null : const Icon(Icons.chevron_right_rounded, color: AppTheme.muted, size: 20),
                  onTap: contact.phone.isEmpty ? null : () => openExternal(context, contact.telUri, l10n.cannotOpenLink),
                ),
                const Divider(indent: 56),
                ListTile(
                  leading: const Icon(Icons.mail_outline_rounded, color: AppTheme.brand),
                  title: Text(l10n.email),
                  subtitle: Text(contact.email),
                  trailing: const Icon(Icons.chevron_right_rounded, color: AppTheme.muted, size: 20),
                  onTap: () => openExternal(context, contact.mailUri, l10n.cannotOpenLink),
                ),
                const Divider(indent: 56),
                ListTile(
                  leading: const Icon(Icons.schedule_rounded, color: AppTheme.inkSecondary),
                  title: Text(l10n.officeHours),
                  subtitle: Text(hours.isEmpty ? l10n.notProvided : hours),
                ),
              ]),
            ),
          ]);
        },
      ),
    );
  }
}
