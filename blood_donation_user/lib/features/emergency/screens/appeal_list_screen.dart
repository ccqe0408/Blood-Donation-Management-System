import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart' show Position;
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../../features/auth/bloc/auth_bloc.dart';
import '../../../features/auth/bloc/auth_state.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/cplus.dart';
import '../../../shared/failure.dart';
import '../../../shared/location_helper.dart';

const _urgencyRank = {'critical': 0, 'high': 1, 'normal': 2};

/// Blood bank appeals still asking for donors. Appeals the donor's blood can
/// help come first, then the most urgent, then the soonest deadline.
class AppealListScreen extends StatefulWidget {
  const AppealListScreen({super.key});

  @override
  State<AppealListScreen> createState() => _AppealListScreenState();
}

class _AppealListScreenState extends State<AppealListScreen> {
  Position? _position;

  /// The appeals this donor has pledged to; the list does not wait for them.
  Set<String> _pledged = const {};
  StreamSubscription<List<PledgedAppeal>>? _pledgeSub;

  @override
  void initState() {
    super.initState();
    getCurrentPositionOrNull().then((p) {
      if (p != null && mounted) setState(() => _position = p);
    });
    final auth = context.read<AuthBloc>().state as AuthAuthenticated;
    _pledgeSub = context.read<AppealRepository>().myPledgesStream(auth.userId).listen((pledges) {
      if (mounted) setState(() => _pledged = {for (final p in pledges) p.appeal.id});
    }, onError: (Object e) => debugPrint('Appeals: pledges could not be read: $e'));
  }

  @override
  void dispose() {
    _pledgeSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final authState = context.read<AuthBloc>().state as AuthAuthenticated;
    final dateFormat = DateFormat('EEE, d MMM · h:mm a', Localizations.localeOf(context).languageCode);

    // The shell gives this tab its title bar.
    return Scaffold(
      body: LiveData<List<AppealModel>>(
        create: () => context.read<AppealRepository>().openAppealsStream(),
        builder: (context, open) {
          final now = DateTime.now();
          final appeals = open.where((a) => a.isOpen(now)).toList();

          return StreamBuilder<UserModel?>(
            stream: context.read<UserRepository>().userStream(authState.userId),
            builder: (context, userSnapshot) {
              final userBloodType = userSnapshot.data?.bloodType;
              bool matches(AppealModel a) => userBloodType != null && a.compatibleBloodTypes.contains(userBloodType);
              appeals.sort((a, b) {
                final byMatch = (matches(a) ? 0 : 1).compareTo(matches(b) ? 0 : 1);
                if (byMatch != 0) return byMatch;
                final byUrgency = (_urgencyRank[a.urgency] ?? 2).compareTo(_urgencyRank[b.urgency] ?? 2);
                if (byUrgency != 0) return byUrgency;
                return a.expiredAt.compareTo(b.expiredAt);
              });
              if (appeals.isEmpty) {
                return Center(child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(l10n.noEmergencyRequests, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
                  ]),
                ));
              }

              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                itemCount: appeals.length,
                separatorBuilder: (_, __) => const SizedBox(height: 14),
                itemBuilder: (context, index) {
                  final appeal = appeals[index];
                  final isMatch = matches(appeal);
                  final km = kmBetween(_position, appeal.hospitalLocation);
                  final progress = appeal.unitsNeeded > 0 ? appeal.unitsCollected / appeal.unitsNeeded : 0.0;
                  return CPlusCard(
                    onTap: () => context.go('/emergency/${appeal.id}'),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        BloodTypeTag(appeal.bloodType, urgent: appeal.urgency == 'critical'),
                        const SizedBox(width: 12),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(appeal.hospital, style: Theme.of(context).textTheme.titleMedium),
                          Text('${l10n.neededBy} ${dateFormat.format(appeal.expiredAt)}', style: Theme.of(context).textTheme.bodySmall),
                        ])),
                        if (km != null) ...[
                          const SizedBox(width: 8),
                          Text(kmText(km), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.inkSecondary)),
                        ],
                        const Icon(Icons.chevron_right_rounded, color: AppTheme.muted, size: 20),
                      ]),
                      const SizedBox(height: 12),
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        if (_pledged.contains(appeal.id)) StatusChip(label: l10n.statusPledged, tone: ChipTone.ok),
                        StatusChip(label: appeal.isLowInventory ? l10n.appealTypeLowInventory : l10n.appealTypeEmergency, tone: ChipTone.info),
                        if (appeal.urgency == 'critical') StatusChip(label: l10n.urgencyCritical, tone: ChipTone.crimson),
                        if (appeal.urgency == 'high') StatusChip(label: l10n.urgencyHigh, tone: ChipTone.wait),
                        if (isMatch) StatusChip(label: l10n.matchesYourBlood, tone: ChipTone.ok),
                      ]),
                      const SizedBox(height: 14),
                      ThinBar(value: progress),
                      const SizedBox(height: 8),
                      Text(
                        appeal.pledgeCount > 0
                            ? '${l10n.unitsProgress(appeal.unitsCollected, appeal.unitsNeeded)} · ${l10n.pledgedCount(appeal.pledgeCount)}'
                            : l10n.unitsProgress(appeal.unitsCollected, appeal.unitsNeeded),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ]),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
