import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../repositories/deferral_repository.dart';
import '../../../repositories/repositories.dart';
import '../../../features/auth/bloc/auth_bloc.dart';
import '../../../features/auth/bloc/auth_state.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/cplus.dart';
import '../../../shared/deferral_reason.dart';
import '../../../shared/failure.dart';
import '../../events/widgets/event_card.dart';

/// Every visit to give blood: the donations, and the times the donor was
/// turned away.
class DonationHistoryScreen extends StatelessWidget {
  const DonationHistoryScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final authState = context.read<AuthBloc>().state as AuthAuthenticated;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.donationHistory)),
      body: LiveData<List<DonationRecordModel>>(
        create: () => context.read<DonationRepository>().userDonationsStream(authState.userId),
        builder: (context, records) => LiveData<List<Deferral>>(
          create: () => context.read<DeferralRepository>().deferralsStream(authState.userId),
          // The donations are still worth showing without them.
          onProblem: _list(context, records, null),
          builder: (context, deferrals) => _list(context, records, deferrals),
        ),
      ),
    );
  }

  /// [deferrals] is null when they could not be read.
  Widget _list(BuildContext context, List<DonationRecordModel> records, List<Deferral>? deferrals) {
    final l10n = AppLocalizations.of(context)!;
    if (records.isEmpty && deferrals != null && deferrals.isEmpty) {
      return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.bloodtype_outlined, size: 64, color: AppTheme.textSecondary),
        const SizedBox(height: 16),
        Text(l10n.noDonations, style: Theme.of(context).textTheme.bodyLarge),
      ]));
    }
    // Newest first, grouped by year; the donor's blood type is the same
    // on every row, so the date leads instead.
    final counted = records.where((r) => r.status != 'cancelled');
    final totalMl = counted.fold<int>(0, (sum, r) => sum + r.volumeMl);
    final locale = Localizations.localeOf(context).languageCode;
    final children = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
        child: Text('${l10n.donationsCount(counted.length)} · ${l10n.mlGiven(totalMl)}',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppTheme.muted)),
      ),
    ];
    if (deferrals == null) {
      children.add(Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 6),
        child: Text(l10n.deferralsNotLoaded, style: const TextStyle(color: AppTheme.error)),
      ));
    }
    final visits = <(DateTime, Widget)>[
      for (final r in records) (r.donationDate, _DonationRow(record: r, locale: locale)),
      for (final d in deferrals ?? const <Deferral>[]) (d.at!, _DeferralRow(deferral: d, locale: locale)),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    int? year;
    for (final (date, row) in visits) {
      if (date.year != year) {
        year = date.year;
        children.add(Padding(
          padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
          child: Text('$year', style: Theme.of(context).textTheme.titleSmall?.copyWith(color: AppTheme.muted)),
        ));
      }
      children.add(row);
    }
    return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: children);
  }
}

/// One time the donor was turned away: when, why, and when they may come back.
class _DeferralRow extends StatelessWidget {
  final Deferral deferral;
  final String locale;
  const _DeferralRow({required this.deferral, required this.locale});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final over = !deferral.blocks(DateTime.now());
    return CPlusCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
      onTap: () => context.push('/profile/deferrals/${deferral.id}'),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Opacity(opacity: over ? 0.45 : 1, child: DateBlock(date: deferral.at!, locale: locale)),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(deferralReason(l10n, deferral.reason), maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              deferral.forGood ? l10n.contactBloodBank : '${l10n.donateAgainFrom} ${DateFormat('d MMM yyyy', locale).format(deferral.until!)}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppTheme.muted),
            ),
            const SizedBox(height: 10),
            StatusChip(label: l10n.deferralLabel, tone: over ? ChipTone.muted : ChipTone.wait),
          ]),
        ),
        const Padding(
          padding: EdgeInsets.only(top: 2, left: 4),
          child: Icon(Icons.chevron_right_rounded, color: AppTheme.muted, size: 22),
        ),
      ]),
    );
  }
}

/// One donation: when, which event or hospital, and how much was given.
class _DonationRow extends StatelessWidget {
  final DonationRecordModel record;
  final String locale;
  const _DonationRow({required this.record, required this.locale});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isCancelled = record.status == 'cancelled';
    return CPlusCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
      onTap: () => context.push('/profile/donations/${record.id}'),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Opacity(opacity: isCancelled ? 0.45 : 1, child: DateBlock(date: record.donationDate, locale: locale)),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(record.eventName, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(record.location, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppTheme.muted)),
            const SizedBox(height: 10),
            Row(children: [
              Text('${record.volumeMl} ml', style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: isCancelled ? AppTheme.muted : AppTheme.ink,
                decoration: isCancelled ? TextDecoration.lineThrough : null,
                fontFeatures: const [FontFeature.tabularFigures()],
              )),
              if (isCancelled) ...[const SizedBox(width: 10), StatusChip(label: l10n.cancelled)],
            ]),
          ]),
        ),
        const Padding(
          padding: EdgeInsets.only(top: 2, left: 4),
          child: Icon(Icons.chevron_right_rounded, color: AppTheme.muted, size: 22),
        ),
      ]),
    );
  }
}
