import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../config/theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/models.dart';
import '../../../repositories/deferral_repository.dart';
import '../../../shared/cplus.dart';
import '../../../shared/deferral_reason.dart';
import '../../../shared/failure.dart';
import '../../../features/auth/bloc/auth_bloc.dart';
import '../../../features/auth/bloc/auth_state.dart';

/// One time the donor was turned away: when, why, and when they may come back.
class DeferralDetailScreen extends StatelessWidget {
  final String deferralId;
  const DeferralDetailScreen({super.key, required this.deferralId});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;
    final userId = (context.read<AuthBloc>().state as AuthAuthenticated).userId;
    final day = DateFormat('d MMM yyyy', locale);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.deferralLabel)),
      body: LiveData<List<Deferral>>(
        create: () => context.read<DeferralRepository>().deferralsStream(userId),
        watch: userId,
        builder: (context, deferrals) {
          final d = deferrals.where((d) => d.id == deferralId).firstOrNull;
          if (d == null) {
            return Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(l10n.deferralGone, textAlign: TextAlign.center)));
          }
          Widget row(String label, String value) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Text(label, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppTheme.muted))),
                  const SizedBox(width: 12),
                  Expanded(child: Text(value, textAlign: TextAlign.end, style: Theme.of(context).textTheme.titleSmall)),
                ]),
              );
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
            CPlusCard(
              child: Column(children: [
                row(l10n.deferralDate, day.format(d.at!)),
                const Divider(),
                row(l10n.reasonLabel, deferralReason(l10n, d.reason)),
                const Divider(),
                row(l10n.donateAgainFrom, d.forGood ? l10n.contactBloodBank : day.format(d.until!)),
              ]),
            ),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: () => context.push('/profile/help'), child: Text(l10n.contactBloodBank)),
          ]);
        },
      ),
    );
  }
}
